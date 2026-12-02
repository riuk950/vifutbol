# Quickstart Validation Guide: Unify Create Competition Button (HU 29.3)

**Feature Branch**: `071-organizer-single-create-cta` | **Date**: 2026-11-30  
**Contracts**: [organizer-single-create-cta-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/contracts/organizer-single-create-cta-contract.md)  
**Data Model**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/data-model.md)

## 1. Prerequisites

- Flutter SDK & Dart toolchain installed (`flutter --version`).
- No localization edits or database migrations required.

## 2. Static Verification

```bash
flutter analyze
```

Expected: `No issues found!` (`0` errors, `0` warnings).

## 3. Targeted Automated Scenarios

Run organizer panel, profile gate, and responsive tests:

```bash
flutter test \
  test/presentation/panel/organizer_competitions_section_test.dart \
  test/presentation/panel/organizer_panel_widget_test.dart \
  test/presentation/panel/organizer_panel_menu_test.dart \
  test/presentation/panel/organizer_panel_appbar_menu_test.dart \
  test/presentation/panel/organizer_competitions_responsive_test.dart \
  test/presentation/panel/organizer_profile_gate_test.dart
```

Expected validations:
- Empty state (`0` tournaments): `organizer_action_create_competition` (`findsOneWidget`), `organizer_action_empty_create_competition` (`findsNothing`), exactly `1` `KickPulseButton` in `OrganizerPanelContent`.
- Populated state (`>= 1` tournaments) & `0 -> 1 -> 0` transition: still exactly `1` `organizer_action_create_competition` button.
- Incomplete organizer tapping the single button opens `OrganizerProfileRequiredDialog` with `"Completar perfil"` -> `/profile/organizer-personal-data`; complete organizer opens `/tournaments/form` once even under double tap.
- Metrics cards, edit/status/delete menus, publish news, and backup actions work identically.
- `320×640` viewport at `TextScaler.linear(1.3)` renders both empty and populated states with `0` overflow exceptions.

## 4. Full Suite Gate

```bash
flutter test
```

Expected: All tests pass (`All tests passed!`).
