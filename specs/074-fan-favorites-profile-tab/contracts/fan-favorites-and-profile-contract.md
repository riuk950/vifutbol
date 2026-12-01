# Interface Contracts: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Feature Branch**: `074-fan-favorites-profile-tab`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## 1. Domain & Application Contracts

### 1.1 `FanEntityFavoritesRepository` (`lib/domain/repositories/fan_entity_favorites_repository.dart`)
- `Future<List<FanFavoriteItem>> loadFavorites(String userId)`
- `Stream<List<FanFavoriteItem>> watchFavorites(String userId)`
- `Future<void> addFavorite(FanFavoriteItem item)` (idempotent by `(userId, targetType, targetId)`)
- `Future<void> addFavoritesBatch(List<FanFavoriteItem> items)` (idempotent batch add for profile suggestions)
- `Future<void> removeFavorite({required String userId, required FanFavoriteTargetType targetType, required String targetId})`

### 1.2 `ManageFanFavoritesUseCase` (`lib/application/use_cases/manage_fan_favorites_use_case.dart`)
- **Role & Session Gate (`_assertAuthenticatedFan`)**:
  - **Allowed**: `user != null && !user.isGuestFan && user.activeRole == UserRole.fan`. No `documentId`, `phone`, `city`, or `isProfileCompleteForActiveRole` prerequisite.
  - **Rejected**:
    - `user == null || user.isGuestFan` -> throws `FanFavoritesValidationFailure` (`'Inicia sesión como Aficionado para guardar tus competencias y jugadores favoritos.'`) with `0` repository writes.
    - `user.activeRole != UserRole.fan` (`organizer`, `coach`, `referee`, `player`) -> throws `FanFavoritesValidationFailure` (`'Los favoritos están disponibles exclusivamente para el rol Aficionado.'`) with `0` repository writes.
- **Operations**:
  - `loadFavorites(UserAccount? user)` -> returns `[]` for non-fan/guest without failing UI, or loads owner favorites for authenticated Fan.
  - `toggleFavorite({required UserAccount? user, required FanFavoriteTargetType targetType, required String targetId, required String targetName, String? targetSubtitle, String? targetAvatarUrl})` -> returns `bool` (`true` if now followed, `false` if removed). Prevents duplicate entries.
  - `addSuggestedFavorites({required UserAccount? user, required List<FanFavoriteItem> items})` -> deduplicates and persists all selected suggestions.
  - `removeFavorite({required UserAccount? user, required FanFavoriteTargetType targetType, required String targetId})` -> idempotent removal.

### 1.3 `FanEntityFavoritesController` (`lib/application/controllers/fan_entity_favorites_controller.dart`)
- Watches active `UserAccount` and subscribes to `watchFavorites(user.id)` exclusively when authenticated Fan; clears state immediately when logged out, switched to guest, or non-fan.
- Guards concurrent taps with `inFlightKeys` (`'${targetType.code}:$targetId'`).
- Exposes `bool isFavorite(FanFavoriteTargetType type, String targetId)` and `Future<bool?> toggleFavorite(...)`.

---

## 2. Navigation & Presentation Contracts

### 2.1 `AppShellScreen` Bottom Navigation (`lib/presentation/shell/app_shell_screen.dart`)
- Computes `isAuthenticatedFan = user != null && !user.isGuestFan && user.activeRole == UserRole.fan`.
- **When `isAuthenticatedFan == true`** (4 destinations in exact Clarified Q2 order):
  1. `0` → `AppShellSection.matches` (`l10n.tabMatchday` = `"Partidos"`)
  2. `1` → `AppShellSection.favorites` (`l10n.tabFavorites` = `"Favoritos"`)
  3. `2` → `AppShellSection.news` (`l10n.tabNews` = `"Noticias"`)
  4. `3` → `AppShellSection.profile` (`l10n.tabProfile` = `"Perfil"`)
- **When `isAuthenticatedFan == false`** (Guest Fan, unauthenticated, or `organizer`, `coach`, `referee`, `player`):
  - Renders exactly 3 destinations (`[Partidos, Noticias, Perfil]`), completely hiding `"Favoritos"` (`NavigationDestination` count `== 3`).
  - If `shellState.activeSection == AppShellSection.favorites`, safely resolves `visualIndex = 0` (`Partidos`).
- **Accessibility & Compactness**: Renders without `RenderFlex` overflow at `320×640` and `TextScaler.linear(1.3)`.

