---
description: "Task list for HU 30.1: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)"
---

# Tasks: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Input**: Design documents from `/specs/074-fan-favorites-profile-tab/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/fan-favorites-and-profile-contract.md`, `quickstart.md`

**Tests**: Explicit test tasks are included across domain, application, infrastructure, presentation, and compact responsive layout (`320×640` @ `1.3x`) per `spec.md`, `plan.md`, and `quickstart.md`.

**Organization**: Tasks are grouped by user story (`US1`, `US2`, `US3`) to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Centralize all Spanish user-facing strings before building UI screens and tests.

- [X] T001 Add all Spanish UI localization keys (`tabFavorites`, `FavoritesTabView` headings/empty state/buttons/SnackBars, `FanProfileCompletionScreen` avatar/suggestions/offline/permission/unsaved-changes strings, and `FanFavoriteToggleButton` follow/unfollow/guest-login strings) in `lib/l10n/app_es.arb` and run `flutter gen-l10n` to regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Database schema, RLS policies, domain entities, completeness rule, offline-first repositories, and application controller/providers that MUST be complete before any user story UI work begins.

**⚠️ CRITICAL**: No user story phase can complete until the database migration, repositories, use case, and controller are ready.

- [X] T002 [P] Create idempotent SQL migration `supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql` targeting schema `vifutboldev`: add `photo_url text` to `vifutboldev.fan_profiles`, update `vifutboldev.complete_role_profile(...)` RPC to persist `p_photo_url` into `user_accounts.photo_url` and `fan_profiles.photo_url` when `p_active_role = 'fan'`, create `vifutboldev.fan_favorites` (`id uuid PRIMARY KEY DEFAULT gen_random_uuid()`, `user_account_id uuid NOT NULL REFERENCES vifutboldev.user_accounts(id) ON DELETE CASCADE`, `target_type text NOT NULL CHECK (target_type IN ('competition', 'player'))`, `target_id text NOT NULL CHECK (char_length(trim(target_id)) > 0)`, `target_name text NOT NULL CHECK (char_length(trim(target_name)) > 0)`, `target_subtitle text`, `target_avatar_url text`, `created_at`, `updated_at`, `CONSTRAINT uq_fan_favorites_user_target UNIQUE (user_account_id, target_type, target_id)`), add index `idx_fan_favorites_user_type_created` and `set_updated_at` trigger, enable RLS with 4 `fan_favorites_{select,insert,update,delete}_owner_fan` policies requiring `user_account_id = (SELECT vifutboldev.current_user_account_id()) AND (SELECT vifutboldev.current_user_has_role(ARRAY['fan'::text]))`, leave `vifutboldev.fan_favorite_teams` untouched, and end with `NOTIFY pgrst, 'reload schema'`
- [X] T003 [P] Create `FanFavoriteTargetType` (`competition`, `player`) and immutable `FanFavoriteItem` (composite uniqueness key `'${targetType.code}:$targetId'`, `toJson`/`fromJson`, `copyWith`) in `lib/domain/entities/fan_favorite_item.dart` and repository contract `FanEntityFavoritesRepository` (`loadFavorites`, `watchFavorites`, `addFavorite`, `addFavoritesBatch`, `removeFavorite`) in `lib/domain/repositories/fan_entity_favorites_repository.dart`
- [X] T004 [P] Append `favorites` at the end of `enum AppShellSection { matches, explore, news, profile, favorites }` in `lib/domain/entities/app_shell_section.dart` (preserving legacy indices `0..3`), add `fanEntityFavorite` to `SyncOutboxEntityType` in `lib/domain/entities/sync_status.dart`, and update exhaustive switches in `lib/infrastructure/sync/supabase_cloud_sync_service.dart` (`dependencyPriority => 5`) and `lib/presentation/sync/sync_status_bottom_sheet.dart` (`_entityLabel => l10n.syncEntityFavorite`)
- [X] T005 [P] Update `UserAccount.isProfileCompleteForActiveRole` for `UserRole.fan` in `lib/domain/entities/user_account.dart` to return `_hasText(photoUrl) || _hasText(roleProfile?.photoUrl)` (avatar-only completeness per Q1, without phone/city/documentId) and update `fetchRoleProfileDetails` in `lib/infrastructure/auth/supabase_auth_repository.dart` to select and coalesce `fan?['photo_url']` from `vifutboldev.fan_profiles`
- [X] T006 Implement `LocalFanEntityFavoritesRepository` (Hive key `'fan_entity_favorites_$userId'`, idempotent deduplication by `(targetType, targetId)`, broadcast stream) in `lib/infrastructure/repositories/local_fan_entity_favorites_repository.dart` and `HybridFanEntityFavoritesRepository` + `PostgrestFanEntityFavoritesRemoteDataSource` targeting `vifutboldev.fan_favorites` with `SyncOutboxEntityType.fanEntityFavorite` in `lib/infrastructure/repositories/hybrid_fan_entity_favorites_repository.dart`
- [X] T007 Implement `ManageFanFavoritesUseCase` (strictly requiring `user != null && !user.isGuestFan && user.activeRole == UserRole.fan`, rejecting guest/non-fan with Spanish error and `0` writes) in `lib/application/use_cases/manage_fan_favorites_use_case.dart`, `FanEntityFavoritesController` (per-item `inFlightKeys` single-flight guard, reactive stream sync, optimistic update + rollback, reset on logout/non-fan) in `lib/application/controllers/fan_entity_favorites_controller.dart`, Riverpod providers in `lib/application/providers/fan_entity_favorites_providers.dart`, and register `fanEntityFavorite` sync bootstrap in `lib/application/providers/sync_bootstrap_provider.dart`
- [X] T008 Apply `supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql` to DEV Supabase (`supabase-db`, schema `vifutboldev`) and verify `fan_profiles.photo_url`, `fan_favorites` table/constraints/`ON DELETE CASCADE` FK, 4 `fan_favorites_*_owner_fan` RLS policies, and updated `complete_role_profile` RPC

