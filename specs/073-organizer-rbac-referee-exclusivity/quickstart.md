# Quickstart Validation Guide: HU 29.5 — Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta

**Feature Branch**: `073-organizer-rbac-referee-exclusivity`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md) | **Data Model**: [`data-model.md`](data-model.md) | **Contracts**: [`contracts/organizer-rbac-referee-exclusivity-contract.md`](contracts/organizer-rbac-referee-exclusivity-contract.md)

## 1. Prerequisites

- Active git branch: `develop`
- Flutter SDK configured and dependencies resolved (`flutter pub get`)
- Access to the DEV PostgreSQL / Supabase container (`supabase-db`, schema `vifutboldev`) for verifying RLS migration `202612010001_restrict_match_reports_and_events_rls_to_referee.sql`

---

## 2. Automated Verification Commands

### 2.1 Static Analysis (Gate: `0` issues)
```bash
flutter analyze
```
Expected: `No issues found!`.

### 2.2 Targeted Domain, Application, and Widget Tests
```bash
flutter test \
  test/domain/role_permission_matrix_test.dart \
  test/application/use_cases/manage_digital_match_report_use_case_test.dart \
  test/unit/application/manage_digital_match_report_use_case_test.dart \
  test/presentation/shell/profile_tab_view_test.dart \
  test/presentation/matches/digital_match_report_screen_test.dart \
  test/widget/digital_match_report_widget_test.dart
```
Expected: All assertions pass, verifying:
- `UserRole.organizer` holds the exact 7 administrative/general capabilities and lacks `recordMatchEvents` and `closeMatchReport` (`RolePermissionMatrix` contract).
- `recordMatchEvents` and `closeMatchReport` are strictly exclusive to `UserRole.referee` across all 5 `UserRole.values`.
- `ManageDigitalMatchReportUseCase` rejects Organizer calls across all live-event, period-transition, observations, and close-report mutations with `MatchReportErrorCode.unauthorizedRole` and `0` persisted writes.
- `ProfileTabView` displays **Denegado** for Organizer and **Permitido** for Referee on both officiating capabilities, with all 7 Organizer administrative capabilities still **Permitido**.
- `DigitalMatchReportScreen` renders strictly read-only for Organizer (open and closed reports) and renders without overflows at `320×640` with `1.3x` text scaling.

### 2.3 Full Regression Test Suite
```bash
flutter test
```
Expected: `All tests passed!` with zero failures or skipped assertions.

---

## 3. Supabase DEV RLS Verification Procedure

After applying `supabase/migrations/202612010001_restrict_match_reports_and_events_rls_to_referee.sql` on `supabase-db` (`postgres`, schema `vifutboldev`):

1. **Inspect `pg_policies` for `digital_match_reports` and `match_events`**:
   - Confirm zero remaining policies named `*_referee_or_organizer` on `vifutboldev.digital_match_reports` or `vifutboldev.match_events`.
   - Confirm presence of:
     - `digital_match_reports_select_public` (`SELECT`, `anon, authenticated`)
     - `digital_match_reports_insert_referee_only`, `digital_match_reports_update_referee_only`, `digital_match_reports_delete_referee_only` (`authenticated`)
     - `match_events_select_public` (`SELECT`, `anon, authenticated`)
     - `match_events_insert_referee_only`, `match_events_update_referee_only`, `match_events_delete_referee_only` (`authenticated`)
2. **Inspect `pg_proc` for `vifutboldev.is_assigned_referee_for_match`**:
   - Confirm function exists in schema `vifutboldev`, `prosecdef = true`, and `EXECUTE` is revoked from `PUBLIC` / `anon`.
3. **Verify Preserved Companion Policies**:
   - Confirm `vifutboldev.matches` and `vifutboldev.match_live_alerts` retain their existing Organizer policies so fixture scheduling and HU 26.2 referee assignment notifications continue working.

---

## 4. End-to-End Manual / UI Validation Scenarios

1. **US1 — Organizer Profile Permissions**:
   - Sign in as `UserRole.organizer` -> open **Perfil** -> scroll to **"Permisos y capacidades del rol"**.
   - Verify **"Registrar goles y tarjetas en vivo"** and **"Firmar y cerrar el acta oficial del partido"** show **Denegado**, while all 7 administrative/general Organizer permissions show **Permitido**.
2. **US2 — Organizer Read-Only Match Report & Blocked Mutations**:
   - Open an active or completed match's digital report as `UserRole.organizer`.
   - Verify scoreboard, timeline, and observations summary (if recorded) are readable, `digital_match_report_unauthorized_banner` is shown when open, and zero edit controls (kickoff/period buttons, event recording buttons, observations input, close-report button, or offline-sync toggle) are rendered.
   - Verify administrative Organizer actions (create/schedule match, assign referee, approve registration, manage venue) still succeed without error.
3. **US3 — Assigned Referee Exclusivity**:
   - Sign in as `UserRole.referee` -> verify **"Permisos y capacidades del rol"** in **Perfil** shows **Permitido** for both officiating capabilities.
   - Open an assigned match -> start match, record live goal/card/substitution events, add observations, and sign/close official report -> verify full persistence and closed-report state.
4. **Compact Viewport Check (`320×640` @ `130%`)**:
   - Validate both **Perfil** capabilities card and read-only `DigitalMatchReportScreen` under `320×640` logical resolution at `130%` text scaling with zero clipped labels or overflow errors.
