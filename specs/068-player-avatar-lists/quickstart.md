# Quickstart & Validation Guide: HU 28.3 (Avatares en Listas de Jugadores)

**Feature**: `068-player-avatar-lists`  
**Plan**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/plan.md)

## Prerequisites
- Dependencias resueltas (`flutter pub get`) y columna `photo_url` presente en `vifutboldev.players` (ya desplegada en migración `202611170004`).

## Automated Verification Scenarios

1. **Análisis estático**:
   ```bash
   flutter analyze
   ```
   **Esperado**: `No issues found!`

2. **Pruebas unitarias de propagación y serialización de `photoUrl`**:
   ```bash
   flutter test test/unit/player_avatar_propagation_test.dart
   ```
   **Esperado**: Validación de `RegisteredPlayer.fromJson`/`toJson`, `copyWith`, `==` y `PlayerDossier.fromRegisteredPlayer` propagando `photoUrl`.

3. **Pruebas de widget de `KickPulsePlayerAvatar` y las 4 vistas actualizadas**:
   ```bash
   flutter test test/widget/kick_pulse_player_avatar_test.dart test/presentation/players_directory_screen_test.dart test/presentation/teams/team_detail_screen_test.dart test/widget/teams_roster_eligibility_widget_test.dart
   ```
   **Esperado**:
   - Renderizado de avatar con imagen local, URL remota con fallback ante error, iniciales y fallback de ícono.
   - Presencia de `KickPulsePlayerAvatar` y ausencia de círculos `#N` en `PlayersDirectoryScreen`, `TeamSquadTabView`, `TeamRosterDetailScreen` y `CoachPositionalRosterSection`.
   - Conservación del orden ascendente por `shirtNumber` en bloques tácticos y cero desbordamientos en `320×640` con escala `1.3x`.

4. **Suite completa de regresión**:
   ```bash
   flutter test
   ```
   **Esperado**: 100% de pruebas aprobadas.
