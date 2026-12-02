# Interface Contracts: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Feature Branch**: `073-organizer-rbac-referee-exclusivity`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## 1. Domain Contract (`RolePermissionMatrix`)

File: `lib/domain/entities/role_permission_matrix.dart`

### Guarantees
1. **Organizer Capability Set**:
   `RolePermissionMatrix.capabilitiesForRole(UserRole.organizer)` **MUST** return the exact 7-element set:
   - `RoleCapability.manageTournaments`
   - `RoleCapability.manageVenues`
   - `RoleCapability.approveRegistrations`
   - `RoleCapability.assignReferees`
   - `RoleCapability.viewPersonalStats`
   - `RoleCapability.viewPublicContent`
   - `RoleCapability.viewCloudSyncIndicator`
   And **MUST NOT** contain:
   - `RoleCapability.recordMatchEvents`
   - `RoleCapability.closeMatchReport`
   - `RoleCapability.manageTeamRoster`
   - `RoleCapability.manageLineups`
2. **Referee Capability Set**:
   `RolePermissionMatrix.capabilitiesForRole(UserRole.referee)` **MUST** contain `RoleCapability.recordMatchEvents`, `RoleCapability.closeMatchReport`, `RoleCapability.viewPersonalStats`, `RoleCapability.viewPublicContent`, and `RoleCapability.viewCloudSyncIndicator`.
3. **Strict Referee Exclusivity Invariant**:
   For every `role` in `UserRole.values`:
   - `RolePermissionMatrix.hasCapability(role, RoleCapability.recordMatchEvents) == (role == UserRole.referee)`
   - `RolePermissionMatrix.hasCapability(role, RoleCapability.closeMatchReport) == (role == UserRole.referee)`

---

## 2. Application Contract (`ManageDigitalMatchReportUseCase`)

File: `lib/application/use_cases/manage_digital_match_report_use_case.dart`

### Actor Assignment Check
- `ManageDigitalMatchReportUseCase.isMatchAssignedToActor(match, activeRole: role, actorUserId: uid, actorRefereeId: rid)` **MUST** return `false` whenever `activeRole != UserRole.referee` (including `UserRole.organizer`, `UserRole.coach`, `UserRole.player`, `UserRole.fan`).

### Mutation Authorization Pre-Condition
Every mutating method:
- `transitionMatchPeriod(...)`
- `recordGoalEvent(...)`
- `recordDisciplinaryCard(...)`
- `recordSubstitution(...)`
- `removeMatchEvent(...)`
- `updateRefereeObservations(...)`
- `closeOfficialMatchReport(...)`

**MUST** satisfy:
- **Authorized Input** (`activeRole == UserRole.referee` AND match assigned to actor / unassigned): validates state transitions and persists via `matchReportsRepository` / `tournamentMatchesRepository`.
- **Unauthorized Input** (`activeRole == UserRole.organizer`, or any non-referee role, or unassigned referee):
  1. **MUST** abort before any repository write (`0` calls to `saveReport`, `saveMatch`, or alert/tracking persistence).
  2. **MUST** throw `MatchReportValidationFailure` with:
     - `code == MatchReportErrorCode.unauthorizedRole`
     - Non-empty Spanish message (`'Solo el árbitro asignado a este partido puede iniciar y gestionar el acta.'` for event/period/observations operations, or `'Solo el árbitro asignado a este partido puede cerrar el acta oficial.'` for report closure).

### Read Path Contract
- `loadOrCreateReport(match)` and `HybridMatchReportsRepository.loadOrCreateReport(match)` execute remote `SELECT` (`fetchReportByMatchId`) with local cache fallback and **MUST NOT** perform any remote `INSERT`/`UPDATE`/`DELETE` when invoked in read-only mode by an Organizer or spectator.

---

## 3. UI Contracts

### 3.1 `ProfileTabView` (`lib/presentation/shell/tabs/profile_tab_view.dart`)
- Uses `RolePermissionMatrix.capabilitiesForRole(activeRole)` via `l10n` without hardcoded strings.
- **When `activeRole == UserRole.organizer`**:
  - Row for `l10n.capRecordMatchEvents` (`"Registrar goles y tarjetas en vivo"`) renders `l10n.capabilityDenied` (`"Denegado"`).
  - Row for `l10n.capCloseMatchReport` (`"Firmar y cerrar el acta oficial del partido"`) renders `l10n.capabilityDenied` (`"Denegado"`).
  - Rows for the 7 Organizer capabilities (`capManageTournaments`, `capManageVenues`, `capApproveRegistrations`, `capAssignReferees`, `capViewPersonalStats`, `capViewPublicContent`, `capViewCloudSyncIndicator`) render `l10n.capabilityGranted` (`"Permitido"`).
