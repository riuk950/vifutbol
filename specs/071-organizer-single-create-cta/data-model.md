# Data Model & View-State Invariants: Unify Create Competition Button (HU 29.3)

**Feature Branch**: `071-organizer-single-create-cta` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md)

This feature introduces **zero** domain entity, repository, or SQL database changes. It defines UI view-state and interaction-state invariants for `OrganizerCompetitionsSection` inside the Organizer Panel.

---

## 1. UI Render State Matrix

| Organizer Tournaments Count (`organizerTournamentsProvider`) | Primary CTA `organizer_action_create_competition` | Duplicate CTA `organizer_action_empty_create_competition` | Empty Card (`organizer_competitions_empty_state`) | Tournament Cards List |
| --- | --- | --- | --- | --- |
| `0` (`tournaments.isEmpty`) | Rendered (`1` widget) | **Removed** (`0` widgets) | Rendered (icon + title + subtitle only) | Hidden |
| `>= 1` (`tournaments.isNotEmpty`) | Rendered (`1` widget) | **Removed** (`0` widgets) | Hidden | Rendered |
| Transition `0 -> 1` or `1 -> 0` | Always `1` widget (same key & position) | Always `0` widgets | Toggles cleanly | Toggles cleanly |

---

## 2. Interaction State Transitions (`_OrganizerCompetitionsSectionState`)

- **Local UI guard**: `bool _isHandlingCreate = false`
- **Transition**:
  1. User taps `organizer_action_create_competition`.
  2. If `_isHandlingCreate == true` → ignore tap immediately (double-tap protection).
  3. Set `_isHandlingCreate = true`.
  4. Await `ensureOrganizerProfileComplete(context, isProfileComplete: ref.read(isOrganizerProfileCompleteProvider), action: OrganizerRestrictedAction.createCompetition)`:
     - If incomplete → shows `OrganizerProfileRequiredDialog` (`"Completar perfil"` -> `/profile/organizer-personal-data`); returns `false` (no tournament form opened).
     - If complete → returns `true`; invokes `widget.onCreateTournament` or `Navigator.of(context).pushNamed('/tournaments/form')`.
  5. `finally`: reset `_isHandlingCreate = false` (guarding `mounted`).
