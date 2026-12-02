# Tasks: Perfil Completo del Organizador (Cédula Colombiana, Escaneo Dual y Fotos por Ambos Lados) — HU 29.1

**Input**: Design documents from `/specs/069-organizer-full-profile-id/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/data-model.md), [organizer-profile-contracts.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/contracts/organizer-profile-contracts.md)

**Tests**: Included per Project Constitution Principle III (*Pruebas Automatizadas como Puerta de Calidad — NON-NEGOTIABLE*) and spec acceptance criteria.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story this task belongs to (`US1`, `US2`, `US3`)

---

## Phase 1: Setup & Backend Schema

**Purpose**: Prepare Spanish localization strings and idempotent Supabase SQL migration for Organizer Colombian ID columns and atomic RPC upsert.

- [X] T001 [P] Add Spanish l10n keys for Organizer personal data form, validations (including `>= 18` age check), summary screen, and `ProfileTabView` tile in `lib/l10n/app_es.arb` and regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart` via `flutter gen-l10n`
- [X] T002 [P] Create idempotent SQL migration `supabase/migrations/202611300001_organizer_profile_personal_data_and_documents.sql` adding the 11 Colombian ID, location, and dual-document columns to `vifutboldev.organizer_profiles` and updating `vifutboldev.complete_role_profile` (preserving 28-parameter signature) to upsert and hydrate organizer fields atomically

---

## Phase 2: Foundational — Domain Completeness Rule

**Purpose**: Enforce complete Organizer identity, organization fields, dual photos, and `>= 18` age verification in `UserAccount`.

- [X] T003 Update `UserAccount.isProfileCompleteForActiveRole` for `UserRole.organizer` in `lib/domain/entities/user_account.dart` to require `phone`, `documentId`, `firstName`, `firstSurname`, `sex`, `birthDate` with `PlayerPersonalDataUtils.calculateAge(birthDate) >= 18`, `bloodType`, `department`, `municipality`, `organizationName`, `baseCity`, `documentFrontUrl`, and `documentBackUrl` (optional `secondName` and `secondSurname`)
- [X] T004 [P] Create unit tests in `test/unit/organizer_profile_completeness_test.dart` covering all 13 mandatory organizer fields, optional `secondName`/`secondSurname`, under-18 rejection, and missing front/back document photo rejection

**Checkpoint**: Backend schema and domain completeness rule ready.

---

## Phase 3: User Story 1 & User Story 2 (Priority: P1) — Formulario del Organizador, Escaneo Dual, Captura Dual y Persistencia Atómica 🎯 MVP

**Goal**: Provide a dedicated Organizer personal data & organization form with Colombian ID dual scan auto-fill, mandatory front/back ID capture, `>= 18` age validation, private upload, single-flight save lock, and routing from `ProfileTabView`.

**Independent Test**: Open `OrganizerPersonalDataScreen`, run Colombian ID dual scan, fill `organizationName` and `baseCity`, test missing photo / `< 18` validation blocks, and submit with valid data to upload both ID photos privately and update `UserAccount.isProfileCompleteForActiveRole` to `true`.

- [X] T005 [US1] Create `OrganizerPersonalDataScreen` in `lib/presentation/shell/tabs/organizer_personal_data_screen.dart` reusing `MlkitColombianIdScannerService`, `IdDocumentCaptureCard`, `ColombiaLocationsCatalog`, `DocumentStorageRepository`, single-flight save locking, `>= 18` age validation, `organizationName` & `baseCity` fields, and Spanish permission/offline error handling
- [X] T006 [US2] Register `/profile/organizer-personal-data` route in `lib/presentation/navigation/app_router.dart` and wire `ProfileTabView` Completar perfil CTA for `UserRole.organizer` in `lib/presentation/shell/tabs/profile_tab_view.dart`
- [X] T007 [P] [US2] Create widget tests in `test/widget/organizer_personal_data_screen_test.dart` covering Colombian ID dual scan auto-fill, mandatory field & `>= 18` validation, missing front/back photo blocking, single-flight save lock, offline state preservation, permission denial guidance, and `320x640` / `1.3x` responsiveness

**Checkpoint**: Organizer profile completion flow independently functional and verified.

---

## Phase 4: User Story 3 (Priority: P2) — Pantalla Resumen del Organizador, Zoom Documental y Edición

**Goal**: Provide a read-only Organizer summary view displaying personal, demographic, organizational fields, signed dual-side ID previews with interactive zoom, and an Edit button leading back to the pre-filled form.

**Independent Test**: Render `OrganizerPersonalDataSummaryScreen` for a completed Organizer; verify organization details, signed front/back thumbnails, zoom viewer dialog, Edit navigation, and `ProfileTabView` tile routing (`complete -> summary`, `incomplete -> form`).

- [X] T008 [US3] Create `OrganizerPersonalDataSummaryScreen` in `lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart` displaying identity header, demographics, `organizationName`, `baseCity`, signed front/back ID previews with `InteractiveViewer` zoom & retry, and Edit AppBar action navigating to `/profile/organizer-personal-data`
- [X] T009 [US3] Register `/profile/organizer-personal-data/summary` route in `lib/presentation/navigation/app_router.dart` and add `profile_organizer_personal_data_tile` in `lib/presentation/shell/tabs/profile_tab_view.dart` routing to summary when complete or form when incomplete
- [X] T010 [P] [US3] Create widget tests in `test/widget/organizer_personal_data_summary_screen_test.dart` covering summary display, signed front/back previews + zoom dialog, Edit button navigation, `ProfileTabView` routing for incomplete vs complete Organizer, and `320x640` / `1.3x` responsiveness

**Checkpoint**: Organizer summary and Profile navigation complete.

---

## Phase 5: Polish & Full Verification

**Purpose**: Static analysis and full automated regression verification across repository.

- [X] T011 Run `flutter analyze` and full `flutter test` suite across repository to confirm zero analyzer issues and 100% passing tests (updating any existing organizer profile test fixtures if affected by stricter `isProfileCompleteForActiveRole`)

---

## Dependencies & Execution Order

- **Phase 1 (`T001`, `T002`)** -> run in parallel.
- **Phase 2 (`T003`, `T004`)** -> `T003` enables `T004`.
- **Phase 3 (`T005`, `T006`, `T007`)** -> depends on `T001` & `T003`; `T005` -> `T006`, with `T007` in parallel after `T005`.
- **Phase 4 (`T008`, `T009`, `T010`)** -> depends on `T001` & `T003`; `T008` -> `T009`, with `T010` in parallel after `T008`–`T009`.
- **Phase 5 (`T011`)** -> final verification after all tasks complete.

## Parallel Execution Examples

```text
# Phase 1:
- T001 [P] (lib/l10n/app_es.arb + flutter gen-l10n)
- T002 [P] (supabase/migrations/202611300001_organizer_profile_personal_data_and_documents.sql)

# After T001 & T003:
- T004 [P] (test/unit/organizer_profile_completeness_test.dart)
- T005 [US1] (lib/presentation/shell/tabs/organizer_personal_data_screen.dart)
- T008 [US3] (lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart)
```

## Implementation Strategy (MVP First)

1. Complete **Setup & Domain** (`T001`–`T004`).
2. Deliver **US1 + US2 MVP** (`T005`–`T007`) so Organizers can complete full profiles with Colombian ID dual scan and dual-side capture.
3. Add **US3 Summary & Edit** (`T008`–`T010`), then run full suite verification (`T011`).
