# Phase 0 Research: Production CI/CD Pipeline on `main` (HU 31.4)

**Feature**: `079-prod-cicd-pipeline`  
**Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md)

## Context Audit

- Existing workflow `.github/workflows/ci-cd-prod.yml` currently runs a single job building only `app-prod-release.apk` (no `.aab`), without `workflow_dispatch` inputs, without `GOOGLE_SERVICES_JSON_PROD`, without `SUPABASE_SCHEMA == vifutbolprod` or `GOOGLE_WEB_CLIENT_ID` enforcement, without automatic monotonic `--build-number`, and without Google Play Console support.
- `android/app/build.gradle.kts` already defines `productFlavors` (`dev` with `.dev` suffix; `prod` with `com.vifutbol.vifutbol`), reads `android/key.properties` for `signingConfigs.release` (with a local debug fallback when `key.properties` is absent), and applies `com.google.gms.google-services` whenever `google-services.json`, `src/dev/google-services.json`, or `src/prod/google-services.json` exists.
- Git branch inspection revealed that `main` is currently at the initial scaffold commit (`3747e70`), while all Epics through HU 31.3 (`07be21c`) reside on `develop`.

---

## Technical Decisions

### 1. Two-Job Fail-Fast Topology (`preflight-secrets` -> `quality-build-distribute`)

