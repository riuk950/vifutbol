# Data Model: Tab Favoritos para Visitantes y Seguimiento de Equipos

**Feature Branch**: `075-guest-favorites-team-following` | **Date**: 2026-12-01

## 1. Database Schema Changes (`vifutboldev`)

### Migration File
`supabase/migrations/202612010003_fan_favorites_teams_support.sql`

- **Table Modified**: `vifutboldev.fan_favorites`
  - Existing constraint (`fan_favorites_target_type_check`) updated from:
    `CHECK (target_type IN ('competition', 'player'))`
  - To:
    `CHECK (target_type IN ('competition', 'team', 'player'))`
  - Preserved columns: `id uuid PRIMARY KEY`, `user_account_id uuid NOT NULL REFERENCES vifutboldev.user_accounts(id) ON DELETE CASCADE`, `target_type text NOT NULL`, `target_id text NOT NULL`, `target_name text NOT NULL`, `target_subtitle text`, `target_avatar_url text`, `created_at timestamptz`, `updated_at timestamptz`.
  - Preserved unique constraint: `uq_fan_favorites_user_target UNIQUE (user_account_id, target_type, target_id)`.
  - Preserved RLS policies (`fan_favorites_select_owner_fan`, `fan_favorites_insert_owner_fan`, `fan_favorites_update_owner_fan`, `fan_favorites_delete_owner_fan`): strict owner + `UserRole.fan` isolation (`user_account_id = current_user_account_id()` and `current_user_has_role(ARRAY['fan'::text])`).

- **Idempotent Legacy Migration Backfill**:
  - Source: `vifutboldev.fan_favorite_teams` joined with `vifutboldev.user_accounts` (`ON ua.id = fft.user_id`) and left-joined with `vifutboldev.teams` (`ON t.id = fft.team_id`).
  - Inserts deduplicated (`DISTINCT ON (fft.user_id, fft.team_id)`) rows with `target_type = 'team'`, `target_id = fft.team_id::text`, `target_name = fft.team_name`, `target_subtitle = NULLIF(trim(t.short_code), '')`, `target_avatar_url = NULLIF(trim(t.crest_url), '')` using `ON CONFLICT (user_account_id, target_type, target_id) DO NOTHING`.
  - Ends with `NOTIFY pgrst, 'reload schema'`.
  - Legacy `vifutboldev.fan_favorite_teams` remains untouched to avoid breaking match-alert subscriptions (`FanAlertsRepository`).

## 2. Domain Entities (`lib/domain/entities/`)

### `FanFavoriteTargetType` (`fan_favorite_item.dart`)
```dart
enum FanFavoriteTargetType {
  competition,
  team,
  player;
}
```
- `code`: `'competition' | 'team' | 'player'`.
- `fromCode(String? raw)`: parses `'team'` -> `FanFavoriteTargetType.team`, `'player'` -> `FanFavoriteTargetType.player`, fallback `competition`.

### `FanFavoriteItem` Projection for Teams
- `userId`: authenticated Fan account UUID.
- `targetType`: `FanFavoriteTargetType.team`.
- `targetId`: canonical club/team ID (works for both autonomous clubs and competition-enrolled teams; no mandatory `tournamentId`).
- `targetName`: team display name.
- `targetSubtitle`: optional concise metadata (e.g., short code `'ATL'` or `'ATL · Categoría Única'`).
- `targetAvatarUrl`: optional remote/local circular crest photo URL (`team.crestUrl`).
- `compositeKey`: `'team:$targetId'`.

### `FanEntityFavoritesState` (`fan_entity_favorites_controller.dart`)
Adds typed getter alongside `competitions` and `players`:
- `List<FanFavoriteItem> get teams => items.where((i) => i.targetType == FanFavoriteTargetType.team).toList();`

## 3. Session & Visibility State Transitions

```text
[Session: null OR isGuestFan == true]
  ├── NavigationBar: 4 tabs [Partidos, Favoritos, Noticias, Perfil]
  ├── Favoritos Tab -> FavoritesGuestIncentiveView (CTA: /auth)
  ├── Toggle Button -> SnackBar invitation + "Iniciar sesión" (/auth), 0 writes
  └── Sign in / Register completed:
        ├── Active role == fan -> FavoritesTabView reveals empty/populated list (migrated teams included)
        └── Active role in {organizer, coach, referee, player} -> NavigationBar shrinks to 3 tabs, fallback index 0 (Partidos)
```

## 4. Validation Rules
- **Role Gate (`ManageFanFavoritesUseCase`)**: Read/watch/mutate of persisted favorites continues rejecting `user == null`, `user.isGuestFan == true`, and all non-fan roles (`organizer`, `coach`, `referee`, `player`) with `FanFavoritesFailure` and `0` writes.
- **Uniqueness & Idempotency**: Composite key `'${targetType.code}:$targetId'` deduplicates rapid taps, batch profile suggestions, outbox replays, and legacy team migrations (`LocalFanEntityFavoritesRepository` reads `'vifutbol.fan_favorites.v1'` filtered by `userId` and records one-time marker `'vifutbol.fan_entity_favorites.legacy_teams_migrated.v1.$userId'`; Supabase uses `uq_fan_favorites_user_target`).
- **Disposed Async Guard**: `PlayersDirectoryController` and `TeamsDirectoryController` enforce `if (!mounted) return;` around async awaits so exiting views or `.autoDispose` teardown never throws `StateError`.
