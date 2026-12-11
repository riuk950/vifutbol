# Implementation Plan: Firebase Cloud Messaging (FCM) Push Notifications (HU 32.1)

**Branch**: `080-fcm-push-notifications` | **Date**: 2026-12-04 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md)

**Input**: Feature specification from `/specs/080-fcm-push-notifications/spec.md` (Notion HU 32.1: *Integración de Firebase Cloud Messaging (FCM) para Notificaciones Push en Tiempo Real*).

---

## Summary

Integrate end-to-end real-time push notifications across Android and iOS using `firebase_messaging` and `flutter_local_notifications` wired into `vifutbol`'s Clean Architecture. Add a pure domain layer (`DevicePushToken`, `PushNotificationPayload`, `PushNavigationPolicy`, `DevicePushTokenRepository`, `PushMessagingGateway`), an injectable `FcmNotificationService` (implementing `NotificationService` and wrapping `LocalNotificationService` fallback) that requests OS notification permission once post-login for authenticated non-guest users, persists and refreshes device tokens in Supabase (`<schema>.user_device_tokens` across both `vifutboldev` and `vifutbolprod` with owner-only RLS, `ON DELETE CASCADE`, and atomic ownership transfer RPC), unregisters tokens safely on `signOut` / `deleteAccount` (with offline pending-removal reconciliation), displays high-importance Spanish local notifications in foreground synced and deduplicated with `MatchAlertsRepository` / `FanAlertsBellAction`, handles background and terminated deep-linking via `AppRouter.navigatorKey` with auth/role guardrails, and provides a ready-to-deploy FCM HTTP v1 Edge Function (`supabase/functions/send-push-notification/index.ts`) plus secret-free operational documentation (`docs/FCM_PUSH_NOTIFICATIONS.md`) and full headless unit tests.

---

## Technical Context

**Language/Version**: Dart `^3.12.0` / Flutter `3.44.0` (`stable`) · Gradle Kotlin DSL (Java 17, core library desugaring `2.1.4`) · PostgreSQL (Supabase self-hosted on Oracle Cloud) · TypeScript / Deno (Supabase Edge Function)

**Primary Dependencies**: `firebase_core: ^3.12.1` (existing), `firebase_messaging: ^15.2.5`, `flutter_local_notifications: ^18.0.1`, `supabase_flutter: ^2.18.3`, `flutter_riverpod: ^2.6.1`, `fluro: ^2.0.5`, `mocktail: ^1.0.4`

**Storage**: Remote PostgreSQL table `<schema>.user_device_tokens` (in both `vifutboldev` and `vifutbolprod`, `ON DELETE CASCADE` from `user_accounts(id)`) + local Hive key-value entries (`vifutbol.fcm_permission_prompted.v1`, `vifutbol.fcm_cached_token.v1`, `vifutbol.fcm_pending_removal_token.v1`) + existing `MatchAlertsRepository`

**Testing**: `flutter analyze` (0 issues) + headless `flutter test` suite covering payload parsing, `PushNavigationPolicy` (signed-out private/public, role mismatch, missing resource, duplicate tap), `FcmNotificationService` (permission granted/denied, single-prompt guard, token registration/refresh, foreground deduplication + tray sync, offline logout reconciliation, zero raw token logging), `SupabaseDevicePushTokenRepository`, and SQL/manifest contract tests

**Target Platform**: Android (API 21+, Android 13+ `POST_NOTIFICATIONS`, high-importance channel `vifutbol_high_importance`) and iOS (APNs `remote-notification` background mode + foreground presentation options)

**Project Type**: Mobile application (Flutter) + Supabase SQL migration + Deno Edge Function

**Performance Goals**: Token registration/refresh `< 5s` (`SC-001`); foreground local notification + internal tray sync `< 2s` (`SC-002`); non-blocking sign-out/delete unregistration `< 3s` (`SC-004`)

**Constraints**: Zero raw FCM tokens in logs, `toString()`, or user error messages (`FR-012`, `SC-006`); zero blocking errors when OS permission is denied or device is offline (`FR-011`, `SC-005`); strict owner-only RLS and DEV/PROD schema isolation (`FR-003`); all user-visible Spanish text centralized in `l10n` (Constitution Principle VI)

**Scale/Scope**: 5 domain files, 4 infrastructure files, 2 application/provider wiring updates, 2 presentation/routing updates (`app.dart`, `app_router.dart`, `auth_gate.dart` listener), `l10n` ARB updates, Android/iOS native configs, 1 dual-schema SQL migration, 1 Deno Edge Function, 1 operational runbook, and 4 unit/contract test files

---

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle (Constitution v2.0.0) | Pre-Design | Post-Design | Verification Notes |
|---|---|---|---|
| **I. La Spec Manda (Spec-Driven Development)** | PASS | PASS | Strictly derived from [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md) (`FR-001`–`FR-012`, `SC-001`–`SC-006`) and all 3 resolved clarifications (`Session 2026-12-04`). |
| **II. Integridad de Datos y Fuente de Verdad Transparente** | PASS | PASS | `user_device_tokens` enforces `UNIQUE(token)`, `ON DELETE CASCADE` from `user_accounts(id)`, atomic ownership transfer RPC, and strict `vifutboldev` / `vifutbolprod` isolation; foreground alerts deduplicate against `MatchAlertsRepository`. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | PASS | Injectable `PushMessagingGateway` enables 100% headless unit testing of domain policy, FCM service, token repository, and migration/manifest contracts with zero network dependency. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | PASS | Domain entities, repository interface, gateway port, and `PushNavigationPolicy` have zero Firebase/Supabase/Flutter UI imports; infrastructure adapters implement them cleanly. |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | PASS | `PushNavigationPolicy` enforces role checks for private targets (`referee`, `player`, `coach`) and discards private payloads when signed out; fallback notices use KickPulse theme SnackBars. |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | PASS | All Dart identifiers, SQL objects, Edge Function code, tests, and commits in English; all notification channel labels, fallback notices, and runbook text in Spanish (`l10n` ARB keys). |
| **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)** | PASS | PASS | Covers all 3 lifecycle states (foreground/background/terminated), single-prompt OS permission resilience, offline pending-removal queue, duplicate-tap route guard, and zero raw token logging. |

