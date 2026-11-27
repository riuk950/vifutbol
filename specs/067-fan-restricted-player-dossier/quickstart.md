# Quickstart & Validation Guide: HU 28.2 (Ficha Restringida para Aficionado)

**Feature**: `067-fan-restricted-player-dossier`  
**Plan**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/plan.md)

## Prerequisites
- Rama `develop` actualizada con las migraciones de HU 28.1 ya aplicadas en `supabase-db` (`202611270001_player_dossier_rbac_select_policies.sql`).
- Dependencias Flutter resueltas (`flutter pub get`) y archivos de localización generados (`flutter gen-l10n`).

## Automated Verification Scenarios

1. **Análisis estático completo**:
   ```bash
   flutter analyze
   ```
   **Esperado**: `No issues found!`

2. **Pruebas unitarias de política RBAC y sanitización en dominio**:
   ```bash
   flutter test test/unit/player_dossier_visibility_policy_test.dart
   ```
   **Esperado**: Verificación de `PlayerDossierVisibilityPolicy` y `PlayerDossier.sanitizedForRole` conservando campos públicos y anulando campos sensibles para `UserRole.fan` y visitante.

3. **Pruebas de widget dedicadas a HU 28.2 (Aficionado y Visitante)**:
   ```bash
   flutter test test/widget/fan_restricted_player_dossier_test.dart
   ```
   **Esperado**:
   - `UserRole.fan` autenticado y sesión visitante (`session == null`) muestran avatar, nombre, edad, demografía y perfil táctico en español.
   - Ausencia total (`findsNothing`) de cédula, teléfono, correo, tarjetas/miniaturas documentales y botón de edición.
   - `0` invocaciones a `getSignedDocumentUrl`.
   - Navegación en 1 toque desde `PlayersDirectoryScreen` y `TeamSquadTabView` bajo rol `fan`.
   - Respuesta limpia sin desbordamientos en `320×640` con escala `1.3x` y cambio reactivo al pasar de `organizer` a `fan`.

4. **Regresión completa de navegación y suite general**:
   ```bash
   flutter test test/widget/player_dossier_detail_screen_test.dart test/presentation/players_directory_screen_test.dart test/presentation/teams/team_detail_screen_test.dart
   flutter test
   ```
   **Esperado**: 100% de pruebas aprobadas sin advertencias ni regresiones.

## Manual Walkthrough (Dispositivo / Emulador)
1. Abrir la app en modo **Visitante** (sin iniciar sesión) o autenticado con rol **Aficionado**.
2. Ir al **Directorio de Jugadores** y tocar cualquier jugador con perfil y cédula registrados.
3. Confirmar que solo se visualizan avatar circular, nombre, edad, **Información Demográfica** y **Perfil Táctico** en español, sin cédula, contacto, fotos de documento ni botón de edición.
4. Repetir desde la pestaña **Plantilla** dentro del detalle de un equipo y verificar el mismo comportamiento restringido.
