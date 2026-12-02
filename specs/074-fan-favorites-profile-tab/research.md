# Research: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Feature Branch**: `074-fan-favorites-profile-tab`  
**Date**: 2026-12-01  
**Spec**: [`spec.md`](spec.md)

## R-001 — Dedicated `vifutboldev.fan_favorites` Table & Repository Alongside Legacy `fan_favorite_teams`

- **Decision**: Introduce a dedicated normalized table `vifutboldev.fan_favorites` (`id`, `user_account_id`, `target_type IN ('competition', 'player')`, `target_id text`, `target_name`, `target_subtitle`, `target_avatar_url`, `created_at`, `updated_at`, with `UNIQUE(user_account_id, target_type, target_id)`), domain entity `FanFavoriteItem` + `FanFavoriteTargetType`, and hybrid offline-first repository `HybridFanEntityFavoritesRepository` (`SyncOutboxEntityType.fanEntityFavorite`), while leaving the existing `vifutboldev.fan_favorite_teams` / `FanFavoritesRepository` pipeline untouched.
- **Rationale**: Preserves 100% compatibility and zero regression risk for existing team-follow alert subscriptions (`fan_favorite_teams` foreign keys to `tournaments` and `teams`, plus existing sync and alert tests), while cleanly modeling polymorphic competition and player favorites with `ON DELETE CASCADE` on `user_accounts(id)` and resilient snapshot metadata if a followed target is removed later.
- **Alternatives considered**: Refactoring `vifutboldev.fan_favorite_teams` into a polymorphic table (rejected: breaks existing `NOT NULL` FKs on `tournament_id`/`team_id`, existing PostgREST upserts, and existing unit/sync tests).

## R-002 — Strict Per-User & Fan-Role RLS + Cascade Account Deletion

- **Decision**: Gate `vifutboldev.fan_favorites` with 4 PostgreSQL RLS policies (`fan_favorites_select_owner_fan`, `fan_favorites_insert_owner_fan`, `fan_favorites_update_owner_fan`, `fan_favorites_delete_owner_fan` for `authenticated`) requiring `user_account_id = (SELECT vifutboldev.current_user_account_id()) AND (SELECT vifutboldev.current_user_has_role(ARRAY['fan'::text]))`. Declare `user_account_id uuid NOT NULL REFERENCES vifutboldev.user_accounts(id) ON DELETE CASCADE` so the existing `vifutboldev.delete_my_account()` RPC automatically removes all fan favorites and `fan_profiles` rows when an account is deleted.
- **Rationale**: Enforces FR-001, FR-003, and FR-009 at the database boundary even against direct API calls from non-fan sessions or other users, while preserving cascade deletion integrity without altering `delete_my_account()`.
- **Alternatives considered**: Relying exclusively on client-side role checks (rejected: leaves remote table writes unprotected).

## R-003 — Fan Profile Avatar Storage & Avatar-Only Completeness Rule (Clarified Q1)

- **Decision**: Add `photo_url text` to `vifutboldev.fan_profiles`, update `vifutboldev.complete_role_profile` RPC to persist `p_photo_url` into both `vifutboldev.user_accounts.photo_url` and `vifutboldev.fan_profiles.photo_url`, update `SupabaseAuthRepository.fetchRoleProfileDetails` to select `photo_url` from `fan_profiles`, reuse `DocumentStorageRepository.uploadPlayerAvatar` (`player-avatars` bucket gated by `auth.uid()` and already wiped by `delete_my_account()`), and update `UserAccount.isProfileCompleteForActiveRole` for `UserRole.fan` to return `_hasText(photoUrl) || _hasText(roleProfile?.photoUrl)` (per Clarified Q1: no `phone`, `city`, or `documentId` required; suggestions selection is optional). Update the corresponding Fan completeness test in `test/domain/entities/user_account_test.dart`.
- **Rationale**: Reuses the verified HU 22.3 / HU 25.2 / HU 29.4 avatar upload and cleanup pipeline while delivering low-friction onboarding matching HU 30.1 and Q1.
- **Alternatives considered**: Creating a separate `fan-avatars` Storage bucket (rejected: duplicates Storage RLS rules and requires modifying `delete_my_account()`).

