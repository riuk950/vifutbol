---
description: "Task list for HU 31.1: Base de Datos de Producción en Supabase Oracle con Esquema vifutbolprod basado en DEV"
---

# Tasks: Entorno de Base de Datos y Almacenamiento de Producción Aislado (`vifutbolprod`)

**Input**: Design documents from `/specs/076-prod-database-schema/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/prod-schema-provisioning-contract.md`, `quickstart.md`

**Tests**: Explicit unit tests for `EnvironmentConfig`, Riverpod providers, `SupabaseAuthRepository.registerAccount`, Storage bucket injection, static audit, and live Oracle Cloud smoke/parity checks are included per `plan.md`, `quickstart.md`, and `.specify/memory/constitution.md` Principle III.

**Organization**: Tasks are grouped by user story (`US1`, `US2`, `US3`, `US4`) so each increment can be implemented and validated independently.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`, `[US4]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Environment Templates & Secret Hygiene)

**Purpose**: Prepare the secret-free production environment template and local runtime env file before provisioning infrastructure or changing provider configuration.

- [X] T001 Update `.env.prod.example` (adding `SUPABASE_SCHEMA=vifutbolprod`, `SUPABASE_URL=https://supabase.artbusinesstechnology.com`, placeholder `SUPABASE_ANON_KEY`, and `--dart-define-from-file=.env.prod` instructions with zero real secrets) and update local gitignored `.env.prod` to define `SUPABASE_SCHEMA=vifutbolprod` alongside existing ignored PROD URL/anon key

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Protect `vifutboldev` against shared `auth.users` production registrations and unlock `vifutbolprod` schema/bucket resolution in `EnvironmentConfig` before executing any user story.

**⚠️ CRITICAL**: No user story work starts until the shared trigger guard and isolated `EnvironmentConfig` contract are in place.

- [X] T002 [P] Create idempotent DEV trigger guard migration `supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql` updating `vifutboldev.handle_new_auth_user()` so `lower(trim(COALESCE(NEW.raw_user_meta_data ->> 'target_schema', 'vifutboldev'))) = 'vifutbolprod'` returns `NEW` immediately with `0` writes to `vifutboldev.user_accounts`, while preserving `'vifutboldev'` or omitted `target_schema` routing to `vifutboldev`
- [X] T003 [P] Update `lib/domain/entities/app_environment.dart`: set `EnvironmentConfig.production()` `SUPABASE_SCHEMA` `defaultValue` from `'public'` to `'vifutbolprod'`; update `_validateSupabase` so `AppEnvironment.production` accepts `https://supabase.artbusinesstechnology.com` ONLY when `config.schema == 'vifutbolprod'` (still throwing `EnvironmentValidationFailure` when `schema` is `'public'`, contains `'dev'`, or when `url` contains `'dev'`, and rejecting `'prod'` schemas in `development`); add `avatarsBucket` (`'player-avatars-prod'` / `'player-avatars'`), `documentsBucket` (`'player-documents-prod'` / `'player-documents'`), and `teamCrestsBucket` (`'team-crests-prod'` / `'team-crests'`) getters and include redacted-safe metadata in `toSafeDiagnosticMap()`

**Checkpoint**: Shared `auth.users` trigger guard and `EnvironmentConfig` production isolation contract ready.

---

## Phase 3: User Story 1 - Aprovisionamiento limpio y paridad estructural del entorno de producción (`vifutbolprod`) (Priority: P1) 🎯 MVP

**Goal**: Replicate the exact validated structure of `vifutboldev` (**23 tables**, **100% RLS**, **90 policies**, **11 canonical functions**, **21 table triggers** + isolated `auth.users` trigger, and **3 dedicated PROD buckets**) into a brand-new `vifutbolprod` schema starting with `0` test rows and 100% idempotency.

