# Tasks: Unificar Botón de Crear Competencia en el Panel de Organización (HU 29.3)

**Input**: Design documents from `/specs/071-organizer-single-create-cta/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/data-model.md), [contracts/organizer-single-create-cta-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/contracts/organizer-single-create-cta-contract.md), [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/quickstart.md)

**Tests**: Included to verify empty & populated single-CTA rendering, transitions, double-tap safety, HU 29.2 gate preservation, and compact `320×640` @ `130%` rendering.

---

## Phase 1: User Story 1 & User Story 2 — Single Create Competition Button in Organizer Panel (Priority: P1)

**Goal**: Eliminate the duplicate create-competition button in the Organizer Panel so both empty (`0` competitions) and populated (`>= 1` competitions) states render strictly one (`1`) primary create-competition CTA.

**Independent Test**: Mount `OrganizerPanelContent` / `OrganizerCompetitionsSection` in both `0` competitions and `>= 1` competitions states and assert `findsOneWidget` for `organizer_action_create_competition` and `findsNothing` for `organizer_action_empty_create_competition`.

- [x] T001 [US1] [US2] Remove the duplicate `KickPulseButton(key: const Key('organizer_action_empty_create_competition'))` and its preceding vertical spacer from the empty-state `KickPulseCard` in `lib/presentation/panel/widgets/organizer_competitions_section.dart`, retaining `Key('organizer_action_create_competition')` (`l10n.organizerCompetitionsCreateAction`) as the single primary button across both empty (`0`) and populated (`>= 1`) states

---

## Phase 2: User Story 3 — Double-Tap Protection & HU 29.2 Gate Continuity (Priority: P1)

**Goal**: Guarantee that rapid taps on the single CTA do not open duplicate dialogs or screens while keeping the HU 29.2 profile completeness gate and all existing panel actions intact.

**Independent Test**: Rapidly tap `organizer_action_create_competition` while a gate dialog or navigation is in progress and confirm only one invocation runs, with HU 29.2 gate enforcement active when incomplete.

- [x] T002 [US3] Add an explicit single-flight double-tap guard (`bool _isHandlingCreate = false` with `try { ... } finally { ... }`) in `_OrganizerCompetitionsSectionState._handleCreate` in `lib/presentation/panel/widgets/organizer_competitions_section.dart`, preserving `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)` and navigation/callback handling

---

## Phase 3: Automated Verification & Non-Regression

**Purpose**: Update existing tests referencing the deleted duplicate button and verify all functional, non-regression, and compact viewport requirements.

- [x] T003 [P] [US1] [US2] [US3] Update and extend `test/presentation/panel/organizer_competitions_section_test.dart` to verify `organizer_action_create_competition` (`findsOneWidget`), `organizer_action_empty_create_competition` (`findsNothing`), and `find.byType(KickPulseButton)` (`findsOneWidget`) in both empty and populated states, plus a `0 -> 1 -> 0` transition check and rapid double-tap protection test
- [x] T004 [P] [US3] Update `test/presentation/panel/organizer_profile_gate_test.dart` so the `OrganizerCompetitionsSection` test verifies `organizer_action_empty_create_competition` (`findsNothing`) and confirms the single `organizer_action_create_competition` CTA enforces the HU 29.2 incomplete-profile dialog and unlocks immediately once complete
- [x] T005 [P] [US1] [US2] Add verification in `test/presentation/panel/organizer_panel_widget_test.dart` and `test/presentation/panel/organizer_competitions_responsive_test.dart` confirming `OrganizerPanelContent` renders strictly one create-competition button in both empty and populated states and renders cleanly without overflow on `320×640` at `TextScaler.linear(1.3)`
- [x] T006 Run `flutter analyze` and confirm `No issues found!`
- [x] T007 Run full `flutter test` suite and confirm all tests pass with `0` regressions

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (`T001`)** and **Phase 2 (`T002`)**: Both edit `lib/presentation/panel/widgets/organizer_competitions_section.dart` and must complete before Phase 3 tests run cleanly.
- **Phase 3 (`T003`–`T005`)**: Depend on `T001` and `T002`; edit separate test files and can run in parallel.
- **`T006` and `T007`**: Final static analysis and full regression test gates.

### Parallel Opportunities

- After `T001`–`T002` complete in `organizer_competitions_section.dart`, `T003`, `T004`, and `T005` operate on three independent test files and can execute completely in parallel.

## Implementation Strategy

1. **Production Cleanup First**: Apply `T001` (remove duplicate empty-card CTA) and `T002` (single-flight double-tap guard) in `lib/presentation/panel/widgets/organizer_competitions_section.dart`.
2. **Test Alignment & Regression Coverage**: Update `T003`–`T005` in parallel across the panel widget test suite.
3. **Final Gates**: Run `T006` (`flutter analyze`) and `T007` (`flutter test`).