**Checkpoint**: Foundation ready — user story slices (`US1`, `US2`, `US3`) can now proceed cleanly.

---

## Phase 3: User Story 1 - Acceso exclusivo y gestión en la pestaña "Favoritos" del menú inferior (Priority: P1) 🎯 MVP

**Goal**: Mostrar la pestaña **"Favoritos"** en segunda posición (`Partidos · Favoritos · Noticias · Perfil`) únicamente al `Aficionado` autenticado (`!isGuestFan`), ocultar el destino para visitantes y los otros cuatro roles, y entregar `FavoritesTabView` con estado vacío, agrupación por Competencias y Jugadores (con avatar circular), navegación segura al detalle/ficha y acción de dejar de seguir.

**Independent Test**: Iniciar sesión como `UserRole.fan` autenticado y comprobar las 4 pestañas en orden `Partidos · Favoritos · Noticias · Perfil`; verificar estado vacío con accesos directos a `/competitions` y `/players`, estado poblado con Competencias y Jugadores (avatar circular, navegación al detalle y a ficha sanitizada sin datos sensibles, acción dejar de seguir) y verificar que Aficionado Visitante y los roles Organizador, Entrenador, Árbitro y Jugador ven únicamente 3 pestañas, todo sin desbordamientos a `320×640` con `130%` de escala de fuente.

### Implementation & Verification for User Story 1

