# Quickstart Validation Guide: Organizer Avatar Profile (HU 29.4)

**Feature Branch**: `072-organizer-avatar-profile` | **Date**: 2026-11-30  
**Contracts**: [organizer-avatar-profile-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/contracts/organizer-avatar-profile-contract.md)  
**Data Model**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/data-model.md)

## 1. Prerequisites & SQL Migration

1. Apply `supabase/migrations/202611300002_organizer_profile_avatar_photo_url.sql` on `supabase-db` (`vifutboldev` schema, using `-U supabase_admin`) and verify `organizer_profiles.photo_url` exists via `information_schema.columns`.
2. Regenerate localization bindings after editing `lib/l10n/app_es.arb`:
   ```bash
   flutter gen-l10n
   ```

## 2. Static Verification

```bash
flutter analyze
```

Expected: `No issues found!` (`0` errors, `0` warnings).

## 3. Automated Validation Scenarios

Run targeted tests covering organizer avatar upload, hydration, UI rendering, permissions/error resilience, and compact layout (`320×640` @ `1.3x`):

```bash
flutter test \
  test/unit/organizer_profile_completeness_test.dart \
  test/widget/organizer_personal_data_screen_test.dart \
  test/widget/organizer_personal_data_summary_screen_test.dart \
  test/widget/organizer_avatar_profile_test.dart
```

Key verified scenarios:
1. Camera/gallery selection previews image in `organizer_form_profile_avatar`, allows replacement before save, calls `uploadPlayerAvatar`, and persists `photoUrl` in `updateRoleProfile`.
2. Invalid extension or `> 5 MB` file is rejected with clear Spanish error without losing form state; denied camera/gallery permissions show `organizer_avatar_permission_banner`.
3. `ProfileTabView` (`profile_identity_avatar`) and `OrganizerPersonalDataSummaryScreen` (`organizer_summary_avatar`) display saved local/remote avatar reactively and fall back safely when absent or invalid.
4. `SupabaseAuthRepository.fetchRoleProfileDetails` / `complete_role_profile` preserve organizer `photo_url`.
5. `320×640` viewport at `TextScaler.linear(1.3)` renders form avatar card, Profile identity card, and Summary header with `0` overflow errors.

## 4. Full Suite Gate

```bash
flutter test
```

Expected: All tests pass (`All tests passed!`).