### 2.2 `FavoritesTabView` (`lib/presentation/favorites/favorites_tab_view.dart`)
- **Empty State (`items.isEmpty`)**:
  - Displays Spanish message inviting the Fan to follow competitions and players + two shortcut buttons (`Key('favorites_explore_competitions_button')` → `/competitions`, `Key('favorites_explore_players_button')` → `/players`).
- **Populated State**:
  - **Competencias** section (if `competitions.isNotEmpty`): each card displays name, format/status (`targetSubtitle`), taps to navigate to `CompetitionDetailScreen(tournamentId: item.targetId)`, and unfollow button (`Key('favorite_remove_competition_${item.targetId}')`).
  - **Jugadores** section (if `players.isNotEmpty`): each card displays circular avatar (`NetworkImage` / local fallback / initial badge), name, position (`targetSubtitle`), taps to navigate to `PlayerDossierDetailScreen(initialDossier: ...)` sanitized for `UserRole.fan` (0 sensitive fields exposed), and unfollow button (`Key('favorite_remove_player_${item.targetId}')`).
  - Uses `ScrollView` / `ListView` with bounded rows so `320×640` @ `1.3x` renders with `0` overflows.

### 2.3 `FanProfileCompletionScreen` (`lib/presentation/shell/tabs/fan_profile_completion_screen.dart`, route `/profile/fan-profile`)
- **Entry from `ProfileTabView`**:
  - `"Completar mi perfil"` (`profile_complete_action_button`) navigates to `/profile/fan-profile` when `activeRole == UserRole.fan && !isGuest`.
  - Dedicated tile `Key('profile_fan_profile_tile')` in `ProfileTabView` allows authenticated Fans to view/update their avatar and suggested favorites anytime.
- **Form Behavior**:
  - Circular avatar section (`Key('fan_profile_avatar_picker')`) supporting Camera & Gallery via `image_picker` (or custom injected callback for tests), validating JPG/PNG/WebP `<= 5 MB` and handling denied permissions gracefully in Spanish.
  - Multi-select **Competencias sugeridas** and **Jugadores sugeridos** checkboxes (selection optional `>= 0`, gracefully displaying Spanish info banner if lists are empty).
  - Pre-selects already-followed items when opened for editing.
  - Connectivity check before uploading a newly picked local avatar: throws clear Spanish offline error while preserving selected image path and suggestion checkboxes.
  - Single-flight `"Guardar perfil"` button (`Key('fan_profile_save_button')`) saves avatar via `uploadPlayerAvatar` + `updateRoleProfile` (updating `UserAccount.photoUrl` and `roleProfile.photoUrl`, marking `isProfileCompleteForActiveRole == true`) and persists selected favorites via `ManageFanFavoritesUseCase`.
  - `PopScope` warns via Spanish confirmation dialog if user presses back with unsaved edits.

### 2.4 `FanFavoriteToggleButton` (`lib/presentation/favorites/widgets/fan_favorite_toggle_button.dart`)
- Embedded in `CompetitionsDirectoryScreen`, `CompetitionDetailScreen`, `PlayersDirectoryScreen`, and `PlayerDossierDetailScreen`.
- **Non-Fan (`organizer`, `coach`, `referee`, `player`)**: returns `const SizedBox.shrink()` (zero visual footprint).
- **Authenticated Fan (`activeRole == UserRole.fan && !isGuest`)**: renders accessible Spanish toggle icon/button (`Icons.favorite` / `Icons.favorite_border`, semantic tooltip `"Seguir"` / `"Dejar de seguir"`), immediately reflecting followed state and preventing double taps during in-flight operation.
- **Guest Fan (`isGuest == true`)**: hidden or shows non-persisting prompt inviting sign-in (`"Inicia sesión como Aficionado para guardar favoritos"`) with `0` repository calls.

---

## 3. Database & Storage Contract (`vifutboldev`)

- Migration `supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql`:
  - `vifutboldev.fan_profiles.photo_url` (`text`).
  - `vifutboldev.fan_favorites` with `UNIQUE (user_account_id, target_type, target_id)` and `ON DELETE CASCADE` to `vifutboldev.user_accounts(id)`.
  - 4 owner+role RLS policies (`fan_favorites_{select,insert,update,delete}_owner_fan`) checking both `user_account_id = current_user_account_id()` and `current_user_has_role(ARRAY['fan'])`.
  - `vifutboldev.complete_role_profile(...)` updated to persist `p_photo_url` into `fan_profiles.photo_url` and `user_accounts.photo_url`.
  - `NOTIFY pgrst, 'reload schema';`.
