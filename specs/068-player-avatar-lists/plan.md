# Implementation Plan: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (HU 28.3)

**Branch**: `068-player-avatar-lists` | **Date**: 2026-11-27 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/spec.md)

**Input**: Feature specification from `/specs/068-player-avatar-lists/spec.md`

## Summary

Sustituir el círculo con el número de camiseta (`#N`) por el avatar circular del jugador en las cuatro vistas principales de listado y plantilla (`PlayersDirectoryScreen`, `TeamSquadTabView`, `TeamRosterDetailScreen` y `CoachPositionalRosterSection`), introduciendo el componente reutilizable `KickPulsePlayerAvatar` (con soporte de URL remota, archivo local offline, recuperación sin excepciones ante fallos de carga y respaldo circular con iniciales/ícono) y propagando `photoUrl` de extremo a extremo desde `vifutboldev.players.photo_url`, `HybridTeamsRepository`, almacenamiento local Hive/JSON y `RegisteredPlayer` hasta `PlayerDossier`.

## Technical Context

**Language/Version**: Dart 3.x / Flutter 3.x  
**Primary Dependencies**: `flutter_riverpod`, `material_ui`, `supabase_flutter`, `mocktail` (testing)  
**Storage**: PostgreSQL / Supabase (`vifutboldev.players.photo_url`, ya existente) + caché local Hive/JSON (`RegisteredPlayer.toJson`/`fromJson`) + archivos locales offline (`dart:io` `File`)  
**Testing**: `flutter test` (`flutter_test`), `flutter analyze`  
**Target Platform**: Android e iOS (compactos desde `320×640`, escala de texto hasta `130%`)  
**Project Type**: Aplicación móvil Flutter con arquitectura limpia por capas  
**Performance Goals**: Scroll fluido a 60 fps en listas extensas de jugadores con tamaño uniforme de avatar y decodificación segura sin bloquear el hilo UI  
**Constraints**: Conservar `shirtNumber` intacto en `RegisteredPlayer` para ordenamiento ascendente por posición y gestión de nómina/partidos; cero excepciones no capturadas si falla la carga de imagen; UI en español / código en inglés  
**Scale/Scope**: 1 entidad de dominio (`RegisteredPlayer`), 1 mapeo de `PlayerDossier`, 1 repositorio (`HybridTeamsRepository`), 1 widget nuevo de design system (`KickPulsePlayerAvatar`), 4 vistas de presentación y sus pruebas unitarias/de widget asociadas

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- **I. La Spec Manda**: PASS — Originado en `specs/068-player-avatar-lists/spec.md` sin ambigüedades pendientes.
- **II. Integridad de Datos y Fuente de Verdad Transparente**: PASS — Propaga `photoUrl` desde `vifutboldev.players.photo_url` y almacenamiento local offline sin alterar integridad ni ordenamiento por `shirtNumber`.
- **III. Pruebas Automatizadas como Puerta de Calidad**: PASS — Planifica pruebas unitarias (`player_avatar_propagation_test.dart`) y pruebas de widget (`kick_pulse_player_avatar_test.dart` + regresión de las 4 vistas).
- **IV. Arquitectura Limpia y Separación de Responsabilidades**: PASS — El dominio (`RegisteredPlayer`, `PlayerDossier`) no depende de UI; el repositorio adapta `photo_url` y la UI reutiliza un componente del Design System.
- **V. Segregación de Roles y Fidelidad al Sistema de Diseño**: PASS — `KickPulsePlayerAvatar` usa tokens de `KickPulseColors` y `KickPulseTypography`; aplica coherentemente en vistas públicas y técnicas.
- **VI. Convenciones de Idioma y Nomenclatura**: PASS — Identificadores y pruebas en inglés; textos visibles/semánticos en español.
- **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)**: PASS — Degradación limpia offline y ante error de imagen sin overflow en `320×640` / `130%`.

**Post-Design Re-check**: PASS — Sin nuevas dependencias externas ni migraciones innecesarias.

## Project Structure

### Documentation (this feature)

```text
specs/068-player-avatar-lists/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── player-avatar-contracts.md
├── checklists/
│   └── requirements.md
└── tasks.md                 # (/speckit-tasks output)
```

### Source Code (repository root)

```text
lib/
├── domain/
│   └── entities/
│       ├── registered_player.dart                     # Add optional photoUrl + JSON/copyWith/equality
│       └── player_dossier.dart                        # Propagate player.photoUrl in fromRegisteredPlayer
├── infrastructure/
│   └── repositories/
│       └── hybrid_teams_repository.dart               # Map photo_url <-> RegisteredPlayer.photoUrl
└── presentation/
    ├── design_system/
    │   └── widgets/
    │       └── kick_pulse_player_avatar.dart          # New reusable circular player avatar widget
    ├── directories/
    │   └── players_directory_screen.dart              # Replace #shirtNumber CircleAvatar with KickPulsePlayerAvatar
    ├── panel/
    │   └── widgets/
    │       └── coach_positional_roster_section.dart   # Replace #shirtNumber badge with KickPulsePlayerAvatar
    └── teams/
        ├── team_roster_detail_screen.dart             # Replace #shirtNumber CircleAvatar with KickPulsePlayerAvatar
        └── widgets/
            └── team_squad_tab_view.dart               # Replace #shirtNumber badge with KickPulsePlayerAvatar

test/
├── unit/
│   └── player_avatar_propagation_test.dart            # Serialization, copyWith, equality, dossier propagation
├── widget/
│   ├── kick_pulse_player_avatar_test.dart             # Local file, remote error fallback, initials/icon, 4-surface integration
│   ├── coach_panel_teams_crud_test.dart               # Update if needed for roster badge expectations
│   └── teams_roster_eligibility_widget_test.dart      # Update if needed for roster card avatar
└── presentation/
    ├── players_directory_screen_test.dart             # Verify avatar rendering (replace #N assertions if any)
    └── teams/
        └── team_detail_screen_test.dart               # Verify avatar rendering & ascending shirtNumber order
```

**Structure Decision**: Extensión limpia del modelo `RegisteredPlayer` y centralización visual en `KickPulsePlayerAvatar` dentro de `lib/presentation/design_system/widgets/`, manteniendo intacta la estructura de módulos y capas existente.

## Complexity Tracking

No Constitution violations — none required.
