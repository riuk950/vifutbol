# Implementation Plan: Unificar Botón de Crear Competencia en el Panel de Organización (HU 29.3)

**Branch**: `071-organizer-single-create-cta` | **Date**: 2026-11-30 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md)

**Input**: Feature specification from `/specs/071-organizer-single-create-cta/spec.md`

## Summary

Eliminate the duplicate create-competition button (`Key('organizer_action_empty_create_competition')`) rendered inside the empty-state card of `OrganizerCompetitionsSection`, retaining `Key('organizer_action_create_competition')` (`l10n.organizerCompetitionsCreateAction`) as the single primary `KickPulseButton` across both empty (`0` competitions) and populated (`>= 1` competitions) Organizer Panel states. Add an explicit single-flight double-tap guard around `_handleCreate` while preserving the HU 29.2 organizer profile completeness gate (`ensureOrganizerProfileComplete`) and all existing administrative panel actions.

## Technical Context

**Language/Version**: Dart `>=3.0.0` / Flutter `3.x`  
**Primary Dependencies**: `flutter_riverpod`, `material_ui`, `flutter_localizations` (`AppLocalizations`) — zero new external packages  
**Storage**: N/A (pure UI unification & interaction safety; zero database or storage changes)  
**Testing**: `flutter_test` (panel widget tests, gate tests, double-tap regression tests, and `320×640` viewport with `TextScaler.linear(1.3)`)  
**Target Platform**: Android & iOS mobile application (compact portrait screens down to `320×640`)  
**Project Type**: Mobile Flutter app using Clean Architecture (`domain`, `application`, `infrastructure`, `presentation`)  
**Performance Goals**: Zero layout jump or extra rebuilds when switching between empty (`0`) and populated (`>= 1`) competition lists  
**Constraints**: All code/tests in English; all UI strings in Spanish via `l10n`; zero overflow at `320×640` with `130%` text scaling; retain HU 29.2 profile gate and all existing panel actions  
**Scale/Scope**: Audit confirmed 1 duplicated CTA (`OrganizerCompetitionsSection`); 1 production widget updated + 2 existing test files updated + regression/responsive tests added

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Pre- & Post-Design Compliance Notes |
| --- | --- | --- |
| **I. La Spec Manda (Spec-Driven Development)** | PASS | Scoped strictly to unifying the create-competition CTA in Organizer Panel per [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/071-organizer-single-create-cta/spec.md); external create buttons (`CompetitionsDirectoryScreen`, `StandingsTabView`) untouched. |
| **II. Integridad de Datos y Fuente de Verdad Transparente** | PASS | No schema/data mutation; single-flight guard prevents duplicate route pushes or dialogs. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | Updates existing tests asserting on the old duplicate key and adds explicit tests for empty/populated single-button counts (`findsOneWidget` / `findsNothing`), `0 <-> 1` transitions, double-tap protection, HU 29.2 gate, and `320×640` @ `1.3x`. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | Presentation-only change delegating profile completeness validation to `isOrganizerProfileCompleteProvider` + `ensureOrganizerProfileComplete`. |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | Retains `KickPulseButton` (`KickPulseButtonVariant.primary`), KickPulse card/typography tokens, and Organizer-only panel actions. |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | Code/keys/tests in English; visible CTA label localized in Spanish (`l10n.organizerCompetitionsCreateAction`). |
| **VII. Resiliencia y Experiencia Móvil** | PASS | Explicit `_isHandlingCreate` single-flight guard prevents double-tap races; responsive layout verified at `320×640` with `1.3x` font scale. |

*Post-Design Re-check*: All Phase 1 artifacts (`research.md`, `data-model.md`, `contracts/organizer-single-create-cta-contract.md`, `quickstart.md`) comply with Principles I–VII.

## Project Structure

### Documentation (this feature)

```text
specs/071-organizer-single-create-cta/
├── spec.md                                            # Feature specification (HU 29.3)
├── checklists/
│   └── requirements.md                                # Spec quality checklist (16/16)
├── plan.md                                            # This implementation plan
├── research.md                                        # Phase 0 duplication audit & design decisions
├── data-model.md                                      # Phase 1 view-state & double-tap guard transitions
├── contracts/
│   └── organizer-single-create-cta-contract.md        # Phase 1 widget key & interaction contract
└── quickstart.md                                      # Phase 1 validation guide
```

### Source Code (repository root)

```text
lib/
└── presentation/panel/widgets/
    ├── organizer_competitions_section.dart            # Remove duplicate empty-card CTA, keep single CTA + single-flight guard
    ├── organizer_panel_content.dart                   # Audited: renders OrganizerCompetitionsSection (no extra CTA)
    └── organizer_panel_appbar_menu.dart               # Audited: Publish News & Backup only (no create CTA)

test/
└── presentation/panel/
    ├── organizer_competitions_section_test.dart       # Update empty-state CTA assertion & verify single CTA + double-tap + transition
    ├── organizer_profile_gate_test.dart               # Update OrganizerCompetitionsSection test to verify single CTA gate
    └── organizer_competitions_responsive_test.dart    # Verify 320x640 @ 1.3x in both empty & populated states
```

**Structure Decision**: Minimal surgical update confined to `lib/presentation/panel/widgets/organizer_competitions_section.dart` and its panel widget tests, leaving `OrganizerPanelContent`, `OrganizerPanelAppBarMenu`, `lib/l10n/app_es.arb`, and external create entry points unmodified.

## Complexity Tracking

No Constitution violations or complexity exceptions required.
