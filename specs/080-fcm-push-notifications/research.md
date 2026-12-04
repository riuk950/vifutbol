# Phase 0 Research: Firebase Cloud Messaging (FCM) Push Notifications (HU 32.1)

**Feature**: `080-fcm-push-notifications`  
**Date**: 2026-12-04  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md)

## Codebase Audit

- `firebase_core` (`^3.12.1`) and `firebase_auth` (`^5.5.1`) are already integrated and safely initialized in `lib/app_bootstrap.dart` (tolerating headless `flutter test` environments).
- Existing alert infrastructure already exists:
  - `lib/domain/services/notification_service.dart` (`isPermissionGranted`, `requestPermission`, `dispatchAlert`)
  - `lib/infrastructure/services/local_notification_service.dart` (local-only fallback)
  - `lib/domain/entities/match_live_alert.dart`, `MatchAlertType`, `MatchAlertsRepository` (`HybridMatchAlertsRepository` + `LocalMatchAlertsRepository`), `FanAlertsBellAction`, and `FanAlertsTraySheet`.
- `lib/presentation/app.dart` uses `AppRouter.router.generator` (Fluro) without a global `navigatorKey` or `scaffoldMessengerKey` yet.
- `lib/application/controllers/auth_controller.dart` centralizes `signOut()` and `deleteAccount()`.
- Supabase migrations live in `supabase/migrations/` (latest: `202612010004_guard_dev_auth_trigger_for_prod.sql`) and use `<schema>.current_user_account_id()` and `<schema>.set_updated_at()` across `vifutboldev` and `vifutbolprod`.

---

## Technical Decisions

### 1. FCM & Local Notifications Packages + Android Core Library Desugaring

- **Decision**: Add `firebase_messaging: ^15.2.5` (compatible with existing `firebase_core: ^3.12.1`) and `flutter_local_notifications: ^18.0.1` to `pubspec.yaml`. Enable `isCoreLibraryDesugaringEnabled = true` and `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")` in `android/app/build.gradle.kts`, declare `POST_NOTIFICATIONS` and default channel `vifutbol_high_importance` in `android/app/src/main/AndroidManifest.xml`, and add `UIBackgroundModes` (`remote-notification`) in `ios/Runner/Info.plist`.
- **Rationale**: `firebase_messaging` handles background/terminated system notifications natively, while `flutter_local_notifications` is required to render non-intrusive high-importance banners in foreground (`onMessage`) on Android and custom tap payloads. Core library desugaring is required by `flutter_local_notifications` v18+ on Android API < 26.
- **Alternatives considered**:
  - *In-app snackbars only in foreground*: Rejected because Notion HU 32.1 explicitly specifies `flutter_local_notifications` with a high-importance Android channel (`POST_NOTIFICATIONS` + monochrome icon).

### 2. Injectable `PushMessagingGateway` for 100% Headless Unit Testability

- **Decision**: Introduce `PushMessagingGateway` (domain/infrastructure port) abstracting `FirebaseMessaging` (`requestPermission`, `getToken`, `deleteToken`, `onTokenRefresh`, `onMessage`, `onMessageOpenedApp`, `getInitialMessage`) and `FlutterLocalNotificationsPlugin` (`initialize`, `showForegroundNotification`). Implement `FcmNotificationService` against this gateway and wrap `LocalNotificationService` for headless/offline fallback.
- **Rationale**: Keeps `flutter test` 100% deterministic with zero native platform channel crashes or real network calls (Constitution Principle III & IV), while preserving full backward compatibility with all existing tests calling `NotificationService`.
- **Alternatives considered**:
  - *Calling `FirebaseMessaging.instance` directly inside controllers*: Rejected because it couples application logic to Firebase SDK and breaks headless widget/unit tests.

### 3. Single-Prompt Authenticated Permission Policy (Clarification Q2)

- **Decision**: Track whether the OS permission prompt has already been presented on this device via a local storage flag (`vifutbol.fcm_permission_prompted.v1`). Trigger `requestPermission()` automatically **once** when a non-guest authenticated session becomes active (post-login or app reopen with active session if not yet prompted). Never prompt guest fans (`user.isGuestFan == true`) and never auto-reprompt after user denial.
- **Rationale**: Directly implements `Clarification Q2` (`FR-001`) and `docs/MOBILE_GUIDELINES.md` (respectful permission handling without blocking core app flows).
- **Alternatives considered**:
  - *Prompting on cold launch before login*: Rejected because guest users have no authenticated account to bind a device token to.

### 4. Dual-Schema `user_device_tokens` Table with Strict Owner RLS & Cascade Delete

