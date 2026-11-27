# Tasks: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

**Input**: Design documents from `/specs/066-player-full-dossier-rbac/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/066-player-full-dossier-rbac/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/066-player-full-dossier-rbac/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/066-player-full-dossier-rbac/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/066-player-full-dossier-rbac/data-model.md), [player-dossier-contracts.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/066-player-full-dossier-rbac/contracts/player-dossier-contracts.md)

**Tests**: Included per Project Constitution Principle III (*Pruebas Automatizadas como Puerta de Calidad — NON-NEGOTIABLE*).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (`US1`, `US2`, `US3`)

---

## Phase 1: Setup & Localization

**Purpose**: Prepare Spanish localization strings and Supabase backend RBAC migration.

- [X] T001 [P] Add Spanish l10n keys for `PlayerDossierDetailScreen` (title, contact labels, fallback "No registrado" / "Sin documento cargado", document error & retry button, zoom tooltip) in `lib/l10n/app_es.arb` and regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart` via `flutter gen-l10n`
- [X] T002 [P] Create SQL migration `supabase/migrations/202611270001_player_dossier_rbac_select_policies.sql` adding `storage.objects` SELECT policy `player_documents_organizer_coach_select` for `player-documents` and `SECURITY DEFINER` RPC `vifutboldev.get_player_dossier(p_player_id uuid, p_document_id text)` masking sensitive fields for non-privileged roles

---

## Phase 2: Foundational — Domain Entity, RBAC Policy & Repository

**Purpose**: Core domain models, visibility policy, and remote dossier repository blocking all UI user stories.

- [X] T003 [P] Create `PlayerDossier` immutable entity with `fromRegisteredPlayer(...)`, `fromDirectoryItem(...)`, `mergeWith(...)`, and `fromRpcJson(...)` in `lib/domain/entities/player_dossier.dart`
- [X] T004 [P] Create `PlayerDossierVisibilityPolicy` with `canViewFullDossier`, `canViewSensitiveIdentity`, `canViewOfficialDocuments`, and `canEditProfile` in `lib/domain/services/player_dossier_visibility_policy.dart`
- [X] T005 [P] Create `PlayerDossierRepository` interface in `lib/domain/repositories/player_dossier_repository.dart` and `SupabasePlayerDossierRepository` implementation calling `vifutboldev.get_player_dossier` with offline fallback in `lib/infrastructure/repositories/supabase_player_dossier_repository.dart`
- [X] T006 Create `playerDossierRepositoryProvider` and `playerDossierProvider` family in `lib/application/providers/player_dossier_providers.dart`

**Checkpoint**: Domain, RBAC policy, and repository layer ready.

---

## Phase 3: User Story 1 & User Story 2 — Ficha Completa Solo Lectura y Documentación Firmada con Zoom (Priority: P1) 🎯 MVP

**Goal**: Build `PlayerDossierDetailScreen` in read-only mode applying `PlayerDossierVisibilityPolicy`, displaying full identity, demographics, tactical chips, and signed private ID previews with interactive zoom for Organizer/Coach (and restricted view for other roles).

**Independent Test**: Render `PlayerDossierDetailScreen` as Organizer, Coach, and Fan/Referee; verify Organizer and Coach see identity (with documentId & contact), demographics, tactical positions, and front/back signed ID previews with zoom (and NO Edit button), while Fan/Referee see only public fields without documentId, contact, or documentation card.

### Implementation for US1 & US2

- [X] T007 [US1] Implement `PlayerDossierDetailScreen` in `lib/presentation/players/player_dossier_detail_screen.dart` showing circular avatar, full name, calculated age, sensitive identity/contact (when authorized), demographics card, tactical profile chips, and strictly read-only AppBar (no Edit action)
- [X] T008 [US2] Add official documentation section in `lib/presentation/players/player_dossier_detail_screen.dart` requesting temporary signed URLs via `documentStorageRepositoryProvider.getSignedDocumentUrl` only when `canViewOfficialDocuments` is true, rendering front/back ID thumbnails with interactive zoom dialog (`InteractiveViewer`) and offline/error retry fallback
- [X] T009 [US1] Register `/players/dossier` route with smooth slide+fade transition in `lib/presentation/navigation/app_router.dart`

### Tests for US1 & US2

- [X] T010 [P] [US1] Create unit tests for `PlayerDossierVisibilityPolicy` and `PlayerDossier` merge/parsing in `test/unit/player_dossier_visibility_policy_test.dart`
- [X] T011 [P] [US2] Create widget tests in `test/widget/player_dossier_detail_screen_test.dart` covering Organizer & Coach full read-only dossier (including signed ID thumbnails and zoom dialog), Fan/Referee restricted view (zero signed URL calls, no document/contact), missing data fallbacks, and compact 320×640 / 130% text scale responsiveness

**Checkpoint**: `PlayerDossierDetailScreen` is independently functional and verified for all roles.

---

## Phase 4: User Story 3 — Puntos de Entrada Unificados (Priority: P2)

**Goal**: Connect tap-to-open `PlayerDossierDetailScreen` from all 4 player list surfaces.

**Independent Test**: Tap a player in `PlayersDirectoryScreen`, `TeamSquadTabView`, `TeamRosterDetailScreen`, and `CoachPositionalRosterSection`, verifying navigation to `/players/dossier` with the tapped player's `PlayerDossier`.

### Implementation for US3

- [X] T012 [P] [US3] Wire tap on player cards in `lib/presentation/directories/players_directory_screen.dart` to navigate to `/players/dossier` with `PlayerDossier.fromDirectoryItem(item)`
- [X] T013 [P] [US3] Wire tap on player rows in `lib/presentation/teams/widgets/team_squad_tab_view.dart` to navigate to `/players/dossier`
- [X] T014 [P] [US3] Wire tap on player rows in `lib/presentation/teams/team_roster_detail_screen.dart` and `lib/presentation/panel/widgets/coach_positional_roster_section.dart` to navigate to `/players/dossier`

### Tests for US3

- [X] T015 [P] [US3] Add navigation verification tests for tapping players into `/players/dossier` in `test/widget/player_dossier_detail_screen_test.dart` (and update any existing player-directory tap test if needed)

---

## Phase 5: Polish & Full Verification

**Purpose**: Static analysis and full automated test suite verification.

- [X] T016 Run `flutter analyze` and `flutter test` across the full suite to confirm zero analyzer warnings/errors and 100% passing tests

---

## Dependencies & Execution Order

- **Phase 1 (`T001`, `T002`)** -> run in parallel.
- **Phase 2 (`T003`, `T004`, `T005`, `T006`)** -> `T003`–`T005` in parallel, then `T006`.
- **Phase 3 (`T007`–`T011`)** -> `T007` -> `T008` -> `T009`, with `T010` & `T011` in parallel.
- **Phase 4 (`T012`–`T015`)** -> `T012`, `T013`, `T014` in parallel, then `T015`.
- **Phase 5 (`T016`)** -> final verification after all tasks complete.
