# Tasks: Visualización Restringida de Ficha del Jugador para Aficionado (HU 28.2)

**Input**: Design documents from `/specs/067-fan-restricted-player-dossier/`  
**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/data-model.md), [fan-restricted-dossier-contracts.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/contracts/fan-restricted-dossier-contracts.md)

**Tests**: Included per Project Constitution Principle III (*Pruebas Automatizadas como Puerta de Calidad — NON-NEGOTIABLE*) and spec acceptance criteria.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story this task belongs to (`US1`, `US2`, `US3`)

---

## Phase 1: Foundational — Domain Sanitization & Unified Role Resolution

**Purpose**: Ensure `PlayerDossier` enforces role-based field redaction in domain and `PlayerDossierDetailScreen` reads `activeUserRoleProvider` cleanly for both authenticated Fans and unauthenticated guests.

- [X] T001 Add `PlayerDossier.sanitizedForRole(UserRole observerRole, {bool isSelf = false})` in `lib/domain/entities/player_dossier.dart` delegating to `PlayerDossierVisibilityPolicy.canViewSensitiveIdentity` and setting `documentId`, `phone`, `email`, `documentFrontUrl`, and `documentBackUrl` to `null` when unauthorized while preserving all public fields
- [X] T002 Update `PlayerDossierDetailScreen.build` in `lib/presentation/players/player_dossier_detail_screen.dart` to watch `activeUserRoleProvider` (defaulting unauthenticated guest `session == null` to `UserRole.fan`) and apply `dossier.sanitizedForRole(observerRole)` before building UI cards

**Checkpoint**: Foundational sanitization and unified role resolution ready across all stories.

---

## Phase 2: User Story 1 (Priority: P1) — Consulta de ficha pública del jugador para Aficionado (autenticado o visitante) 🎯 MVP

**Goal**: Authenticated Fans and unauthenticated guests/visitors view exclusively circular avatar, full name, calculated age, Demographics card, and Tactical Profile card in Spanish, with zero sensitive identity fields or Edit actions.

**Independent Test**: Render `PlayerDossierDetailScreen` with `UserRole.fan` and with `AuthStatus.unauthenticated` (`session: null`) on a fully populated `PlayerDossier`; verify allowlist elements appear in Spanish while `documentId`, `phone`, `email`, documentation section, ID thumbnails, and Edit buttons return `findsNothing`.

- [X] T003 [P] [US1] Add unit tests for `PlayerDossier.sanitizedForRole` in `test/unit/player_dossier_visibility_policy_test.dart` verifying sensitive fields are stripped for `UserRole.fan` and guest default while public fields remain intact, and sensitive fields are preserved for `UserRole.organizer`, `UserRole.coach`, and `isSelf: true`
- [X] T004 [US1] Create widget tests in `test/widget/fan_restricted_player_dossier_test.dart` verifying authenticated `UserRole.fan` and unauthenticated guest/visitor (`session == null`) render avatar, full name, calculated age, Demographics card, and Tactical Profile card in Spanish, with `findsNothing` for `documentId`, `phone`, `email`, documentation card, ID thumbnails, and Edit buttons

**Checkpoint**: User Story 1 MVP independently verifiable.

---

## Phase 3: User Story 2 (Priority: P1) — Prevención de exposición y descarga de documentos privados

**Goal**: Ensure `0` signed-URL requests are triggered for `UserRole.fan` or guest sessions even when `documentFrontUrl`/`documentBackUrl` paths exist, and confirm dynamic role switches (`UserRole.organizer` -> `UserRole.fan`) drop sensitive sections immediately.

**Independent Test**: Render `PlayerDossierDetailScreen` with private document paths under `UserRole.fan`, guest session, and dynamic role downgrade; verify `verifyNever(getSignedDocumentUrl(...))` and immediate hiding of sensitive/documentation widgets.

- [X] T005 [US2] Add privacy and role-switch widget tests in `test/widget/fan_restricted_player_dossier_test.dart` verifying `verifyNever(getSignedDocumentUrl)` for authenticated `UserRole.fan` and unauthenticated guest when ID document paths exist, and verifying reactive role switch from `UserRole.organizer` to `UserRole.fan` immediately hides sensitive and documentation sections

**Checkpoint**: End-to-end privacy and zero signed-URL behavior verified.

---

## Phase 4: User Story 3 (Priority: P2) — Navegación consistente desde listados públicos y responsividad

**Goal**: Confirm 1-tap navigation from `PlayersDirectoryScreen` and `TeamSquadTabView` under `UserRole.fan` opens the restricted `PlayerDossierDetailScreen` with Spanish fallbacks and zero visual overflow at `320×640` / `1.3x` text scale.

**Independent Test**: Tap a player item in `PlayersDirectoryScreen` and `TeamSquadTabView` as `UserRole.fan`, verify restricted `PlayerDossierDetailScreen` renders without sensitive fields, test missing optional public fields, and test `320×640` viewport with `1.3x` text scaler.

- [X] T006 [US3] Add navigation, fallback, and responsive widget tests in `test/widget/fan_restricted_player_dossier_test.dart` verifying 1-tap navigation from `PlayersDirectoryScreen` and `TeamSquadTabView` under `UserRole.fan` into restricted `PlayerDossierDetailScreen`, Spanish fallback placeholders for missing optional fields, and zero overflow at `320x640` with `1.3x` text scale

**Checkpoint**: All public entry points and mobile guidelines verified.

---

## Phase 5: Polish & Full Verification

**Purpose**: Static analysis and full automated regression verification across the codebase.

- [X] T007 Run `flutter analyze` and full `flutter test` suite across repository to confirm zero analyzer issues and 100% passing tests

---

## Dependencies & Execution Order

- **Phase 1 (`T001` -> `T002`)**: `T001` adds `PlayerDossier.sanitizedForRole`, then `T002` consumes both `activeUserRoleProvider` and `sanitizedForRole`.
- **Phase 2 (`T003`, `T004`)**: `T003` can run in parallel with `T002` once `T001` finishes; `T004` runs after `T002`.
- **Phase 3 (`T005`)** and **Phase 4 (`T006`)**: Add focused test groups to `test/widget/fan_restricted_player_dossier_test.dart` after `T004` creates the harness.
- **Phase 5 (`T007`)**: Final verification gate after all tasks complete.

## Parallel Execution Examples

```text
# After T001 completes:
- T002 (lib/presentation/players/player_dossier_detail_screen.dart)
- T003 [P] (test/unit/player_dossier_visibility_policy_test.dart)
```

## Implementation Strategy (MVP First)

1. Implement **Foundational** (`T001`–`T002`) to enforce domain redaction + unified `activeUserRoleProvider`.
2. Verify **US1 MVP** (`T003`–`T004`) for authenticated `UserRole.fan` and unauthenticated guest sessions.
3. Complete **US2** (`T005`) and **US3** (`T006`) test coverage, then run `T007` (`flutter analyze && flutter test`).