**Independent Test**: Apply the DEV trigger guard + `supabase/prod/01..03*.sql` twice consecutively on Oracle Cloud `supabase-db`, run `supabase/prod/verify_vifutbolprod.sql`, and confirm `0` errors, exact structural/policy parity vs `vifutboldev`, `0` hardcoded `vifutboldev` references inside `vifutbolprod`, and `0` rows across all 23 tables.

### Implementation & Verification for User Story 1

- [X] T004 [P] [US1] Create `supabase/prod/01_vifutbolprod_schema_and_tables.sql` (idempotent, zero secrets, zero seed data) creating schema `vifutbolprod`, least-privilege `REVOKE ALL ON SCHEMA vifutbolprod FROM PUBLIC` + controlled `GRANT` to `authenticated`/`anon`/`service_role`, and all **23 tables** matching live `vifutboldev` (`user_accounts`, `organizer_profiles`, `coach_profiles`, `fan_profiles`, `players`, `tournaments`, `sports_venues`, `venue_pitches`, `rule_audit_entries`, `tournament_news`, `season_honor_rolls`, `teams`, `tournament_teams`, `team_join_requests`, `player_internal_trackings`, `matches`, `match_referees`, `match_lineup_convocations`, `digital_match_reports`, `match_events`, `fan_favorites` with `CHECK (target_type IN ('competition', 'team', 'player'))` and `UNIQUE (user_account_id, target_type, target_id)`, `fan_favorite_teams`, `match_live_alerts`) including all PKs, `ON DELETE CASCADE`/`ON DELETE SET NULL` FKs, constraints, and indexes
- [X] T005 [P] [US1] Create `supabase/prod/02_vifutbolprod_functions_and_triggers.sql` (idempotent, referencing only `vifutbolprod.*` and `SET search_path = ''`) creating all **11 canonical functions** (`set_updated_at`, `current_user_account_id`, `current_user_has_role`, `is_assigned_referee_for_match`, `handle_new_auth_user` inserting into `vifutbolprod.user_accounts` ONLY when `NEW.raw_user_meta_data ->> 'target_schema' = 'vifutbolprod'`, canonical 28-arg `complete_role_profile`, `delete_my_account` deleting personal media strictly from `('player-avatars-prod', 'player-documents-prod')` before cascading `vifutbolprod.user_accounts` and `auth.users`, `get_player_dossier`, `notify_referee_match_assigned`, `respond_team_join_request`, `search_registered_players`), all **21 table triggers**, and trigger `on_auth_user_created_vifutbolprod` on `auth.users`
- [X] T006 [P] [US1] Create `supabase/prod/03_vifutbolprod_rls_and_storage.sql` (idempotent) enabling `ALTER TABLE ... ENABLE ROW LEVEL SECURITY` on all **23 tables**, creating all **90 RLS policies** scoped strictly to `vifutbolprod`, provisioning the 3 dedicated PROD buckets (`player-avatars-prod` public `5242880` bytes `image/jpeg,image/png,image/webp`, `player-documents-prod` private `5242880` bytes `image/jpeg,image/png,image/webp,application/pdf` with owner + active `vifutbolprod` `organizer`/`coach` RBAC SELECT policies, `team-crests-prod` public `5242880` bytes `image/jpeg,image/png,image/webp`) with `storage.objects` RLS policies, and emitting `NOTIFY pgrst, 'reload schema'`
- [X] T007 [P] [US1] Create read-only verification script `supabase/prod/verify_vifutbolprod.sql` asserting exact parity between `vifutbolprod` and `vifutboldev`: `23` tables, `0` tables with `rowsecurity = false`, `90` RLS policies, `11` canonical functions, `22` triggers (`21` table triggers + `on_auth_user_created_vifutbolprod`), `3` `*-prod` buckets in `storage.buckets`, `0` occurrences of `'vifutboldev'` in `pg_proc`/`pg_policies` definitions of `vifutbolprod`, and `0` rows across all `23` tables
- [X] T008 [US1] Execute `supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql` and `supabase/prod/01..03*.sql` on Oracle Cloud `supabase-db`, re-execute `supabase/prod/01..03*.sql` a second time to verify idempotency (`0` errors, `0` duplicates), and run `supabase/prod/verify_vifutbolprod.sql` confirming 100% parity and `0` initial rows (depends on `T002`, `T004`–`T007`)

