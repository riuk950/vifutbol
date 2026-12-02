# Interface Contract: Production CI/CD Pipeline (`.github/workflows/ci-cd-prod.yml`)

**Feature**: `079-prod-cicd-pipeline`  
**Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md)

---

## 1. Workflow Triggers, Inputs & Concurrency Contract

```yaml
name: CI/CD PROD - Android Release (APK & AAB) & Distribution

on:
  push:
    branches:
      - main
  workflow_dispatch:
    inputs:
      distribution_channel:
        description: 'Target distribution channel after signed PROD APK + AAB build'
        required: true
        default: 'firebase'
        type: choice
        options:
          - firebase
          - play_console
          - both
          - none
      play_track:
        description: 'Google Play Console track (used when distribution_channel is play_console or both)'
        required: true
        default: 'internal'
        type: choice
        options:
          - internal
          - alpha
          - beta
          - production
      firebase_groups:
        description: 'Firebase App Distribution tester group(s), comma-separated'
        required: false
        default: 'testers-prod'
        type: string

concurrency:
  group: ci-cd-prod-${{ github.ref }}
  cancel-in-progress: true
```

### Invariants
- `push.branches` MUST contain ONLY `main` (never `develop`).
- `.github/workflows/ci-cd-dev.yml` MUST remain isolated on `develop`.

---

## 2. Job 1 Contract: `preflight-secrets`

- **Runner**: `ubuntu-latest` (no `actions/checkout`, no Java/Flutter install — completes in `< 15s`, satisfying `SC-003` `< 1 min`).
- **Outputs**:
  - `distribution_channel`: `firebase` on `push`; `${{ inputs.distribution_channel }}` on `workflow_dispatch`.
  - `play_track`: `internal` on `push`; `${{ inputs.play_track }}` on `workflow_dispatch`.
  - `firebase_groups`: `testers-prod` on `push` (or empty input); trimmed `${{ inputs.firebase_groups }}` otherwise.
  - `distribute_firebase`: `'true'` iff `distribution_channel` is `firebase` or `both`.
  - `distribute_play`: `'true'` iff `distribution_channel` is `play_console` or `both`.
- **Presence Validation Rules**:
  - Always check non-empty presence of: `ENV_PROD_FILE`, `GOOGLE_SERVICES_JSON_PROD`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.
  - If `distribute_firebase == 'true'`, also check: `FIREBASE_SERVICE_ACCOUNT_JSON`, `FIREBASE_APP_ID_PROD`.
  - If `distribute_play == 'true'`, also check: `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON`.
  - For every missing secret, emit `::error::Missing required GitHub Secret: <SECRET_NAME>` and exit `1`.
  - NEVER echo, print, or write any secret value.

---

## 3. Job 2 Contract: `quality-build-distribute` (`needs: preflight-secrets`)

### Ordered Step Sequence

1. **Checkout & Deterministic Toolchain (`FR-010`)**:
   - `actions/checkout@v4`
   - `actions/setup-java@v4` (`distribution: temurin`, `java-version: '17'`)
   - `subosito/flutter-action@v2` (`flutter-version: '3.44.0'`, `channel: stable`, `cache: true`)
2. **Quality Gate (`FR-003`, `SC-002` — ZERO `secrets.*` bound to these steps)**:
   - Create empty `.env.dev` and `.env.prod` placeholders (`: > .env.dev`, `: > .env.prod`) for `pubspec.yaml` asset bundling.
   - Run `flutter pub get` and `flutter gen-l10n`.
   - Run `flutter analyze`.
   - Run `flutter test`.
   - Any non-zero exit code halts the job immediately with zero credentials materialized on disk and zero artifacts built.
