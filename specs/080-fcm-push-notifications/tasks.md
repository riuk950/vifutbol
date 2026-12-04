---

description: "Actionable, dependency-ordered task list for HU 32.1: Firebase Cloud Messaging (FCM) Push Notifications"
---

# Tasks: Firebase Cloud Messaging (FCM) Push Notifications (HU 32.1)

**Input**: Design documents from `/specs/080-fcm-push-notifications/`

**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/data-model.md), [fcm-push-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/contracts/fcm-push-contract.md), [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/quickstart.md)

**Tests**: Included per Constitution Principle III (Pruebas Automatizadas como Puerta de Calidad) and Notion HU 32.1 checklist.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story mapping (`[US1]`, `[US2]`, `[US3]`, `[US4]`)
- Exact file paths included in every task description

---

## Phase 1: Setup (Packages, Native Android/iOS Configuration & Localization)

**Purpose**: Install `firebase_messaging` and `flutter_local_notifications`, configure Android 13+ notification permissions, monochrome icon, core library desugaring, iOS background remote notifications, and Spanish/English `l10n` strings.

- [X] T001 Add `firebase_messaging: ^15.2.5` and `flutter_local_notifications: ^18.0.1` to `pubspec.yaml` and verify dependency resolution with `flutter pub get`
- [X] T002 [P] Enable `isCoreLibraryDesugaringEnabled = true` in `compileOptions` and add `coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")` in `android/app/build.gradle.kts`
- [X] T003 [P] Add `<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />`, default channel metadata `com.google.firebase.messaging.default_notification_channel_id` (`vifutbol_high_importance`), and default icon metadata `com.google.firebase.messaging.default_notification_icon` (`@drawable/ic_stat_vifutbol`) in `android/app/src/main/AndroidManifest.xml`, and create monochrome vector drawable `android/app/src/main/res/drawable/ic_stat_vifutbol.xml`
- [X] T004 [P] Add `UIBackgroundModes` with `remote-notification` to `ios/Runner/Info.plist`
- [X] T005 [P] Add localized push fallback & channel strings (`pushNotificationChannelName`, `pushNotificationChannelDescription`, `pushFallbackResourceUnavailable`, `pushFallbackRoleUnauthorized`, `pushFallbackInvalidTarget`) in `lib/l10n/app_es.arb` and `lib/l10n/app_en.arb` and regenerate via `flutter gen-l10n`

---

## Phase 2: Foundational (Pure Domain Entities, Gateway Port & Dual-Schema SQL Migration)

**Purpose**: Create the technology-agnostic domain models, injectable gateway/repository ports, and the dual-schema Supabase migration (`vifutboldev` + `vifutbolprod`) required by all user stories.

**⚠️ CRITICAL**: Complete this phase before implementing user story services and UI wiring.

- [X] T006 [P] Create `DevicePushPlatform` (`android`, `ios`, `web`) and `DevicePushToken` entity (`id`, `userAccountId`, `token`, `platform`, `updatedAt`, static `redactToken(String? token)` returning `'[EMPTY]'` or `'[REDACTED:len=<N>]'`, and redacted `toString()` never exposing raw tokens) in `lib/domain/entities/device_push_token.dart`
- [X] T007 [P] Create `PushNotificationTargetType` (`refereeMatchAssigned`, `matchDetail`, `competitionDetail`, `newsFeed`, `teamRequests`, `alertsTray`, `unknown`) and `PushNotificationPayload` (`eventId`, `targetType`, `title`, `body`, `matchId`, `tournamentId`, `newsId`, `teamId`, `recipientUserId`, `receivedAt`, `isPrivateResource`, `fromDataMap()`, and `toMatchLiveAlert()` mapper) in `lib/domain/entities/push_notification_payload.dart`
- [X] T008 [P] Create abstract `DevicePushTokenRepository` (`upsertToken`, `deleteToken`, `getCachedToken`, `clearCachedToken`, `getPendingRemovalToken`, `savePendingRemovalToken`, `clearPendingRemovalToken`) in `lib/domain/repositories/device_push_token_repository.dart`
- [X] T009 [P] Create injectable `PushMessagingGateway` port (`isPermissionGranted`, `requestPermission`, `getToken`, `deleteToken`, `onTokenRefresh`, `onForegroundMessage`, `onNotificationOpenedApp`, `getInitialNotification`, `showLocalNotification`) in `lib/domain/services/push_messaging_gateway.dart`
- [X] T010 [P] Create idempotent dual-schema SQL migration applying to both `vifutboldev` and `vifutbolprod`: table `<schema>.user_device_tokens` (`id uuid PK`, `user_account_id uuid NOT NULL REFERENCES <schema>.user_accounts(id) ON DELETE CASCADE`, `token text NOT NULL UNIQUE`, `platform text CHECK (platform IN ('android','ios','web'))`, `created_at`, `updated_at`), index `(user_account_id, updated_at DESC)`, `set_updated_at()` trigger, strict owner-only RLS via `<schema>.current_user_account_id()`, and `SECURITY DEFINER` RPC `<schema>.upsert_user_device_token(p_token text, p_platform text)` in `supabase/migrations/202612040001_user_device_tokens_fcm.sql`