- **When `activeRole == UserRole.referee`**:
  - Both `l10n.capRecordMatchEvents` and `l10n.capCloseMatchReport` render `l10n.capabilityGranted` (`"Permitido"`).
- **Layout & Accessibility**: Renders with `0` `RenderFlex` overflow exceptions at `320×640` logical pixels and `TextScaler.linear(1.3)`.

### 3.2 `DigitalMatchReportScreen` (`lib/presentation/matches/digital_match_report_screen.dart`)
- Computes `final bool isAssignedReferee = ManageDigitalMatchReportUseCase.isMatchAssignedToActor(...)` and `final bool canEdit = isAssignedReferee && !report.isClosed`.
- **When `activeRole == UserRole.organizer` (or any non-assigned actor)**:
  - `isAssignedReferee == false` and `canEdit == false`.
  - AppBar action `Key('digital_match_report_offline_toggle')` is **hidden** (shown only when `canEdit == true`).
  - When `!report.isClosed`, displays `Key('digital_match_report_unauthorized_banner')` with `l10n.refereeMatchUnauthorizedBanner` (`"Solo el árbitro asignado a este partido puede iniciar y gestionar el acta."`).
  - Zero interactive controls for period start/transition (`Iniciar Partido`, halftime, second half, extra time, penalties), live events (goal, assist, yellow card, red card, substitution), observations editing (`Key('digital_match_report_observations_field')`), or closing the report.
  - Preserves complete read-only visibility of scoreboard, period/minute badge, event timeline, and closed-report summary (when `report.isClosed == true`).
- **When `activeRole == UserRole.referee` (assigned referee, `!report.isClosed`)**:
  - `isAssignedReferee == true` and `canEdit == true`.
  - Retains AppBar `Key('digital_match_report_offline_toggle')` and all period, live-event, observations, and report-closure controls.
- **Layout & Accessibility**: Renders with `0` `RenderFlex` overflow exceptions at `320×640` logical pixels and `TextScaler.linear(1.3)` for Organizer read-only inspection (both open and closed states).

---

## 4. PostgreSQL / Supabase RLS Contract (`vifutboldev`)

Target schema: `vifutboldev` (never `public`). Migration file: `supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql`.

### Helper Function
- Signature: `vifutboldev.is_assigned_referee_for_match(p_match_id uuid) RETURNS boolean`
- Qualifiers: `LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''`
- Privileges: `REVOKE ALL FROM PUBLIC, anon; GRANT EXECUTE TO authenticated, service_role;`
- Contract: Returns `true` iff authenticated caller's `user_accounts.active_role = 'referee'` AND row `m` in `vifutboldev.matches` (`m.id = p_match_id`) has `m.referee_id IS NULL` OR `m.referee_id = vifutboldev.current_user_account_id()` OR `EXISTS (SELECT 1 FROM vifutboldev.match_referees mr WHERE mr.id = m.referee_id AND mr.user_account_id = vifutboldev.current_user_account_id())`.

### Policies on `vifutboldev.digital_match_reports` and `vifutboldev.match_events`
- `SELECT`: Existing `digital_match_reports_select_public` and `match_events_select_public` (`TO anon, authenticated USING (true)`) remain unchanged.
- `INSERT`, `UPDATE`, `DELETE` (`TO authenticated`):
  - Drop all 6 legacy `*_referee_or_organizer` policies.
  - Create `*_referee_only` policies on both tables checking `(SELECT vifutboldev.is_assigned_referee_for_match(match_id))` in `USING` and/or `WITH CHECK`.
  - Caller with `active_role = 'organizer'` (or `'coach'`, `'player'`, `'fan'`, or `'referee'` assigned to a different referee record) fails RLS check on any `INSERT`/`UPDATE`/`DELETE` with PostgreSQL insufficient-privilege/RLS error (`42501`), persisting `0` rows.

### Regression Guardrail on Administrative & Notification Tables
- `vifutboldev.matches` policies remain untouched so Organizer fixture creation, rescheduling, and referee assignment continue succeeding.
- `vifutboldev.match_live_alerts` policies remain untouched so HU 26.2 referee assignment notifications triggered by an Organizer continue succeeding.
