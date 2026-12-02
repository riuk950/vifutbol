---

description: "Actionable, dependency-ordered task list for HU 31.4: Production CI/CD Pipeline on main (signed APK + AAB, Firebase App Distribution, Google Play Console)"
---

# Tasks: Production CI/CD Pipeline on main (HU 31.4)

**Input**: Design documents from `/specs/079-prod-cicd-pipeline/`

**Prerequisites**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/plan.md), [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md), [research.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/research.md), [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/data-model.md), [prod-cicd-pipeline-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/contracts/prod-cicd-pipeline-contract.md), [quickstart.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/quickstart.md)

**Tests**: Included per Constitution Principle III (Pruebas Automatizadas como Puerta de Calidad).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story mapping (`[US1]`, `[US2]`, `[US3]`, `[US4]`)
- Exact file paths included in every task description

---

## Phase 1: Setup (Repository Hygiene & Config Templates)

**Purpose**: Harden Git ignore rules, document the required PROD environment keys, and unify the PROD entrypoints before touching the workflow.

- [X] T001 [P] Add `android/app/src/prod/google-services.json` and `android/app/src/dev/google-services.json` to `.gitignore` (keep the existing `.env`, `.env.*`, `!.env*.example`, `android/key.properties`, `*.jks`, `*.keystore` rules untouched) in `.gitignore`
- [X] T002 [P] Add `GOOGLE_WEB_CLIENT_ID=your_google_web_client_id.apps.googleusercontent.com` (placeholder only, with a Spanish explanatory comment) and change the run-command comment to `--target lib/main_prod.dart` in `.env.prod.example`
- [X] T003 [P] Refactor `lib/env/main.prod.dart` into a thin forwarder: `import 'package:vifutbol/main_prod.dart' as prod_entrypoint;` + `Future<void> main() => prod_entrypoint.main();` in `lib/env/main.prod.dart`

---

## Phase 2: Foundational (Contract Test Scaffold)

**Purpose**: Create the automated workflow contract test file first (Constitution Principle III). Story-specific test groups are appended in later phases and MUST fail before the workflow is upgraded.

**⚠️ CRITICAL**: Complete this phase before upgrading `.github/workflows/ci-cd-prod.yml`.

- [X] T004 Create `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` reading `.github/workflows/ci-cd-prod.yml`, `.github/workflows/ci-cd-dev.yml`, `.gitignore`, `.env.prod.example`, and `lib/env/main.prod.dart` via `dart:io` `File(...).readAsStringSync()` using **plain string/RegExp assertions only** (NO `package:yaml`: it is not a declared dependency and would trip `depend_on_referenced_packages`). Groups: (a) trigger isolation (`main` only in prod workflow, `develop` only in dev workflow, `workflow_dispatch` with `distribution_channel` options `firebase|play_console|both|none` and `play_track` options `internal|alpha|beta|production`), (b) `concurrency` with `group: ci-cd-prod-${{ github.ref }}` and `cancel-in-progress: true`, (c) hygiene invariants (`.gitignore` entries for `.env.*`, `android/key.properties`, `*.jks`, `android/app/src/prod/google-services.json`, `android/app/src/dev/google-services.json`; `.env.prod.example` keys `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SCHEMA=vifutbolprod`, `GOOGLE_WEB_CLIENT_ID`; `lib/env/main.prod.dart` imports `package:vifutbol/main_prod.dart`)

**Checkpoint**: Contract test scaffold exists; trigger/concurrency tests fail until T006.

---

## Phase 3: User Story 1 - Automatic trigger on main, quality gate & signed PROD build (Priority: P1) 🎯 MVP

**Goal**: Every push to `main` (or controlled manual dispatch) cancels obsolete runs, runs the mandatory quality gate with zero secrets bound, then materializes PROD credentials ephemerally and produces signed, non-debug release APK + AAB with a monotonic build number, archived for 30 days (FR-001, FR-002, FR-003, FR-005, FR-006, FR-007, FR-010).

**Independent Test**: Contract tests assert the quality gate precedes every `secrets.` reference in the build job, both artifacts are built with `--build-name`/`--build-number`, signatures reject `Android Debug`, and both artifacts are uploaded with 30-day retention.

### Tests for User Story 1

