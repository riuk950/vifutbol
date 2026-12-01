# Data Model: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Feature Branch**: `074-fan-favorites-profile-tab`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## 1. Domain Entities (`lib/domain/entities/`)

### 1.1 `FanFavoriteTargetType` & `FanFavoriteItem` (`fan_favorite_item.dart`)
- **Enum `FanFavoriteTargetType`**:
  - `competition` (wire code `'competition'`)
  - `player` (wire code `'player'`)
- **Entity `FanFavoriteItem`**:
  - `id` (`String`): Deterministic UUID per user/type/target (`favEntity|$userId|$type|$targetId`) for idempotent upserts.
  - `userId` (`String`, required, non-empty): Owning `UserAccount.id`.
  - `targetType` (`FanFavoriteTargetType`, required): `'competition'` or `'player'`.
  - `targetId` (`String`, required, non-empty): Tournament ID or Player ID.
  - `targetName` (`String`, required, non-empty): Display title (tournament name or player full name).
  - `targetSubtitle` (`String?`): Format/status summary for competitions, or primary position / team label for players.
  - `targetAvatarUrl` (`String?`): Circular avatar photo URL for followed players (fallback to initials/icon when `null` or empty).
  - `createdAt` (`DateTime`): Local timestamp when followed.
  - `updatedAt` (`DateTime`): Last update timestamp.
- **Identity & Uniqueness Rule**:
  - Canonical composite key: `'${targetType.code}:$targetId'` per `userId` (`UNIQUE(user_account_id, target_type, target_id)` remotely and deduplicated map/list locally).

### 1.2 `AppShellSection` (`app_shell_section.dart`)
- Updated enum values: `matches`, `explore`, `news`, `profile`, `favorites` (appending `favorites` at the end preserves legacy indices `0..3` for `AppShellController.setSectionByIndex`, while `AppShellScreen` renders the clarified visual order `[Partidos, Favoritos, Noticias, Perfil]`).
- Compatibility aliases (`matchday`, `standings`, `venues`) preserved untouched.

### 1.3 `UserAccount.isProfileCompleteForActiveRole` (`user_account.dart`)
- Updated rule for `UserRole.fan` (per Clarified Q1):
  - When `isGuestFan == true`: returns `true` (unchanged).
  - When `activeRole == UserRole.fan && !isGuestFan`: returns `_hasText(photoUrl) || _hasText(roleProfile?.photoUrl)`.
  - `phone`, `city`, `documentId`, and suggested favorites selection are **not** required for Fan completeness.
- `UserRole.player`, `UserRole.referee`, `UserRole.coach`, `UserRole.organizer` completeness rules remain 100% unchanged.

### 1.4 `SyncOutboxEntityType` (`sync_status.dart`)
- Add `fanEntityFavorite` enum value alongside existing `fanFavorite` (`fan_favorite_teams`) so outbox synchronization handles `vifutboldev.fan_favorites` without disturbing `fan_favorite_teams`.

---

## 2. PostgreSQL / Supabase Schema (`vifutboldev`)

Migration file: `supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql` (additive & idempotent, schema `vifutboldev` only).

### 2.1 `vifutboldev.fan_profiles` Extension
- `ALTER TABLE IF EXISTS vifutboldev.fan_profiles ADD COLUMN IF NOT EXISTS photo_url text;`
- `vifutboldev.complete_role_profile(...)` RPC updated so when `p_active_role = 'fan'`, `p_photo_url` is written to both `vifutboldev.user_accounts.photo_url` and `vifutboldev.fan_profiles.photo_url` using `COALESCE(NULLIF(trim(...), ''), ...)` pattern matching `organizer_profiles` (HU 29.4).

### 2.2 New Table: `vifutboldev.fan_favorites`

