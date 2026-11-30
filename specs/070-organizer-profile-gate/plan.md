# Implementation Plan: Requisito de Perfil Completo del Organizador para Crear Competiciones y Noticias (HU 29.2)

**Branch**: `070-organizer-profile-gate` | **Date**: 2026-11-30 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md)

**Input**: Feature specification from `/specs/070-organizer-profile-gate/spec.md`

## Summary

Enforce mandatory organizer profile completeness (`UserAccount.isProfileCompleteForActiveRole == true`, established in HU 29.1 with 13 required fields, minimum age 18, and both front/back ID photos) before any Organizer can create a new competition or create/publish an official news announcement. The design adds a reactive `isOrganizerProfileCompleteProvider`, a reusable compact-safe Spanish dialog (`OrganizerProfileRequiredDialog`) that navigates directly to `/profile/organizer-personal-data`, UI entry-point guards across panel/directory/standings/form/appbar-menu triggers, and defensive application-layer checks in `ManageTournamentsUseCase`, `TournamentsController`, `PublishTournamentNewsUseCase`, and `TournamentNewsController`, unlocking immediately in the active session once the organizer saves a complete profile.

## Technical Context

**Language/Version**: Dart `>=3.0.0` / Flutter `3.x`  
**Primary Dependencies**: `flutter_riverpod`, `material_ui`, `flutter_localizations` (`AppLocalizations` generated from `lib/l10n/app_es.arb`) — zero new external packages required  
**Storage**: Reuses existing Supabase PostgreSQL `vifutboldev.organizer_profiles` and local encrypted auth storage from HU 29.1; zero database schema migrations needed  
**Testing**: `flutter_test` (unit tests for use cases/controllers/providers and widget tests including `320×640` viewport with `TextScaler.linear(1.3)`)  
**Target Platform**: Android & iOS mobile application (portrait compact screens down to `320×640`)  
**Project Type**: Mobile Flutter app using Clean Architecture (`domain`, `application`, `infrastructure`, `presentation`)  
**Performance Goals**: Instant synchronous/provider-reactive gate evaluation with 0 extra network round-trips before navigation; immediate same-session unlock upon auth state update  
**Constraints**: All technical identifiers, tests, and comments in English; 100% of visible strings in Spanish via `l10n`; zero overflow at `320×640` with `130%` text scaling; existing competition editing and news reading must remain unrestricted  
**Scale/Scope**: 1 reactive provider, 1 shared dialog widget, 6 localization keys, 4 UI entry-point screens/widgets wired, 4 application use-case/controller signatures hardened, plus unit and widget test suites

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Pre- & Post-Design Compliance Notes |
| --- | --- | --- |
| **I. La Spec Manda (Spec-Driven Development)** | PASS | Strict adherence to [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md): covers creation of competitions and publishing of news only; preserves editing/reading; leaves button unification to HU 29.3. |
| **II. Integridad de Datos y Fuente de Verdad Transparente** | PASS | Reuses `UserAccount.isProfileCompleteForActiveRole` as single source of truth and blocks unauthorized persistence defensively at application layer (`0` partial/invalid records persisted). |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | Design defines isolated unit tests (`ManageTournamentsUseCase`, `TournamentsController`, `PublishTournamentNewsUseCase`, `TournamentNewsController`, `isOrganizerProfileCompleteProvider`) and widget tests (`OrganizerProfileRequiredDialog`, entry points, same-session unlock, `320×640` + `130%`). |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | Domain completeness remains in `UserAccount`; reactive eligibility lives in `application/providers`; defensive guards live in `application/use_cases` and `application/controllers`; guided prompt & form guard live in `presentation`. |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | Gate targets `UserRole.organizer` creation flows exclusively without disrupting other roles or read/edit permissions; uses KickPulse tokens (`KickPulseColors`, `KickPulseTypography`, `KickPulseRadiiSpacing`, `KickPulseCard`, `KickPulseButton`). |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | All classes, providers, keys, methods, and tests are in English; all user-facing labels, dialog text, and error messages are centralized in `lib/l10n/app_es.arb`. |
| **VII. Resiliencia y Experiencia Móvil** | PASS | Immediate offline/reactive evaluation from `AuthController` state; dismissible modal with clean cancellation; responsive layout verified at `320×640` with `1.3x` font scale; single-tap redirect to `/profile/organizer-personal-data`. |

*Post-Design Re-check*: All Phase 1 artifacts (`research.md`, `data-model.md`, `contracts/organizer-profile-gate-contract.md`, `quickstart.md`) satisfy Principles I–VII with zero constitutional violations.

## Project Structure

### Documentation (this feature)

```text
specs/070-organizer-profile-gate/
├── spec.md                                      # Feature specification (HU 29.2)
├── checklists/
│   └── requirements.md                          # Spec quality checklist (16/16)
├── plan.md                                      # This implementation plan
├── research.md                                  # Phase 0 architectural & test-compatibility decisions
├── data-model.md                                # Phase 1 gate state, validation rules & transitions
├── contracts/
│   └── organizer-profile-gate-contract.md       # Phase 1 provider, use-case, dialog, key & ARB contracts
└── quickstart.md                                # Phase 1 validation scenarios and verification commands
```

### Source Code (repository root)

```text
lib/
├── l10n/
│   ├── app_es.arb                               # Add 6 Spanish gate & defensive error keys
│   ├── app_localizations.dart                   # Regenerated via flutter gen-l10n
│   └── app_localizations_es.dart                # Regenerated via flutter gen-l10n
├── application/
│   ├── providers/
│   │   └── auth_providers.dart                  # Add isOrganizerProfileCompleteProvider
│   ├── use_cases/
│   │   ├── manage_tournaments_use_case.dart     # Guard create mode with isOrganizerProfileComplete
│   │   └── manage_tournament_news_use_cases.dart # Guard publishNews with isOrganizerProfileComplete
│   └── controllers/
│       ├── tournaments_controller.dart          # Forward isOrganizerProfileComplete in saveTournament
│       └── tournament_news_controller.dart      # Forward isOrganizerProfileComplete in publishNews
└── presentation/
    ├── panel/widgets/
    │   ├── organizer_profile_required_dialog.dart # NEW: reusable guided dialog + ensureOrganizerProfileComplete
    │   ├── organizer_competitions_section.dart  # Gate primary & empty-state create competition CTAs
    │   └── organizer_panel_appbar_menu.dart     # Gate Publish News menu action & pass completeness flag
    ├── directories/
    │   └── competitions_directory_screen.dart   # Gate AppBar create competition button
    ├── shell/tabs/
    │   └── standings_tab_view.dart              # Gate create mode only (keep edit mode unblocked)
    └── tournaments/
        └── tournament_form_screen.dart          # Direct-route guard banner in create mode + forward flag on save

test/
├── unit/application/
│   ├── manage_tournaments_use_case_test.dart    # Add incomplete vs complete vs edit-mode organizer gate tests
│   └── tournament_news_use_cases_test.dart      # Add incomplete vs complete organizer news publish gate tests
└── presentation/panel/
    └── organizer_profile_gate_test.dart         # NEW: dialog, all UI entry points, direct route, unlock & 320x640 tests
```

**Structure Decision**: Clean Architecture single-repo Flutter layout matching `lib/{l10n,application,presentation}` and `test/{unit/application,presentation/panel}`, placing shared organizer gate UI in `lib/presentation/panel/widgets/organizer_profile_required_dialog.dart` alongside existing panel components and placing reactive eligibility state in `lib/application/providers/auth_providers.dart`.

## Complexity Tracking

No Constitution violations or exceptional complexity trade-offs required.