- [X] T005 [US1] Add a contract test group to `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` asserting: jobs `preflight-secrets` and `quality-build-distribute` exist with `needs: preflight-secrets`; steps `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, `flutter test` appear BEFORE the first `secrets.` reference inside the `quality-build-distribute` job; `java-version: '17'`, `flutter-version: '3.44.0'`, `cache: true`; both `flutter build apk --release --flavor prod -t lib/main_prod.dart` and `flutter build appbundle --release --flavor prod -t lib/main_prod.dart` each carrying `--build-name` and `--build-number`; the `1000` offset plus `GITHUB_RUN_NUMBER` build-number logic; the `Android Debug` rejection check; and `actions/upload-artifact@v4` uploads named `vifutbol-prod-apk-` and `vifutbol-prod-aab-` with `retention-days: 30` and `if-no-files-found: error`

### Implementation for User Story 1

- [X] T006 [US1] Rewrite the header of `.github/workflows/ci-cd-prod.yml` exactly per contract §1: `name: CI/CD PROD - Android Release (APK & AAB) & Distribution`; `on.push.branches: [main]`; `workflow_dispatch` inputs `distribution_channel` (choice `firebase|play_console|both|none`, default `firebase`), `play_track` (choice `internal|alpha|beta|production`, default `internal`), `firebase_groups` (string, default `testers-prod`); `concurrency.group: ci-cd-prod-${{ github.ref }}` with `cancel-in-progress: true` in `.github/workflows/ci-cd-prod.yml`
- [X] T007 [US1] Implement job `quality-build-distribute` (`needs: preflight-secrets`, `runs-on: ubuntu-latest`) with `actions/checkout@v4`, `actions/setup-java@v4` (`temurin`, `17`), `subosito/flutter-action@v2` (`3.44.0`, `stable`, `cache: true`), empty placeholders `: > .env.dev` / `: > .env.prod`, `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, `flutter test` with ZERO `secrets.*` bound to these steps in `.github/workflows/ci-cd-prod.yml`
- [X] T008 [US1] Implement post-gate ephemeral materialization steps per contract §3.3 in `.github/workflows/ci-cd-prod.yml`: (1) `.env.prod` from `ENV_PROD_FILE` with Python validation (`SUPABASE_URL` starts with `https://` and does not contain `dev`; `SUPABASE_ANON_KEY` non-empty; `SUPABASE_SCHEMA == 'vifutbolprod'`; `GOOGLE_WEB_CLIENT_ID` ends with `.apps.googleusercontent.com`; log only presence, schema name and lengths); (2) `android/app/google-services.json` from `GOOGLE_SERVICES_JSON_PROD` with Python validation (non-empty `project_info.project_id`; a client with `package_name == 'com.vifutbol.vifutbol'` having `client_type == 1` and `client_type == 3`; never print keys or hashes); (3) keystore decode to `android/app/upload-keystore.jks` (assert non-empty) + `android/key.properties` + `keytool -list -keystore android/app/upload-keystore.jks -storepass "$ANDROID_KEYSTORE_PASSWORD" -alias "$ANDROID_KEY_ALIAS" >/dev/null`
- [X] T009 [US1] Implement in `.github/workflows/ci-cd-prod.yml`: version resolution step (parse `pubspec.yaml` `version:` into `BUILD_NAME` and `BASE_BUILD`; `BUILD_NUMBER = (BASE_BUILD >= 1000 ? BASE_BUILD : 1000) + GITHUB_RUN_NUMBER`; export via `$GITHUB_OUTPUT`), dual signed builds (`flutter build apk --release --flavor prod -t lib/main_prod.dart` and `flutter build appbundle --release --flavor prod -t lib/main_prod.dart`, both with identical `--build-name` and `--build-number`), post-build verification (both files exist, size > 0, `keytool -printcert -jarfile` output must NOT contain `Android Debug`), and two `actions/upload-artifact@v4` uploads (`vifutbol-prod-apk-${{ github.run_number }}` → `build/app/outputs/flutter-apk/app-prod-release.apk`, `vifutbol-prod-aab-${{ github.run_number }}` → `build/app/outputs/bundle/prodRelease/app-prod-release.aab`, `retention-days: 30`, `if-no-files-found: error`)

**Checkpoint**: Signed PROD APK + AAB build and archival logic is complete (requires US3 preflight job to be syntactically valid).

---

## Phase 4: User Story 2 - Controlled distribution to closed testing and/or store (Priority: P1)

**Goal**: Publish the signed APK to Firebase App Distribution by default on `push` to `main`, and optionally the signed AAB to Google Play Console (track selectable) or both/none via manual dispatch, with Spanish release notes (FR-001, FR-008, FR-009, Clarification Q1).

**Independent Test**: Contract tests assert each distribution step is guarded by its preflight output, uses the correct artifact, and release notes include `whatsnew-es-419` and `whatsnew-es-ES`.

### Tests for User Story 2

- [X] T010 [US2] Add a contract test group to `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` asserting: the Firebase step is guarded by `needs.preflight-secrets.outputs.distribute_firebase == 'true'` and uses `firebase-tools appdistribution:distribute` with `app-prod-release.apk` and `--release-notes-file release-notes.txt`; the Play Console step is guarded by `needs.preflight-secrets.outputs.distribute_play == 'true'` and uses `r0adkll/upload-google-play@v1` with `packageName: com.vifutbol.vifutbol`, `app-prod-release.aab`, `track: ${{ needs.preflight-secrets.outputs.play_track }}`, `whatsNewDirectory: distribution/whatsnew`; and the release-notes step creates `distribution/whatsnew/whatsnew-es-419` and `distribution/whatsnew/whatsnew-es-ES`