**Checkpoint**: Pure domain contracts and database migration are complete.

---

## Phase 3: User Story 1 - Automatic device registration, token refresh & secure unregistration (Priority: P1) 🎯 MVP

**Goal**: Request OS notification permission once for authenticated non-guest users, persist and refresh device tokens in `<schema>.user_device_tokens`, and unregister/invalidate tokens cleanly on `signOut` and `deleteAccount` with zero raw token logging (FR-001, FR-002, FR-003, FR-004, FR-005, FR-012).

**Independent Test**: Unit tests verify single-prompt guard for authenticated users (skipping guests), `upsert_user_device_token` persistence, `onTokenRefresh` updates, `signOut`/`deleteAccount` cleanup, and zero raw tokens in diagnostic output.

### Tests for User Story 1

- [X] T011 [P] [US1] Write unit tests for `SupabaseDevicePushTokenRepository` (token upsert via RPC, single-device delete, local cache + offline `pending_removal_token` persistence, and zero raw token logging) in `test/unit/infrastructure/supabase_device_push_token_repository_test.dart`
- [X] T012 [P] [US1] Write contract test verifying `202612040001_user_device_tokens_fcm.sql` (covers `vifutboldev` & `vifutbolprod`, `ON DELETE CASCADE`, `UNIQUE`, owner RLS, `upsert_user_device_token`), `AndroidManifest.xml` (`POST_NOTIFICATIONS`, `vifutbol_high_importance`), and `ios/Runner/Info.plist` (`remote-notification`) in `test/unit/infrastructure/fcm_migration_and_manifest_contract_test.dart`

### Implementation for User Story 1

- [X] T013 [US1] Implement `SupabaseDevicePushTokenRepository` (calling `<schema>.upsert_user_device_token` RPC, deleting by `token` on `signOut`, persisting `vifutbol.fcm_cached_token.v1` and `vifutbol.fcm_pending_removal_token.v1` in `LocalStorageRepository`, redacting tokens in all logs) in `lib/infrastructure/repositories/supabase_device_push_token_repository.dart`
- [X] T014 [P] [US1] Implement top-level `@pragma('vm:entry-point') Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message)` in `lib/infrastructure/services/fcm_background_handler.dart` and register `FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler)` safely in `lib/app_bootstrap.dart`
- [X] T015 [US1] Implement `FcmMessagingGateway` adapting `FirebaseMessaging` (with iOS foreground presentation options) and `FlutterLocalNotificationsPlugin` (Android high-importance channel `vifutbol_high_importance`, monochrome icon `@drawable/ic_stat_vifutbol`, and `onNotificationOpenedApp` unifying both `FirebaseMessaging.onMessageOpenedApp` and local `onDidReceiveNotificationResponse` tap payloads) in `lib/infrastructure/services/fcm_messaging_gateway.dart`
- [X] T016 [US1] Implement `FcmNotificationService` (implementing `NotificationService`, wrapping `LocalNotificationService` fallback, single-prompt guard via `vifutbol.fcm_permission_prompted.v1`, guest-user skip, `initializeForAuthenticatedUser()`, `onTokenRefresh` subscription, and `unregisterCurrentDevice()` with offline pending-removal queue) in `lib/infrastructure/services/fcm_notification_service.dart`
- [X] T017 [US1] Add optional `onClearPushToken` callback to `AuthController.signOut()` and `AuthController.deleteAccount()` in `lib/application/controllers/auth_controller.dart`, wire Riverpod providers (`devicePushTokenRepositoryProvider`, `pushMessagingGatewayProvider`, `fcmNotificationServiceProvider`) in `lib/application/providers/push_notifications_providers.dart`, and connect cleanup in `lib/application/providers/auth_providers.dart` and `lib/application/providers/fan_alerts_and_favorites_providers.dart`

