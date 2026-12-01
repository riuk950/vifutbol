# Research: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Feature Branch**: `073-organizer-rbac-referee-exclusivity`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## R-001 — Revoke `recordMatchEvents` and `closeMatchReport` from `UserRole.organizer` in `RolePermissionMatrix`

- **Decision**: Remove `RoleCapability.recordMatchEvents` and `RoleCapability.closeMatchReport` from `UserRole.organizer` in `lib/domain/entities/role_permission_matrix.dart`. Keep the remaining 7 Organizer capabilities (`manageTournaments`, `manageVenues`, `approveRegistrations`, `assignReferees`, `viewPersonalStats`, `viewPublicContent`, `viewCloudSyncIndicator`) intact. Preserve both officiating capabilities exclusively on `UserRole.referee` across all five system roles (`UserRole.values`).
- **Rationale**: `RolePermissionMatrix` is the domain single source of truth consumed by `CheckRolePermissionUseCase`, `ManageDigitalMatchReportUseCase`, and `ProfileTabView`. Removing those two capabilities at the domain matrix automatically propagates RBAC exclusivity across domain queries, application validation, and profile UI presentation without diverging rules.
- **Alternatives considered**: Special-casing `UserRole.organizer` exclusively in UI or application-layer guards without modifying `RolePermissionMatrix` (rejected: leaves `ProfileTabView` displaying "Permitido" and breaks single source of truth across layers).

## R-002 — Profile Permissions Matrix UI (`ProfileTabView`) & l10n

- **Decision**: Keep `lib/presentation/shell/tabs/profile_tab_view.dart` dynamically deriving granted and denied capability rows from `RolePermissionMatrix.capabilitiesForRole(activeRole)`. Reuse existing `lib/l10n/app_es.arb` localization keys (`capRecordMatchEvents` = `"Registrar goles y tarjetas en vivo"`, `capCloseMatchReport` = `"Firmar y cerrar el acta oficial del partido"`, `capabilityGranted` = `"Permitido"`, `capabilityDenied` = `"Denegado"`) without adding duplicate keys.
- **Rationale**: Zero UI drift between domain rules and what the user inspects in Perfil, while complying strictly with Constitution Principle VI (Spanish UI text centralized in `l10n` with no hardcoded strings).
- **Alternatives considered**: Hardcoding Organizer-specific overrides inside `ProfileTabView` (rejected: duplicates RBAC definitions and risks future divergence).

## R-003 — Application-Layer Guard Alignment (`ManageDigitalMatchReportUseCase`)

- **Decision**: Preserve and verify the existing guards in `lib/application/use_cases/manage_digital_match_report_use_case.dart` (`isMatchAssignedToActor`, `_assertAuthorizedForEvents`, and `_assertAuthorizedForClose`), which require `activeRole == UserRole.referee` and `RolePermissionMatrix.hasCapability(...)`, throwing `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole, ...)` with clear Spanish messages and `0` persisted changes. During implementation, audit all mutation methods (`transitionMatchPeriod`, `recordGoalEvent`, `recordDisciplinaryCard`, `recordSubstitution`, `removeMatchEvent`, `updateRefereeObservations`, `closeOfficialMatchReport`) to guarantee none bypass these checks.
- **Rationale**: Provides defense-in-depth between the domain permission matrix and application mutations, protecting both remote and local offline repository paths.
- **Alternatives considered**: Relying solely on hiding UI controls or backend RLS (rejected: violates FR-006 and leaves local/offline application calls unprotected).

## R-004 — Read-Only Match Report UI Cleanup (`DigitalMatchReportScreen`)

- **Decision**: In `lib/presentation/matches/digital_match_report_screen.dart`, rename the misleading local variable `isAssignedOrOrganizer` to `isAssignedReferee` and render the AppBar offline-sync toggle (`Key('digital_match_report_offline_toggle')`) only when `canEdit` is `true` so read-only Organizer viewers do not see live-sync/offline-mutation toggles, while assigned Referees retain full offline contingency controls. Confirm `HybridMatchReportsRepository.loadOrCreateReport` only executes remote `SELECT` (`fetchReportByMatchId`, falling back to local cache) and never issues a remote `INSERT`, guaranteeing Organizer read-only inspection works cleanly before or after kickoff.
- **Rationale**: Aligns English source identifier naming with referee exclusivity (Constitution VI), prevents UI ambiguity for Organizers auditing open or closed reports (FR-005), and avoids unnecessary RLS `INSERT` attempts during read-only loading.
- **Alternatives considered**: Leaving `isAssignedOrOrganizer` and rendering the offline toggle for read-only actors (rejected: misleading identifier name and exposes a mutation/sync control on a strictly read-only screen).

