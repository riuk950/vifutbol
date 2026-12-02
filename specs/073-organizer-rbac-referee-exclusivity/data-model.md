# Data Model: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Feature Branch**: `073-organizer-rbac-referee-exclusivity`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## 1. Role-Capability Matrix (Post-HU 29.5)

Source of truth: `lib/domain/entities/role_permission_matrix.dart` (`RolePermissionMatrix`).

| `RoleCapability` | `organizer` | `coach` | `referee` | `player` | `fan` | Change in HU 29.5 |
| --- | :---: | :---: | :---: | :---: | :---: | --- |
| `manageTournaments` | Permitido | Denegado | Denegado | Denegado | Denegado | Preserved |
| `manageVenues` | Permitido | Denegado | Denegado | Denegado | Denegado | Preserved |
| `approveRegistrations` | Permitido | Denegado | Denegado | Denegado | Denegado | Preserved |
| `assignReferees` | Permitido | Denegado | Denegado | Denegado | Denegado | Preserved |
| `manageTeamRoster` | Denegado | Permitido | Denegado | Denegado | Denegado | Unchanged |
| `manageLineups` | Denegado | Permitido | Denegado | Denegado | Denegado | Unchanged |
| `recordMatchEvents` | **Denegado** | Denegado | **Permitido (Exclusivo)** | Denegado | Denegado | **Revoked from `organizer`** |
| `closeMatchReport` | **Denegado** | Denegado | **Permitido (Exclusivo)** | Denegado | Denegado | **Revoked from `organizer`** |
| `viewPersonalStats` | Permitido | Permitido | Permitido | Permitido | Denegado | Preserved |
| `viewPublicContent` | Permitido | Permitido | Permitido | Permitido | Permitido | Preserved |
| `viewCloudSyncIndicator` | Permitido | Permitido | Permitido | Denegado | Denegado | Preserved |

### Summary Counts by Role
- `UserRole.organizer`: **7** capabilities (`manageTournaments`, `manageVenues`, `approveRegistrations`, `assignReferees`, `viewPersonalStats`, `viewPublicContent`, `viewCloudSyncIndicator`), reduced from 9.
- `UserRole.referee`: **5** capabilities (`recordMatchEvents`, `closeMatchReport`, `viewPersonalStats`, `viewPublicContent`, `viewCloudSyncIndicator`), unchanged. Both `recordMatchEvents` and `closeMatchReport` are strictly exclusive to `UserRole.referee`.
- `UserRole.coach`: **5** capabilities (`manageTeamRoster`, `manageLineups`, `viewPersonalStats`, `viewPublicContent`, `viewCloudSyncIndicator`), unchanged.
- `UserRole.player`: **2** capabilities (`viewPersonalStats`, `viewPublicContent`), unchanged.
- `UserRole.fan`: **1** capability (`viewPublicContent`), unchanged.

---

## 2. Authorization Evaluation Model

### 2.1 Domain Layer
- **`RolePermissionMatrix`** (`lib/domain/entities/role_permission_matrix.dart`): Defines `capabilitiesForRole(UserRole)` and `hasCapability(UserRole, RoleCapability)`.
- **`RefereeAssignedMatchesService.isAssignedToReferee`** (`lib/domain/services/referee_assigned_matches_service.dart`): Evaluates whether `match.refereeId` matches `linkedRefereeId` or `userId`.

### 2.2 Application Layer
- **`CheckRolePermissionUseCase`** (`lib/application/use_cases/check_role_permission_use_case.dart`): Evaluates `hasPermission({role, capability, isGuestFan})`. When `isGuestFan == true`, returns `capability == RoleCapability.viewPublicContent`; otherwise delegates to `RolePermissionMatrix.hasCapability(role, capability)`.
- **`ManageDigitalMatchReportUseCase`** (`lib/application/use_cases/manage_digital_match_report_use_case.dart`):
  - `isMatchAssignedToActor(match, activeRole, actorUserId, actorRefereeId)`: Returns `false` immediately whenever `activeRole != UserRole.referee`. For `UserRole.referee`, permits unassigned matches or matches whose `refereeId` matches `actorUserId` / `actorRefereeId` via `RefereeAssignedMatchesService.isAssignedToReferee`.
  - `_assertAuthorizedForEvents(...)`: Requires `role == UserRole.referee && RolePermissionMatrix.hasCapability(role, RoleCapability.recordMatchEvents)` AND `isMatchAssignedToActor(...)`. Throws `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole, 'Solo el árbitro asignado a este partido puede iniciar y gestionar el acta.')`.
  - `_assertAuthorizedForClose(...)`: Requires `role == UserRole.referee && RolePermissionMatrix.hasCapability(role, RoleCapability.closeMatchReport)` AND `isMatchAssignedToActor(...)`. Throws `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole, 'Solo el árbitro asignado a este partido puede cerrar el acta oficial.')`.