- **Decision**: Add idempotent migration `supabase/migrations/202612040001_user_device_tokens_fcm.sql` using a `DO $$ ... END $$;` loop over `ARRAY['vifutboldev', 'vifutbolprod']` (executing per schema when present). Define:
  - `id uuid PRIMARY KEY DEFAULT gen_random_uuid()`
  - `user_account_id uuid NOT NULL REFERENCES <schema>.user_accounts(id) ON DELETE CASCADE`
  - `token text NOT NULL UNIQUE` (enforcing single active owner per physical device token!)
  - `platform text NOT NULL CHECK (platform IN ('android', 'ios', 'web'))`
  - `created_at timestamptz`, `updated_at timestamptz` with `set_updated_at()` trigger.
  - Strict RLS policies for `authenticated` (`SELECT`, `INSERT`, `UPDATE`, `DELETE`) restricted to `user_account_id = (SELECT <schema>.current_user_account_id())`, plus `GRANT ALL` to `service_role`.
  - Also add a `SECURITY DEFINER` helper RPC `upsert_user_device_token(p_token text, p_platform text)` scoped to `current_user_account_id()` so if User B signs in on a device previously owned by User A (even if User A logged out offline), the token cleanly transfers ownership to User B without RLS conflict on the `UNIQUE(token)` constraint!
- **Rationale**: Plain client-side `UPSERT` with `UNIQUE(token)` fails under strict owner RLS if an orphaned row from a previous user still holds that `token` (e.g., after an offline sign-out). A narrow `SECURITY DEFINER` RPC bound to `current_user_account_id()` guarantees atomic ownership transfer while maintaining zero cross-user read exposure (`FR-003`, Edge Case: account switch on same device).
- **Alternatives considered**:
  - *Composite `UNIQUE(user_account_id, token)`*: Rejected because two accounts could simultaneously hold the same physical device token if User A logged out offline, risking cross-account push leaks (`SC-004`).

### 5. Offline-Resilient Token Unregistration in `signOut` & `deleteAccount`

- **Decision**: Inject an optional non-blocking `Future<void> Function({String? userAccountId})? onClearPushToken` hook into `AuthController` (defaulting to no-op in legacy unit tests). On `signOut()` and `deleteAccount()`:
  1. Delete the current device token from `<schema>.user_device_tokens` (best-effort with short timeout).
  2. Call `gateway.deleteToken()` locally so FCM invalidates the token immediately.
  3. If offline when deleting remotely, persist `pending_removal_token` in `LocalStorageRepository` so the next online startup reconciles and deletes it remotely without ever blocking `signOut()` (`FR-005`, `FR-011`, `SC-004`).
  4. On `deleteAccount()`, `ON DELETE CASCADE` from `user_accounts` automatically removes **all** device tokens for that user across every device.
- **Rationale**: Guarantees `signOut()` and `deleteAccount()` remain responsive offline while preventing cross-account notifications.

### 6. Foreground Deduplication & Internal Tray Synchronization

- **Decision**: Map incoming foreground FCM messages to `MatchLiveAlert` using a deterministic `eventId` (`data['event_id']` or `message.messageId` fallback). Before saving into `MatchAlertsRepository` and showing a local notification, check `alertsRepository` for an existing alert with the same `id` (`FR-007`), then trigger `fanAlertsTrayControllerProvider.notifier.loadAlerts()` so the AppBar bell badge increments immediately (`SC-002`).
- **Rationale**: Prevents duplicate alerts when both remote push and local/hybrid alert polling emit the same match event.

### 7. Role- & Auth-Aware Deep-Link Navigation Policy (Clarification Q3)

- **Decision**: Add `AppRouter.navigatorKey` and `AppRouter.scaffoldMessengerKey` to `MaterialApp`. Introduce pure domain `PushNavigationPolicy.resolve(payload, authState, resourceExists)`:
  - **Signed out + private target** (`refereeMatchAssigned`, `teamRequests`): navigate to `/auth` (`WelcomeAuthScreen`) and discard the private target immediately (`Clarification Q3`).
  - **Signed out + public target** (`matchDetail`, `competitionDetail`, `newsFeed`): allow opening the public route.
  - **Signed in + valid authorized target**: navigate directly to the target route (`/panel` for referee assignment, `/matches` or match/competition detail, `/news`, `/player/team-requests`) while guarding against duplicate stacked routes on repeated taps.
  - **Signed in + missing resource or unauthorized role**: navigate safely to `/` (`AppShellScreen`) and show a brief localized Spanish SnackBar (`l10n`, zero hardcoded strings).
- **Rationale**: Cleanly separates navigation authorization logic into a unit-testable pure domain policy (`FR-008`, `FR-009`, `FR-010`, `Clarification Q3`).

### 8. Remote FCM HTTP v1 Dispatch Edge Function (Clarification Q1)

- **Decision**: Create `supabase/functions/send-push-notification/index.ts` (Deno / Supabase Edge Function) using the modern **FCM HTTP v1 API** (`https://fcm.googleapis.com/v1/projects/{project_id}/messages:send`) authenticated via Google Service Account OAuth2 JWT (`FCM_SERVICE_ACCOUNT_JSON`), targeting either `vifutboldev` or `vifutbolprod` via explicit validated `schema` parameter, pruning `UNREGISTERED` tokens automatically, and logging only redacted token counts/statuses. Document deployment, test invocation, and future database triggers in `docs/FCM_PUSH_NOTIFICATIONS.md`.
- **Rationale**: Legacy FCM Server Keys are deprecated by Google; FCM HTTP v1 with Service Account OAuth2 is the official production standard and directly fulfills `Clarification Q1` & `FR-012`.
- **Alternatives considered**:
  - *Legacy FCM HTTP API*: Rejected (permanently shut down by Google).
