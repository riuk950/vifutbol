# Data Model: Production CI/CD Pipeline on `main` (HU 31.4)

**Feature**: `079-prod-cicd-pipeline`  
**Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md)

This feature introduces operational CI/CD configuration entities (no database tables or persistent app models are modified). Below are the canonical entities, schemas, validation rules, and lifecycle transitions.

---

## 1. `ProdWorkflowInvocation`

Represents a single GitHub Actions execution of `.github/workflows/ci-cd-prod.yml`.

| Field | Type | Source / Default | Validation Rules |
|---|---|---|---|
| `trigger` | Enum (`push`, `workflow_dispatch`) | GitHub event | `push` restricted exclusively to `branches: [main]` |
| `concurrency_group` | String | `ci-cd-prod-${{ github.ref }}` | `cancel-in-progress: true` |
| `distribution_channel` | Enum (`firebase`, `play_console`, `both`, `none`) | `firebase` on `push`; `inputs.distribution_channel` on `workflow_dispatch` | Must match one of the 4 allowed values |
| `play_track` | Enum (`internal`, `alpha`, `beta`, `production`) | `internal` on `push`; `inputs.play_track` on `workflow_dispatch` | Used only when `distribution_channel` is `play_console` or `both` |
| `firebase_groups` | String (comma-separated) | `testers-prod` (or `inputs.firebase_groups`) | Trimmed non-empty fallback to `testers-prod` |
| `distribute_firebase` | Boolean string (`true`/`false`) | `true` iff `distribution_channel` in `{firebase, both}` | Exported from `preflight-secrets` job |
| `distribute_play` | Boolean string (`true`/`false`) | `true` iff `distribution_channel` in `{play_console, both}` | Exported from `preflight-secrets` job |
| `build_name` | SemVer String (`X.Y.Z`) | Parsed from `pubspec.yaml` `version:` before `+` | Non-empty semantic version (currently `1.0.0`) |
| `build_number` | Positive Integer | `max(1000, base_build) + github.run_number` (using `1000 + run_number` while `base_build < 1000`) | Strictly monotonic across consecutive runs (`>= 1001`) |

---

## 2. `ProdSecretsManifest`

Defines the 9 GitHub Actions Repository Secrets, their scope, ephemeral materialization target, validation rules, and cleanup guarantees.

| # | Secret Name | Required When | Ephemeral Runner Path | Validation Rules (Zero Value Logging) | Cleanup (`if: always()`) |
|---|---|---|---|---|---|
| 1 | `ENV_PROD_FILE` | Always (Base) | `.env.prod` (`.env.dev` forced to 0 bytes) | Non-empty; `SUPABASE_URL` valid `https://` without `dev`; `SUPABASE_ANON_KEY` non-empty; `SUPABASE_SCHEMA == "vifutbolprod"`; `GOOGLE_WEB_CLIENT_ID` ends with `.apps.googleusercontent.com` | `rm -f .env.prod .env.dev` |
| 2 | `GOOGLE_SERVICES_JSON_PROD` | Always (Base) | `android/app/google-services.json` | Valid JSON; `project_info.project_id` non-empty; `client[]` contains `package_name == "com.vifutbol.vifutbol"` with `oauth_client` (`client_type == 1` & `client_type == 3`) | `git checkout -- android/app/google-services.json \|\| rm -f android/app/google-services.json` |
| 3 | `ANDROID_KEYSTORE_BASE64` | Always (Base) | `android/app/upload-keystore.jks` | Valid Base64; decoded file size `> 0` bytes; readable by `keytool -list` | `rm -f android/app/upload-keystore.jks` |
| 4 | `ANDROID_KEYSTORE_PASSWORD` | Always (Base) | `android/key.properties` (`storePassword`) | Non-empty; accepted by `keytool -list` | `rm -f android/key.properties` |
| 5 | `ANDROID_KEY_PASSWORD` | Always (Base) | `android/key.properties` (`keyPassword`) | Non-empty | `rm -f android/key.properties` |
| 6 | `ANDROID_KEY_ALIAS` | Always (Base) | `android/key.properties` (`keyAlias`) | Non-empty; alias exists inside decoded keystore | `rm -f android/key.properties` |
| 7 | `FIREBASE_SERVICE_ACCOUNT_JSON` | `distribution_channel` in `{firebase, both}` | `/tmp/firebase-sa.json` | Valid JSON with `type == "service_account"` and non-empty `project_id` | `rm -f /tmp/firebase-sa.json` |
| 8 | `FIREBASE_APP_ID_PROD` | `distribution_channel` in `{firebase, both}` | Step env only (no file) | Matches `1:<project_number>:android:<app_hash>` | Unset at step exit |
| 9 | `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` | `distribution_channel` in `{play_console, both}` | Action memory only (no repo file) | Valid JSON with `type == "service_account"` | Unset at step exit |