- [X] T009 [US1] Create `FavoritesTabView` in `lib/presentation/favorites/favorites_tab_view.dart` with loading/error-with-retry/empty state (shortcuts `Key('favorites_explore_competitions_button')` -> `/competitions` and `Key('favorites_explore_players_button')` -> `/players`), grouped Competencias section (name, format/status subtitle, tap -> `CompetitionDetailScreen`, unfollow `Key('favorite_remove_competition_${item.targetId}')`), and Jugadores section (circular `KickPulsePlayerAvatar`, name, position subtitle, tap -> `/players/dossier` sanitized for `UserRole.fan` privacy, unfollow `Key('favorite_remove_player_${item.targetId}')`), responsive at `320x640` @ `1.3x`
- [X] T010 [US1] Update `lib/presentation/shell/app_shell_screen.dart` to render 4 bottom navigation destinations in exact order `[Partidos, Favoritos, Noticias, Perfil]` with `FavoritesTabView` ONLY when `user != null && !user.isGuestFan && user.activeRole == UserRole.fan`, keeping 3 destinations `[Partidos, Noticias, Perfil]` with safe fallback index `0` for Guest Fan and all other 4 roles, and register `/favorites` route alias in `lib/presentation/navigation/app_router.dart`
- [X] T011 [P] [US1] Update `test/application/app_shell_controller_test.dart` (out-of-bounds index `5` and `AppShellSection.favorites`) and `test/presentation/app_shell_widget_test.dart` to preserve existing 3-tab checks and verify authenticated `UserRole.fan` renders 4 tabs in exact order `Partidos · Favoritos · Noticias · Perfil` while Guest Fan and authenticated `organizer`/`coach`/`referee`/`player` render 3 tabs without `Favoritos`, with `0` `RenderFlex` overflows at `320x640` and `TextScaler.linear(1.3)`
- [X] T012 [P] [US1] Create widget tests in `test/presentation/favorites/favorites_tab_view_test.dart` verifying empty state shortcuts, grouped Competencias and Jugadores sections with circular avatar fallback, unfollow action, navigation to `CompetitionDetailScreen` and sanitized `PlayerDossierDetailScreen` (`0` sensitive ID/contact fields exposed), and `0` `RenderFlex` overflows at `320x640` with `TextScaler.linear(1.3)`

**Checkpoint**: User Story 1 (`MVP`) is independently functional and verified.

---

## Phase 4: User Story 2 - Completar perfil del Aficionado con foto de avatar y sugerencias de seguimiento (Priority: P1)

**Goal**: Permitir al Aficionado autenticado completar o actualizar su perfil desde `ProfileTabView` capturando/seleccionando su foto de avatar (único requisito para `"Perfil completo"`, validando JPG/PNG/WebP <= 5 MB) y seleccionando opcionalmente competencias y jugadores sugeridos que se guardan de inmediato en `"Favoritos"`.

**Independent Test**: Abrir `/profile/fan-profile` desde `ProfileTabView` (`Completar mi perfil` o tile del perfil Aficionado), capturar/elegir una foto de avatar válida y seleccionar competencias/jugadores sugeridos (o guardar únicamente con avatar cuando no haya sugerencias o ninguna marcada), confirmar guardado single-flight, estado `"Perfil completo"` con avatar circular en `ProfileTabView`, alerta offline al subir foto sin red, diálogo de confirmación al salir con cambios sin guardar y `0` desbordamientos en `320×640` a `130%`.

### Implementation & Verification for User Story 2

- [X] T013 [US2] Create `FanProfileCompletionScreen` in `lib/presentation/shell/tabs/fan_profile_completion_screen.dart` and register route `/profile/fan-profile` in `lib/presentation/navigation/app_router.dart` with circular avatar capture/pick (camera/gallery, JPG/PNG/WebP <= 5 MB via `DocumentStorageRepository.uploadPlayerAvatar`, denied permission Spanish handling, offline upload guard preserving form state), optional multi-select suggested Competitions (`tournamentsControllerProvider`) & Players (`playersDirectoryControllerProvider`) pre-selecting existing favorites with empty-catalog message, single-flight `"Guardar perfil"` button updating `authController.updateRoleProfile(...)` + `fanEntityFavoritesControllerProvider`, and `PopScope` unsaved-changes confirmation dialog
- [X] T014 [US2] Update `lib/presentation/shell/tabs/profile_tab_view.dart` so authenticated `UserRole.fan` routes `"Completar mi perfil"` (`profile_complete_action_button`) and a dedicated `Key('profile_fan_profile_tile')` to `/profile/fan-profile`, displaying the uploaded circular avatar and `"Perfil completo"` badge
- [X] T015 [P] [US2] Update `UserRole.fan` completeness unit test (avatar-only rule per Q1) in `test/domain/entities/user_account_test.dart` and create unit tests for `FanFavoriteItem` serialization and composite uniqueness in `test/domain/entities/fan_favorite_item_test.dart`
- [X] T016 [P] [US2] Create widget tests in `test/presentation/shell/fan_profile_completion_screen_test.dart` covering avatar upload + suggested favorites save, avatar-only save with empty suggestions, offline avatar upload error preserving selections, `PopScope` unsaved-changes confirmation, single-flight double-tap prevention, and `0` `RenderFlex` overflows at `320x640` with `TextScaler.linear(1.3)`
- [X] T017 [P] [US2] Expand `test/presentation/shell/profile_tab_view_test.dart` verifying authenticated `UserRole.fan` navigates from `Completar mi perfil` and `profile_fan_profile_tile` to `/profile/fan-profile`, shows `Datos incompletos` without avatar, and shows `Perfil completo` with circular avatar photo once saved