**Checkpoint**: Authenticated users register/refresh/unregister device FCM tokens cleanly with full offline & security protection.

---

## Phase 4: User Story 2 - Foreground reception & internal alerts tray synchronization (Priority: P1)

**Goal**: Display a non-intrusive high-importance Spanish local notification when a push arrives in foreground, deduplicate by `eventId`, save into `MatchAlertsRepository`, and refresh the AppBar bell unread counter immediately (FR-006, FR-007, SC-002).

**Independent Test**: Unit tests emit duplicate and distinct foreground messages through a fake `PushMessagingGateway` and assert local notification display, exact single persistence in `MatchAlertsRepository`, and unread badge refresh callback invocation.

### Tests for User Story 2

- [X] T018 [US2] Write unit tests in `test/unit/infrastructure/fcm_notification_service_test.dart` covering: single-prompt permission flow, guest skip, token registration + `onTokenRefresh`, foreground `onMessage` local banner display + `MatchAlertsRepository` deduplication by `eventId` + tray refresh callback, `unregisterCurrentDevice()` online/offline reconciliation, and permission-denied graceful fallback

### Implementation for User Story 2

- [X] T019 [US2] Complete foreground `onMessage` listener in `lib/infrastructure/services/fcm_notification_service.dart` to convert `PushNotificationPayload.toMatchLiveAlert()`, check `MatchAlertsRepository` for existing `eventId` to prevent duplicates, persist new alerts, show local notification via `PushMessagingGateway.showLocalNotification()`, and invoke tray refresh callback connected to `fanAlertsTrayControllerProvider` in `lib/application/providers/push_notifications_providers.dart`

**Checkpoint**: Foreground notifications render locally and synchronize without duplicates with the AppBar bell tray.

---

## Phase 5: User Story 3 - Background & terminated deep-link navigation with role/auth guards (Priority: P1)

**Goal**: Navigate directly to the target screen (`refereeMatchAssigned`, `teamRequests`, `matchDetail`, `competitionDetail`, `newsFeed`) when tapping a notification from background or terminated state, enforcing Q3 auth/role guardrails and duplicate-tap protection (FR-008, FR-009, FR-010, SC-003).

**Independent Test**: Pure unit tests exercise `PushNavigationPolicy` across all target types, signed-out private/public cases, role mismatch, recipient mismatch, missing resource, and duplicate taps.

### Tests for User Story 3

- [X] T020 [P] [US3] Write unit tests for `PushNotificationPayload.fromDataMap()` and `PushNavigationPolicy.resolve()` covering all 6 target types, signed-out private discard → `/auth`, signed-out public open, recipient mismatch, role mismatch, missing resource fallback, and duplicate `eventId` suppression in `test/unit/domain/push_notification_payload_and_policy_test.dart`

### Implementation for User Story 3

- [X] T021 [P] [US3] Implement pure domain `PushNavigationPolicy` and sealed `PushNavigationDecision` (`OpenPushRoute`, `RedirectToAuthDiscardingPrivate`, `FallbackToHomeWithNotice`) per contract §1 in `lib/domain/services/push_navigation_policy.dart`
- [X] T022 [US3] Expose `AppRouter.navigatorKey` and `AppRouter.scaffoldMessengerKey` in `lib/presentation/navigation/app_router.dart`, attach them to `MaterialApp` in `lib/presentation/app.dart`, implement `PushNotificationNavigationCoordinator` (executing `PushNavigationDecision` with localized Spanish SnackBar notices and duplicate-event guard) in `lib/presentation/navigation/push_notification_navigation_coordinator.dart`, and wire authenticated lifecycle + `getInitialNotification()` / `onNotificationOpenedApp` listeners inside `lib/presentation/auth/auth_gate.dart`

**Checkpoint**: Background and terminated notification taps navigate directly and safely across all roles and auth states.

---

## Phase 6: User Story 4 - Remote FCM HTTP v1 dispatch function & operational runbook (Priority: P2)

