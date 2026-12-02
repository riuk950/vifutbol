# Contract: Unify Create Competition Button in Organizer Panel (HU 29.3)

**Feature Branch**: `071-organizer-single-create-cta` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md)

## 1. Organizer Panel Competition Creation Contract

**Widget**: `OrganizerCompetitionsSection` (`lib/presentation/panel/widgets/organizer_competitions_section.dart`)  
**Parent Container**: `OrganizerPanelContent` (`lib/presentation/panel/widgets/organizer_panel_content.dart`)  
**AppBar Menu**: `OrganizerPanelAppBarMenu` (`lib/presentation/panel/widgets/organizer_panel_appbar_menu.dart`)

### Render Guarantees

1. **Single Primary Create Competition CTA**:
   - Key: `const Key('organizer_action_create_competition')`
   - Widget: `KickPulseButton` (`variant: KickPulseButtonVariant.primary`, `icon: const Icon(Icons.add, size: 18)`, `label: l10n.organizerCompetitionsCreateAction` -> `"Nueva Competición"`).
   - Must match `findsOneWidget` inside `OrganizerPanelContent` and `OrganizerCompetitionsSection` regardless of whether `organizerTournamentsProvider` has `0` or `>= 1` items.
2. **Removed Duplicate CTA**:
   - Key `const Key('organizer_action_empty_create_competition')` MUST NOT be rendered anywhere in the widget tree (`findsNothing` in empty state, populated state, and full `OrganizerPanelContent`).
   - Empty-state card (`const Key('organizer_competitions_empty_state')`) displays only the `Icons.emoji_events_outlined` icon, `l10n.organizerCompetitionsEmptyTitle`, and `l10n.organizerCompetitionsEmptySubtitle`.
3. **Zero Duplicate Actions Elsewhere in Panel**:
   - `OrganizerPanelContent` renders only metrics cards + `OrganizerCompetitionsSection`.
   - `OrganizerPanelAppBarMenu` renders only `organizer_menu_publish_news` and `organizer_menu_backup`.

### Interaction & Safety Guarantees

- **Single-flight / Double-tap Guard**: `_OrganizerCompetitionsSectionState._handleCreate` rejects overlapping calls while an active tap is executing (`_isHandlingCreate`), preventing duplicate dialogs or double route pushes.
- **HU 29.2 Profile Completeness Gate**: Before calling `widget.onCreateTournament` or pushing `'/tournaments/form'`, `_handleCreate` awaits `ensureOrganizerProfileComplete(context, isProfileComplete: ref.read(isOrganizerProfileCompleteProvider), action: OrganizerRestrictedAction.createCompetition)`.
- **Non-regression**: Card tap navigation (`/competitions/${tournament.id}`) and popup menu callbacks (`edit`, `status`, `delete`) remain unchanged.