### Implementation for User Story 2

- [X] T011 [US2] Implement the Spanish release-notes step in `.github/workflows/ci-cd-prod.yml`: `release-notes.txt` (`Entorno: PROD (com.vifutbol.vifutbol)`, `Versión: X.Y.Z (build N)`, `Rama`, `Commit`, `Autor`, `Mensaje`) and `distribution/whatsnew/whatsnew-es-419` + `distribution/whatsnew/whatsnew-es-ES` truncated to `<= 480` UTF-8 characters (Python)
- [X] T012 [US2] Implement the conditional Firebase App Distribution step (`if: needs.preflight-secrets.outputs.distribute_firebase == 'true'`) in `.github/workflows/ci-cd-prod.yml`: validate `FIREBASE_SERVICE_ACCOUNT_JSON` has `type == 'service_account'` and `FIREBASE_APP_ID_PROD` contains `:android:`, write `/tmp/firebase-sa.json`, then `npx --yes firebase-tools appdistribution:distribute build/app/outputs/flutter-apk/app-prod-release.apk --app "$APP_ID" --groups "$FIREBASE_GROUPS" --release-notes-file release-notes.txt`
- [X] T013 [US2] Implement the conditional Google Play Console steps (`if: needs.preflight-secrets.outputs.distribute_play == 'true'`) in `.github/workflows/ci-cd-prod.yml`: Python pre-validation of `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` (`type == 'service_account'`), then `r0adkll/upload-google-play@v1` with `serviceAccountJsonPlainText`, `packageName: com.vifutbol.vifutbol`, `releaseFiles: build/app/outputs/bundle/prodRelease/app-prod-release.aab`, `track: ${{ needs.preflight-secrets.outputs.play_track }}`, `status: completed`, `whatsNewDirectory: distribution/whatsnew`

**Checkpoint**: Both distribution channels are implemented and selectable.

---

## Phase 5: User Story 3 - Preventive blocking on quality failure or missing secrets (Priority: P1)

**Goal**: Abort in under 1 minute naming the exact missing secret (without printing any values), only require channel-specific secrets for selected channels, and guarantee ephemeral credential cleanup (FR-003, FR-004, FR-005, SC-002, SC-003, SC-005).

**Independent Test**: Contract tests assert the `preflight-secrets` job has no checkout/Flutter usage, validates the right secrets per channel, emits `::error::Missing required GitHub Secret:`, never echoes secret values, and an `if: always()` cleanup step exists.

### Tests for User Story 3