---

## 3. Database Schema & RLS Policy Matrix (`vifutboldev`)

> **Schema Integrity**: Zero columns, constraints, or tables are added, altered, or dropped. All changes live strictly within the RLS layer of schema `vifutboldev`.

### 3.1 New Security Helper Function
- **Name**: `vifutboldev.is_assigned_referee_for_match(p_match_id uuid)`
- **Return Type**: `boolean`
- **Volatility & Security**: `STABLE SECURITY DEFINER`, `SET search_path = ''`
- **Execute Grants**: `authenticated`, `service_role` only (`REVOKE ALL ... FROM PUBLIC, anon`)
- **Evaluation Logic**:
  1. Returns `false` if `NOT vifutboldev.current_user_has_role(ARRAY['referee'::text])` or `p_match_id IS NULL`.
  2. Resolves `v_account_id := vifutboldev.current_user_account_id()`; returns `false` if `NULL`.
  3. Checks `EXISTS` on `vifutboldev.matches AS m` where `m.id = p_match_id` and:
     - `m.referee_id IS NULL`, OR
     - `m.referee_id = v_account_id`, OR
     - `EXISTS (SELECT 1 FROM vifutboldev.match_referees AS mr WHERE mr.id = m.referee_id AND mr.user_account_id = v_account_id)`.

### 3.2 Before / After RLS Policy Matrix

| Table (`vifutboldev`) | Command | Before (Pre-HU 29.5) | After (Post-HU 29.5) |
| --- | --- | --- | --- |
| `digital_match_reports` | `SELECT` | `digital_match_reports_select_public` (`anon`, `authenticated`, `USING (true)`) | Preserved unchanged |
| `digital_match_reports` | `INSERT` | `digital_match_reports_insert_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `digital_match_reports_insert_referee_only` (`is_assigned_referee_for_match(match_id)`) |
| `digital_match_reports` | `UPDATE` | `digital_match_reports_update_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `digital_match_reports_update_referee_only` (`is_assigned_referee_for_match(match_id)`) |
| `digital_match_reports` | `DELETE` | `digital_match_reports_delete_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `digital_match_reports_delete_referee_only` (`is_assigned_referee_for_match(match_id)`) |
| `match_events` | `SELECT` | `match_events_select_public` (`anon`, `authenticated`, `USING (true)`) | Preserved unchanged |
| `match_events` | `INSERT` | `match_events_insert_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `match_events_insert_referee_only` (`is_assigned_referee_for_match(match_id)`) |
| `match_events` | `UPDATE` | `match_events_update_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `match_events_update_referee_only` (`is_assigned_referee_for_match(match_id)`) |
| `match_events` | `DELETE` | `match_events_delete_referee_or_organizer` (`organizer` or `referee`) | Dropped -> `match_events_delete_referee_only` (`is_assigned_referee_for_match(match_id)`) |

### 3.3 Preserved Companion Tables (Unchanged Policies)
- `vifutboldev.matches`: Retains Organizer scheduling/referee-assignment writes alongside Referee score/status updates (`matches_insert_organizer_or_referee`, `matches_update_organizer_or_referee`, `matches_delete_organizer`).
- `vifutboldev.match_live_alerts`: Retains existing `match_live_alerts_*_referee_or_organizer` policies so HU 26.2 referee-assignment alerts generated when an Organizer assigns a referee continue working without regression.
- Administrative Organizer tables (`tournaments`, `sports_venues`, `venue_pitches`, `teams`, `tournament_teams`, `match_referees`, `rule_audit_entries`, `season_honor_rolls`, `tournament_news`): Untouched.

---

## 4. State Transition & Read-Only Invariants

1. **Read-Only Inspection (`UserRole.organizer`)**:
   - `DigitalMatchReportScreen` computes `isAssignedReferee = false` -> `canEdit = false`.
   - `HybridMatchReportsRepository.loadOrCreateReport(match)` performs remote `SELECT` (`fetchReportByMatchId`) with local cache fallback; zero remote `INSERT`/`UPDATE`/`DELETE` calls are issued.
   - Displays scoreboard, event timeline, observations summary (if present), and unauthorized/read-only notice when open, or closed-report banner when `report.isClosed == true`.
2. **Blocked Mutations (`UserRole.organizer` or unassigned actor)**:
   - Any direct call to `transitionMatchPeriod`, `recordGoalEvent`, `recordDisciplinaryCard`, `recordSubstitution`, `removeMatchEvent`, `updateRefereeObservations`, or `closeOfficialMatchReport` aborts prior to repository mutation, throws `MatchReportValidationFailure(MatchReportErrorCode.unauthorizedRole, ...)`, and leaves persisted score, period, events, and closure state completely unchanged (`0` writes).