| Column | Type | Constraints | Notes |
| --- | --- | --- | --- |
| `id` | `uuid` | `PRIMARY KEY DEFAULT gen_random_uuid()` | Deterministic client UUID on upsert |
| `user_account_id` | `uuid` | `NOT NULL REFERENCES vifutboldev.user_accounts(id) ON DELETE CASCADE` | Cascades on `delete_my_account()` |
| `target_type` | `text` | `NOT NULL CHECK (target_type IN ('competition', 'player'))` | Polymorphic category |
| `target_id` | `text` | `NOT NULL CHECK (char_length(trim(target_id)) > 0)` | Supports UUID and catalog seed IDs cleanly |
| `target_name` | `text` | `NOT NULL CHECK (char_length(trim(target_name)) > 0)` | Cached display title |
| `target_subtitle` | `text` | `NULL` | Cached status/format or player position |
| `target_avatar_url` | `text` | `NULL` | Cached player avatar URL |
| `created_at` | `timestamptz` | `NOT NULL DEFAULT timezone('utc', now())` | UTC creation timestamp |
| `updated_at` | `timestamptz` | `NOT NULL DEFAULT timezone('utc', now())` | Maintained by `set_updated_at()` trigger |

- **Unique Constraint**: `CONSTRAINT uq_fan_favorites_user_target UNIQUE (user_account_id, target_type, target_id)`
- **Index**: `idx_fan_favorites_user_type_created ON vifutboldev.fan_favorites (user_account_id, target_type, created_at DESC)`
- **Grants**: `REVOKE ALL FROM PUBLIC, anon; GRANT ALL TO service_role; GRANT SELECT, INSERT, UPDATE, DELETE TO authenticated;`
- **RLS Policies (`ENABLE ROW LEVEL SECURITY`)**:
  - `fan_favorites_select_owner_fan`: `FOR SELECT TO authenticated USING (user_account_id = (SELECT vifutboldev.current_user_account_id()) AND (SELECT vifutboldev.current_user_has_role(ARRAY['fan'::text])))`
  - `fan_favorites_insert_owner_fan`: `FOR INSERT TO authenticated WITH CHECK (user_account_id = (SELECT vifutboldev.current_user_account_id()) AND (SELECT vifutboldev.current_user_has_role(ARRAY['fan'::text])))`
  - `fan_favorites_update_owner_fan`: `FOR UPDATE TO authenticated USING (...) WITH CHECK (...)` (same predicate)
  - `fan_favorites_delete_owner_fan`: `FOR DELETE TO authenticated USING (...)` (same predicate)

### 2.3 Storage & Cascade Deletion
- **Avatar Storage**: Reuses `player-avatars` bucket (`<auth_uid>/player_avatar_<timestamp>.<ext>` via `DocumentStorageRepository.uploadPlayerAvatar`, already RLS-restricted to `auth.uid()` owner and supporting JPG/PNG/WebP <= 5 MB).
- **Cascade Deletion**: `vifutboldev.delete_my_account()` deletes the row in `vifutboldev.user_accounts` (which cascades `fan_profiles` and `fan_favorites`) and deletes all `storage.objects` in `player-avatars` owned by `auth.uid()`.

---

## 3. Offline-First Cache & State Lifecycle

### 3.1 Local Persistence & Sync Queue
- Local key: `'fan_entity_favorites_$userId'` storing JSON list of `FanFavoriteItem`.
- Read flow (`loadFavorites(userId)`): fetches remote `fan_favorites` via `support.executeRead(...)`, updates Hive cache, falls back seamlessly to local cache when offline or unauthenticated remotely.
- Mutation flow (`addFavorite` / `removeFavorite` / `addFavoritesBatch`):
  1. Immediately updates local Hive cache idempotently (deduplicated by `(targetType, targetId)`).
  2. Executes remote upsert/delete via `support.executeWrite(...)`, enqueueing `SyncOutboxItem` (`entityType: SyncOutboxEntityType.fanEntityFavorite`) on transient/offline failure for FIFO replay on connectivity recovery.

### 3.2 UI State Models
- **`FanEntityFavoritesState`**:
  - `items` (`List<FanFavoriteItem>`), computed `competitions` & `players` getters.
  - `isLoading`, `errorMessage`, `inFlightKeys` (`Set<String>` preventing duplicate concurrent taps per `'${type.code}:$targetId'`).
- **`FanProfileCompletionScreen` State**:
  - `_selectedPhotoPath` / `_existingPhotoUrl`, `_selectedCompetitions` / `_selectedPlayers` sets, `_isDirty`, `_isSubmitting` (single-flight save lock).
  - Pre-check connectivity before `uploadPlayerAvatar` if a new local photo was picked; retains selected photo & suggested items on offline or validation error so user can retry without re-entering.
