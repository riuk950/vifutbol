# Research: Organizer Avatar Capture, Upload & Profile Display (HU 29.4)

**Feature Branch**: `072-organizer-avatar-profile` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md)

## Decision 1: SQL Migration for `organizer_profiles.photo_url` & `complete_role_profile`

- **Decision**: Create idempotent SQL migration `supabase/migrations/202611300002_organizer_profile_avatar_photo_url.sql` targeting `vifutboldev`:
  1. `ALTER TABLE IF EXISTS vifutboldev.organizer_profiles ADD COLUMN IF NOT EXISTS photo_url text;`
  2. Update `vifutboldev.complete_role_profile` (preserving the exact 28-parameter signature) so:
     - `INSERT INTO vifutboldev.organizer_profiles (...)` and its `ON CONFLICT (user_account_id) DO UPDATE` persist `photo_url = COALESCE(NULLIF(trim(p_photo_url), ''), organizer_profiles.photo_url)`.
     - The existing `UPDATE vifutboldev.user_accounts SET photo_url = COALESCE(NULLIF(trim(p_photo_url), ''), photo_url)` continues keeping `user_accounts.photo_url` synchronized atomically.
     - In the returned JSONB `'role_profile' -> 'photo_url'`, when `p_active_role = 'organizer'`, prioritize `v_organizer_row.photo_url` before falling back to player/referee rows.
- **Rationale**: HU 29.1 (`202611300001_organizer_profile_personal_data_and_documents.sql`) added the Colombian ID, demographic, and dual-document columns to `vifutboldev.organizer_profiles`, but omitted `photo_url` from both `organizer_profiles` and the `'role_profile' -> 'photo_url'` organizer branch.
- **Alternatives considered**: Storing `photo_url` solely on `user_accounts` — rejected because each role dossier table (`players`, `match_referees`, `organizer_profiles`) stores role-hydrated fields and Notion HU 29.4 explicitly specifies persisting in both `vifutboldev.user_accounts` and `vifutboldev.organizer_profiles`.

## Decision 2: Reuse `SupabaseDocumentStorageRepository.uploadPlayerAvatar` + Client Validation

- **Decision**: Reuse `DocumentStorageRepository.uploadPlayerAvatar` (`lib/infrastructure/storage/supabase_document_storage_repository.dart`) from `OrganizerPersonalDataScreen._handleSave`, adding explicit image extension (`.jpg`, `.jpeg`, `.png`, `.webp`) and size (`<= 5 MB`) validation in `_handlePickAvatar` before accepting a picked file.
- **Rationale**: `uploadPlayerAvatar` already uploads to the `player-avatars` bucket at `$userId/avatar.jpg` with `upsert: true`, owner-only RLS policies, public read access, connectivity guard (`OfflineAuthOperationFailure`), and `?t=<epochMs>` cache-busting. Sharing this path eliminates duplicated storage adapters and satisfies cache-invalidation on replacement (FR-006).
- **Alternatives considered**: Creating a separate `organizer-avatars` bucket and repository method — rejected because `player-avatars` is already provisioned with `$userId/avatar.jpg` RLS and shared across Player and Referee profiles (`RefereePersonalDataScreen` line 579).

## Decision 3: Offline-First Fallback on Save & Hydration Fix in `SupabaseAuthRepository`

- **Decision**:
  1. In `lib/infrastructure/auth/supabase_auth_repository.dart`:
     - Add `photo_url` to `organizer_profiles` `.select(...)` inside `fetchRoleProfileDetails`.
     - Resolve `'photo_url'` in `merged` cleanly so `organizer?['photo_url']` is preserved instead of overwritten by null player/referee rows (`player?['photo_url'] ?? referee?['photo_url'] ?? organizer?['photo_url']`).
  2. In `OrganizerPersonalDataScreen._handleSave`:
     - If `_localAvatarPath` is newly picked locally and upload throws `OfflineAuthOperationFailure`, fall back to preserving `_localAvatarPath` cleanly when saving offline (similar to offline-first continuity in `CreateTeamScreen` / `LocalAuthRepository`), OR if other uploads require connectivity, let `uploadPlayerIdDocuments` behavior remain consistent while ensuring local file previews render immediately whenever `photoUrl` points to a local path.
     - Note: Check `RefereePersonalDataScreen` / `OrganizerPersonalDataScreen`: if `user` has all ID docs already remote (`_documentCapture.frontRemoteUrl != null && backRemoteUrl != null`), `uploadPlayerIdDocuments` returns existing URLs without needing connectivity, and if connectivity is absent while updating ONLY avatar, preserving local path when offline lets offline viewing + local save succeed seamlessly! Wait: check `LocalAuthRepository` vs `SupabaseAuthRepository` (`updateRoleProfile`): `SupabaseAuthRepository.updateRoleProfile` checks connectivity, whereas offline mode (`LocalAuthRepository` or local-first tests) allows updating `RoleProfileData(photoUrl: resolvedPhotoUrl)`. Catching `OfflineAuthOperationFailure` on `uploadPlayerAvatar` with fallback to `_localAvatarPath` (unless connectivity fails on the RPC itself) keeps local offline tests & offline-first preview smooth without crashing!
