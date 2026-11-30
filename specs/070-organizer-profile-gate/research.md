# Research: Organizer Profile Gate for Competitions & News (HU 29.2)

**Feature Branch**: `070-organizer-profile-gate` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md)

## Decision 1: Reuse HU 29.1 Completeness Model & Zero Database Migrations

- **Decision**: Reuse `UserAccount.isProfileCompleteForActiveRole` (`lib/domain/entities/user_account.dart`) as the single source of truth for `UserRole.organizer` completeness (13 mandatory fields: `phone`, `documentId`, `firstName`, `firstSurname`, `sex`, `birthDate` with age `>= 18`, `bloodType`, `department`, `municipality`, `organizationName`, `baseCity`, `documentFrontUrl`, `documentBackUrl`), with **zero** new SQL migrations.
- **Rationale**: HU 29.1 (`specs/069-organizer-full-profile-id`) already implemented the domain validation in `UserAccount.isProfileCompleteForActiveRole`, the persistence schema in `vifutboldev.organizer_profiles`, and the personal data form at `/profile/organizer-personal-data`. Reusing it guarantees consistency across profile tab badges, summaries, and creation gates without schema duplication.
- **Alternatives considered**: Introducing a separate organizer verification flag or duplicate validator in the presentation layer — rejected because it risks drift between profile completeness and gate evaluation.

## Decision 2: Reactive Eligibility Provider (`isOrganizerProfileCompleteProvider`)

- **Decision**: Add `isOrganizerProfileCompleteProvider` (`Provider<bool>`) in `lib/application/providers/auth_providers.dart` watching `authControllerProvider`:
  - If `authState.session?.user == null`: return `true` (preserves compatibility with isolated widget tests that override `activeUserRoleProvider` without mocking an `AuthSession`).
  - If `user.activeRole != UserRole.organizer`: return `true`.
  - Otherwise: return `user.isProfileCompleteForActiveRole`.
- **Rationale**: Because `OrganizerPersonalDataScreen` updates `authControllerProvider` immediately upon saving (HU 29.1), watching `authControllerProvider` ensures immediate, zero-restart session unlocking across all organizer creation entry points (FR-007 / SC-003). The null-session default aligns with how isolated tests for `TournamentFormScreen` and `OrganizerCompetitionsSection` override only role/catalog providers without needing boilerplate auth fixtures, while real sessions (and explicit incomplete-organizer tests) always evaluate `user.isProfileCompleteForActiveRole`.
- **Alternatives considered**: Reading `authControllerProvider.session?.user.isProfileCompleteForActiveRole ?? false` everywhere — rejected because existing widget tests for `OrganizerCompetitionsSection`, `OrganizerPanelContent`, `StandingsTabView`, and `TournamentFormScreen` mount those widgets as `UserRole.organizer` via `activeUserRoleProvider` override without overriding `authControllerProvider` session, which would break dozens of existing unrelated tests. Explicit `session == null -> true` keeps existing tests green while strictly enforcing the gate whenever an authenticated user exists (or when tests provide an `AuthSession` / override `isOrganizerProfileCompleteProvider`).

## Decision 3: Reusable Guided Prompt Dialog (`OrganizerProfileRequiredDialog`)

- **Decision**: Create `lib/presentation/panel/widgets/organizer_profile_required_dialog.dart` exposing:
  - `enum OrganizerRestrictedAction { createCompetition, publishNews }`
  - `class OrganizerProfileRequiredDialog extends StatelessWidget` with `static Future<bool?> show(BuildContext context, {required OrganizerRestrictedAction action})`
  - Convenience helper `Future<bool> ensureOrganizerProfileComplete(BuildContext context, {required bool isProfileComplete, required OrganizerRestrictedAction action})` that returns `true` immediately when complete, or shows the dialog and returns `false` when incomplete (navigating to `/profile/organizer-personal-data` if the user chooses `"Completar perfil"`).
  - Compact mobile safety (`320×640` at `130%` text scale): `AlertDialog` with `SingleChildScrollView` content, `Row` title using `Expanded` + `TextOverflow.ellipsis`, `"Cancelar"` (`TextButton`), and `"Completar perfil"` (`KickPulseButton` or `ElevatedButton` in `Wrap`/constrained layout).
- **Rationale**: Matches the UX pattern of `CompleteProfileDialog` / KickPulse design tokens while delegating editing directly to `/profile/organizer-personal-data` (instead of duplicating the 13-field + ID photo upload form inside a dialog). Centralizing the check prevents diverging dialog copy or navigation routes across multiple UI callers.
- **Alternatives considered**: Embedding a bespoke dialog inline in every screen/menu — rejected per clean code and DRY principles; duplicating the profile form inside the dialog — rejected because HU 29.1's `/profile/organizer-personal-data` is already the dedicated multi-section + ID upload route.

## Decision 4: Exhaustive UI Entry-Point Coverage (Create-Only & Publish-Only)

