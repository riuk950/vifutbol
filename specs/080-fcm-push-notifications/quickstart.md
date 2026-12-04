# Quickstart Validation Guide: FCM Push Notifications (HU 32.1)

**Feature**: `080-fcm-push-notifications`  
**Date**: 2026-12-04  
**Related Artifacts**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/data-model.md) · [fcm-push-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/080-fcm-push-notifications/contracts/fcm-push-contract.md)

---

## 1. Local Automated Validation Commands

Run from repository root after implementation:

```bash
flutter pub get
flutter gen-l10n
flutter analyze
flutter test test/unit/domain/push_notification_payload_and_policy_test.dart \
             test/unit/infrastructure/fcm_notification_service_test.dart \
             test/unit/infrastructure/supabase_device_push_token_repository_test.dart \
             test/unit/infrastructure/fcm_migration_and_manifest_contract_test.dart
flutter test
```

**Expected outcomes**:
- `flutter analyze`: `No issues found!` (0 errors, 0 warnings).
- Targeted push notification tests + full `flutter test` suite: 100% pass rate with zero network dependency.

---

## 2. Database Migration Application (`vifutboldev` & `vifutbolprod`)

Apply `supabase/migrations/202612040001_user_device_tokens_fcm.sql` against Oracle Cloud PostgreSQL (idempotent across both schemas):

```bash
psql "$DATABASE_URL" -f supabase/migrations/202612040001_user_device_tokens_fcm.sql
```

**Verify**:
- `\d vifutboldev.user_device_tokens` and `\d vifutbolprod.user_device_tokens` both exist with `UNIQUE (token)`, `ON DELETE CASCADE` to `user_accounts(id)`, RLS enabled, and `upsert_user_device_token(text, text)` function present.

---

## 3. End-to-End Device Verification Scenarios

1. **Permission & Token Registration (`FR-001`, `FR-002`)**:
   - Sign in on Android 13+ (or iOS) with an authenticated non-guest account → confirm OS notification permission prompt appears once, approve it, and confirm a row appears in `vifutboldev.user_device_tokens` (or `vifutbolprod.user_device_tokens`) for `user_account_id` with zero raw token printed in Logcat.
2. **Foreground Delivery & Tray Sync (`FR-006`, `FR-007`)**:
   - Keep app open in foreground and send a test notification via Firebase Console (Messaging) or `send-push-notification` Edge Function → confirm high-importance Spanish local banner appears and the AppBar bell badge increments without duplicates.
3. **Background & Terminated Deep-Linking (`FR-008`, `FR-009`, `FR-010`)**:
   - Background or force-close the app, send a notification with `data.type = "referee_match_assigned"` (or `"news_published"`), tap it → confirm direct navigation to the target screen (or safe fallback if unauthenticated / wrong role).
4. **Sign-Out & Permission-Denied Resilience (`FR-005`, `FR-011`)**:
   - Sign out → confirm the device row is deleted from `user_device_tokens`.
   - Deny OS notification permission on a fresh install → confirm the app operates normally with internal bell alerts and zero blocking errors.