**Checkpoint**: User Story 1 (`MVP`) complete — `vifutbolprod` exists, is 100% clean, idempotent, and verified in PostgreSQL.

---

## Phase 4: User Story 2 - Exposición segura y aislamiento operativo del cliente de producción (Priority: P1)

**Goal**: Expose `vifutbolprod` via PostgREST alongside `vifutboldev` on Oracle Cloud and unlock remote Supabase auth/sync providers for `AppEnvironment.production` while keeping Hive local cache isolated under `vifutbol_prod` and preserving unconfigured offline fallback.

**Independent Test**: Verify `GET /rest/v1/tournaments?select=id&limit=1` returns HTTP `200 OK` for BOTH `Accept-Profile: vifutbolprod` (`[]`) and `Accept-Profile: vifutboldev`, and pass unit tests verifying `EnvironmentConfig.production()` uses `'vifutbolprod'`, enables remote providers when configured, and falls back to local Hive repositories when unconfigured.

### Implementation & Verification for User Story 2

- [X] T009 [US2] Update `PGRST_DB_SCHEMAS` in `/home/ubuntu/supabase/docker/.env` on Oracle Cloud (`157.137.227.250`) to `public,graphql_public,vifutboldev,vifutbolprod`, recreate container `supabase-rest` via `docker compose up -d --force-recreate rest`, and verify HTTP `200 OK` on `/rest/v1/tournaments?select=id&limit=1` for both `Accept-Profile: vifutbolprod` (`[]`) and `Accept-Profile: vifutboldev` plus RLS enforcement on protected tables (`depends on T008`)
- [X] T010 [P] [US2] Remove legacy `config.environment == AppEnvironment.development &&` gates in `lib/application/providers/auth_providers.dart` (`authRepositoryProvider`) and `lib/application/providers/sync_providers.dart` (`isRemoteCloudSyncEnabledProvider`) so both `development` and `production` activate Supabase whenever `config.supabase.isConfigured && client != null`, retaining local `LocalAuthRepository` / `vifutbol_prod` Hive fallback when unconfigured (`depends on T003`)
- [X] T011 [P] [US2] Update and expand unit tests for schema `'vifutbolprod'`, shared Oracle URL validation, rejecting `EnvironmentConfig.development(supabase: SupabaseConfig(..., schema: 'vifutbolprod'))`, `*-prod` bucket getters, and PROD provider activation/fallback in `test/unit/domain/environment_entrypoints_config_test.dart`, `test/unit/infrastructure/supabase_config_test.dart`, `test/unit/application/supabase_providers_test.dart`, `test/application/auth_providers_test.dart`, and create `test/unit/application/sync_providers_test.dart` (`depends on T003`, `T010`)

**Checkpoint**: `vifutbolprod` is safely exposed via PostgREST and production providers/configs route cleanly to `vifutbolprod`.

---

## Phase 5: User Story 3 - Aislamiento de registro de usuarios y completado de perfil en producción (Priority: P1)

**Goal**: Ensure every new user registration in production tags `target_schema: 'vifutbolprod'` so server triggers, role profile completion (`complete_role_profile`), and cascading deletion (`delete_my_account`) operate strictly inside `vifutbolprod` with zero cross-writes into `vifutboldev`.

**Independent Test**: Unit tests verify `SupabaseAuthRepository.registerAccount` passes `'target_schema': config.supabase.schema` (`'vifutbolprod'` in PROD, `'vifutboldev'` in DEV) and uses the configured schema for profile and deletion RPCs without hardcoded `vifutboldev`.

### Implementation & Verification for User Story 3

