---
description: "Task list for HU 30.2: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado"
---

# Tasks: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado

**Input**: Design documents from `/specs/075-guest-favorites-team-following/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/guest-favorites-and-team-following-contract.md`, `quickstart.md`

**Tests**: Explicit unit and responsive (`320×640` @ `1.3x`) widget test tasks are included per `spec.md`, `plan.md`, `quickstart.md`, and Notion HU 30.2 acceptance criteria.

**Organization**: Tasks are grouped by user story (`US1`, `US2`, `US3`) to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Centralize all new Spanish user-facing strings before modifying UI views and tests.

- [X] T001 Add Spanish l10n keys (`favoritesGuestTitle`: `"Guarda tus favoritos en un solo lugar"`, `favoritesGuestSubtitle`: `"Crea una cuenta o inicia sesión para seguir competencias, equipos y jugadores y acceder a ellos al instante desde aquí."`, `favoritesGuestAuthAction`: `"Crear cuenta o iniciar sesión"`, `favoritesGuestLoginAction`: `"Iniciar sesión"`, `favoritesTeamsSection`: `"Equipos seguidos"`, `favoritesExploreTeamsAction`: `"Explorar equipos"`, `fanProfileSuggestionsTeamsTitle`: `"Equipos destacados"`, plus updated `favoritesEmptySubtitle` and `fanProfileSuggestionsSubtitle` covering competencias, equipos y jugadores) in `lib/l10n/app_es.arb` and regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart` via `flutter gen-l10n`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Unified database constraint, idempotent legacy team backfill migration, `FanFavoriteTargetType.team` domain/controller support, and offline-first local migration that MUST be ready before User Stories 1–3 complete.

**⚠️ CRITICAL**: No user story phase is complete until schema, entity enum, and unified local/cloud repositories are in place.

- [X] T002 [P] Create idempotent SQL migration `supabase/migrations/202612010003_fan_favorites_teams_support.sql` targeting schema `vifutboldev`: drop existing `target_type` check constraint on `vifutboldev.fan_favorites` and add `CHECK (target_type IN ('competition', 'team', 'player'))`; run idempotent backfill `INSERT INTO vifutboldev.fan_favorites (...) SELECT DISTINCT ON (fft.user_id, fft.team_id) ... FROM vifutboldev.fan_favorite_teams fft INNER JOIN vifutboldev.user_accounts ua ON ua.id = fft.user_id LEFT JOIN vifutboldev.teams t ON t.id = fft.team_id ... ON CONFLICT (user_account_id, target_type, target_id) DO NOTHING` preserving `vifutboldev.fan_favorite_teams` untouched, preserving all 4 `fan_favorites_{select,insert,update,delete}_owner_fan` RLS policies and `ON DELETE CASCADE`, and ending with `NOTIFY pgrst, 'reload schema'`
- [X] T003 [P] Extend `FanFavoriteTargetType` (`competition`, `team`, `player`) and `FanFavoriteTargetType.fromCode` (`'team' => team`, `'player' => player`, fallback `competition`) in `lib/domain/entities/fan_favorite_item.dart`, and add `List<FanFavoriteItem> get teams` filtering `FanFavoriteTargetType.team` to `FanEntityFavoritesState` in `lib/application/controllers/fan_entity_favorites_controller.dart`
- [X] T004 Add idempotent one-time per-user local Hive migration reading legacy `FanFavoriteTeam` entries from shared key `'vifutbol.fan_favorites.v1'` filtered by `userId`, deduplicating by `compositeKey = 'team:$targetId'`, keeping `'vifutbol.fan_favorites.v1'` intact for alerts, and persisting completion flag `'vifutbol.fan_entity_favorites.legacy_teams_migrated.v1.$userId'` (so later unfollowed teams are never re-imported) in `lib/infrastructure/repositories/local_fan_entity_favorites_repository.dart`; verify `PostgrestFanEntityFavoritesRemoteDataSource` and `HybridFanEntityFavoritesRepository` support `FanFavoriteTargetType.team` and `SyncOutboxEntityType.fanEntityFavorite` outbox replay without duplicates in `lib/infrastructure/repositories/hybrid_fan_entity_favorites_repository.dart`, and wire any needed dependency in `lib/application/providers/fan_entity_favorites_providers.dart`
- [X] T005 Apply `supabase/migrations/202612010003_fan_favorites_teams_support.sql` to DEV Supabase (`supabase-db`, schema `vifutboldev`) and verify updated `CHECK (target_type IN ('competition', 'team', 'player'))`, idempotent re-execution with `0` duplicates, preserved 4 `fan_favorites_*_owner_fan` RLS policies, and `ON DELETE CASCADE` foreign key

**Checkpoint**: Unified foundation ready (`competition`, `team`, `player`) — User Story phases (`US1`, `US2`, `US3`) can proceed cleanly.

---

## Phase 3: User Story 1 - Pestaña "Favoritos" visible para visitantes / sin sesión con incentivo al registro y ocultamiento para otros roles (Priority: P1) 🎯 MVP

**Goal**: Mostrar el destino **"Favoritos"** en el menú de navegación inferior (`Partidos · Favoritos · Noticias · Perfil`) tanto para visitantes / usuarios sin sesión (`isGuestFan == true` o `session == null`) como para Aficionado autenticado, mantener 3 pestañas sin **"Favoritos"** para Organizador, Entrenador, Árbitro y Jugador, y presentar en `FavoritesTabView` la pantalla en español de incentivo al registro con CTA single-flight hacia `WelcomeAuthScreen`.

**Independent Test**: Abrir la app sin sesión y en modo `Aficionado Visitante` verificando las 4 pestañas en orden `Partidos · Favoritos · Noticias · Perfil`, abrir **"Favoritos"**, pulsar *"Crear cuenta o iniciar sesión"* comprobando redirección a `WelcomeAuthScreen` (`0` escrituras) y retorno limpio tras autenticarse; verificar además que Organizador, Entrenador, Árbitro y Jugador solo ven 3 pestañas (`Partidos · Noticias · Perfil`) sin desbordamientos en `320×640` a `130%`.

### Implementation & Verification for User Story 1

- [X] T006 [US1] Update `lib/presentation/shell/app_shell_screen.dart` to compute `showFavoritesTab = (currentUser == null && activeRole == UserRole.fan) || (currentUser != null && (currentUser.isGuestFan || currentUser.activeRole == UserRole.fan))`, rendering 4 destinations in exact order `[Partidos, Favoritos, Noticias, Perfil]` for visitors, unauthenticated sessions, and authenticated Fans, and rendering 3 destinations `[Partidos, Noticias, Perfil]` with safe fallback index `0` for `organizer`, `coach`, `referee`, and `player`
- [X] T007 [US1] Implement the visitor/unauthenticated sign-up incentive view (`Key('favorites_guest_cta_view')`, Spanish headline & value proposition for competencias/equipos/jugadores, single-flight `KickPulseButton` `Key('favorites_guest_auth_cta_button')` pushing `/auth` with `0` repository writes) in `lib/presentation/favorites/favorites_tab_view.dart`, and add a reactive `ref.listen<AuthFlowState>(authControllerProvider, ...)` in `lib/presentation/auth/welcome_auth_screen.dart` so completing sign-in/registration when pushed onto the stack returns cleanly to root `AuthGate` (`popUntil((route) => route.isFirst)`)
- [X] T008 [P] [US1] Update `test/presentation/app_shell_widget_test.dart` verifying Guest Fan (`isGuestFan: true`), unauthenticated shell (`session == null`), and authenticated `UserRole.fan` render 4 tabs in order `Partidos · Favoritos · Noticias · Perfil` (updating the pre-HU 30.2 `session == null` assertion for `UserRole.fan` accordingly, with `0` `RenderFlex` overflows at `320×640` @ `1.3x`), while authenticated `organizer`, `coach`, `referee`, and `player` render 3 tabs without `Favoritos` and fall back to index `0`

**Checkpoint**: User Story 1 (`MVP`) is independently functional and verified.

---

## Phase 4: User Story 2 - Seguimiento y gestión de Equipos en "Favoritos", Directorio de Equipos y Detalle de Equipo para Aficionado autenticado (Priority: P1)

**Goal**: Permitir al `Aficionado` autenticado seguir y dejar de seguir **Equipos** (autónomos o inscritos en competencias) desde `TeamsDirectoryScreen`, `TeamDetailScreen` y `FavoritesTabView`, visualizándolos agrupados en la sección **"Equipos"** con su escudo circular (`KickPulseTeamCrest`), navegación al detalle del equipo y accesos directos en estado vacío (`/competitions`, `/teams`, `/players`).

**Independent Test**: Iniciar sesión como `UserRole.fan` autenticado, seguir un equipo desde `TeamsDirectoryScreen` o `TeamDetailScreen`, abrir `FavoritesTabView`, verificar la sección **"Equipos"** con escudo circular (`KickPulseTeamCrest`) y nombre, navegar a `TeamDetailScreen`, quitar el favorito y comprobar sincronización local/nube y layout libre de desbordamientos en `320×640` a `130%`.

### Implementation & Verification for User Story 2

- [X] T009 [US2] Extend `lib/presentation/favorites/favorites_tab_view.dart` to render the **"Equipos"** section (`Key('favorites_teams_header')`, card `Key('favorite_team_card_${item.targetId}')`, circular `KickPulseTeamCrest` `Key('favorite_team_crest_${item.targetId}')` hydrated safely when `favState.teams.isNotEmpty` via `teamsDirectoryControllerProvider` with deterministic monogram fallback, 1-tap navigation to `TeamDetailScreen(teamId: item.targetId)`, and unfollow `Key('favorite_remove_team_${item.targetId}')`), and add the `Key('favorites_explore_teams_button')` -> `/teams` shortcut to `favorites_empty_state`
- [X] T010 [P] [US2] Integrate `FanFavoriteToggleButton(targetType: FanFavoriteTargetType.team, targetId: ..., targetName: team.name, targetSubtitle: team.shortCode, targetAvatarUrl: team.crestUrl, compact: true)` into `lib/presentation/directories/teams_directory_screen.dart` (responsive team cards without overflow at `320×640` @ `1.3x`) and `lib/presentation/teams/team_detail_screen.dart` (`AppBar.actions`, resolving canonical club/team ID for both autonomous and tournament-enrolled teams)
- [X] T011 [P] [US2] Expand unit tests for `FanFavoriteTargetType.team`, batch/toggle fan gate, `FanEntityFavoritesState.teams`, and idempotent legacy local team migration + offline team outbox sync in `test/domain/entities/fan_favorite_item_test.dart`, `test/application/use_cases/manage_fan_favorites_use_case_test.dart`, `test/application/controllers/fan_entity_favorites_controller_test.dart`, and `test/infrastructure/sync/hybrid_fan_entity_favorites_repository_test.dart`
- [X] T012 [P] [US2] Expand `test/presentation/favorites/favorites_tab_view_test.dart` covering visitor CTA -> `/auth` (`0` writes), authenticated empty state with all 3 shortcuts (`/competitions`, `/teams`, `/players`), populated **Equipos** section with circular `KickPulseTeamCrest` fallback, 1-tap navigation to `TeamDetailScreen`, unfollow action, and `0` overflows at `320×640` @ `1.3x`
- [X] T013 [P] [US2] Create widget tests in `test/presentation/teams/teams_directory_team_favorites_test.dart` (depends on `T010` and `T015`) verifying follow/unfollow from `TeamsDirectoryScreen` and `TeamDetailScreen` for authenticated Fan (both autonomous and tournament teams), visitor login-prompt SnackBar with `"Iniciar sesión"` action (`0` writes), completely hidden toggles for non-fan roles, and `0` `RenderFlex` overflows at `320×640` @ `1.3x`

**Checkpoint**: User Stories 1 and 2 work seamlessly across shell, directories, team detail, and favorites tab.

---

## Phase 5: User Story 3 - Sugerencias de Equipos al completar el perfil del Aficionado e invitación sin persistencia para visitantes (Priority: P1)

**Goal**: Incluir la subsección opcional de **Equipos** sugeridos en `FanProfileCompletionScreen` (junto con Competencias y Jugadores) y asegurar que cuando un usuario visitante o sin sesión pulsa cualquier botón de seguir en equipos, competencias o jugadores reciba un aviso breve en español con botón de acción directa *"Iniciar sesión"* hacia `/auth` sin escrituras locales ni remotas.

**Independent Test**: Abrir `FanProfileCompletionScreen` con equipos disponibles, verificar preselección de equipos ya seguidos, marcar equipos sugeridos + avatar y guardar confirmando aparición en `FavoritesTabView` (y confirmar guardado solo con avatar sin equipos); luego, como visitante y usuario sin sesión, pulsar el corazón en equipo/competencia/jugador confirmando SnackBar con acción *"Iniciar sesión"* hacia `/auth` y `0` escrituras persistidas.

### Implementation & Verification for User Story 3

- [X] T014 [US3] Extend `lib/presentation/shell/tabs/fan_profile_completion_screen.dart` to read/watch `teamsDirectoryControllerProvider.allTeams`, initialize `_selectedTeamIds` and `_initialTeamIds` from `existingFavorites.teams`, render optional `FilterChip`s `Key('fan_suggestion_team_${team.id}')` under `l10n.fanProfileSuggestionsTeamsTitle` (treating catalog empty only when `tournaments.isEmpty && teams.isEmpty && players.isEmpty`), and persist selected/removed `FanFavoriteTargetType.team` entries on save while keeping avatar-only save valid
- [X] T015 [US3] Update `lib/presentation/favorites/widgets/fan_favorite_toggle_button.dart` so both Guest Fan (`user.isGuestFan == true`) and unauthenticated sessions (`user == null && activeRole == UserRole.fan`) render the follow button and tapping clears SnackBars and shows `l10n.favoritesGuestLoginPrompt` with `SnackBarAction(key: const Key('favorites_guest_login_snack_action'), label: l10n.favoritesGuestLoginAction, onPressed: () => Navigator.of(context).pushNamed('/auth'))` (`0` repository writes), while non-fan roles (`organizer`, `coach`, `referee`, `player`) still return `const SizedBox.shrink()`
- [X] T016 [P] [US3] Expand `test/presentation/shell/fan_profile_completion_screen_test.dart` verifying **Equipos** suggestions rendering, preselection of already-followed teams, multi-select save of teams alongside avatar, avatar-only save when teams list is empty, and `0` overflows at `320×640` @ `1.3x`
- [X] T017 [P] [US3] Expand `test/presentation/favorites/fan_favorite_toggle_button_test.dart` verifying both Guest Fan (`isGuestFan: true`) and unauthenticated (`session == null`) sessions show the Spanish SnackBar with `"Iniciar sesión"` action navigating to `/auth` (`0` repository writes), while non-fan roles hide the control completely

**Checkpoint**: All three user stories (`US1`, `US2`, `US3`) are implemented, isolated, and tested.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final localization generation, static analysis gate, and full regression suite validation.

- [X] T018 Run `flutter gen-l10n` and `flutter analyze` across the entire repository confirming `0` errors and `0` warnings
- [X] T019 Run all targeted HU 30.2 tests per `specs/075-guest-favorites-team-following/quickstart.md` and the full `flutter test` regression suite confirming `100%` pass rate and `0` regressions

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately (`T001`: `app_es.arb` + `gen-l10n`, needed by all presentation views & tests).
- **Phase 2 (Foundational)**: `T002` and `T003` run in parallel right away; `T004` depends on `T003`; `T005` depends on `T002`.
- **Phase 3 (US1)**, **Phase 4 (US2)**, and **Phase 5 (US3)**: Depend on Phase 1 (`T001`) and Phase 2 (`T002`–`T005`).
  - **Shared file ordering**:
    - `lib/presentation/favorites/favorites_tab_view.dart` is updated by `T007` (visitor CTA) and `T009` (**Equipos** section + `/teams` shortcut) — execute `T007` before `T009`.
  - Within **US1**: `T006` & `T007` can run in parallel once Phase 1–2 pass, followed by `T008`.
  - Within **US2**: `T009`, `T010`, and `T011` can run in parallel (different files after Phase 2), followed by `T012` (after `T009`) and `T013` (after `T010` and `T015`).
  - Within **US3**: `T014` and `T015` run in parallel on separate files, followed by `T016` and `T017` in parallel.
- **Phase 6 (Polish)**: Runs after Phases 3–5 (`T018` → `T019`).

### Parallel Opportunities

- Phase 2 parallel foundation: `T002` (SQL migration) and `T003` (`FanFavoriteTargetType.team` enum + controller getter).
- Phase 4 parallel team UI & unit tests: `T010` (`TeamsDirectoryScreen` & `TeamDetailScreen`), `T011` (domain/use-case/controller/repo unit tests), then `T012` + `T013` (widget tests).
- Phase 5 parallel work: `T014` (`FanProfileCompletionScreen`) + `T015` (`FanFavoriteToggleButton`), then `T016` + `T017` (widget tests).

---

## Parallel Example: Foundational + User Story 2 & 3

```bash
# Phase 2 parallel foundation:
Task: "T002 SQL migration supabase/migrations/202612010003_fan_favorites_teams_support.sql"
Task: "T003 Extend FanFavoriteTargetType & FanEntityFavoritesState.teams"