---

## 3. `SignedReleaseArtifact`

Represents each production release binary produced on every green run.

| Artifact Type | Build Command | Output Path | Artifact Upload Name | Retention | Signing & Package Assertions |
|---|---|---|---|---|---|
| **Release APK** | `flutter build apk --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"` | `build/app/outputs/flutter-apk/app-prod-release.apk` | `vifutbol-prod-apk-${{ github.run_number }}` | `30` days (`if-no-files-found: error`) | File exists, size `> 0`, `keytool -printcert -jarfile` Owner does NOT contain `Android Debug` |
| **Release AAB** | `flutter build appbundle --release --flavor prod -t lib/main_prod.dart --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"` | `build/app/outputs/bundle/prodRelease/app-prod-release.aab` | `vifutbol-prod-aab-${{ github.run_number }}` | `30` days (`if-no-files-found: error`) | File exists, size `> 0`, `keytool -printcert -jarfile` Owner does NOT contain `Android Debug` |

---

## 4. `SpanishReleaseNotesPayload`

| Target Channel | File Path | Language | Size Constraint | Content Fields |
|---|---|---|---|---|
| **Firebase App Distribution** | `release-notes.txt` | Spanish (`es`) | Multi-line text | `Entorno: PROD (com.vifutbol.vifutbol)`, `Versión: X.Y.Z (build N)`, `Rama`, `Commit`, `Autor`, `Mensaje` |
| **Google Play Console** | `distribution/whatsnew/whatsnew-es-419` & `distribution/whatsnew/whatsnew-es-ES` | Spanish (`es-419`, `es-ES`) | `<= 480` UTF-8 chars (hard Google Play cap is `500`) | `Versión X.Y.Z (build N) — <resumen de cambios>` cleanly truncated |

---

## 5. Pipeline State Transitions

```text
Triggered (push:main | workflow_dispatch)
  │
  ├─► [Job 1: preflight-secrets (<1 min)]
  │     ├─ Missing required secret for selected channel ──► FAILED (::error::Missing required GitHub Secret: <NAME>, 0 artifacts)
  │     └─ All required secrets present ──────────────────► PREFLIGHT_PASSED
  │
  └─► [Job 2: quality-build-distribute (needs: preflight-secrets)]
        ├─ Quality Gate (pub get, gen-l10n, analyze, test; 0 secrets bound)
        │    ├─ Any error/warning/test failure ───────────► FAILED (0 credentials materialized, 0 artifacts)
        │    └─ 100% Green ───────────────────────────────► QUALITY_PASSED
        ├─ Materialize & Validate (.env.prod, google-services.json, keystore + keytool)
        ├─ Compute Monotonic Version (BUILD_NAME + BUILD_NUMBER)
        ├─ Build & Signature-Verify Dual Artifacts (APK + AAB)
        ├─ Generate Spanish Release Notes (release-notes.txt + whatsnew-es-419/es-ES)
        ├─ Archive Artifacts (APK + AAB, 30-day retention)
        ├─ Conditional Publish
        │    ├─ distribute_firebase == 'true' ────────────► Firebase App Distribution (APK)
        │    └─ distribute_play == 'true' ────────────────► Google Play Console (AAB, play_track)
        └─ Always Cleanup (if: always()) ─────────────────► Ephemeral secrets removed / restored
```