## R-005 — Supabase RLS Hardening on `vifutboldev.digital_match_reports` and `vifutboldev.match_events`

- **Decision**: Create an idempotent SQL migration `supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql` targeting schema `vifutboldev` only:
  - Define a `SECURITY DEFINER`, `STABLE` helper function `vifutboldev.is_assigned_referee_for_match(p_match_id uuid) RETURNS boolean` with `SET search_path = ''`, granted exclusively to `authenticated` and `service_role`. It verifies `vifutboldev.current_user_has_role(ARRAY['referee'::text])` AND confirms a matching row in `vifutboldev.matches` where `m.id = p_match_id` and (`m.referee_id IS NULL` OR `m.referee_id = (SELECT vifutboldev.current_user_account_id())` OR `EXISTS (SELECT 1 FROM vifutboldev.match_referees AS mr WHERE mr.id = m.referee_id AND mr.user_account_id = (SELECT vifutboldev.current_user_account_id()))`).
  - Drop the 6 existing permissive write policies (`digital_match_reports_{insert,update,delete}_referee_or_organizer` and `match_events_{insert,update,delete}_referee_or_organizer`).
  - Create 6 strict policies (`digital_match_reports_{insert,update,delete}_referee_only` and `match_events_{insert,update,delete}_referee_only`) for `authenticated`, each gated by `(SELECT vifutboldev.is_assigned_referee_for_match(match_id))`.
  - Keep existing `*_select_public` (`USING (true)` for `anon, authenticated`) policies on both tables unchanged.
  - Explicitly leave existing `organizer` policies untouched on `vifutboldev.matches` (fixture scheduling and referee assignment), `vifutboldev.match_live_alerts` (HU 26.2 referee assignment notifications triggered by Organizer), and all tournament, venue, pitch, team, and registration tables.
  - Finish the migration with `NOTIFY pgrst, 'reload schema';`.
- **Rationale**: Mirrors `ManageDigitalMatchReportUseCase.isMatchAssignedToActor` and `RefereeAssignedMatchesService.isAssignedToReferee` 1:1 in PostgreSQL RLS, preventing any non-referee or unassigned referee write on `digital_match_reports` or `match_events` while preserving every administrative Organizer flow and HU 26.2 notifications.
- **Alternatives considered**:
  - (a) Gating RLS only with `current_user_has_role(ARRAY['referee'])` without verifying match assignment (rejected: weaker than FR-007 requiring assigned-referee authorization).
  - (b) Revoking Organizer write policies on `vifutboldev.matches` or `vifutboldev.match_live_alerts` (rejected: would break Organizer scheduling, referee assignment, and HU 26.2 assignment alerts).

## R-006 — Automated Regression & Responsive Layout Coverage (`320×640` @ `1.3x`)

- **Decision**: Update `test/domain/role_permission_matrix_test.dart` (currently expecting `recordMatchEvents` and `closeMatchReport` for `UserRole.organizer`) and add/expand tests in `test/application/use_cases/manage_digital_match_report_use_case_test.dart`, `test/presentation/shell/profile_tab_view_test.dart`, `test/presentation/matches/digital_match_report_screen_test.dart`, and `test/widget/digital_match_report_widget_test.dart` to verify `FR-001`–`FR-008` and `SC-001`–`SC-004`, including `320×640` compact viewport rendering with `TextScaler.linear(1.3)`.
- **Rationale**: Enforces Constitution Principles III and VII with deterministic verification of RBAC exclusivity, Spanish error feedback, zero unauthorized persistence, and zero visual overflows.
- **Alternatives considered**: Manual-only verification of `ProfileTabView` and `DigitalMatchReportScreen` (rejected: violates Constitution Principle III quality gate).