**Checkpoint**: User Stories 1 and 2 are both independently functional and verified.

---

## Phase 5: User Story 3 - Seguir y dejar de seguir competencias y jugadores desde toda la plataforma con persistencia sincronizada (Priority: P1)

**Goal**: Exponer el control reutilizable de seguir/dejar de seguir competencias y jugadores en los directorios y vistas de detalle exclusivamente para `Aficionado` autenticado, garantizando persistencia offline-first sin duplicados y protección estricta contra accesos de visitantes u otros roles.

**Independent Test**: Seguir y dejar de seguir competencias desde `CompetitionsDirectoryScreen` / `CompetitionDetailScreen` y jugadores desde `PlayersDirectoryScreen` / `PlayerDossierDetailScreen` como `UserRole.fan` autenticado; verificar actualización reactiva en `FavoritesTabView`, soporte offline + outbox FIFO en `HybridFanEntityFavoritesRepository`, invitación sin persistencia para Visitante, ocultamiento total para los otros 4 roles y rechazo en `ManageFanFavoritesUseCase`.

### Implementation & Verification for User Story 3

- [X] T018 [US3] Create reusable `FanFavoriteToggleButton` in `lib/presentation/favorites/widgets/fan_favorite_toggle_button.dart` displaying an accessible Spanish follow/unfollow toggle with single-flight loading guard for authenticated `UserRole.fan`, a non-persisting Spanish sign-in prompt SnackBar (`0` repository calls) for Guest Fan, and `const SizedBox.shrink()` for `organizer`, `coach`, `referee`, and `player`
- [X] T019 [P] [US3] Integrate `FanFavoriteToggleButton` into `lib/presentation/directories/competitions_directory_screen.dart` (competition cards) and `lib/presentation/tournaments/competition_detail_screen.dart` (AppBar action)
- [X] T020 [P] [US3] Integrate `FanFavoriteToggleButton` into `lib/presentation/directories/players_directory_screen.dart` (player cards) and `lib/presentation/players/player_dossier_detail_screen.dart` (AppBar action)
- [X] T021 [P] [US3] Create unit tests for `ManageFanFavoritesUseCase` (role/session gate for guest and non-fan roles with `0` writes, idempotent toggle and batch suggestions) in `test/application/use_cases/manage_fan_favorites_use_case_test.dart` and `FanEntityFavoritesController` (reactive sync, single-flight `inFlightKeys`, logout/role switch reset) in `test/application/controllers/fan_entity_favorites_controller_test.dart`
- [X] T022 [P] [US3] Create offline-first repository tests for `LocalFanEntityFavoritesRepository` and `HybridFanEntityFavoritesRepository` (remote read + Hive fallback, offline outbox queuing via `SyncOutboxEntityType.fanEntityFavorite`, zero duplicates on reconnect) in `test/infrastructure/sync/hybrid_fan_entity_favorites_repository_test.dart`
- [X] T023 [P] [US3] Create widget tests in `test/presentation/favorites/fan_favorite_toggle_button_test.dart` verifying authenticated `UserRole.fan` toggles follow/unfollow state, Guest Fan triggers Spanish sign-in prompt with `0` repository writes, non-Fan roles (`organizer`/`coach`/`referee`/`player`) render nothing, and competition/player directory cards stay overflow-free at `320x640` with `TextScaler.linear(1.3)`

**Checkpoint**: All three P1 user stories work seamlessly and are independently tested across all layers.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final code generation, static analysis, and full regression suite gate.

