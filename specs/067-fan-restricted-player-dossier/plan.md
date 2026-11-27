# Implementation Plan: Visualización Restringida de Ficha del Jugador para Aficionado (HU 28.2)

**Branch**: `067-fan-restricted-player-dossier` | **Date**: 2026-11-27 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/spec.md)

**Input**: Feature specification from `/specs/067-fan-restricted-player-dossier/spec.md`

## Summary

Asegurar de extremo a extremo que todo usuario con rol **Aficionado** (`UserRole.fan`) o en **modo visitante/invitado** (`session == null`) que abra la ficha de un jugador desde `PlayersDirectoryScreen` o `TeamSquadTabView` reciba exclusivamente la vista pública de solo lectura (avatar circular, nombre completo, edad calculada, información demográfica y perfil táctico en español), anulando en dominio cualquier dato sensible residual mediante `PlayerDossier.sanitizedForRole(...)`, resolviendo el rol reactivo mediante `activeUserRoleProvider`, impidiendo al 100% peticiones de URLs firmadas al almacenamiento privado y respaldando el comportamiento con una suite dedicada de pruebas unitarias y de widget.

## Technical Context

**Language/Version**: Dart 3.x / Flutter 3.x  
**Primary Dependencies**: `flutter_riverpod`, `fluro`, `material_ui`, `supabase_flutter`, `mocktail` (testing), `AppLocalizations` (`lib/l10n/app_es.arb`)  
**Storage**: PostgreSQL / Supabase (`vifutboldev.get_player_dossier` RPC ya desplegada con enmascaramiento para `anon` y `fan` + bucket privado `player-documents` bloqueado por RLS)  
**Testing**: `flutter test` (`flutter_test` + `mocktail`), `flutter analyze`  
**Target Platform**: Android e iOS (compactos desde `320×640` hasta tabletas, escala de texto hasta `130%`)  
**Project Type**: Aplicación móvil Flutter con arquitectura limpia por capas  
**Performance Goals**: Renderizado inmediato de datos locales públicos (< 16 ms por frame, 60 fps) y cero llamadas innecesarias a Storage para observadores sin privilegios  
**Constraints**: Cero exposición en UI o memoria de `documentId`, `phone`, `email`, `documentFrontUrl` o `documentBackUrl` para `UserRole.fan` y visitantes; textos UI 100% en español; código técnico en inglés  
**Scale/Scope**: Aplica a todas las consultas públicas desde Directorio de Jugadores y Plantilla de Equipo sobre una pantalla compartida (`PlayerDossierDetailScreen`)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- **I. La Spec Manda**: PASS — Originado en `specs/067-fan-restricted-player-dossier/spec.md` sin ambigüedades pendientes.
- **II. Integridad de Datos y Fuente de Verdad Transparente**: PASS — Reutiliza `vifutboldev.get_player_dossier` con enmascaramiento en servidor y defensa en profundidad en dominio (`sanitizedForRole`).
- **III. Pruebas Automatizadas como Puerta de Calidad**: PASS — Planifica pruebas unitarias (`PlayerDossier.sanitizedForRole`) y pruebas de widget dedicadas (`fan_restricted_player_dossier_test.dart`) para Aficionado, visitante sin sesión, navegación pública, fallbacks y responsividad.
- **IV. Arquitectura Limpia y Separación de Responsabilidades**: PASS — La lógica de sanitización y visibilidad vive en la capa de dominio (`PlayerDossier`, `PlayerDossierVisibilityPolicy`), desacoplada de infraestructura y UI.
- **V. Segregación de Roles y Fidelidad al Sistema de Diseño**: PASS — Usa `activeUserRoleProvider` (`UserRole.fan` por defecto para visitante) y tokens `KickPulseColors`, `KickPulseTypography`, `KickPulseCard`.
- **VI. Convenciones de Idioma y Nomenclatura**: PASS — Todo identificador y prueba en inglés; textos visibles 100% en español vía `lib/l10n/app_es.arb`.
- **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)**: PASS — Resiliencia offline para datos públicos locales, estados vacíos/fallback en español, ausencia de overflow a `320×640` / `130%` y cero fugas de datos privados.

**Post-Design Re-check**: PASS — No se introducen dependencias externas nuevas ni violaciones arquitectónicas.

## Project Structure

### Documentation (this feature)

```text
specs/067-fan-restricted-player-dossier/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── fan-restricted-dossier-contracts.md
├── checklists/
│   └── requirements.md
└── tasks.md                 # (/speckit-tasks output)
```

### Source Code (repository root)

```text
lib/
├── domain/
│   └── entities/
│       └── player_dossier.dart                        # Add sanitizedForRole(UserRole observerRole, {bool isSelf = false})
└── presentation/
    └── players/
        └── player_dossier_detail_screen.dart          # Watch activeUserRoleProvider & apply dossier.sanitizedForRole(observerRole)

test/
├── unit/
│   └── player_dossier_visibility_policy_test.dart     # Add sanitizedForRole unit tests
└── widget/
    └── fan_restricted_player_dossier_test.dart        # Dedicated HU 28.2 widget & navigation tests (Fan + Guest)
```

**Structure Decision**: Refinamiento quirúrgico sobre la arquitectura limpia existente en `lib/domain/` y `lib/presentation/players/` reutilizando la ruta `/players/dossier` y la migración backend `202611270001` sin duplicar pantallas ni endpoints.

## Complexity Tracking

No Constitution violations — none required.
