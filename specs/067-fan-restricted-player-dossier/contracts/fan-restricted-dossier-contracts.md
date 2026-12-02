# Contracts: Visualización Restringida de Ficha del Jugador para Aficionado (HU 28.2)

**Feature**: `067-fan-restricted-player-dossier`  
**Date**: 2026-11-27

## 1. UI Visibility Contract (`PlayerDossierDetailScreen`)

Cuando `activeUserRoleProvider` resuelve a `UserRole.fan` (tanto Aficionado autenticado como visitante con `session == null`):

### Allowlist (Elementos obligatorios visibles)
- `AppBar`: título localizado `l10n.playerDossierTitle` ("Ficha del Jugador") y botón de regreso, **sin acciones de edición**.
- Encabezado (`Key('player_dossier_header_card')`):
  - `Key('player_dossier_avatar')`: avatar circular con foto o ícono fallback.
  - `Key('player_dossier_full_name')`: nombre completo del jugador.
  - `Key('player_dossier_age')`: edad calculada (`l10n.playerSummaryAgeFormat(age)` o `l10n.playerSummaryAgeUnknown`).
- Información Demográfica (`Key('player_dossier_demographics_card')`): sexo, fecha de nacimiento, tipo de sangre (RH), departamento y municipio (con fallback `l10n.playerDossierNotRegistered`).
- Perfil Táctico (`Key('player_dossier_tactical_card')`): posición principal y posiciones secundarias (chips tácticos o fallback `l10n.playerDossierNotRegistered`).

### Denylist (Elementos estrictamente prohibidos)
- `Key('player_dossier_document_id')` → `findsNothing`
- `Key('player_dossier_phone')` → `findsNothing`
- `Key('player_dossier_email')` → `findsNothing`
- `Key('player_dossier_documentation_card')` → `findsNothing`
- `Key('player_dossier_front_doc_thumbnail')` / `Key('player_dossier_back_doc_thumbnail')` → `findsNothing`
- Botones o textos con acción de edición (`Editar`) → `findsNothing`

### Side-Effect Contract (Storage Privado)
- `DocumentStorageRepository.getSignedDocumentUrl(...)` MUST be called **0 times** (`verifyNever`) whenever `activeUserRoleProvider == UserRole.fan`.

## 2. Navigation Contract (Listados Públicos -> `/players/dossier`)

- **`PlayersDirectoryScreen`**: Al tocar cualquier tarjeta de jugador (`Key('player_item_<playerId>')`), ejecuta `Navigator.of(context).pushNamed('/players/dossier', arguments: PlayerDossier.fromDirectoryItem(item))`.
- **`TeamSquadTabView`**: Al tocar cualquier tarjeta de jugador (`Key('team_squad_player_item_<playerId>')`), ejecuta `Navigator.of(context).pushNamed('/players/dossier', arguments: PlayerDossier.fromRegisteredPlayer(p))`.
- En ambos flujos, `PlayerDossierDetailScreen` aplica `sanitizedForRole(observerRole)` inmediatamente al construir la pantalla.

## 3. Backend RPC Contract (`vifutboldev.get_player_dossier`)

Invocado desde `SupabasePlayerDossierRepository.fetchDossier`:
- **Callers**: Roles PostgreSQL `anon` (visitante sin sesión) y `authenticated` con perfil `fan`.
- **Expected Response Payload for `fan` / `anon`**:
  - Campos públicos poblados si existen: `player_id`, `full_name`, `shirt_number`, `primary_position`, `secondary_positions`, `is_eligible`, `photo_url`, `sex`, `birth_date`, `blood_type`, `department`, `municipality`.
  - Campos sensibles estrictamente `null`: `document_id: null`, `phone: null`, `email: null`, `document_front_url: null`, `document_back_url: null`.
