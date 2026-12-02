# Interface & UI Contract: Tab Favoritos para Visitantes y Seguimiento de Equipos

**Feature Branch**: `075-guest-favorites-team-following` | **Date**: 2026-12-01

## 1. `AppShellScreen` Bottom Navigation Visibility Contract
- **Eligible for 4 tabs (`[Partidos, Favoritos, Noticias, Perfil]`)**:
  - Authenticated non-guest `UserRole.fan` (`user != null && !user.isGuestFan && user.activeRole == UserRole.fan`).
  - Guest `UserRole.fan` (`user != null && user.isGuestFan`).
  - Unauthenticated shell with default role `UserRole.fan` (`user == null && activeRole == UserRole.fan`).
- **Restricted to 3 tabs (`[Partidos, Noticias, Perfil]`, `Favoritos` hidden, fallback index `0`)**:
  - Authenticated users (or overridden active role) with `organizer`, `coach`, `referee`, or `player`.

## 2. `FavoritesTabView` Modes Contract
1. **Visitor / Unauthenticated Mode (`user == null || user.isGuestFan`)**:
   - Renders `Key('favorites_guest_cta_view')` with:
     - Clear Spanish headline & value proposition (`l10n.favoritesGuestTitle`, `l10n.favoritesGuestSubtitle`) highlighting competitions, teams, and players.
     - Single primary `KickPulseButton` (`Key('favorites_guest_auth_cta_button')`, label `l10n.favoritesGuestAuthAction` = `"Crear cuenta o iniciar sesión"`) pushing `/auth` (`WelcomeAuthScreen`), protected against rapid double taps.
   - Executes `0` writes and `0` remote favorites fetches.
2. **Authenticated Fan Loading / Error States**:
   - Loading: centered `CircularProgressIndicator`.
   - Error (`errorMessage != null && items.isEmpty`): `Key('favorites_error_state')` + `Key('favorites_retry_button')`.
3. **Authenticated Fan Empty State (`competitions.isEmpty && teams.isEmpty && players.isEmpty`)**:
   - `Key('favorites_empty_state')` with 3 directory shortcuts:
     - `Key('favorites_explore_competitions_button')` -> `/competitions`
     - `Key('favorites_explore_teams_button')` -> `/teams`
     - `Key('favorites_explore_players_button')` -> `/players`
4. **Authenticated Fan Populated State**:
   - Displays three grouped sections when non-empty:
     - **Competencias** (`Key('favorites_competitions_header')`, card `Key('favorite_competition_card_${item.targetId}')`, remove `Key('favorite_remove_competition_${item.targetId}')`).
     - **Equipos** (`Key('favorites_teams_header')`, card `Key('favorite_team_card_${item.targetId}')`, crest `Key('favorite_team_crest_${item.targetId}')` rendered via `KickPulseTeamCrest`, tap -> `TeamDetailScreen(teamId: item.targetId)`, remove `Key('favorite_remove_team_${item.targetId}')`).
     - **Jugadores** (`Key('favorites_players_header')`, card `Key('favorite_player_card_${item.targetId}')`, avatar `Key('favorite_player_avatar_${item.targetId}')`, tap -> sanitized `PlayerDossierDetailScreen`, remove `Key('favorite_remove_player_${item.targetId}')`).

## 3. `FanFavoriteToggleButton` Contract
- **Authenticated non-guest `UserRole.fan`**:
  - Renders `Key('fan_favorite_toggle_${targetType.code}_$targetId')`, toggles favorite with single-flight `inFlightKeys` protection, updates UI/local immediately, syncs offline-first, shows `favoritesAddedFeedback` / `favoritesRemovedFeedback`.
- **Visitor / Unauthenticated (`user?.isGuestFan == true || (user == null && activeRole == UserRole.fan)`)**:
  - Renders `Key('fan_favorite_toggle_${targetType.code}_$targetId')` in border heart state.
  - On tap: clears current SnackBar and displays `favoritesGuestLoginPrompt` with `SnackBarAction(label: l10n.favoritesGuestLoginAction, onPressed: () => Navigator.of(context).pushNamed('/auth'))`, with `0` repository writes.
- **Non-Fan roles (`organizer`, `coach`, `referee`, `player`) or missing test ProviderScope overrides**:
  - Returns `const SizedBox.shrink()`.

## 4. Team Integration Screens Contract
- **`TeamsDirectoryScreen`**:
  - Each `team_item_${team.id}` card includes `FanFavoriteToggleButton(targetType: FanFavoriteTargetType.team, targetId: team.id, targetName: team.name, targetSubtitle: team.shortCode, targetAvatarUrl: team.crestUrl, compact: true)` before the trailing chevron without overflowing at `320×640` @ `1.3x`.
- **`TeamDetailScreen`**:
  - `AppBar.actions` places `FanFavoriteToggleButton(targetType: FanFavoriteTargetType.team, targetId: followTeamId, targetName: team.name, targetSubtitle: team.shortCode, targetAvatarUrl: team.crestUrl, compact: true)` cleanly alongside `team_detail_eligibility_badge`, respecting compact widths.
- **`FanProfileCompletionScreen`**:
  - Displays optional multi-select `FilterChip` list `Key('fan_suggestion_team_${team.id}')` under `l10n.fanProfileSuggestionsTeamsTitle` alongside Competitions and Players, pre-selecting `favState.teams`.

## 5. Spanish Localization Keys (`lib/l10n/app_es.arb`)
- `favoritesGuestTitle`: `"Guarda tus favoritos en un solo lugar"`
- `favoritesGuestSubtitle`: `"Crea una cuenta o inicia sesión para seguir competencias, equipos y jugadores y acceder a ellos al instante desde aquí."`
- `favoritesGuestAuthAction`: `"Crear cuenta o iniciar sesión"`
- `favoritesGuestLoginAction`: `"Iniciar sesión"`
- `favoritesTeamsSection`: `"Equipos seguidos"`
- `favoritesExploreTeamsAction`: `"Explorar equipos"`
- `fanProfileSuggestionsTeamsTitle`: `"Equipos destacados"`
- (Plus updated `favoritesEmptySubtitle` / `fanProfileSuggestionsSubtitle` mentioning competencias, equipos y jugadores cleanly.)