**Goal**: Deliver the ready-to-deploy FCM HTTP v1 Edge Function supporting `vifutboldev` and `vifutbolprod` with automatic invalid-token pruning and secret-free Spanish operational documentation covering deployment, live testing, and future DB triggers (FR-011 resilience verified in `T018`; FR-012 remote dispatch & docs).

**Independent Test**: Inspect Edge Function contract (schema whitelist `vifutboldev|vifutbolprod`, FCM HTTP v1 OAuth2 JWT signing, `UNREGISTERED` token pruning, zero raw token logs) and confirm operational runbook contains zero real secrets.

### Implementation for User Story 4

- [X] T023 [P] [US4] Create ready-to-deploy Deno Edge Function `supabase/functions/send-push-notification/index.ts` implementing contract §4 (caller auth check, strict `schema` whitelist `vifutboldev|vifutbolprod`, query `<schema>.user_device_tokens`, Google Service Account OAuth2 JWT minting from `FCM_SERVICE_ACCOUNT_JSON`, FCM HTTP v1 `messages:send` with Android `HIGH` priority & `vifutbol_high_importance` channel, automatic `UNREGISTERED`/`INVALID_ARGUMENT` pruning, and redacted summary response)
- [X] T024 [P] [US4] Create secret-free Spanish runbook `docs/FCM_PUSH_NOTIFICATIONS.md` documenting SQL migration deployment (`vifutboldev` & `vifutbolprod`), Edge Function deployment & `FCM_SERVICE_ACCOUNT_JSON` secret setup, payload contract, manual test via Firebase Console / `curl`, and reference trigger wiring for referee assignments, favorites, team requests, and official news

---

## Phase 7: Polish & Cross-Cutting Quality Gate

**Purpose**: Run full static analysis, full automated test suite, secret hygiene scan, and optional live SQL migration application (with user confirmation).

- [X] T025 Run `flutter pub get`, `flutter gen-l10n`, `flutter analyze` (0 issues), full `flutter test` suite (100% pass rate including all 4 new HU 32.1 test files), and scan `git diff` to confirm zero raw secrets or hardcoded Spanish UI strings outside `lib/l10n/`

---

## Dependencies & Execution Order

- **Phase 1 (`T001`–`T005`)**: `T001` runs first for `pubspec.yaml`; `T002`–`T005` run in parallel across distinct files.
- **Phase 2 (`T006`–`T010`)**: All 5 tasks touch distinct files and run in parallel.
- **Phase 3 (`T011`–`T017`)**: `T011`, `T012`, `T014` run in parallel; `T013` + `T015` → `T016` → `T017`.
- **Phase 4 (`T018`–`T019`)**: Depends on `T016`–`T017`; `T018` written before `T019`.
- **Phase 5 (`T020`–`T022`)**: `T020` and `T021` run in parallel (pure domain); `T022` integrates into `AppRouter`, `App`, and `AuthGate`.
- **Phase 6 (`T023`–`T024`)**: Independent files, fully parallel with Phases 4–5.
- **Phase 7 (`T025`)**: Final quality gate after all implementation tasks complete.

## Parallel Examples

- **Setup**: `T002` (Gradle desugaring), `T003` (AndroidManifest + icon), `T004` (iOS Info.plist), `T005` (`l10n` ARB) in parallel.
- **Foundational**: `T006`, `T007`, `T008`, `T009`, `T010` all in parallel.
- **US4**: `T023` (Edge Function) and `T024` (Runbook) in parallel.

## Implementation Strategy

### MVP First
1. Complete Phase 1 (Setup) + Phase 2 (Foundational).
2. Complete Phase 3 (US1 — device registration, refresh & secure cleanup).
3. Complete Phase 4 (US2 — foreground local banner & tray sync) + Phase 5 (US3 — deep-linking).
4. Complete Phase 6 (US4 — FCM HTTP v1 Edge Function & docs) + Phase 7 (`T025` full quality gate).

## Notes

- Never log or commit real FCM tokens, `FCM_SERVICE_ACCOUNT_JSON`, or Firebase Admin private keys.
- `flutter` CLI commands require `BypassSandbox: true`.
- Applying `202612040001_user_device_tokens_fcm.sql` to Oracle Cloud, committing to Git, or closing Notion HU 32.1 requires explicit user confirmation.
