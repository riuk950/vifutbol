# Research: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (HU 28.3)

**Feature**: `068-player-avatar-lists`  
**Date**: 2026-11-27  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/spec.md)

## Decisions

### Decision 1: Componente reutilizable `KickPulsePlayerAvatar` en Design System
- **Decision**: Crear el widget `KickPulsePlayerAvatar` en [kick_pulse_player_avatar.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/design_system/widgets/kick_pulse_player_avatar.dart) con estado interno para recuperarse ante errores de descarga remota (`onBackgroundImageError`), soporte de rutas locales offline (`File(path).existsSync()`), recorte circular uniforme (`ClipOval` + `BoxFit.cover` o `CircleAvatar` con `foregroundImage`/`backgroundImage`) y fallback determinista con iniciales del `fullName` (o `Icons.person_outline` si el nombre está vacío).
- **Rationale**: Un componente centralizado dentro de `lib/presentation/design_system/widgets/` garantiza dimensiones uniformes, paleta coherente (`KickPulseColors.surfaceElevated`, `KickPulseColors.borderSubtle`, `KickPulseColors.accentPrimary`), cero duplicación entre las 4 pantallas de listado y manejo seguro de errores en scroll largo.
- **Alternatives considered**: Duplicar `CircleAvatar` + lógica `NetworkImage`/`FileImage` en cada pantalla. Se descartó porque rompe el principio DRY y dificulta mantener consistencia visual y tolerancia a fallos.

### Decision 2: Propagar `photoUrl` en `RegisteredPlayer` y adaptadores
- **Decision**: Agregar `final String? photoUrl;` opcional a [registered_player.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/domain/entities/registered_player.dart) (retrocompatible en constructor, `copyWith`, `toJson`/`fromJson` tolerante a `'photoUrl'` / `'photo_url'`, `==`/`hashCode`) y mapear `photo_url` en `HybridTeamsRepository` ([hybrid_teams_repository.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/infrastructure/repositories/hybrid_teams_repository.dart)) y en `PlayerDossier.fromRegisteredPlayer(...)` ([player_dossier.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/domain/entities/player_dossier.dart)).
- **Rationale**: Tanto `PlayerDirectoryItem` como `TeamSquadPlayerItem` envuelven una instancia de `RegisteredPlayer`. Incorporar `photoUrl` directamente en `RegisteredPlayer` propaga automáticamente el avatar hacia `PlayersDirectoryScreen`, `TeamSquadTabView`, `TeamRosterDetailScreen`, `CoachPositionalRosterSection`, caché local Hive/JSON y navegación a `PlayerDossierDetailScreen`.
- **Alternatives considered**: Agregar `photoUrl` por separado en `PlayerDirectoryItem` y `TeamSquadPlayerItem`. Se descartó por redundante y porque dejaría fuera `TeamRosterDetailScreen` y `RegisteredPlayer` serializado localmente.

### Decision 3: Reutilizar columna existente `vifutboldev.players.photo_url`
- **Decision**: No crear nueva migración SQL; aprovechar la columna `photo_url text` ya agregada en `vifutboldev.players` mediante `supabase/migrations/202611170004_player_profile_avatar.sql` y consultada por `HybridTeamsRepository`.
- **Rationale**: El esquema remoto de base de datos ya almacena y actualiza `photo_url` en `vifutboldev.players`; solo faltaba proyectar y mapear ese campo en el cliente Flutter.
- **Alternatives considered**: Consultar `user_accounts` por separado en cada carga de equipo. Se descartó por innecesario y costoso frente a la lectura directa en `vifutboldev.players`.

### Decision 4: Sustituir el círculo `#N` en las 4 vistas conservando ordenamiento y tests actualizados
- **Decision**: Reemplazar el contenedor/badge circular `#${shirtNumber}` por `KickPulsePlayerAvatar` en:
  1. [players_directory_screen.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/directories/players_directory_screen.dart)
  2. [team_squad_tab_view.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/teams/widgets/team_squad_tab_view.dart)
  3. [team_roster_detail_screen.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/teams/team_roster_detail_screen.dart)
  4. [coach_positional_roster_section.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/panel/widgets/coach_positional_roster_section.dart)
  Conservando intacto `shirtNumber` en `RegisteredPlayer` y el orden ascendente en `TeamSquadRoster.fromCatalog`. Además, actualizar pruebas existentes que buscaban `#${shirtNumber}` en esas vistas y crear [kick_pulse_player_avatar_test.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/test/widget/kick_pulse_player_avatar_test.dart).
- **Rationale**: Cumple `FR-001`, `FR-002`, `FR-006` y evita romper formularios de inscripción, actas de partido o alineaciones donde el dorsal sigue siendo funcional.
- **Alternatives considered**: Mover el `#N` como badge secundario en la fila. La HU 28.3 especifica reemplazar el número en el espacio visual principal por el avatar para limpiar la tarjeta, manteniendo el dato `shirtNumber` en el modelo.