- [X] T024 Run `flutter gen-l10n` and `flutter analyze` across the repository confirming `0` errors and `0` warnings
- [X] T025 Run all targeted HU 30.1 tests and full `flutter test` suite per `specs/074-fan-favorites-profile-tab/quickstart.md` confirming `100%` pass rate and `0` regressions

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately (`T001`: `app_es.arb` + `gen-l10n`, needed by all UI views/tests).
- **Phase 2 (Foundational)**: `T002`–`T005` run in parallel once started (or right alongside `T001`); `T006` depends on `T003`–`T004`; `T007` depends on `T003`–`T006`; `T008` depends on `T002`.
- **Phase 3 (US1)**, **Phase 4 (US2)**, and **Phase 5 (US3)**: Depend on Phase 1 (`T001`) and Phase 2 (`T002`–`T008`).
  - **Router coordination**: `T010` (`/favorites`) and `T013` (`/profile/fan-profile`) both update `lib/presentation/navigation/app_router.dart` — execute `T010` before `T013` (or register both routes cleanly in order).
  - Within **US1**: `T009` → `T010`; `T011` and `T012` run in parallel after `T009` and `T010`.
  - Within **US2**: `T013` → `T014`; `T015` can run right after `T003`+`T005`; `T016` runs after `T013`; `T017` runs after `T014`.
  - Within **US3**: `T018` → `T019`, `T020` in parallel; `T021`, `T022`, and `T023` run in parallel once `T006`–`T007` and `T018`–`T020` complete.
- **Phase 6 (Polish)**: Depends on Phases 3–5 (`T024` → `T025`).

### Parallel Opportunities

- Phase 2 parallel foundation: `T002` (SQL migration), `T003` (`fan_favorite_item.dart` + repository interface), `T004` (`app_shell_section.dart` + `sync_status.dart` + `SyncOutboxEntityType` switches), and `T005` (`user_account.dart` + `supabase_auth_repository.dart`).
- Phase 3 tests: `T011` (`app_shell_controller_test.dart` + `app_shell_widget_test.dart`) and `T012` (`favorites_tab_view_test.dart`).
- Phase 4 tests: `T015`, `T016`, and `T017` target separate test files.
- Phase 5: `T019` (competitions), `T020` (players), `T021` (use case + controller tests), `T022` (hybrid repository tests), and `T023` (`fan_favorite_toggle_button_test.dart`) target completely independent files.

---

## Parallel Example: Foundational + User Story 3

```bash
# Phase 2 parallel foundation:
Task: "T002 SQL migration supabase/migrations/202612010002_fan_favorites_and_profile_avatar.sql"
Task: "T003 Domain entities & repository contract in lib/domain/"
Task: "T004 AppShellSection & SyncOutboxEntityType extensions + exhaustive switches"
Task: "T005 UserRole.fan completeness & fetchRoleProfileDetails photo_url"

# Phase 5 parallel integrations & unit tests after T018 / T007:
Task: "T019 Integrate FanFavoriteToggleButton in competitions directory & detail"
Task: "T020 Integrate FanFavoriteToggleButton in players directory & dossier"
Task: "T021 Unit tests for ManageFanFavoritesUseCase & FanEntityFavoritesController"
Task: "T022 Offline-first repository tests in test/infrastructure/sync/hybrid_fan_entity_favorites_repository_test.dart"
Task: "T023 Role/compact widget tests in test/presentation/favorites/fan_favorite_toggle_button_test.dart"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`).
2. Complete **Phase 2: Foundational** (`T002`–`T008`).
3. Complete **Phase 3: User Story 1** (`T009`–`T012`).
4. **STOP and VALIDATE**: Confirm authenticated `UserRole.fan` gets the 4-tab menu (`Partidos · Favoritos · Noticias · Perfil`), `FavoritesTabView` handles empty/populated/privacy/320×640, and Guest Fan + 4 non-fan roles see only 3 tabs.

### Incremental Delivery

1. **Setup + Foundation (`T001`–`T008`)** → l10n, DEV SQL schema/RLS, offline-first repository, use case & controller ready.
2. **US1 (`T009`–`T012`)** → Exclusive `Favoritos` tab in `AppShellScreen` (`MVP`).
3. **US2 (`T013`–`T017`)** → `FanProfileCompletionScreen` (avatar camera/gallery + optional suggested favorites) + `ProfileTabView` integration.
4. **US3 (`T018`–`T023`)** → `FanFavoriteToggleButton` across Competition & Player directories/details + offline sync & role widget test suites.
5. **Polish (`T024`–`T025`)** → `flutter gen-l10n`, `flutter analyze` (`0` issues), full `flutter test` suite pass.