---

## Project Structure

### Documentation (this feature)

```text
specs/080-fcm-push-notifications/
├── spec.md                                      # Feature specification + 3 clarifications
├── checklists/
│   └── requirements.md                          # Spec quality checklist (16/16 PASS)
├── plan.md                                      # This file (/speckit-plan output)
├── research.md                                  # Phase 0 architecture & codebase audit
├── data-model.md                                # SQL schema, domain entities, storage keys & lifecycle
├── quickstart.md                                # Local tests, migration & device verification guide
├── contracts/
│   └── fcm-push-contract.md                     # Payload schema, route policy, gateway, SQL & Edge Function contracts
└── tasks.md                                     # Phase 2 output (/speckit-tasks — not created yet)
```

### Source Code & Infrastructure Files (repository root)

```text
lib/
├── domain/
│   ├── entities/
│   │   ├── device_push_token.dart               # New — DevicePushToken + DevicePushPlatform + redactToken()
│   │   └── push_notification_payload.dart       # New — PushNotificationPayload + PushNotificationTargetType + toMatchLiveAlert()
│   ├── repositories/
│   │   └── device_push_token_repository.dart    # New — Abstract token persistence & offline queue contract
│   └── services/
│       ├── notification_service.dart            # Existing (backward-compatible)
│       ├── push_messaging_gateway.dart          # New — Injectable SDK port (FCM + local notifications)
│       └── push_navigation_policy.dart          # New — Pure role/auth-aware deep-link resolution policy
├── infrastructure/
│   ├── repositories/
│   │   └── supabase_device_push_token_repository.dart  # New — PostgREST RPC/delete + LocalStorage offline queue
│   └── services/
│       ├── fcm_background_handler.dart          # New — Top-level @pragma('vm:entry-point') background handler
│       ├── fcm_messaging_gateway.dart           # New — FirebaseMessaging + FlutterLocalNotificationsPlugin adapter
│       └── fcm_notification_service.dart        # New — Implements NotificationService (lifecycle, dedup, cleanup)
├── application/
│   ├── controllers/
│   │   └── auth_controller.dart                 # Updated — Optional onClearPushToken hook on signOut & deleteAccount
│   └── providers/
│       ├── auth_providers.dart                  # Updated — Wires push token cleanup callback into AuthController
│       ├── fan_alerts_and_favorites_providers.dart  # Updated — Connects NotificationService with FCM service when available
│       └── push_notifications_providers.dart    # New — Riverpod providers for gateway, token repo, FCM service & coordinator
├── presentation/
│   ├── app.dart                                 # Updated — Attaches AppRouter.navigatorKey & scaffoldMessengerKey
│   ├── auth/
│   │   └── auth_gate.dart                       # Updated — Triggers single-prompt FCM bootstrap on authenticated session
│   └── navigation/
│       ├── app_router.dart                      # Updated — Exposes navigatorKey & scaffoldMessengerKey
│       └── push_notification_navigation_coordinator.dart  # New — Executes PushNavigationDecision with SnackBar l10n & dedup
├── l10n/
│   ├── app_es.arb                               # Updated — Spanish push notification fallback & channel strings
│   └── app_en.arb                               # Updated — Matching English template keys
└── app_bootstrap.dart                           # Updated — Registers FirebaseMessaging.onBackgroundMessage safely

android/
└── app/
    ├── build.gradle.kts                         # Updated — Core library desugaring for flutter_local_notifications
    └── src/main/
        ├── AndroidManifest.xml                  # Updated — POST_NOTIFICATIONS + default FCM channel/icon metadata
        └── res/drawable/ic_stat_vifutbol.xml    # New — Monochrome vector notification status icon

ios/
└── Runner/
    └── Info.plist                               # Updated — UIBackgroundModes remote-notification

supabase/
├── migrations/
│   └── 202612040001_user_device_tokens_fcm.sql  # New — Dual-schema (vifutboldev + vifutbolprod) table, RLS & upsert RPC
└── functions/
    └── send-push-notification/
        └── index.ts                             # New — Ready-to-deploy Deno FCM HTTP v1 dispatch Edge Function

docs/
└── FCM_PUSH_NOTIFICATIONS.md                    # New — Secret-free Spanish operational & trigger wiring guide

test/
└── unit/
    ├── domain/
    │   └── push_notification_payload_and_policy_test.dart
    └── infrastructure/
        ├── fcm_notification_service_test.dart
        ├── supabase_device_push_token_repository_test.dart
        └── fcm_migration_and_manifest_contract_test.dart
```

**Structure Decision**: Follows `vifutbol`'s strict four-layer Clean Architecture (`domain` → `application` → `infrastructure` → `presentation`) plus `supabase/migrations/` and `supabase/functions/`, keeping all existing tests backward-compatible via injectable gateways and optional callbacks.

---

## Complexity Tracking

> No Constitution violations. Table intentionally empty.

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| *(none)* | — | — |
