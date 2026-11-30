# Quickstart Validation Guide: Organizer Profile Gate (HU 29.2)

**Feature Branch**: `070-organizer-profile-gate` | **Date**: 2026-11-30  
**Contracts**: [organizer-profile-gate-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/contracts/organizer-profile-gate-contract.md)  
**Data Model**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/data-model.md)

## 1. Prerequisites

- Flutter SDK & Dart toolchain installed (`flutter --version`).
- Localization generated after updating `lib/l10n/app_es.arb`:
  ```bash
  flutter gen-l10n
  ```
- No Supabase SQL migrations are required (completeness fields and `organizer_profiles` schema from HU 29.1 are reused directly).

## 2. Static Verification

```bash
flutter analyze
```

Expected: `No issues found!` (0 errors, 0 warnings).

## 3. Automated Validation Scenarios (Unit & Widget)

Run targeted tests covering application rules, UI gates, same-session unlock, and compact responsiveness (`320×640` at `1.3x` text scale):

1. **Defensive Application Validation (US3)**:
   - Run `ManageTournamentsUseCase` and `TournamentsController` tests verifying `saveTournament(existingTournament: null, isOrganizerProfileComplete: false)` rejects creation with `UnauthorizedRoleFailure` and persists `0` tournaments, while `existingTournament != null` (editing) still succeeds.
   - Run `PublishTournamentNewsUseCase` and `TournamentNewsController` tests verifying `publishNews(isOrganizerProfileComplete: false)` rejects publishing with `UnauthorizedRoleFailure` and persists `0` news items.

2. **Competition Creation Entry-Point Gates (US1)**:
   - Organizer with incomplete profile taps create competition in `OrganizerCompetitionsSection` (primary & empty-state buttons), `CompetitionsDirectoryScreen`, and `StandingsTabView`:
     - Verifies `OrganizerProfileRequiredDialog` renders in Spanish without opening `/tournaments/form`.
     - Verifies tapping `organizer_profile_gate_cancel_button` closes cleanly without navigating.
     - Verifies tapping `organizer_profile_gate_complete_button` navigates to `/profile/organizer-personal-data`.
   - Direct navigation to `TournamentFormScreen()` in create mode with incomplete profile:
     - Verifies `tournament_form_incomplete_profile_banner` + `tournament_form_complete_profile_button` are shown and creation save is blocked; edit mode (`initialTournament != null`) remains enabled.

3. **News Publication Entry-Point Gate (US2)**:
   - Organizer with incomplete profile selects `Publicar Noticia` from `OrganizerPanelAppBarMenu`:
     - Verifies `CreateNewsDialog` is NOT opened and `OrganizerProfileRequiredDialog` shows news-specific copy + `"Completar perfil"` navigation to `/profile/organizer-personal-data`.
   - Verifies reading news in `NewsTabView` / `TournamentNewsFeedView` remains unrestricted.

4. **Immediate Session Unlock & Compact Mobile Accessibility (SC-003, SC-004)**:
   - Update `authControllerProvider` state with a complete organizer profile (13 mandatory fields, age `>= 18`, front & back ID URLs) in the same `ProviderScope`:
     - Verifies `isOrganizerProfileCompleteProvider` switches to `true` immediately and both competition creation and news publishing open without restart.
   - Render `OrganizerProfileRequiredDialog` and `TournamentFormScreen` incomplete banner in a `320×640` viewport with `TextScaler.linear(1.3)`:
     - Verifies zero layout overflow exceptions and interactive visibility of `"Completar perfil"`.

## 4. Full Suite Gate

```bash
flutter test
```

Expected: All existing and newly added tests pass (`All tests passed!`).
