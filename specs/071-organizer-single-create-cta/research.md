# Research: Unify Create Competition Button in Organizer Panel (HU 29.3)

**Feature Branch**: `071-organizer-single-create-cta` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md)

## Decision 1: Exact Duplication Audit Across Organizer Panel

- **Decision**: Eliminate the duplicate button inside the empty-state card (`Key('organizer_action_empty_create_competition')`) in `lib/presentation/panel/widgets/organizer_competitions_section.dart`, while confirming `OrganizerPanelContent` (`lib/presentation/panel/widgets/organizer_panel_content.dart`) and `OrganizerPanelAppBarMenu` (`lib/presentation/panel/widgets/organizer_panel_appbar_menu.dart`) do not render any create-competition actions.
- **Rationale**:
  - `OrganizerPanelContent` only renders the metrics grid and delegates competition rendering to `OrganizerCompetitionsSection`.
  - `OrganizerPanelAppBarMenu` only renders `Publicar Noticia` and `Copia de Seguridad`.
  - `OrganizerCompetitionsSection` currently renders `Key('organizer_action_create_competition')` at line 155 AND renders a second `KickPulseButton` (`Key('organizer_action_empty_create_competition')`) inside `Key('organizer_competitions_empty_state')` whenever `tournaments.isEmpty`, causing two stacked primary `"Nueva Competición"` / `"Crear mi primera competición"` buttons on screen at the same time.
- **Alternatives considered**: Removing `Key('organizer_action_create_competition')` and only showing a create button inside the empty state — rejected because organizers with `>= 1` tournaments still need a visible primary button to create additional competitions.

## Decision 2: Retain `organizer_action_create_competition` as Single Primary CTA

- **Decision**: Keep `KickPulseButton(key: const Key('organizer_action_create_competition'), label: l10n.organizerCompetitionsCreateAction, ...)` unconditionally in `OrganizerCompetitionsSection` across both `0` and `>= 1` tournament states, and remove the duplicate button (and its leading vertical spacer) from `organizer_competitions_empty_state`, leaving only the trophy icon, `l10n.organizerCompetitionsEmptyTitle`, and `l10n.organizerCompetitionsEmptySubtitle`.
- **Rationale**: Preserves a single stable `Key`, fixed layout position, consistent `KickPulseButtonVariant.primary` styling, and zero layout jump when transitioning between `0` and `1` competition.
- **Alternatives considered**: Showing the button in the empty-state card when `tournaments.isEmpty` and at the top only when `tournaments.isNotEmpty` — rejected because transitioning from `0` to `1` tournament causes the CTA to jump position and switch key/label.

## Decision 3: Explicit Double-Tap Guard + HU 29.2 Gate Preservation

- **Decision**: Add an explicit `_isHandlingCreate` single-flight boolean guard around `_handleCreate(BuildContext context)` in `_OrganizerCompetitionsSectionState` (`lib/presentation/panel/widgets/organizer_competitions_section.dart`), wrapping `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)` and navigation/callback invocation in `try { ... } finally { _isHandlingCreate = false; }`, plus keeping `_lastNavigationTap` debounce before navigation.
- **Rationale**: Even though `KickPulseButton` tracks an internal loading future, adding an explicit `_isHandlingCreate` guard guarantees zero concurrent modal dialogs (`OrganizerProfileRequiredDialog`) or duplicate `/tournaments/form` pushes under rapid programmatic or touch taps.
- **Alternatives considered**: Relying solely on `KickPulseButton`'s internal busy state — kept as defense in depth rather than replacement.

## Decision 4: Test Strategy & Localization Preservation

- **Decision**:
  - Update existing tests referencing the removed duplicate button key:
    - `test/presentation/panel/organizer_competitions_section_test.dart`
    - `test/presentation/panel/organizer_profile_gate_test.dart`
  - Add explicit regression tests verifying `findsOneWidget` for `organizer_action_create_competition`, `findsNothing` for `organizer_action_empty_create_competition`, `findsOneWidget` for `KickPulseButton` within `OrganizerPanelContent` in both empty (`0`) and populated (`>= 1`) states, `0 -> 1 -> 0` state transition invariance, double-tap protection, HU 29.2 profile completeness gate enforcement, and `320×640` at `1.3x` text scale zero-overflow.
  - Retain `organizerCompetitionsEmptyCreateButton` in `lib/l10n/app_es.arb` without removing ARB keys unnecessarily to avoid churn in generated l10n files.
- **Rationale**: Keeps localization bindings stable while validating all FR-001..FR-006 and SC-001..SC-004 requirements deterministically.