## R-004 — Conditional 4-Tab Bottom Navigation in `AppShellScreen` (Clarified Q2)

- **Decision**: Add `AppShellSection.favorites` to `lib/domain/entities/app_shell_section.dart`. In `lib/presentation/shell/app_shell_screen.dart`, compute `isAuthenticatedFan = user != null && !user.isGuestFan && user.activeRole == UserRole.fan`. When `true`, render 4 destinations in the exact clarified order `[Partidos, Favoritos, Noticias, Perfil]` (`IndexedStack` children `[MatchdayTabView(), FavoritesTabView(), NewsTabView(), ProfileTabView()]`). When `false` (Guest Fan, unauthenticated, or `organizer`/`coach`/`referee`/`player`), render the existing 3 destinations `[Partidos, Noticias, Perfil]` and map `AppShellSection.favorites` safely to visual index `0`.
- **Rationale**: Fulfills FR-001, FR-002, FR-003, and Clarified Q2 cleanly while preserving full backward compatibility for existing `AppShellScreen` widget tests without an authenticated Fan session.
- **Alternatives considered**: Keeping 4 tabs always visible and showing a locked screen on Favoritos (rejected: violates FR-003 requiring total hiding of the Favoritos tab for Guest Fans and non-Fan roles).

## R-005 — Dedicated `FanProfileCompletionScreen` & Reusable `FanFavoriteToggleButton`

- **Decision**: Create `/profile/fan-profile` (`FanProfileCompletionScreen`) launched from `ProfileTabView` (`Completar mi perfil` button for incomplete Fans and a dedicated `profile_fan_profile_tile` so Fans can edit avatar/suggestions anytime), offering circular avatar capture/pick (camera/gallery, JPG/PNG/WebP up to 5 MB, offline upload guard, denied permission error message), optional multi-select suggested Competitions (`tournamentsControllerProvider`) & Players (`playersDirectoryControllerProvider`), single-flight save (`"Guardar perfil"`), and `PopScope` unsaved-changes guard. Create reusable `FanFavoriteToggleButton` embedded on `CompetitionsDirectoryScreen`, `CompetitionDetailScreen`, `PlayersDirectoryScreen`, and `PlayerDossierDetailScreen`: interactive follow/unfollow toggle for authenticated Fan, sign-in invitation prompt (0 persisted writes) for Guest Fan, and `SizedBox.shrink()` for `organizer`, `coach`, `referee`, and `player`.
- **Rationale**: Centralizes favorite toggle behavior, offline outbox queuing, single-flight protection, and role gating in one reusable widget backed by `fanEntityFavoritesControllerProvider`, preventing duplicated logic and stale state across screens.
- **Alternatives considered**: Reusing `CompleteProfileDialog` modal for Fan (rejected: a modal dialog is too cramped at `320×640` @ `1.3x` for a circular avatar preview plus multi-select suggested competitions and players lists).

## R-006 — Public Fan Player Dossier Privacy & Responsive Layout (`320×640` @ `1.3x`)

- **Decision**: Tapping a followed player in `FavoritesTabView` navigates to `/players/dossier` with a `PlayerDossier` hydrated from `PlayersDirectoryController` when available or constructed safely from the cached `FanFavoriteItem` snapshot offline, where `PlayerDossierDetailScreen` applies `dossier.sanitizedForRole(observerRole)` (HU 28.2), guaranteeing `0` sensitive identity or document fields are ever exposed to a Fan. Verify `AppShellScreen` (4 tabs), `FavoritesTabView` (empty and populated), and `FanProfileCompletionScreen` under `320×640` and `TextScaler.linear(1.3)`.
- **Rationale**: Guarantees FR-011, FR-012, SC-004, and SC-005 with zero privacy leakage or layout overflows.
- **Alternatives considered**: Opening a separate custom player summary sheet inside `FavoritesTabView` (rejected: duplicates UI and risks bypassing `PlayerDossierVisibilityPolicy`).
