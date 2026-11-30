# Implementation Plan: Perfil Completo del Organizador (Cédula Colombiana, Escaneo Dual y Fotos por Ambos Lados) — HU 29.1

**Branch**: `069-organizer-full-profile-id` | **Date**: 2026-11-30 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/spec.md)

**Input**: Feature specification from `/specs/069-organizer-full-profile-id/spec.md`

## Summary

Dotar al rol **Organizador** (`UserRole.organizer`) del mismo flujo completo de acreditación con cédula colombiana ya implementado para Jugador y Entrenador: extensión de `vifutboldev.organizer_profiles` y actualización atómica de `vifutboldev.complete_role_profile` en PostgreSQL/Supabase, validación estricta en `UserAccount.isProfileCompleteForActiveRole` (13 requisitos obligatorios incluyendo edad `>= 18 años`, `organizationName`, `baseCity` y fotografías frontal/posterior de la cédula), nuevas pantallas `OrganizerPersonalDataScreen` (con escaneo dual MLKit y `IdDocumentCaptureCard`) y `OrganizerPersonalDataSummaryScreen` (resumen con zoom y edición), rutas en `AppRouter`, enlaces desde `ProfileTabView`, cadenas `l10n` en español y suite completa de pruebas unitarias y de widget.

## Technical Context

**Language/Version**: Dart 3.x / Flutter 3.x  
**Primary Dependencies**: `flutter_riverpod`, `fluro`, `material_ui`, `supabase_flutter`, `google_mlkit_barcode_scanning`, `google_mlkit_text_recognition`, `image_picker`, `mocktail` (testing)  
**Storage**: PostgreSQL / Supabase (`vifutboldev.organizer_profiles`, `vifutboldev.user_accounts`, RPC `vifutboldev.complete_role_profile`) + Storage privado (`player-documents` con RLS `auth.uid()`) + caché local Hive  
**Testing**: `flutter test` (`flutter_test` + `mocktail`), `flutter analyze`  
**Target Platform**: Android e iOS (pantallas compactas desde `320×640` hasta tabletas, escala de texto hasta `130%`)  
**Project Type**: Aplicación móvil Flutter con arquitectura limpia por capas  
**Performance Goals**: Subida secuencial/paralela y guardado atómico sin bloquear la UI, bloqueo `single-flight` ante doble toque, scroll a 60 fps  
**Constraints**: Edad mínima `>= 18 años`; textos visibles 100% en español vía `lib/l10n/app_es.arb`; identificadores técnicos y pruebas en inglés; fotos privadas solo accesibles con URLs firmadas por su propietario  
**Scale/Scope**: 1 migración SQL, 1 regla de dominio (`UserAccount`), 1 archivo `l10n`, 2 pantallas nuevas + router + `ProfileTabView`, y 3 archivos de pruebas dedicados

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- **I. La Spec Manda**: PASS — Basado íntegramente en `specs/069-organizer-full-profile-id/spec.md` incluyendo clarificación de mayoría de edad (`>= 18 años`).
- **II. Integridad de Datos y Fuente de Verdad Transparente**: PASS — Persistencia atómica en `user_accounts` y `organizer_profiles` mediante `complete_role_profile` preservando firma de 28 parámetros.
- **III. Pruebas Automatizadas como Puerta de Calidad**: PASS — Planifica pruebas unitarias (`organizer_profile_completeness_test.dart`) y pruebas de widget de formulario, resumen y navegación (`organizer_personal_data_screen_test.dart`, `organizer_personal_data_summary_screen_test.dart`).
- **IV. Arquitectura Limpia y Separación de Responsabilidades**: PASS — Regla de completitud en dominio (`UserAccount`), persistencia encapsulada en `AuthController`/`AuthRepository`, escaneo y almacenamiento abstraídos vía interfaces y presentación en Flutter.
- **V. Segregación de Roles y Fidelidad al Sistema de Diseño**: PASS — Exclusivo para `UserRole.organizer`; usa tokens `KickPulseColors`, `KickPulseTypography`, `KickPulseCard`, `KickPulseButton` e `IdDocumentCaptureCard`.
- **VI. Convenciones de Idioma y Nomenclatura**: PASS — Código técnico y pruebas en inglés; UI 100% en español mediante `AppLocalizations` (`app_es.arb`).
- **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)**: PASS — Protección `single-flight`, manejo de permisos denegados, preservación de formulario ante pérdida de red y diseño responsivo `320×640` / `130%`.

**Post-Design Re-check**: PASS — Sin nuevas dependencias externas ni violaciones arquitectónicas.

## Project Structure

### Documentation (this feature)

```text
specs/069-organizer-full-profile-id/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── organizer-profile-contracts.md
├── checklists/
│   └── requirements.md
└── tasks.md                 # (/speckit-tasks output)
```

### Source Code (repository root)

```text
supabase/migrations/
└── 202611300001_organizer_profile_personal_data_and_documents.sql

lib/
├── domain/entities/
│   └── user_account.dart                                      # Strict isProfileCompleteForActiveRole for UserRole.organizer (>= 18 + 13 checks)
├── l10n/
│   ├── app_es.arb                                             # Organizer profile form & summary Spanish keys
│   ├── app_localizations.dart                                 # Generated
│   └── app_localizations_es.dart                              # Generated
└── presentation/
    ├── navigation/
    │   └── app_router.dart                                    # Register /profile/organizer-personal-data & /summary
    └── shell/tabs/
        ├── organizer_personal_data_screen.dart                # New form screen (Colombian ID + dual scan + front/back photos + org fields)
        ├── organizer_personal_data_summary_screen.dart        # New read-only summary screen with zoom & Edit button
        └── profile_tab_view.dart                              # Wire "Completar perfil" & profile_organizer_personal_data_tile

test/
├── unit/
│   └── organizer_profile_completeness_test.dart               # Unit tests for UserAccount.isProfileCompleteForActiveRole (organizer)
└── widget/
    ├── organizer_personal_data_screen_test.dart               # Form validation, >=18 check, dual scan, photos, permissions, single-flight, 320x640
    └── organizer_personal_data_summary_screen_test.dart       # Summary rendering, signed ID zoom, Edit route, ProfileTabView routing
```

**Structure Decision**: Replica exactamente la estructura limpia de `CoachPersonalDataScreen` / `CoachPersonalDataSummaryScreen` (`HU 27.1`) y reutiliza todos los servicios existentes de escaneo MLKit, catálogo de municipios, almacenamiento privado y diseño KickPulse.

## Complexity Tracking

No Constitution violations — none required.
