# Quickstart Validation Guide: Production CI/CD Pipeline on `main` (HU 31.4)

**Feature**: `079-prod-cicd-pipeline`  
**Date**: 2026-12-02  
**Related Artifacts**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/data-model.md) · [prod-cicd-pipeline-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/contracts/prod-cicd-pipeline-contract.md)

---

## 1. Prerequisites — GitHub Actions Secrets Checklist

Configure the following secrets under **GitHub Repository → Settings → Secrets and variables → Actions** (never commit any real value to Git):

### Required for Default `push` to `main` (Base + Firebase App Distribution — 8 Secrets)
1. `ENV_PROD_FILE` — Full multiline `.env.prod` containing `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SCHEMA=vifutbolprod`, and `GOOGLE_WEB_CLIENT_ID`.
2. `GOOGLE_SERVICES_JSON_PROD` — Full `google-services.json` downloaded from Firebase Console **after** adding the **release keystore** SHA-1 and SHA-256 fingerprints to Android app `com.vifutbol.vifutbol`.
3. `ANDROID_KEYSTORE_BASE64` — Single-line Base64 of `upload-keystore.jks`.
4. `ANDROID_KEYSTORE_PASSWORD` — Keystore password (`storePassword`).
5. `ANDROID_KEY_PASSWORD` — Key alias password (`keyPassword`).
6. `ANDROID_KEY_ALIAS` — Key alias (e.g., `upload`).
7. `FIREBASE_SERVICE_ACCOUNT_JSON` — Service Account JSON with **Firebase App Distribution Admin** role.
8. `FIREBASE_APP_ID_PROD` — Firebase Android App ID for `com.vifutbol.vifutbol` (format `1:<project_number>:android:<hash>`).

### Optional until Manual Play Console Publishing (1 Secret)
9. `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` — Google Play Android Developer Service Account JSON (required only when running `workflow_dispatch` with `distribution_channel=play_console` or `both`).

---

## 2. Preparing `GOOGLE_SERVICES_JSON_PROD` with Release Fingerprints

1. Extract the release keystore SHA-1 and SHA-256 fingerprints locally:
   ```bash
   keytool -list -v -keystore /path/to/upload-keystore.jks -alias upload
   ```
2. Open **Firebase Console → Project Settings → Your Apps → `com.vifutbol.vifutbol` → Add fingerprint** and register both the release **SHA-1** and **SHA-256**.
3. Download the updated `google-services.json` and paste its full JSON contents into the GitHub Secret `GOOGLE_SERVICES_JSON_PROD`.

---

## 3. Local Pre-Merge Validation Commands

Run from repository root before merging to `main`:

```bash
# 1. Verify YAML syntax of both workflows
python3 -c "import yaml; yaml.safe_load(open('.github/workflows/ci-cd-prod.yml')); yaml.safe_load(open('.github/workflows/ci-cd-dev.yml')); print('YAML OK')"

# 2. Verify secret-file hygiene in .gitignore
git check-ignore -v .env.prod android/key.properties android/app/upload-keystore.jks android/app/src/prod/google-services.json

# 3. Run full Flutter quality gate (includes prod_cicd_workflow_contract_test.dart)
flutter pub get
flutter gen-l10n
flutter analyze
flutter test
```

**Expected outcomes**:
- `YAML OK` with exit code `0`.
- All 4 secret paths matched by `.gitignore`.
- `flutter analyze` exits `0` with `No issues found!`.
- `flutter test` exits `0` with 100% passing tests (including all new PROD CI/CD contract tests).

---

## 4. Live `main` End-to-End Verification Scenarios

### Scenario A — Default Automatic Release on `push` to `main` (`FR-001`, `FR-012`, `SC-006`)
1. After user approval, merge the verified release branch (`develop`) into `main` and push `origin main`.
2. Open **GitHub → Actions → CI/CD PROD - Android Release (APK & AAB) & Distribution**.
3. Confirm:
   - `preflight-secrets` completes in `< 1 min` (green) with `distribution_channel=firebase`.
   - `quality-build-distribute` passes `flutter analyze` & `flutter test`, materializes `.env.prod` (`SUPABASE_SCHEMA=vifutbolprod`) & `google-services.json`, compiles signed `app-prod-release.apk` and `app-prod-release.aab` with monotonic `--build-number` (`1000 + run_number`), passes release certificate check (not `Android Debug`), uploads both 30-day artifacts, distributes APK to `testers-prod` with Spanish release notes, and cleans up ephemeral credentials.

### Scenario B — Manual Dispatch to Google Play Console or Build-Only (`FR-001`, `FR-008`)
1. Open **GitHub → Actions → CI/CD PROD - Android Release (APK & AAB) & Distribution → Run workflow** on `main`.
2. Choose:
   - `distribution_channel = none` to compile & archive signed APK + AAB without publishing, OR
   - `distribution_channel = play_console` (or `both`) with `play_track = internal | alpha | beta | production` once `PLAY_CONSOLE_SERVICE_ACCOUNT_JSON` is configured.
3. Confirm only the selected channel(s) run and that Spanish `whatsnew-es-419` / `whatsnew-es-ES` notes are uploaded to Google Play Console.

---

## 5. Live Verification Record (`T019`)

- **Date**: `2026-12-02`
- **Workflow Run**: `#46971095830` (`run_number: 4`, commit `39ed858` on `main`, `event: push`)
- **URL**: `https://github.com/riuk950/vifutbol/actions/runs/46971095830`
- **Duration**: `12m 16s` (`21:08:41Z` → `21:20:57Z`, well within `SC-004` `< 20 min`)
- **Result**: **SUCCESS** (`Preflight PROD Secrets & Channel Resolution` + `Quality Gate, Build Signed APK & AAB, and Distribute PROD`)
- **Verified Artifacts**:
  - `vifutbol-prod-apk-4` (`56,473,584` bytes, non-debug release signature verified)
  - `vifutbol-prod-aab-4` (`91,707,515` bytes, non-debug release signature verified)
- **Distribution**: Signed PROD APK (`1.0.0+1004`) distributed to Firebase App Distribution group `testers-prod` with Spanish release notes, and ephemeral credentials cleaned up (`if: always()`).