- **Decision**: Structure `.github/workflows/ci-cd-prod.yml` into two jobs:
  1. **`preflight-secrets`** (`runs-on: ubuntu-latest`, no checkout, no SDK setup, `< 10s` runtime): resolves `distribution_channel` (`firebase` by default on `push` to `main`; `inputs.distribution_channel` on `workflow_dispatch`: `firebase | play_console | both | none`), `play_track` (`internal | alpha | beta | production`), and `firebase_groups` (default `testers-prod`), checks non-empty presence of the 6 base secrets plus only the channel-specific secrets for the selected destination, emits `::error::Missing required GitHub Secret: <NAME>` on any absence without printing values, and exports boolean/string job outputs (`distribution_channel`, `play_track`, `firebase_groups`, `distribute_firebase`, `distribute_play`).
  2. **`quality-build-distribute`** (`needs: preflight-secrets`, `runs-on: ubuntu-latest`): runs `actions/checkout@v4`, `actions/setup-java@v4` (Temurin Java 17), `subosito/flutter-action@v2` (`3.44.0`, `stable`, `cache: true`), empty `.env.dev` / `.env.prod` placeholders, `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, and `flutter test` with **zero** `secrets.*` bound to those steps. Only after quality gates pass does it materialize and structurally validate `.env.prod`, `android/app/google-services.json`, and `android/app/upload-keystore.jks` + `android/key.properties`, compile signed APK + AAB, verify release signatures, archive artifacts, distribute to the selected channel(s), and execute an `if: always()` ephemeral cleanup step.
- **Rationale**: Satisfies both `SC-003` (missing secrets abort in `< 1 minute`) and `FR-003` / `SC-002` (quality gate runs with zero credentials materialized on disk and halts before any build or distribution on analysis/test failure) without paying double VM/SDK setup time.
- **Alternatives considered**:
  - *Single job validating secrets after `flutter test`*: Rejected because `flutter pub get` + `flutter test` takes ~2–3 minutes, violating the `< 1 minute` fail-fast requirement (`SC-003`).
  - *Three-job split (`preflight` + `quality-gate` + `build-distribute`)*: Rejected because it doubles Java/Flutter setup and `flutter pub get` overhead across a second VM.

### 2. PROD Entrypoint Unification (`lib/main_prod.dart` + `lib/env/main.prod.dart`)

- **Decision**: Keep `lib/main_prod.dart` as the canonical CI target (`-t lib/main_prod.dart`, mirroring `lib/main_dev.dart` in `ci-cd-dev.yml`) and refactor `lib/env/main.prod.dart` into a thin forwarder that delegates directly to `lib/main_prod.dart` (`Future<void> main() => prod_entrypoint.main();`).
- **Rationale**: Eliminates the historical drift between `README.md` / `.env.prod.example` (`lib/env/main.prod.dart`) and `.github/workflows/ci-cd-prod.yml` (`lib/main_prod.dart`) without breaking existing local CLI commands.
- **Alternatives considered**:
  - *Deleting `lib/env/main.prod.dart`*: Rejected to avoid breaking documented local commands and developer scripts.
  - *Maintaining two duplicate `main()` implementations*: Rejected due to long-term drift risk.

### 3. Ephemeral `GOOGLE_SERVICES_JSON_PROD` Materialization & Validation

- **Decision**: After the quality gate succeeds, write `secrets.GOOGLE_SERVICES_JSON_PROD` directly to `android/app/google-services.json` on the ephemeral runner, validate via Python `json.loads` that `project_info.project_id` is non-empty and `client[]` contains an entry with `android_client_info.package_name == "com.vifutbol.vifutbol"` plus OAuth clients (`client_type == 1` and `client_type == 3`) without logging API keys or certificate hashes, and restore/remove it in `if: always()`. Also add `android/app/src/prod/google-services.json` and `android/app/src/dev/google-services.json` to `.gitignore` for local safety.
- **Rationale**: The tracked `android/app/google-services.json` carries the local debug SHA-1 for contributor convenience, while production release-signed binaries require the release keystore SHA-1/SHA-256 registered in Firebase so Google Sign-In (`HU 31.3`) mints valid OIDC ID tokens. Overwriting `android/app/google-services.json` feeds Gradle's `processProdReleaseGoogleServices` task deterministically.
- **Alternatives considered**:
  - *Committing production release `google-services.json` into Git*: Rejected to preserve environment/secret separation required by HU 31.4 and support future multi-project Firebase separation cleanly.

### 4. Strict `.env.prod` Isolation & Content Validation (`vifutbolprod` + `GOOGLE_WEB_CLIENT_ID`)

- **Decision**: Materialize `: > .env.dev` (0-byte placeholder required by `pubspec.yaml` assets) and write `secrets.ENV_PROD_FILE` to `.env.prod`. Run a Python validator asserting:
  - `SUPABASE_URL` is non-empty, starts with `https://`, and does not contain `dev`.
  - `SUPABASE_ANON_KEY` is non-empty.
  - `SUPABASE_SCHEMA == "vifutbolprod"` (enforcing HU 31.1 isolation).
  - `GOOGLE_WEB_CLIENT_ID` is non-empty and ends with `.apps.googleusercontent.com` (enforcing HU 31.3 OIDC sign-in).
  Print only boolean presence, schema name, and key length—never raw values. Update `.env.prod.example` to include `GOOGLE_WEB_CLIENT_ID`.
- **Rationale**: Prevents silent misconfiguration where a production binary connects to `public`/`vifutboldev` or ships with non-functional Google Sign-In.
- **Alternatives considered**:
  - *`--dart-define-from-file` without `.env.prod`*: Rejected because `lib/main_prod.dart` loads `.env.prod` via `flutter_dotenv` and `pubspec.yaml` declares `.env.prod` as a bundled asset.

### 5. Monotonic Build Number Versioning (`1000 + github.run_number`)

- **Decision**: Parse `BUILD_NAME` (`X.Y.Z` before `+`) and `BASE_BUILD` (integer after `+`, currently `6`) from `pubspec.yaml`. Compute:
  - If `BASE_BUILD >= 1000`, `BUILD_NUMBER = BASE_BUILD + GITHUB_RUN_NUMBER`
  - Otherwise, `BUILD_NUMBER = 1000 + GITHUB_RUN_NUMBER`
  Pass `--build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"` identically to both `flutter build apk` and `flutter build appbundle`.
