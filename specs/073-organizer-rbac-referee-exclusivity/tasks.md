---
description: "Task list for HU 29.5: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)"
---

# Tasks: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Input**: Design documents from `/specs/073-organizer-rbac-referee-exclusivity/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/organizer-rbac-referee-exclusivity-contract.md`, `quickstart.md`

**Tests**: Explicit test tasks are included across domain, application, presentation, and responsive layout (`320×640` @ `1.3x`) per `spec.md` and `plan.md`.

**Organization**: Tasks are grouped by user story (`US1`, `US2`, `US3`) to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Verify cross-codebase references prior to revoking Organizer officiating permissions.

- [X] T001 Audit all references to `RoleCapability.recordMatchEvents`, `RoleCapability.closeMatchReport`, and `UserRole.organizer` across `lib/` and `test/` to confirm no unintended callers rely on Organizer officiating permissions

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core domain RBAC update and Supabase schema RLS hardening that MUST be complete before validating any user story.

**⚠️ CRITICAL**: No user story verification can complete until the domain matrix and RLS migration are prepared.

- [X] T002 Remove `RoleCapability.recordMatchEvents` and `RoleCapability.closeMatchReport` from `UserRole.organizer` in `lib/domain/entities/role_permission_matrix.dart`, preserving the exact 7 Organizer capabilities (`manageTournaments`, `manageVenues`, `approveRegistrations`, `assignReferees`, `viewPersonalStats`, `viewPublicContent`, `viewCloudSyncIndicator`) and keeping both officiating capabilities exclusive to `UserRole.referee` across all 5 `UserRole.values`
- [X] T003 [P] Create idempotent SQL migration `supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql` targeting schema `vifutboldev`: add `STABLE SECURITY DEFINER` function `vifutboldev.is_assigned_referee_for_match(p_match_id uuid)` (`SET search_path = ''`, `EXECUTE` granted only to `authenticated` and `service_role`), drop the 6 legacy `*_referee_or_organizer` write policies on `vifutboldev.digital_match_reports` and `vifutboldev.match_events`, create 6 `*_referee_only` `INSERT`/`UPDATE`/`DELETE` policies gated by `(SELECT vifutboldev.is_assigned_referee_for_match(match_id))`, preserve `*_select_public` (`anon`, `authenticated`), keep `vifutboldev.matches` and `vifutboldev.match_live_alerts` unchanged, and end with `NOTIFY pgrst, 'reload schema'`

**Checkpoint**: Foundation ready — user story verification and refinement can now proceed in parallel.

---

## Phase 3: User Story 1 - Matriz de permisos actualizada en el Perfil del Organizador (Priority: P1) 🎯 MVP

**Goal**: Garantizar que la matriz de permisos en dominio y la vista de capacidades en el Perfil del Organizador muestren *"Registrar goles y tarjetas en vivo"* y *"Firmar y cerrar el acta oficial del partido"* como **Denegado**, manteniendo intactos sus 7 permisos administrativos y generales como **Permitido**.

**Independent Test**: Iniciar sesión con rol Organizador, abrir Perfil y verificar en "Permisos y capacidades del rol" que ambas capacidades arbitrales aparecen como **Denegado** mientras gestionar competiciones, gestionar sedes, aprobar inscripciones, asignar árbitros, consultar estadísticas personales, ver contenido público y visualizar estado de sincronización siguen como **Permitido**, sin desbordamientos en `320×640` a `130%` de escala de fuente.

### Implementation & Verification for User Story 1

- [X] T004 [P] [US1] Update Organizer capability assertions (exact 7 capabilities, excluding `recordMatchEvents` and `closeMatchReport`) and add strict `UserRole.referee` exclusivity loop assertions across all 5 `UserRole.values` for `RoleCapability.recordMatchEvents` and `RoleCapability.closeMatchReport` in `test/domain/role_permission_matrix_test.dart`
- [X] T005 [P] [US1] Verify dynamic capability row mapping in `lib/presentation/shell/tabs/profile_tab_view.dart` uses `RolePermissionMatrix.capabilitiesForRole(activeRole)` with existing `lib/l10n/app_es.arb` keys (`capRecordMatchEvents`, `capCloseMatchReport`, `capabilityGranted`, `capabilityDenied`) and no hardcoded strings
- [X] T006 [US1] Add widget tests in `test/presentation/shell/profile_tab_view_test.dart` verifying `UserRole.organizer` sees `"Registrar goles y tarjetas en vivo"` and `"Firmar y cerrar el acta oficial del partido"` as `"Denegado"`, all 7 Organizer administrative/general capabilities as `"Permitido"`, and 0 `RenderFlex` overflows at `320x640` with `TextScaler.linear(1.3)`

