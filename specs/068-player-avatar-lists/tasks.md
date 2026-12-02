# Tasks: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (HU 28.3)

**Input**: Design documents from `/specs/068-player-avatar-lists/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/data-model.md), [player-avatar-contracts.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/068-player-avatar-lists/contracts/player-avatar-contracts.md)

**Tests**: Included per Project Constitution Principle III (*Pruebas Automatizadas como Puerta de Calidad — NON-NEGOTIABLE*) and spec acceptance criteria.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story this task belongs to (`US1`, `US2`, `US3`)

---

## Phase 1: Foundational — `photoUrl` Propagation & Reusable Avatar Widget

**Purpose**: Propagate optional `photoUrl` across domain entities and Supabase/Hive adapters, and build the shared `KickPulsePlayerAvatar` widget required by all UI surfaces.

- [X] T001 Add optional `photoUrl` field (`String?`) with `copyWith`, `toJson`, `fromJson` (supporting `'photoUrl'` and `'photo_url'`), `==`, and `hashCode` in `lib/domain/entities/registered_player.dart`
- [X] T002 [P] Propagate `player.photoUrl` in `PlayerDossier.fromRegisteredPlayer(...)` in `lib/domain/entities/player_dossier.dart`
- [X] T003 [P] Map `vifutboldev.players.photo_url` into `RegisteredPlayer.photoUrl` (in team roster hydration, `loadAllPlayers`, and player upsert payload) in `lib/infrastructure/repositories/hybrid_teams_repository.dart`
- [X] T004 [P] Create reusable `KickPulsePlayerAvatar` widget supporting remote `http`/`https` URL with error recovery, local offline `File` when `File.existsSync()` is true, circular `BoxFit.cover` cropping, and uppercase initials / `Icons.person_outline` fallback in `lib/presentation/design_system/widgets/kick_pulse_player_avatar.dart`

**Checkpoint**: Domain propagation and reusable avatar widget ready.

---

## Phase 2: User Story 1 (Priority: P1) — Avatar circular en el Directorio de Jugadores 🎯 MVP

**Goal**: Replace the `#N` shirt number badge with `KickPulsePlayerAvatar` on every item in the Players Directory.

**Independent Test**: Render `PlayersDirectoryScreen` with players having local/remote photos and players without photos; confirm `KickPulsePlayerAvatar` (`player_avatar_<id>`) renders on every card while `#N` leading circles do not appear.

- [X] T005 [US1] Replace the leading `#shirtNumber` `CircleAvatar` with `KickPulsePlayerAvatar` (`key: Key('player_avatar_${p.id}')`, `radius: 20`) in `lib/presentation/directories/players_directory_screen.dart`

**Checkpoint**: Players Directory displays circular avatars MVP.

---

## Phase 3: User Story 2 (Priority: P1) — Avatar circular en Plantilla del Equipo, Detalle de Nómina y Panel Técnico

**Goal**: Replace the `#N` leading circle with `KickPulsePlayerAvatar` across the 3 team squad/roster views while retaining ascending `shirtNumber` sorting.

**Independent Test**: Render `TeamSquadTabView`, `TeamRosterDetailScreen`, and `CoachPositionalRosterSection`; verify every player row shows `KickPulsePlayerAvatar` instead of `#N` and tactical blocks stay sorted ascending by `shirtNumber`.

- [X] T006 [P] [US2] Replace the leading `#shirtNumber` badge container with `KickPulsePlayerAvatar` (`key: Key('team_squad_player_avatar_${p.id}')`, `radius: 19`) while preserving ascending `shirtNumber` order and `Semantics` label in `lib/presentation/teams/widgets/team_squad_tab_view.dart`
- [X] T007 [P] [US2] Replace the leading `#shirtNumber` `CircleAvatar` in `_PlayerRowCard` with `KickPulsePlayerAvatar` (`key: Key('roster_player_avatar_${player.id}')`, `radius: 20`) in `lib/presentation/teams/team_roster_detail_screen.dart`
- [X] T008 [P] [US2] Replace the leading `#shirtNumber` circular badge with `KickPulsePlayerAvatar` (`key: Key('coach_roster_player_avatar_${item.player.id}')`, `radius: 18`) in `lib/presentation/panel/widgets/coach_positional_roster_section.dart`

**Checkpoint**: All 4 list and squad surfaces unified with circular player avatars.

---

## Phase 4: User Story 3 (Priority: P2) — Resiliencia offline, fallos de carga y pruebas automatizadas

**Goal**: Verify offline/missing/error resilience, `photoUrl` propagation, compact `320×640` / `130%` layout safety, and update affected widget tests across the repository.

**Independent Test**: Run targeted unit and widget tests covering `RegisteredPlayer` serialization, `KickPulsePlayerAvatar` error/offline/fallback states, all 4 player list surfaces, and full regression tests.

- [X] T009 [P] [US3] Create unit tests in `test/unit/player_avatar_propagation_test.dart` verifying `RegisteredPlayer` `photoUrl` JSON/Hive roundtrip (`'photoUrl'` and `'photo_url'` keys), `copyWith`, equality, and `PlayerDossier.fromRegisteredPlayer` propagation
- [X] T010 [P] [US3] Create widget tests in `test/widget/kick_pulse_player_avatar_test.dart` covering local offline file rendering, missing local file fallback, null/empty photo initials and icon fallback, rendering across all 4 list surfaces without `#N` leading badges, and `320x640` / `1.3x` responsiveness; update any existing widget tests asserting `#N` leading badges in `test/presentation/` and `test/widget/`

**Checkpoint**: Automated tests confirm resilience, propagation, and zero visual regressions.

---

## Phase 5: Polish & Full Verification

**Purpose**: Static analysis and full automated test suite verification.

- [X] T011 Run `flutter analyze` and full `flutter test` suite across repository to confirm zero analyzer issues and 100% passing tests

---

## Dependencies & Execution Order

- **Phase 1**: `T001` (`RegisteredPlayer`) -> enables `T002`, `T003`, `T004` (can run in parallel with `T004`).
- **Phase 2 (`T005`)** & **Phase 3 (`T006`, `T007`, `T008`)**: Can all execute in parallel once `T001` and `T004` complete.
- **Phase 4 (`T009`, `T010`)**: `T009` can run after `T001`–`T002`; `T010` runs after `T005`–`T008`.
- **Phase 5 (`T011`)**: Final gate after all tasks complete.

## Parallel Execution Examples

```text
# After T001:
- T002 [P] (lib/domain/entities/player_dossier.dart)
- T003 [P] (lib/infrastructure/repositories/hybrid_teams_repository.dart)
- T004 [P] (lib/presentation/design_system/widgets/kick_pulse_player_avatar.dart)

# After T004:
- T005 [US1] (players_directory_screen.dart)
- T006 [P] [US2] (team_squad_tab_view.dart)
- T007 [P] [US2] (team_roster_detail_screen.dart)
- T008 [P] [US2] (coach_positional_roster_section.dart)
```

## Implementation Strategy (MVP First)

1. Complete **Foundational** (`T001`–`T004`) to propagate `photoUrl` and build `KickPulsePlayerAvatar`.
2. Ship **US1 MVP** (`T005`) in `PlayersDirectoryScreen`, then **US2** (`T006`–`T008`) across squad/roster screens.
3. Add **US3** test coverage (`T009`–`T010`) and finish with `T011` (`flutter analyze && flutter test`).