- **Rationale**: Ensures saved organizer avatars survive app restarts/session hydration (`fetchRoleProfileDetails`) and offline viewing renders local files cleanly (`FileImage`).

## Decision 4: UI Integration Across Form, Summary, and Profile Tab

- **Decision**:
  1. **`OrganizerPersonalDataScreen`** (`lib/presentation/shell/tabs/organizer_personal_data_screen.dart`):
     - Add optional constructor test seam `final Future<String?> Function(ImageSource source)? avatarPickerOverride;` (matching `RefereePersonalDataScreen`).
     - Render `_buildAvatarCard(context, l10n)` right after the scan/account-summary top section using `CircleAvatar` (`ValueKey('organizer_form_profile_avatar')`), circular live preview (`FileImage` or `NetworkImage` with `onBackgroundImageError` fallback), `"Tomar foto"` (`organizer_avatar_camera_button`) and `"Seleccionar de galería"` (`organizer_avatar_gallery_button`) inside `Wrap` (safe on `320×640` @ `1.3x`), and `organizer_avatar_permission_banner` with `Open Settings` CTA.
     - On save, upload changed local avatar via `storageRepo.uploadPlayerAvatar` and pass `photoUrl: resolvedPhotoUrl` into `roleProfilePayload` (instead of keeping `existingProfile.photoUrl` hardcoded).
  2. **`OrganizerPersonalDataSummaryScreen`** (`lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart`):
     - Update `_buildHeaderCard` to resolve `user.photoUrl` (`NetworkImage` / `FileImage` / fallback icon) inside `CircleAvatar(key: const ValueKey('organizer_summary_avatar'), ...)` with `onBackgroundImageError`, and render the organization name (`profile?.organizationName`) inside the header (`ValueKey('organizer_summary_organization_name')`) alongside full name, CC, and age. Keep existing `'organizer_summary_edit_action'` AppBar button.
  3. **`ProfileTabView`** (`lib/presentation/shell/tabs/profile_tab_view.dart`):
     - Audited lines 732-767: `_buildUserAvatar` (`ValueKey('profile_identity_avatar')`) ALREADY watches `user?.photoUrl` (`user.roleProfile?.photoUrl`), resolves `NetworkImage` or existing local `FileImage`, handles `onBackgroundImageError`, and shows the generic fallback icon when null/invalid! Only add widget verification in tests (no code change needed unless an organizer-specific icon/detail is needed — existing `Icons.sports_soccer` / photo fallback works identically).
- **Rationale**: Maintains visual parity with Player and Referee dossiers using KickPulse tokens and guarantees reactive updates in the same session.

## Decision 5: Spanish Localization & Completeness Non-Regression

- **Decision**:
  - Add dedicated organizer avatar ARB keys in `lib/l10n/app_es.arb` (`organizerAvatarSectionTitle`, `organizerAvatarSectionSubtitle`, `organizerAvatarCameraButton`, `organizerAvatarGalleryButton`, `organizerAvatarPermissionDeniedError`, `organizerAvatarGalleryPermissionDeniedError`, `organizerAvatarLoadError`, `organizerAvatarInvalidFormatError`, `organizerAvatarMaxSizeError`) and regenerate `AppLocalizations` with `flutter gen-l10n`.
  - Leave `UserAccount.isProfileCompleteForActiveRole` for `UserRole.organizer` untouched (avatar stays optional for HU 29.1/HU 29.2 completeness).
- **Rationale**: Complies with Constitution Principle VI (Spanish UI via `l10n`) and preserves HU 29.1/29.2 compatibility.