**Checkpoint**: User Story 1 is independently verified and complete.

---

## Phase 4: User Story 2 - Bloqueo de registro en vivo y cierre de acta para Organizador en interfaz, aplicación y respaldo (Priority: P1)

**Goal**: Bloquear cualquier inicio o transición de periodo, registro de evento en vivo, edición de observaciones o firma/cierre de acta oficial para el Organizador en aplicación, interfaz y políticas RLS del servidor, preservando la inspección en modo de solo lectura.

**Independent Test**: Abrir un partido/acta digital como Organizador verificando modo solo lectura (sin controles de inicio/transición de periodos, eventos en vivo, observaciones, cierre de acta ni botón offline), invocar directamente las mutaciones en `ManageDigitalMatchReportUseCase` confirmando error `unauthorizedRole` en español con `0` escrituras persistidas, y verificar en `supabase-db` (`pg_policies` y `pg_proc`) las políticas `*_referee_only`.

### Implementation & Verification for User Story 2

- [X] T007 [US2] Audit all mutating methods (`transitionMatchPeriod`, `recordGoalEvent`, `recordDisciplinaryCard`, `recordSubstitution`, `removeMatchEvent`, `updateRefereeObservations`, `closeOfficialMatchReport`) in `lib/application/use_cases/manage_digital_match_report_use_case.dart` to guarantee `UserRole.organizer` is rejected before any repository write with `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole, ...)` in Spanish, and confirm `loadOrCreateReport` in `lib/infrastructure/repositories/hybrid_match_reports_repository.dart` performs remote `SELECT` only (`0` remote `INSERT`)
- [X] T008 [US2] Rename local variable `isAssignedOrOrganizer` to `isAssignedReferee` and render AppBar `Key('digital_match_report_offline_toggle')` only when `canEdit` is `true` in `lib/presentation/matches/digital_match_report_screen.dart` so `UserRole.organizer` sees strictly read-only open and closed reports with zero period/event/observations/close/offline controls
- [X] T009 [P] [US2] Expand unit tests in `test/application/use_cases/manage_digital_match_report_use_case_test.dart` verifying `UserRole.organizer` fails with `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole)` and `0` persisted writes across `transitionMatchPeriod`, `recordGoalEvent`, `recordDisciplinaryCard`, `recordSubstitution`, `removeMatchEvent`, `updateRefereeObservations`, and `closeOfficialMatchReport`, and confirming non-referee roles (`coach`, `player`, `fan`) also remain rejected with `MatchReportErrorCode.unauthorizedRole`
- [X] T010 [P] [US2] Expand widget tests in `test/presentation/matches/digital_match_report_screen_test.dart` verifying `UserRole.organizer` read-only rendering for both open (`Key('digital_match_report_unauthorized_banner')` visible) and closed reports, absence of `Key('digital_match_report_offline_toggle')` and all mutation controls, and 0 `RenderFlex` overflows at `320x640` with `TextScaler.linear(1.3)`
- [X] T011 [US2] Apply `supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql` to DEV Supabase (`supabase-db`, schema `vifutboldev`) and verify via `pg_policies` and `pg_proc` that `digital_match_reports` and `match_events` enforce `*_referee_only` writes + `*_select_public` reads, `vifutboldev.is_assigned_referee_for_match` is `SECURITY DEFINER`, and `vifutboldev.matches` and `vifutboldev.match_live_alerts` retain Organizer policies

**Checkpoint**: User Stories 1 and 2 are both independently verified end-to-end across Domain, Application, UI, and Supabase RLS.

---

## Phase 5: User Story 3 - Exclusividad preservada para el rol Árbitro (Priority: P1)

**Goal**: Confirmar que el rol Árbitro asignado conserva íntegras todas sus capacidades de gestión de acta digital (Perfil, control de periodos, registro de goles/tarjetas/sustituciones en vivo, observaciones, contingencia offline y cierre oficial).

**Independent Test**: Verificar que con rol Árbitro el Perfil muestra ambas capacidades arbitrales como **Permitido** y el árbitro asignado completa sin restricciones el flujo completo del acta digital desde `DigitalMatchReportScreen` y `ManageDigitalMatchReportUseCase`.

### Implementation & Verification for User Story 3