- **Rationale**: Guarantees strictly monotonic `versionCode` across consecutive Firebase App Distribution and Google Play Console uploads (`Clarification Q2`), remains immune to future semantic bumps resetting `+1` in `pubspec.yaml`, and keeps APK and AAB version metadata identical within each release run.
- **Alternatives considered**:
  - *Manual `+N` increments in `pubspec.yaml`*: Rejected in `Clarification Q2` due to human error risk on merges to `main`.
  - *Raw `github.run_number` without base offset*: Rejected because `run_number` 1–6 would collide with existing `pubspec.yaml` `1.0.0+6`.

### 6. Dual Signed Release Builds (APK + AAB) & Cryptographic Signature Verification

- **Decision**: Always compile both:
  - `flutter build apk --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"` → `build/app/outputs/flutter-apk/app-prod-release.apk`
  - `flutter build appbundle --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"` → `build/app/outputs/bundle/prodRelease/app-prod-release.aab`
  Verify keystore credentials before Gradle via `keytool -list`, verify post-build signatures on both APK and AAB via `keytool -printcert -jarfile` (failing if `Owner:` contains `Android Debug`), and archive both artifacts via `actions/upload-artifact@v4` with `retention-days: 30` and `if-no-files-found: error`.
- **Rationale**: Because `android/app/build.gradle.kts` includes a safe debug-signing fallback for local developers, post-build certificate verification guarantees CI can never silently ship a debug-signed release artifact. Always producing both artifacts satisfies `Clarification Q1`, `FR-006`, and `FR-007`.
- **Alternatives considered**:
  - *Conditional AAB build only for `play_console`*: Rejected by `Clarification Q1` and `FR-006`; always building both catches AAB packaging issues immediately.

### 7. Dual-Channel Distribution & Spanish Release Notes (`Firebase` + `Google Play Console`)

- **Decision**: Generate Spanish release notes in two formats from commit/run metadata:
  1. `release-notes.txt` (multi-line Spanish summary with Entorno, Versión `X.Y.Z (build N)`, Rama, Commit, Autor, Mensaje) for `npx --yes firebase-tools appdistribution:distribute` (`--groups "${FIREBASE_GROUPS}"`).
  2. `distribution/whatsnew/whatsnew-es-419` and `distribution/whatsnew/whatsnew-es-ES` truncated cleanly to `<= 480` UTF-8 characters for `r0adkll/upload-google-play@v1` (`packageName: com.vifutbol.vifutbol`, `releaseFiles: build/app/outputs/bundle/prodRelease/app-prod-release.aab`, `track: ${{ needs.preflight-secrets.outputs.play_track }}`, `status: completed`, `whatsNewDirectory: distribution/whatsnew`).
- **Rationale**: Google Play Console enforces a strict 500-character limit per locale and requires BCP-47 locale files (`es-419`, `es-ES`), while `firebase-tools` is already proven in `ci-cd-dev.yml` without Docker container pull overhead.
- **Alternatives considered**:
  - *`wzieba/Firebase-Distribution-Github-Action@v1`*: Rejected because Docker container actions add pull latency compared to the existing `npx --yes firebase-tools` flow already working in `ci-cd-dev.yml`.

### 8. Branch Merge & First Live `main` Verification Strategy (`FR-012`, `SC-006`)

- **Decision**: Implement and verify locally on `develop` first (`flutter analyze`, full `flutter test` including a new Dart workflow contract test `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart`, YAML syntax check, and `git check-ignore`). Then—after explicit user confirmation and verification that all 8 required default secrets (`6` base + `2` Firebase) are provisioned in GitHub Actions Secrets—merge `develop` into `main`, push `main`, and verify the live GitHub Actions execution end-to-end.
- **Rationale**: Upholds repository branch governance (never merge/push `main` without explicit approval) while fulfilling `FR-012` and `SC-006`.
- **Alternatives considered**:
  - *Temporarily triggering `ci-cd-prod.yml` on `develop`*: Rejected because it violates strict branch-to-environment isolation (`FR-001`).