- **Decision**: Guard every organizer competition-creation and news-publishing entry point:
  1. `OrganizerCompetitionsSection._handleCreate` (`lib/presentation/panel/widgets/organizer_competitions_section.dart`) — covers both `organizer_action_create_competition` and `organizer_action_empty_create_competition` inside `OrganizerPanelContent`.
  2. `CompetitionsDirectoryScreen._openCreateTournament` (`lib/presentation/directories/competitions_directory_screen.dart`).
  3. `StandingsTabView._openTournamentForm` (`lib/presentation/shell/tabs/standings_tab_view.dart`) — guarded **only** when `initialTournament == null` (creation mode); editing (`initialTournament != null`) remains enabled.
  4. `TournamentFormScreen` (`lib/presentation/tournaments/tournament_form_screen.dart`) — direct route `/tournaments/form` when `!_isEditMode` and `!isOrganizerProfileComplete`: render a dedicated responsive warning card (`tournament_form_incomplete_profile_banner`) with `"Completar perfil"` CTA (`tournament_form_complete_profile_button`) navigating to `/profile/organizer-personal-data`, and block `_handleSave()` defensively in create mode (mirroring `CreateTeamScreen` lines 412-421 and 611-647).
  5. `OrganizerPanelAppBarMenu._handlePublishNews` (`lib/presentation/panel/widgets/organizer_panel_appbar_menu.dart`) — currently the sole UI trigger for `CreateNewsDialog.show(...)`.
  6. `NewsTabView` (`lib/presentation/shell/tabs/news_tab_view.dart`) and `TournamentNewsFeedView` (`lib/presentation/news/tournament_news_feed_view.dart`) — verified read-only for news feeds (no create button exists today; audit confirms reading/filtering remains unrestricted per Spec Edge Case 1). If a create button is added in a future HU, it will call `ensureOrganizerProfileComplete`.
- **Rationale**: Covers 100% of current UI buttons and direct named-route entry points while explicitly preserving editing (`initialTournament != null`) and reading existing competitions/news. Note: unifying duplicate create-competition buttons in Organizer Panel is explicitly deferred to HU 29.3 per `spec.md` Assumptions.
- **Alternatives considered**: Only blocking in `OrganizerCompetitionsSection` — rejected because an organizer can reach `/tournaments/form` from `StandingsTabView`, `CompetitionsDirectoryScreen`, or deep link.

## Decision 5: Defensive Application-Layer Validation

- **Decision**: Add `bool isOrganizerProfileComplete = true` (defaulting to `true` for backward compatibility with existing tests, identical to `ManageTeamsEligibilityUseCase.registerOrUpdateTeam`'s `isCoachProfileComplete = true` pattern) to:
  - `ManageTournamentsUseCase.saveTournament(...)` (`lib/application/use_cases/manage_tournaments_use_case.dart`): after `_ensureOrganizerPermission(actorRole)`, if `actorRole == UserRole.organizer && existingTournament == null && !isOrganizerProfileComplete`, throw `UnauthorizedRoleFailure` with Spanish message (`l10n.organizerIncompleteProfileCompetitionError` / default constant in domain-friendly Spanish).
  - `TournamentsController.saveTournament(...)` (`lib/application/controllers/tournaments_controller.dart`): accept and forward `bool isOrganizerProfileComplete = true` to `manageTournamentsUseCase.saveTournament(...)`.
  - `PublishTournamentNewsUseCase.execute(...)` (`lib/application/use_cases/manage_tournament_news_use_cases.dart`): after `userRole != UserRole.organizer` check, if `!isOrganizerProfileComplete`, throw `UnauthorizedRoleFailure` with Spanish message.
  - `TournamentNewsController.publishNews(...)` (`lib/application/controllers/tournament_news_controller.dart`): accept and forward `bool isOrganizerProfileComplete = true` to `publishUseCase.execute(...)`.
  - UI callers (`TournamentFormScreen._handleSave`, `OrganizerPanelAppBarMenu._handlePublishNews`) pass `isOrganizerProfileComplete: ref.read(isOrganizerProfileCompleteProvider)`.
- **Rationale**: Prevents unauthorized persistence even if invoked directly from controllers, stale widget state, or named routes, while keeping `updateTournamentMetadata` / existing tournament edits unblocked (`existingTournament != null`).
- **Alternatives considered**: Throwing a new failure subclass or injecting `AuthRepository` into `ManageTournamentsUseCase` — rejected to stay aligned with `ManageTeamsEligibilityUseCase` (pure parameter check, no extra repository coupling in unit tests, and standard `UnauthorizedRoleFailure` handling already wired into controller `catch` blocks).

## Decision 6: Spanish Localization (`l10n`) & Verification Strategy

- **Decision**: Add 6 ARB keys to `lib/l10n/app_es.arb` and regenerate `AppLocalizations` with `flutter gen-l10n`:
  - `organizerProfileGateDialogTitle`
  - `organizerProfileGateCompetitionMessage`
  - `organizerProfileGateNewsMessage`
  - `organizerProfileGateCompleteAction`
  - `organizerIncompleteProfileCompetitionError`
  - `organizerIncompleteProfileNewsError`
- **Rationale**: Enforces Constitution Principle VI (all UI copy in Spanish via `l10n`, zero hardcoded visible strings). Verification covers unit tests for use cases & controllers, widget tests for every entry point (`OrganizerPanelContent`/`OrganizerCompetitionsSection`, `CompetitionsDirectoryScreen`, `StandingsTabView`, `TournamentFormScreen`, `OrganizerPanelAppBarMenu`), non-regression for edits/reading/complete profiles, same-session unlock, and `320×640` with `TextScaler.linear(1.3)`.
- **Alternatives considered**: Hardcoding Spanish strings inside `OrganizerProfileRequiredDialog` — rejected as a Constitution Principle VI violation.