- [X] T012 [US3] Update `registerAccount` in `lib/infrastructure/auth/supabase_auth_repository.dart` to pass `'target_schema': schema` (using the resolved repository field `schema = schema ?? config.supabase.schema`) inside `client.auth.signUp(..., data: {'full_name': trimmedName, 'target_schema': schema})` (`depends on T003`)
- [X] T013 [P] [US3] Expand `test/infrastructure/supabase_auth_repository_test.dart` verifying `registerAccount` forwards `'target_schema': 'vifutbolprod'` in `AppEnvironment.production` and `'target_schema': 'vifutboldev'` in `AppEnvironment.development`, while `complete_role_profile` and `delete_my_account` target the configured schema (`depends on T012`)

**Checkpoint**: Auth registration, profile completion, and cascading deletion are schema-isolated across DEV and PROD.

---

## Phase 6: User Story 4 - Almacenamiento aislado de archivos multimedia y documentos sensibles de producción (Priority: P2)

**Goal**: Route all production avatars, private identity documents, referee certifications, and team crests to the dedicated `*-prod` Storage buckets via `EnvironmentConfig`, removing hardcoded DEV bucket literals.

**Independent Test**: Unit tests confirm `documentStorageRepositoryProvider` and `teamsRepositoryProvider` pass `player-documents-prod`, `player-avatars-prod`, and `team-crests-prod` in `AppEnvironment.production` (while preserving DEV buckets in `AppEnvironment.development` and local fallback when unconfigured).

### Implementation & Verification for User Story 4

- [X] T014 [P] [US4] Update `lib/application/providers/document_scanner_providers.dart` (`documentStorageRepositoryProvider`) removing the `config.environment == AppEnvironment.development &&` gate and injecting `bucketName: config.documentsBucket`, `avatarBucketName: config.avatarsBucket`, and `teamCrestBucketName: config.teamCrestsBucket` into `SupabaseDocumentStorageRepository` whenever `config.supabase.isConfigured && supabaseClient != null` (`depends on T003`)
- [X] T015 [P] [US4] Add configurable `teamCrestBucketName` (default `'team-crests'`) to `PostgrestTeamsRemoteDataSource` in `lib/infrastructure/repositories/hybrid_teams_repository.dart` replacing hardcoded `'team-crests'` at line 209, and inject `teamCrestBucketName: config.teamCrestsBucket` in `lib/application/providers/teams_providers.dart` (`depends on T003`)
- [X] T016 [P] [US4] Create `test/unit/application/document_scanner_providers_test.dart` and expand `test/unit/team_crest_storage_test.dart` verifying `*-prod` bucket injection in `AppEnvironment.production`, original DEV buckets in `AppEnvironment.development`, and `LocalDocumentStorageRepository` fallback when Supabase is unconfigured (`depends on T014`, `T015`)

**Checkpoint**: All 4 asset categories isolate cleanly between `vifutboldev` and `vifutbolprod`.

---

## Phase 7: Polish, Live Smoke Verification & Cross-Cutting Gates

**Purpose**: Verify zero hardcoded DEV strings/buckets in runtime code, zero exposed secrets, clean static analysis & full test suite pass, and clean live E2E smoke test on `vifutbolprod`.

- [X] T017 Audit `lib/` and tracked repository files confirming `0` hardcoded runtime references to `'vifutboldev'` or DEV bucket names outside `EnvironmentConfig` development defaults and `0` tracked secrets/credentials (`.env.prod` ignored by Git)
- [X] T018 Run `flutter analyze` (`0` errors, `0` warnings) and full `flutter test` suite confirming `100%` pass rate and `0` regressions
- [X] T019 Execute live E2E smoke verification against Oracle Cloud `vifutbolprod` using production configuration and a dedicated synthetic email (`smoke-prod-<timestamp>@vifutbol.test`, never reusing an existing DEV account before `delete_my_account()`): register with `target_schema: 'vifutbolprod'`, verify `1` row created in `vifutbolprod.user_accounts` and `0` new rows in `vifutboldev.user_accounts`, verify `complete_role_profile` + `*-prod` Storage access + `delete_my_account` cascade cleanup, and re-run `supabase/prod/verify_vifutbolprod.sql` confirming `vifutbolprod` finishes completely clean (`0` synthetic rows)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately (`T001`).
- **Phase 2 (Foundational)**: `T002` and `T003` run in parallel once `T001` starts/completes; **blocks** Phases 3–6.
- **Phase 3 (US1 - MVP)**: SQL scripts `T004`, `T005`, `T006`, `T007` run in parallel (after/alongside `T002`), followed by `T008` (apply & verify idempotency on Oracle Cloud `supabase-db`).
- **Phase 4 (US2)**: `T009` depends on `T008`; `T010` depends on `T003`; `T011` runs after `T003` + `T010` (`T009` and `T010` can run in parallel).
- **Phase 5 (US3)**: `T012` depends on `T003`; `T013` depends on `T012`.
- **Phase 6 (US4)**: `T014` and `T015` depend on `T003` and run in parallel; `T016` depends on `T014` + `T015`.
- **Phase 7 (Polish)**: Runs sequentially after Phases 3–6 (`T017` → `T018` → `T019`).

