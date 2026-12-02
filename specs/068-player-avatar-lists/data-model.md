# Data Model: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (HU 28.3)

**Feature**: `068-player-avatar-lists`  
**Date**: 2026-11-27

## 1. `RegisteredPlayer` (`lib/domain/entities/registered_player.dart`)

| Campo | Tipo | Obligatorio | Descripción |
| --- | --- | --- | --- |
| `id` | `String` | Sí | Identificador único del jugador |
| `fullName` | `String` | Sí | Nombre completo del jugador |
| `documentId` | `String` | Sí | Documento de identidad (uso administrativo/RBAC) |
| `shirtNumber` | `int` | Sí | Dorsal conservado para ordenamiento ascendente e inscripciones |
| `position` | `PlayerPosition` | Sí | Posición táctica principal |
| `isEligible` | `bool` | No (`false`) | Estado de habilitación en plantilla |
| `photoUrl` | `String?` | **No (`null`)** | **Nuevo**: URL remota (`http`/`https`) o ruta local del avatar |

### Reglas de serialización y copia
- `toJson()`: incluye `'photoUrl': photoUrl` (cuando es no nulo o explícito).
- `fromJson(json)`: lee `(json['photoUrl'] ?? json['photo_url']) as String?`, normalizando cadenas vacías a `null` o conservando retrocompatibilidad con objetos existentes sin la clave.
- `copyWith({..., String? photoUrl})` y `operator ==` / `hashCode` incluyen `photoUrl`.

## 2. Propagación hacia proyecciones y repositorios

- **`PlayerDirectoryItem`**: expone `player.photoUrl` a `PlayersDirectoryScreen` y `PlayerDossier.fromDirectoryItem(...)`.
- **`TeamSquadPlayerItem`**: expone `player.photoUrl` a `TeamSquadTabView` y `CoachPositionalRosterSection`.
- **`PlayerDossier.fromRegisteredPlayer(...)`**: propaga `photoUrl: player.photoUrl` como respaldo local inmediato al abrir `/players/dossier`.
- **`HybridTeamsRepository`**:
  - Lectura de `vifutboldev.players`: mapea `photo_url: row['photo_url'] as String?` en `RegisteredPlayer(...)` (tanto en equipos con `players(...)` anidados como en carga plana de `loadAllPlayers`).
  - Persistencia/upsert de jugadores en `vifutboldev.players`: preserva `photo_url` cuando `player.photoUrl` tiene valor.

## 3. Estados de `KickPulsePlayerAvatar`

1. **Archivo local válido**: `photoUrl` no es `http(s)://` y `File(photoUrl).existsSync() == true` → renderiza `FileImage(File(photoUrl))` con recorte circular y `BoxFit.cover`.
2. **URL remota válida**: `photoUrl` inicia con `http://` o `https://` → renderiza `NetworkImage(photoUrl)`; si dispara `onBackgroundImageError`, cambia estado interno `_imageFailed = true` y muestra el respaldo circular.
3. **Sin foto / error / ruta local inexistente**: `photoUrl` nulo, vacío, archivo inexistente o `_imageFailed == true` → renderiza contenedor circular con iniciales de `fullName` (hasta 2 letras en mayúsculas) o `Icons.person_outline` si `fullName.trim().isEmpty`.