- [X] T012 [P] [US3] Add widget test in `test/presentation/shell/profile_tab_view_test.dart` verifying `UserRole.referee` displays `"Registrar goles y tarjetas en vivo"` and `"Firmar y cerrar el acta oficial del partido"` as `"Permitido"`
- [X] T013 [P] [US3] Verify assigned `UserRole.referee` retains full officiating workflow (period transitions, live goal/card/substitution recording, observations, report closure, and visible `Key('digital_match_report_offline_toggle')` when `canEdit` is `true`) across `test/application/use_cases/manage_digital_match_report_use_case_test.dart`, `test/presentation/matches/digital_match_report_screen_test.dart`, and `test/widget/digital_match_report_widget_test.dart`

**Checkpoint**: All three P1 user stories pass independently without regressions.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final repository-wide static analysis and full regression test suite gate.

- [X] T014 Run `flutter analyze` across the repository and confirm `0` errors and `0` warnings
- [X] T015 Run targeted RBAC/report/profile tests and full `flutter test` suite per `specs/073-organizer-rbac-referee-exclusivity/quickstart.md` confirming `100%` pass rate and `0` regressions

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: No dependencies — starts immediately (`T001`).
- **Phase 2 (Foundational)**: Depends on `T001` — `T002` and `T003` can run in parallel (`RolePermissionMatrix` vs. SQL migration file).
- **Phase 3 (US1)**, **Phase 4 (US2)**, and **Phase 5 (US3)**: Depend on Phase 2 (`T002` and `T003`) completion.
  - Within US2: `T007` and `T008` should finish before/alongside `T009` and `T010`; `T011` executes SQL migration verification after `T003`.
  - Within US3: `T012` depends on `T006` (shared `test/presentation/shell/profile_tab_view_test.dart`), and `T013` depends on `T009` and `T010` (shared `test/application/use_cases/manage_digital_match_report_use_case_test.dart` and `test/presentation/matches/digital_match_report_screen_test.dart`).
- **Phase 6 (Polish)**: Depends on all User Stories (`Phase 3`–`Phase 5`) completion (`T014` → `T015`).

### Parallel Opportunities

- `T002` (Dart domain matrix) and `T003` (PostgreSQL RLS migration file) modify independent files and run in parallel.
- Within **US1**: `T004` (`role_permission_matrix_test.dart`), `T005` (`profile_tab_view.dart` audit), and `T006` (`profile_tab_view_test.dart` — after `T002`) modify distinct files.
- Within **US2**: `T009` (`manage_digital_match_report_use_case_test.dart`) and `T010` (`digital_match_report_screen_test.dart`) modify distinct test files and can run in parallel once `T007`/`T008` are ready; `T011` (DEV DB SQL verification) is independent of Flutter widget tests.
- Within **US3**: `T012` (depends on `T006` for `profile_tab_view_test.dart`) and `T013` (depends on `T009` and `T010` for `manage_digital_match_report_use_case_test.dart` and `digital_match_report_screen_test.dart`) run in parallel with each other once those dependencies finish.

---

## Parallel Example: Foundational + User Story 1 & 2 Tests

```bash
# Phase 2 parallel foundation:
Task: "T002 Remove recordMatchEvents & closeMatchReport from UserRole.organizer in lib/domain/entities/role_permission_matrix.dart"
Task: "T003 Create SQL migration supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql"

# Parallel test updates across distinct files after T002/T007/T008:
Task: "T004 Update domain RBAC assertions in test/domain/role_permission_matrix_test.dart"
Task: "T009 Expand unauthorizedRole unit tests in test/application/use_cases/manage_digital_match_report_use_case_test.dart"
Task: "T010 Expand read-only & compact 320x640 @ 1.3x widget tests in test/presentation/matches/digital_match_report_screen_test.dart"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`).
2. Complete **Phase 2: Foundational** (`T002` + `T003`).
3. Complete **Phase 3: User Story 1** (`T004`–`T006`).
4. **STOP and VALIDATE**: Confirm `role_permission_matrix_test.dart` and `profile_tab_view_test.dart` verify Organizer sees **Denegado** for both officiating capabilities and **Permitido** for all 7 administrative capabilities.

### Incremental Delivery

1. **Foundation (`T001`–`T003`)** → RBAC matrix + RLS migration ready.
2. **US1 (`T004`–`T006`)** → Profile matrix transparently reflects Organizer restriction.
3. **US2 (`T007`–`T011`)** → End-to-end mutation blocking across Use Case, read-only Screen, and live Supabase RLS.
4. **US3 (`T012`–`T013`)** → Referee officiating exclusivity verified without regression.
5. **Polish (`T014`–`T015`)** → `flutter analyze` (`0` issues) + full `flutter test` suite pass.