### Parallel Opportunities

- **Foundational**: `T002` (SQL DEV trigger guard) + `T003` (Dart `EnvironmentConfig` changes).
- **US1 SQL authoring**: `T004` + `T005` + `T006` + `T007` can all be authored in parallel cleanly across 4 separate files.
- **Dart client wiring (`US2` + `US3` + `US4`)**: `T010` (`auth_providers.dart` + `sync_providers.dart`), `T012` (`supabase_auth_repository.dart`), `T014` (`document_scanner_providers.dart`), and `T015` (`hybrid_teams_repository.dart` + `teams_providers.dart`) touch disjoint files and can proceed in parallel right after `T003`.

---

## Parallel Example: Foundational + User Story 1 & Dart Client Wiring

```bash
# Foundational parallel tasks:
Task: "T002 DEV auth trigger guard in supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql"
Task: "T003 EnvironmentConfig PROD schema & buckets in lib/domain/entities/app_environment.dart"

# User Story 1 SQL authoring in parallel:
Task: "T004 23 PROD tables in supabase/prod/01_vifutbolprod_schema_and_tables.sql"
Task: "T005 11 canonical functions & 22 triggers in supabase/prod/02_vifutbolprod_functions_and_triggers.sql"
Task: "T006 90 RLS policies & 3 PROD buckets in supabase/prod/03_vifutbolprod_rls_and_storage.sql"
Task: "T007 Parity verifier in supabase/prod/verify_vifutbolprod.sql"

# Client wiring in parallel after T003:
Task: "T010 Enable Supabase in PROD auth & sync providers"
Task: "T012 Pass target_schema in SupabaseAuthRepository.registerAccount"
Task: "T014 Inject *-prod buckets into SupabaseDocumentStorageRepository"
Task: "T015 Inject teamCrestsBucket into PostgrestTeamsRemoteDataSource"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`).
2. Complete **Phase 2: Foundational** (`T002`–`T003`).
3. Complete **Phase 3: User Story 1** (`T004`–`T008`).
4. **STOP and VALIDATE**: Confirm `vifutbolprod` exists in Oracle Cloud with 23 tables, 90 RLS policies, 11 functions, 22 triggers, 3 `*-prod` buckets, `0` errors on re-run, and `0` initial rows.

### Incremental Delivery

1. Deliver **US1 (MVP)**: Reproducible clean database & storage foundation in `vifutbolprod` (`T004`–`T008`).
2. Deliver **US2**: PostgREST exposure (`PGRST_DB_SCHEMAS`) + PROD auth/sync activation (`T009`–`T011`).
3. Deliver **US3**: `target_schema` routing in registration & verified account lifecycle isolation (`T012`–`T013`).
4. Deliver **US4**: Dedicated `*-prod` Storage buckets injected end-to-end (`T014`–`T016`).
5. Finish **Phase 7**: Static audit + `flutter analyze` + full `flutter test` + clean live E2E smoke test on `vifutbolprod` (`T017`–`T019`).