# Phase 4 parallel team integration & tests after T001-T005:
Task: "T009 FavoritesTabView Equipos section & /teams empty shortcut"
Task: "T010 FanFavoriteToggleButton in TeamsDirectoryScreen & TeamDetailScreen"
Task: "T011 Unit tests for team target type & legacy local team migration"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`).
2. Complete **Phase 2: Foundational** (`T002`–`T005`).
3. Complete **Phase 3: User Story 1** (`T006`–`T008`).
4. **STOP and VALIDATE**: Confirm visitors/unauthenticated sessions see 4 tabs (`Partidos · Favoritos · Noticias · Perfil`) with the Spanish sign-up incentive view & CTA to `/auth`, and authenticated non-fan roles continue seeing only 3 tabs.

### Incremental Delivery

1. Deliver **US1 (MVP)**: Visitor visibility + conversion flow (`T006`–`T008`).
2. Deliver **US2**: Full Team following in directory, detail, and **Favoritos** with circular crests & `/teams` shortcut (`T009`–`T013`).
3. Deliver **US3**: Profile team suggestions + direct login action on visitor follow prompt (`T014`–`T017`).
4. Finish **Phase 6**: Full `flutter analyze` (`0` issues) + full `flutter test` (`100%` pass) (`T018`–`T019`).
