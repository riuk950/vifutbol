# Tasks: Captura y Subida de Foto de Avatar del Organizador y Visualización en Perfil (HU 29.4)

**Input**: Design documents from `/specs/072-organizer-avatar-profile/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/data-model.md), [contracts/organizer-avatar-profile-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/contracts/organizer-avatar-profile-contract.md), [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/072-organizer-avatar-profile/quickstart.md)

**Tests**: Included to verify avatar capture/upload, format & size validation, permission denial handling, offline continuity, Profile/Summary rendering, and `320×640` @ `130%` layout safety.

---

## Phase 1: Setup (Database Schema & Spanish Localization)

**Purpose**: Provision the `vifutboldev.organizer_profiles.photo_url` column & RPC update on Supabase and generate the Spanish `l10n` strings.

- [x] T001 Create idempotent SQL migration `supabase/migrations/202611300002_organizer_profile_avatar_photo_url.sql` adding `photo_url text` to `vifutboldev.organizer_profiles`, updating `vifutboldev.complete_role_profile` (preserving its 28-parameter signature) to persist `photo_url` in `organizer_profiles` alongside `user_accounts` and prioritize `v_organizer_row.photo_url` when `p_active_role = 'organizer'`, and issuing `NOTIFY pgrst, 'reload schema'`
- [x] T002 Apply `supabase/migrations/202611300002_organizer_profile_avatar_photo_url.sql` on remote `supabase-db` via SSH (`-U supabase_admin`) and verify `vifutboldev.organizer_profiles.photo_url` exists
- [x] T003 [P] Add the 9 Spanish organizer avatar localization keys (`organizerAvatarSectionTitle`, `organizerAvatarSectionSubtitle`, `organizerAvatarCameraButton`, `organizerAvatarGalleryButton`, `organizerAvatarPermissionDeniedError`, `organizerAvatarGalleryPermissionDeniedError`, `organizerAvatarLoadError`, `organizerAvatarInvalidFormatError`, `organizerAvatarMaxSizeError`) with `@` metadata to `lib/l10n/app_es.arb`
- [x] T004 Regenerate localization bindings (`lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_es.dart`) via `flutter gen-l10n`

---

## Phase 2: Foundational (Auth Repository Hydration)

**Purpose**: Ensure Supabase auth hydration selects and preserves `organizer_profiles.photo_url`.

- [x] T005 Update `SupabaseAuthRepository.fetchRoleProfileDetails` in `lib/infrastructure/auth/supabase_auth_repository.dart` to select `photo_url` from `organizer_profiles` and preserve `organizer['photo_url']` in `merged['photo_url']` without letting null player/referee rows overwrite it

---

## Phase 3: User Story 1 & User Story 3 — Avatar Capture, Validation, Upload & Offline Resilience (Priority: P1/P2)

**Goal**: Enable the Organizer to take or pick an avatar photo in their personal data form with real-time circular preview, validate format/size and permission denials cleanly in Spanish, upload to Storage on save (with offline fallback), and persist `photoUrl` atomically.

**Independent Test**: Open `OrganizerPersonalDataScreen`, pick a valid avatar image via camera/gallery, confirm `organizer_form_profile_avatar` displays it, replace it before saving, save verifying `uploadPlayerAvatar` + `updateRoleProfile` carry the new `photoUrl`, and confirm invalid files (`> 5 MB` or unsupported extension) and denied permissions show Spanish errors while keeping form fields intact.

- [x] T006 [US1] [US3] Add `avatarPickerOverride` test seam, `_localAvatarPath`/`_remoteAvatarUrl`/`_avatarPermissionError` state, `_handlePickAvatar` with format (JPG/PNG/WebP) and size (`<= 5 MB`) validation plus camera/gallery permission denial handling, and `_buildAvatarCard` (`ValueKey('organizer_form_profile_avatar')`, `ValueKey('organizer_avatar_camera_button')`, `ValueKey('organizer_avatar_gallery_button')`, `ValueKey('organizer_avatar_permission_banner')`) inside `Wrap` in `lib/presentation/shell/tabs/organizer_personal_data_screen.dart`
- [x] T007 [US1] [US3] Wire `storageRepo.uploadPlayerAvatar` in `_handleSave` of `lib/presentation/shell/tabs/organizer_personal_data_screen.dart` with offline fallback to `_localAvatarPath` on `OfflineAuthOperationFailure` and pass `photoUrl: resolvedPhotoUrl` inside `RoleProfileData` to `updateRoleProfile`

---

## Phase 4: User Story 2 — Reactive Display in Summary Screen & Profile Tab (Priority: P1)

**Goal**: Display the Organizer's saved circular avatar photo reactively in `OrganizerPersonalDataSummaryScreen` header alongside their name and organization, complementing `ProfileTabView`'s reactive `_buildUserAvatar`.

**Independent Test**: Render `ProfileTabView` and `OrganizerPersonalDataSummaryScreen` with an Organizer having a saved local or remote `photoUrl`, verify circular photo display (and fallback icon when absent or errored), and tap Edit in Summary to verify navigation to `/profile/organizer-personal-data`.

- [x] T008 [P] [US2] Update `_buildHeaderCard` in `lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart` to render the organizer's circular avatar (`ValueKey('organizer_summary_avatar')` with `NetworkImage`, local `FileImage`, `onBackgroundImageError`, and `Icons.admin_panel_settings_outlined` fallback) alongside the organizer's full name, organization name (`ValueKey('organizer_summary_organization_name')`), CC, and age

---

## Phase 5: Automated Verification & Polish

**Purpose**: Verify form capture/validation/upload, auth hydration, Profile/Summary rendering, compact `320×640` @ `130%` layout, static analysis, and full regression suite.

- [x] T009 [P] [US1] [US3] Extend `test/widget/organizer_personal_data_screen_test.dart` with tests for camera/gallery avatar preview, replacing avatar before save, calling `uploadPlayerAvatar` and persisting `photoUrl` on save, permission denial banner preserving form fields, invalid format/`> 5 MB` rejection, and offline local fallback
- [x] T010 [P] [US2] Create `test/widget/organizer_avatar_profile_test.dart` covering `ProfileTabView` (`profile_identity_avatar`) rendering organizer local/remote avatar & icon fallback, `OrganizerPersonalDataSummaryScreen` (`organizer_summary_avatar` + `organizer_summary_organization_name`) rendering & Edit navigation, `SupabaseAuthRepository.mapRowToUserAccount` organizer `photo_url` hydration, and compact `320×640` @ `TextScaler.linear(1.3)` zero-overflow checks for form avatar card, Profile card, and Summary header
- [x] T011 Run `flutter analyze` and confirm `No issues found!`
- [x] T012 Run full `flutter test` suite and confirm all tests pass (`0` regressions)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (`T001`–`T004`)**: `T001` -> `T002` (SQL migration & apply), while `T003` -> `T004` (`app_es.arb` + `flutter gen-l10n`) runs in parallel; `T004` must finish before Phase 3/4 widgets compile.
- **Phase 2 (`T005`)**: Can run immediately in parallel with Phase 1.
- **Phase 3 (`T006`–`T007`)** & **Phase 4 (`T008`)**: Depend on `T004` (`AppLocalizations` getters). `T008` (`organizer_personal_data_summary_screen.dart`) can run in parallel with `T006`–`T007` (`organizer_personal_data_screen.dart`).
- **Phase 5 (`T009`–`T012`)**: `T009` and `T010` edit separate test files and run in parallel once Phases 2–4 finish; `T011` and `T012` run last.

### Parallel Opportunities

- `T001`–`T002` (DB) and `T003`–`T004` (`l10n`) and `T005` (`supabase_auth_repository.dart`) touch completely independent files.
- `T006`–`T007` (`organizer_personal_data_screen.dart`) and `T008` (`organizer_personal_data_summary_screen.dart`) touch separate presentation files.
- `T009` and `T010` touch separate test files.

## Implementation Strategy

1. **Schema & `l10n` Foundation**: Apply SQL migration (`T001`–`T002`), generate Spanish localization keys (`T003`–`T004`), and update `SupabaseAuthRepository` (`T005`).
2. **Form Capture + Summary Display**: Implement avatar picker/preview/validation/upload in `OrganizerPersonalDataScreen` (`T006`–`T007`) alongside Summary header avatar display (`T008`).
3. **Verify Everything**: Execute `T009`–`T010` tests plus `T011` (`flutter analyze`) and `T012` (`flutter test`).