- [X] T014 [US3] Add a contract test group to `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` asserting: the `preflight-secrets` job contains no `actions/checkout` and no `flutter` usage; always references the 6 base secrets (`ENV_PROD_FILE`, `GOOGLE_SERVICES_JSON_PROD`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`); references `FIREBASE_SERVICE_ACCOUNT_JSON`/`FIREBASE_APP_ID_PROD` conditionally for firebase/both and `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` conditionally for play_console/both; emits `::error::Missing required GitHub Secret:`; exports outputs `distribution_channel`, `play_track`, `firebase_groups`, `distribute_firebase`, `distribute_play`; has no `echo "$<SECRET>"`-style printing of any of the 9 secret names; and an `if: always()` cleanup step removes `/tmp/firebase-sa.json`, `android/key.properties`, `android/app/upload-keystore.jks`, `.env.prod`

### Implementation for User Story 3

- [X] T015 [US3] Implement job `preflight-secrets` (`runs-on: ubuntu-latest`, no checkout, no SDK) per contract §2 in `.github/workflows/ci-cd-prod.yml`: resolve channel/track/groups (`push` → `firebase` / `internal` / `testers-prod`; `workflow_dispatch` → inputs with trimmed `firebase_groups` fallback `testers-prod`), compute `distribute_firebase` (`firebase|both`) and `distribute_play` (`play_console|both`), validate presence with a `${!var_name}` loop emitting `::error::Missing required GitHub Secret: <NAME>` and `exit 1`, and export all outputs via `$GITHUB_OUTPUT`
- [X] T016 [US3] Implement the final `if: always()` ephemeral cleanup step in `.github/workflows/ci-cd-prod.yml`: `rm -f /tmp/firebase-sa.json android/key.properties android/app/upload-keystore.jks .env.prod .env.dev` and `git checkout -- android/app/google-services.json || true`

**Checkpoint**: Fail-fast preflight and guaranteed cleanup are in place; the full workflow is complete.

---

## Phase 6: User Story 4 - Operational documentation & first live production run (Priority: P1)

**Goal**: Provide a secret-free runbook and verify one real green run on `main` (FR-011, FR-012, SC-005, SC-006).

**Independent Test**: Review docs for zero real credentials and observe a successful live run on `main` that archives signed APK + AAB and distributes to `testers-prod`.

### Implementation for User Story 4

- [X] T017 [P] [US4] Create the secret-free Spanish runbook `docs/CI_CD_PRODUCTION.md` with the 9-secret table (scope per channel), triggers and dispatch inputs, Play tracks (`internal`, `alpha`, `beta`, `production`), release SHA-1/SHA-256 registration for `GOOGLE_SERVICES_JSON_PROD`, build-number policy (`1000 + run_number`), isolation from `ci-cd-dev.yml`, and troubleshooting in `docs/CI_CD_PRODUCTION.md`
- [X] T018 [P] [US4] Update the CI/CD section of `README.md`: PROD bullet → signed APK + AAB (Firebase default, Play Console manual), add `GOOGLE_SERVICES_JSON_PROD` and `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` rows to the secrets table, link to `docs/CI_CD_PRODUCTION.md`, and change PROD run commands to `--target lib/main_prod.dart` in `README.md`
- [X] T019 [US4] ⚠️ Execute AFTER `T020`–`T022` pass and with explicit user confirmation only: verify the 8 default secrets exist in GitHub, merge `develop` into `main`, push `origin main`, and monitor the first live run of `.github/workflows/ci-cd-prod.yml` until green (preflight < 1 min, signed APK + AAB archived, Firebase distribution to `testers-prod`); record run URL/result in the verification notes of `specs/079-prod-cicd-pipeline/quickstart.md`

**Checkpoint**: Documentation complete and first live run verified.

---

## Phase 7: Polish & Cross-Cutting Quality Gate

**Purpose**: Final static, test, and secret-hygiene verification before handoff and before T019.

- [X] T020 Validate YAML syntax of `.github/workflows/ci-cd-prod.yml` and `.github/workflows/ci-cd-dev.yml` (python3 `yaml.safe_load`, or `ruby -ryaml` fallback if PyYAML is unavailable) and run `git check-ignore -v .env.prod android/key.properties android/app/upload-keystore.jks android/app/src/prod/google-services.json`
- [X] T021 Run `flutter pub get`, `flutter gen-l10n`, `flutter analyze` (0 issues) and the full `flutter test` suite (100% pass, including `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart`) from the repository root
- [X] T022 Scan the working-tree diff (`git diff`) of all changed files for leaked secrets (`AIza`, `BEGIN PRIVATE KEY`, real `service_account` JSON bodies) and confirm only placeholders are present

---

## Dependencies & Execution Order

- **Phase 1 (`T001`–`T003`)**: Distinct files, fully parallel.
- **Phase 2 (`T004`)**: After Phase 1.
- **Workflow tasks** (`T006`–`T009`, `T011`–`T013`, `T015`–`T016`) all edit `.github/workflows/ci-cd-prod.yml` and MUST run sequentially.
- **Test tasks** (`T004`, `T005`, `T010`, `T014`) all edit `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` and MUST run sequentially; each story's test task precedes its workflow tasks.
- **US1 depends on US3's `preflight-secrets` job** (`needs: preflight-secrets`), so the recommended order is: Phase 1 → Phase 2 → US1 → US3 → US2 → US4 docs (`T017`, `T018`) → Phase 7 → `T019` last.
- **T017/T018** can run in parallel with any workflow task.
- **T019** requires T020–T022 green AND explicit user approval.

## Parallel Examples

- **Setup**: `T001`, `T002`, `T003` together.
- **Docs**: `T017` and `T018` together (and alongside `T006`).

## Implementation Strategy

### MVP First
1. Phase 1 Setup + Phase 2 Foundational.
2. US1 (`T005`–`T009`) plus the US3 preflight job (`T014`–`T015`) so the workflow is valid.
3. **STOP and VALIDATE** with `T020`/`T021`.

### Incremental Delivery
1. Add US2 distribution (`T010`–`T013`) and US3 cleanup (`T016`).
2. Add US4 docs (`T017`–`T018`).
3. Run Phase 7 gates, then, with user approval, `T019` live run.

## Notes

- Never print or commit secrets (`ENV_PROD_FILE`, keystore, service-account JSONs, `GOOGLE_SERVICES_JSON_PROD`).
- `flutter` commands and `git push` require `BypassSandbox: true`.
- Do not merge to `main`, push, commit, or close Notion HU 31.4 without explicit user confirmation.
- Code, workflows, tests, and commits in English; release notes and operational docs in Spanish.
