# Contracts: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (HU 28.3)

**Feature**: `068-player-avatar-lists`  
**Date**: 2026-11-27

## 1. Component Contract (`KickPulsePlayerAvatar`)

Archivo: [kick_pulse_player_avatar.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/design_system/widgets/kick_pulse_player_avatar.dart)

- **Propiedades públicas**:
  - `required String fullName`
  - `String? photoUrl`
  - `double radius = 20`
  - `Key? key`
- **Garantías**:
  - Renderiza un `CircleAvatar` (o contenedor circular equivalente) de diámetro uniforme `radius * 2` con borde `KickPulseColors.borderSubtle` y fondo `KickPulseColors.surfaceElevated`.
  - Si `photoUrl` es remota (`http://` o `https://`), usa `Image.network` / `NetworkImage` con `BoxFit.cover` y captura fallos vía `errorBuilder` / `onBackgroundImageError` sin lanzar excepciones no controladas.
  - Si `photoUrl` apunta a una ruta local existente (`File(path).existsSync()`), usa `FileImage` / `Image.file` con `BoxFit.cover`.
  - Si no existe foto válida o falla la carga, muestra iniciales en mayúsculas derivadas de `fullName` (máx. 2 caracteres) con color `KickPulseColors.accentPrimary`, o `Icons.person_outline` si `fullName` está vacío.

## 2. UI List Replacement Contract (4 Superficies)

| Pantalla / Widget | Leading antiguo eliminado | Nuevo leading con avatar + `Key` |
| --- | --- | --- |
| `PlayersDirectoryScreen` | `CircleAvatar` con `#${p.shirtNumber}` | `KickPulsePlayerAvatar(key: Key('player_avatar_${p.id}'), fullName: p.fullName, photoUrl: p.photoUrl, radius: 20)` |
| `TeamSquadTabView` | Contenedor 38×38 con `#${p.shirtNumber}` | `KickPulsePlayerAvatar(key: Key('team_squad_player_avatar_${p.id}'), fullName: p.fullName, photoUrl: p.photoUrl, radius: 19)` |
| `TeamRosterDetailScreen` (`_PlayerRowCard`) | `CircleAvatar` con `#${player.shirtNumber}` | `KickPulsePlayerAvatar(key: Key('roster_player_avatar_${player.id}'), fullName: player.fullName, photoUrl: player.photoUrl, radius: 20)` |
| `CoachPositionalRosterSection` | `Container` circular con `#${item.shirtNumber}` | `KickPulsePlayerAvatar(key: Key('coach_roster_player_avatar_${item.player.id}'), fullName: item.fullName, photoUrl: item.player.photoUrl, radius: 18)` |

- **Regla transversal**: En ninguna de las 4 listas anteriores se muestra texto `#${shirtNumber}` como insignia principal de la fila; el orden ascendente por `shirtNumber` y la accesibilidad (`Semantics`) permanecen intactos.

## 3. Data & Repository Contract

- `RegisteredPlayer` serializa/deserializa `photoUrl` (`'photoUrl'` / `'photo_url'`).
- `HybridTeamsRepository` mapea `row['photo_url']` al hidratar `RegisteredPlayer` desde Supabase (`vifutboldev.players`) y preserva `'photo_url'` al sincronizar si no es nulo.
