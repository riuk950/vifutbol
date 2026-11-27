# Tasks: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

**Input**: Design documents from `/specs/065-team-registration-no-tournament/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/065-team-registration-no-tournament/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/065-team-registration-no-tournament/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/065-team-registration-no-tournament/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/065-team-registration-no-tournament/data-model.md), [team-registration-no-tournament-contracts.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/065-team-registration-no-tournament/contracts/team-registration-no-tournament-contracts.md)

**Tests**: Included per Project Constitution Principle III (*Pruebas Automatizadas como Puerta de Calidad — NON-NEGOTIABLE*).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (`US1`, `US2`, `US3`)

---

## Phase 1: Foundational — RBAC & Autonomous Creation Rules

**Purpose**: Enforce strict RBAC in domain/application layer before updating UI flows.

- [X] T001 [P] Enforce coach autonomous-only creation in `ManageTeamsEligibilityUseCase.registerOrUpdateTeam` in `lib/application/use_cases/manage_teams_eligibility_use_case.dart` (rejecting `actorRole == UserRole.coach && !isEdit && (tournament != null || team.tournamentId.trim().isNotEmpty)` with `UnauthorizedRoleFailure`)
- [X] T002 [P] Update `TeamsController.updateTeam` in `lib/application/controllers/teams_controller.dart` to preserve `existingTeam.tournamentId` when `tournament == null` (so editing a club never clears an existing tournament enrollment)

**Checkpoint**: Application layer enforces coach autonomous-only creation and preserves existing enrollments on edit.

---

## Phase 2: User Story 1 - Registro de Equipo Autónomo sin Selector de Competencia (Priority: P1) 🎯 MVP

**Goal**: Remove the tournament/competition selector and unnecessary tournament catalog loading from `CreateTeamScreen` and `CreateTeamDialog`.

**Independent Test**: Open `CreateTeamScreen` as a coach, verify zero competition/tournament dropdowns exist, fill required fields, and confirm an autonomous team (`tournamentId == ''`) is saved with `single-flight` protection.

### Implementation for User Story 1

- [X] T003 [US1] Remove `_selectedTournamentId`, `tournamentsControllerProvider` watch/loadCatalog call, and the `create_team_tournament_dropdown` section from `lib/presentation/teams/create_team_screen.dart` (passing `tournament: null` on create and preserving `existingTeam.tournamentId` on edit)
- [X] T004 [P] [US1] Remove `_selectedTournamentId`, `tournamentsControllerProvider` watch, and tournament dropdown from `lib/presentation/teams/dialogs/create_team_dialog.dart` so teams are always created autonomously (`tournament: null`)

### Tests for User Story 1

- [X] T005 [P] [US1] Update `test/widget/create_team_screen_test.dart` and `test/presentation/teams/create_team_dialog_test.dart` to assert `create_team_tournament_dropdown` is absent in both create and edit modes and that teams are saved autonomously (and preserve `tournamentId` in edit mode)

**Checkpoint**: User Story 1 is independently functional and testable.

---

## Phase 3: User Story 2 - Retorno Automático y Actualización Inmediata del Panel Técnico (Priority: P1)

**Goal**: Ensure that after a coach successfully registers a team, the app immediately refreshes team/directory providers and returns automatically to the Coach Technical Panel showing the new team and its metrics.

**Independent Test**: Open `/teams/create` from `CoachPanelContent` (or from `TeamsDirectoryScreen`), submit a valid team as a coach, and verify Spanish confirmation SnackBar, automatic return to `/panel`, and immediate display of the new team without manual reload.

### Implementation for User Story 2

- [X] T006 [US2] Update `CreateTeamScreen._handleSubmit` in `lib/presentation/teams/create_team_screen.dart` to refresh `teamsDirectoryControllerProvider` safely after a successful save, display the Spanish confirmation SnackBar, and return `true` via `Navigator.of(context).pop(true)`
- [X] T007 [P] [US2] Update `CoachPanelContent` in `lib/presentation/panel/widgets/coach_panel_content.dart` and `TeamsDirectoryScreen._openCreateTeamScreen` in `lib/presentation/directories/teams_directory_screen.dart` so returning `true` from `/teams/create` or `/teams/edit` immediately refreshes `teamsControllerProvider` (and navigates a coach from `/teams` to `/panel`)

### Tests for User Story 2

- [X] T008 [P] [US2] Add widget test in `test/widget/coach_panel_teams_crud_test.dart` verifying that registering a team as a coach returns automatically to `CoachPanelContent` and immediately renders the newly created team card, circular crest, and metrics

**Checkpoint**: User Story 2 is independently functional and testable.

---

## Phase 4: User Story 3 - Exclusividad del Organizador para Inscribir Equipos en Competiciones (Priority: P2)

**Goal**: Verify that `ManageTeamsEligibilityUseCase` blocks coach direct tournament enrollment while preserving Organizer enrollment flows and passing all existing tests.

**Independent Test**: Run unit tests verifying coach cannot enroll directly into a tournament via `registerOrUpdateTeam`, while Organizer can enroll autonomous teams into competitions.

### Tests for User Story 3

- [X] T009 [P] [US3] Update `test/unit/application/manage_teams_eligibility_use_case_test.dart` (and any affected unit/widget tests that previously passed `UserRole.coach` with a tournament to `registerOrUpdateTeam`) to cover coach direct-enrollment rejection and Organizer enrollment continuity

---

## Phase 5: Polish & Full Verification

**Purpose**: Static analysis and full automated test suite verification across the repository.

- [X] T010 Run `flutter analyze` and `flutter test` across the full suite to confirm zero analyzer issues and 100% passing tests

---

## Dependencies & Execution Order

- **Phase 1 (`T001`, `T002`)** -> run in parallel; unblocks `US1`, `US2`, `US3`.
- **Phase 2 (`T003`–`T005`)** -> `T003` and `T004` in parallel, then `T005`.
- **Phase 3 (`T006`–`T008`)** -> `T006` (after `T003`) and `T007` in parallel, then `T008`.
- **Phase 4 (`T009`)** -> after `T001`.
- **Phase 5 (`T010`)** -> final verification after all code and test tasks complete.