3. **Ephemeral PROD Configuration Materialization & Structural Validation (`FR-004`, `FR-005`)**:
   - **`.env.prod`** (`ENV_PROD_FILE`): force `: > .env.dev`, write `.env.prod`, validate via Python:
     - `SUPABASE_URL` starts with `https://` and does not contain `dev`.
     - `SUPABASE_ANON_KEY` is non-empty.
     - `SUPABASE_SCHEMA == 'vifutbolprod'`.
     - `GOOGLE_WEB_CLIENT_ID` is non-empty and ends with `.apps.googleusercontent.com`.
   - **`android/app/google-services.json`** (`GOOGLE_SERVICES_JSON_PROD`): write file and validate via Python:
     - Valid JSON with non-empty `project_info.project_id`.
     - `client[]` contains an entry with `android_client_info.package_name == 'com.vifutbol.vifutbol'`.
     - That client entry contains at least one Android OAuth client (`client_type == 1`) and Web OAuth client (`client_type == 3`).
   - **Android Release Keystore** (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`):
     - Decode Base64 into `android/app/upload-keystore.jks` (assert non-empty).
     - Write `android/key.properties` (`storePassword`, `keyPassword`, `keyAlias`, `storeFile=upload-keystore.jks`).
     - Verify keystore integrity and alias via `keytool -list -keystore android/app/upload-keystore.jks -storepass "$ANDROID_KEYSTORE_PASSWORD" -alias "$ANDROID_KEY_ALIAS" >/dev/null`.
4. **Monotonic Version Resolution (`FR-006`, Clarification Q2)**:
   - Parse `version:` from `pubspec.yaml` (`<BUILD_NAME>+<BASE_BUILD>`).
   - Compute `BUILD_NUMBER = (BASE_BUILD >= 1000 ? BASE_BUILD : 1000) + GITHUB_RUN_NUMBER`.
   - Export `build_name` and `build_number` step outputs.
5. **Dual Signed Release Compilation & Signature Verification (`FR-006`)**:
   - `flutter build apk --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"`
   - `flutter build appbundle --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"`
   - Verify both `build/app/outputs/flutter-apk/app-prod-release.apk` and `build/app/outputs/bundle/prodRelease/app-prod-release.aab` exist, are non-empty, and `keytool -printcert -jarfile <file>` does NOT contain `Android Debug`.
6. **Spanish Release Notes Generation (`FR-009`)**:
   - Generate `release-notes.txt` (Spanish metadata with version, build number, branch, short SHA, author, commit subject).
   - Generate `distribution/whatsnew/whatsnew-es-419` and `distribution/whatsnew/whatsnew-es-ES` (`<= 480` UTF-8 chars).
7. **Artifact Archival (`FR-007`)**:
   - `actions/upload-artifact@v4`: `vifutbol-prod-apk-${{ github.run_number }}` (`retention-days: 30`, `if-no-files-found: error`).
   - `actions/upload-artifact@v4`: `vifutbol-prod-aab-${{ github.run_number }}` (`retention-days: 30`, `if-no-files-found: error`).
8. **Conditional Channel Distribution (`FR-008`, Clarification Q1)**:
   - **Firebase App Distribution** (`if: needs.preflight-secrets.outputs.distribute_firebase == 'true'`):
     - Validate `FIREBASE_SERVICE_ACCOUNT_JSON` (`type == 'service_account'`) & `FIREBASE_APP_ID_PROD` (`:android:`).
     - Write `/tmp/firebase-sa.json`, run `npx --yes firebase-tools appdistribution:distribute build/app/outputs/flutter-apk/app-prod-release.apk --app "$APP_ID" --groups "$FIREBASE_GROUPS" --release-notes-file release-notes.txt`.
   - **Google Play Console** (`if: needs.preflight-secrets.outputs.distribute_play == 'true'`):
     - Validate `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` (`type == 'service_account'`).
     - Run `r0adkll/upload-google-play@v1` with `serviceAccountJsonPlainText`, `packageName: com.vifutbol.vifutbol`, `releaseFiles: build/app/outputs/bundle/prodRelease/app-prod-release.aab`, `track: ${{ needs.preflight-secrets.outputs.play_track }}`, `status: completed`, `whatsNewDirectory: distribution/whatsnew`.
9. **Guaranteed Ephemeral Cleanup (`FR-005`, `SC-005`)**:
   - `if: always()` step removing `/tmp/firebase-sa.json`, `android/key.properties`, `android/app/upload-keystore.jks`, `.env.prod`, `.env.dev`, and restoring `android/app/google-services.json`.

---

## 4. Entrypoint & `.gitignore` Contracts

- `lib/main_prod.dart` remains the canonical PROD entrypoint (`dotenv.load(fileName: '.env.prod', isOptional: true)` + `EnvironmentConfig.production()`).
- `lib/env/main.prod.dart` delegates directly to `package:vifutbol/main_prod.dart` so both paths behave identically.
- `.env.prod.example` documents all 4 required PROD keys (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SCHEMA=vifutbolprod`, `GOOGLE_WEB_CLIENT_ID`) with placeholder values only.
- `.gitignore` excludes `.env`, `.env.*`, `android/key.properties`, `*.jks`, `*.keystore`, `android/app/src/prod/google-services.json`, and `android/app/src/dev/google-services.json`.

---

## 5. Automated Contract Test Suite Contract

`test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` runs under `flutter test` and asserts:
1. Trigger isolation (`main` only on `ci-cd-prod.yml`, `develop` only on `ci-cd-dev.yml`, `workflow_dispatch` inputs `distribution_channel` and `play_track`).
2. Concurrency group with `cancel-in-progress: true`.
3. Two-job fail-fast dependency (`preflight-secrets` -> `quality-build-distribute`) and mandatory quality gate (`flutter pub get`, `flutter gen-l10n`, `flutter analyze`, `flutter test`).
4. All 9 secret names validated according to channel without secret-value echoing.
5. `.env.prod` validation enforces `vifutbolprod` and `GOOGLE_WEB_CLIENT_ID`; `GOOGLE_SERVICES_JSON_PROD` validation enforces `com.vifutbol.vifutbol`.
6. Both signed APK and signed AAB builds present with `--flavor prod -t lib/main_prod.dart --build-name` and `--build-number`, plus post-build `Android Debug` rejection check and `actions/upload-artifact@v4`.
7. Both Firebase App Distribution and `r0adkll/upload-google-play@v1` distribution steps plus `if: always()` cleanup step present.
8. `.gitignore`, `.env.prod.example`, and `lib/env/main.prod.dart` delegation invariants hold.
