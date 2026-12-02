# Tasks: Requisito de Perfil Completo del Organizador para Crear Competiciones y Noticias (HU 29.2)

**Input**: Design documents from `/specs/070-organizer-profile-gate/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/data-model.md), [contracts/organizer-profile-gate-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/contracts/organizer-profile-gate-contract.md), [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/quickstart.md)

**Tests**: Included as explicit automated verification tasks per Constitution Principle III and [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/quickstart.md).

**Organization**: Tasks are grouped by phase and user story (`US1`, `US2`, `US3`) so each increment can be implemented and validated cleanly.

---

## Phase 1: Setup (Localization & Regeneration)

**Purpose**: Centralize all Spanish user-facing gate copy and defensive failure strings in `l10n` before implementing UI and application logic.

- [x] T001 Add the 6 Spanish localization keys (`organizerProfileGateDialogTitle`, `organizerProfileGateCompetitionMessage`, `organizerProfileGateNewsMessage`, `organizerProfileGateCompleteAction`, `organizerIncompleteProfileCompetitionError`, `organizerIncompleteProfileNewsError`) with `@` metadata to `lib/l10n/app_es.arb`
- [x] T002 Regenerate `AppLocalizations` bindings (`lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_es.dart`) by running `flutter gen-l10n`

---

## Phase 2: Foundational (Eligibility Provider & Reusable Guided Dialog)

**Purpose**: Establish the reactive completeness provider and compact-safe guided Spanish dialog required by all user stories.

**CRITICAL**: User Story UI gating tasks depend on completing Phase 2.

- [x] T003 Add reactive `isOrganizerProfileCompleteProvider` (`Provider<bool>`) watching `authControllerProvider` in `lib/application/providers/auth_providers.dart`
- [x] T004 [P] Create `OrganizerRestrictedAction`, `OrganizerProfileRequiredDialog` (`Key('organizer_profile_required_dialog')`, `Key('organizer_profile_gate_cancel_button')`, `Key('organizer_profile_gate_complete_button')`, `SingleChildScrollView`, `Expanded` + `TextOverflow.ellipsis` title for `320×640` / `130%`), and `ensureOrganizerProfileComplete(...)` navigating to `/profile/organizer-personal-data` in `lib/presentation/panel/widgets/organizer_profile_required_dialog.dart`

**Checkpoint**: Reactive organizer eligibility state and reusable Spanish prompt dialog are ready for all entry points.

---

## Phase 3: User Story 1 — Bloqueo guiado al crear competiciones con perfil incompleto (Priority: P1)

**Goal**: Block all UI entry points and direct `/tournaments/form` navigation for creating new competitions when the active Organizer has an incomplete profile, showing the guided Spanish prompt with direct `"Completar perfil"` navigation while preserving tournament editing.

**Independent Test**: Sign in as an incomplete Organizer, tap create competition in `OrganizerCompetitionsSection`, `CompetitionsDirectoryScreen`, and `StandingsTabView`, and push `/tournaments/form` directly; confirm creation is blocked, the Spanish prompt or banner navigates in 1 tap to `/profile/organizer-personal-data`, and editing an existing tournament remains unblocked.

- [x] T005 [P] [US1] Guard `_handleCreate` in `lib/presentation/panel/widgets/organizer_competitions_section.dart` using `isOrganizerProfileCompleteProvider` and `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)` covering both primary and empty-state buttons in `OrganizerPanelContent`
- [x] T006 [P] [US1] Guard `_openCreateTournament` in `lib/presentation/directories/competitions_directory_screen.dart` using `isOrganizerProfileCompleteProvider` and `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)`
- [x] T007 [P] [US1] Guard `_openTournamentForm` (create mode only when `initialTournament == null`; keep edit mode unblocked when `initialTournament != null`) in `lib/presentation/shell/tabs/standings_tab_view.dart` using `isOrganizerProfileCompleteProvider` and `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)`
- [x] T008 [US1] Add direct-route create-mode incomplete-profile guard banner (`Key('tournament_form_incomplete_profile_banner')`, `Key('tournament_form_complete_profile_button')` -> `/profile/organizer-personal-data`) and defensive `_handleSave` check in `lib/presentation/tournaments/tournament_form_screen.dart`

**Checkpoint**: User Story 1 blocks 100% of competition creation UI entry points and direct `/tournaments/form` access while keeping edits working.

---

## Phase 4: User Story 2 — Bloqueo guiado al crear o publicar noticias con perfil incompleto (Priority: P1)

**Goal**: Block news creation/publishing from `OrganizerPanelAppBarMenu` when the Organizer profile is incomplete, presenting the guided Spanish prompt with `"Completar perfil"` navigation while keeping read-only news viewing unrestricted.

**Independent Test**: Sign in as an incomplete Organizer, tap `Publicar Noticia` in `OrganizerPanelAppBarMenu`, verify `CreateNewsDialog` does not open and `OrganizerProfileRequiredDialog` navigates to `/profile/organizer-personal-data`, and verify `NewsTabView` / `TournamentNewsFeedView` continue displaying news normally.

- [x] T009 [US2] Guard `_handlePublishNews` in `lib/presentation/panel/widgets/organizer_panel_appbar_menu.dart` before `CreateNewsDialog.show(...)` using `isOrganizerProfileCompleteProvider` and `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.publishNews)`, pass `isOrganizerProfileComplete` to `publishNews(...)`, and surface defensive error `SnackBar` if `publishNews` returns `false`

**Checkpoint**: User Story 2 blocks organizer news publishing with guided navigation while preserving read-only feeds.

---

## Phase 5: User Story 3 — Validación defensiva y habilitación inmediata tras completar el perfil (Priority: P1)

**Goal**: Enforce defensive application-layer validation in tournament creation and news publishing use cases/controllers (`0` unauthorized records persisted) and ensure immediate same-session unlocking via `isOrganizerProfileCompleteProvider` once the organizer saves their complete profile.

**Independent Test**: Call `ManageTournamentsUseCase.saveTournament` (new tournament) and `PublishTournamentNewsUseCase.execute` directly with `isOrganizerProfileComplete: false` and verify `UnauthorizedRoleFailure` with `0` persisted records; update `AuthController` session with a complete organizer profile and verify creation unlocks immediately without app restart.

- [x] T010 [P] [US3] Add optional `bool isOrganizerProfileComplete = true` parameter and create-only defensive `UnauthorizedRoleFailure` guard (`actorRole == UserRole.organizer && existingTournament == null && !isOrganizerProfileComplete`) to `ManageTournamentsUseCase.saveTournament` in `lib/application/use_cases/manage_tournaments_use_case.dart`
- [x] T011 [US3] Forward `bool isOrganizerProfileComplete = true` in `TournamentsController.saveTournament` in `lib/application/controllers/tournaments_controller.dart` and wire `isOrganizerProfileComplete` from `TournamentFormScreen._handleSave` in `lib/presentation/tournaments/tournament_form_screen.dart`
- [x] T012 [P] [US3] Add optional `bool isOrganizerProfileComplete = true` parameter and defensive `UnauthorizedRoleFailure` guard (`userRole == UserRole.organizer && !isOrganizerProfileComplete`) to `PublishTournamentNewsUseCase.execute` in `lib/application/use_cases/manage_tournament_news_use_cases.dart`
- [x] T013 [US3] Forward `bool isOrganizerProfileComplete = true` in `TournamentNewsController.publishNews` in `lib/application/controllers/tournament_news_controller.dart`

**Checkpoint**: Application layer defends both flows against bypasses and UI unlocks reactively in the same session.

---

## Phase 6: Automated Verification & Polish

**Purpose**: Verify use-case/controller defensive rules, all UI entry points, same-session unlocking, compact screen accessibility (`320×640` at `1.3x`), static analysis, and full regression suite.

- [x] T014 [P] [US3] Add unit tests covering incomplete organizer create rejection (`0` persisted), complete organizer create success, and incomplete organizer edit-mode allowance in `test/unit/application/manage_tournaments_use_case_test.dart`
- [x] T015 [P] [US3] Add unit tests covering incomplete organizer news publish rejection (`0` persisted) and complete organizer news publish success in `test/unit/application/tournament_news_use_cases_test.dart`
- [x] T016 [US1] [US2] [US3] Create comprehensive widget and provider tests in `test/presentation/panel/organizer_profile_gate_test.dart` covering `isOrganizerProfileCompleteProvider` transitions, `OrganizerProfileRequiredDialog` Spanish copy/cancel/`"Completar perfil"` -> `/profile/organizer-personal-data`, competition gates across `OrganizerCompetitionsSection`/`CompetitionsDirectoryScreen`/`StandingsTabView`/direct `TournamentFormScreen` (create blocked vs edit allowed), news gate in `OrganizerPanelAppBarMenu` (dialog not opened, read-only `NewsTabView`/`TournamentNewsFeedView` unaffected), immediate same-session unlock, and `320×640` viewport with `TextScaler.linear(1.3)` zero-overflow checks
- [x] T017 Run `flutter analyze` (0 issues) and full `flutter test` suite to verify zero regressions across the repository

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No prerequisites; must finish `T002` before compiling widgets/tests that use the new `AppLocalizations` getters.
- **Phase 2 (Foundational)**: Depends on Phase 1 (`T004` uses new `AppLocalizations` keys; `T003` can proceed independently). Blocks Phase 3 and Phase 4 UI gating.
- **Phase 3 (US1)** & **Phase 4 (US2)**: Depend on Phase 2 completion (`T003`, `T004`). Both phases can run in parallel.
- **Phase 5 (US3)**: Use-case tasks (`T010`, `T012`) can run immediately in parallel with Phase 2/3/4; controller/screen wiring (`T011`, `T013`) completes after `T008`, `T010`, and `T012`.
- **Phase 6 (Verification)**: Unit tests (`T014`, `T015`) depend on `T010` and `T012`; widget suite (`T016`) depends on Phases 3–5; `T017` runs last.

### Parallel Opportunities

- **Setup -> Foundational**: `T003` (provider) and `T001`/`T002` (ARB + `gen-l10n`) touch separate files.
- **Application hardening (`US3`)**: `T010` (`manage_tournaments_use_case.dart`) and `T012` (`manage_tournament_news_use_cases.dart`) can execute in parallel.
- **UI Entry Points (`US1` & `US2`)**: Once `T003` and `T004` exist, `T005`, `T006`, `T007`, and `T009` edit four distinct presentation files and can run completely in parallel.
- **Automated Tests**: `T014` and `T015` edit distinct unit test files and can run in parallel with or right before `T016`.

## Implementation Strategy

1. **MVP First**: Complete Phase 1 (`T001`–`T002`) + Phase 2 (`T003`–`T004`) + Phase 5 (`T010`–`T013`) first so localization, reactive gate state, guided dialog, and defensive application guards are live.
2. **Incremental Story Delivery**: Wire `US1` competition UI entry points (`T005`–`T008`) and `US2` news UI entry point (`T009`) cleanly against the shared helper.
3. **Final Verification**: Land `T014`–`T016` tests and close with `T017` (`flutter analyze` + `flutter test`).
