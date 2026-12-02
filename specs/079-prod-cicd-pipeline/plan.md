# Implementation Plan: Production CI/CD Pipeline on `main` (HU 31.4)

**Branch**: `079-prod-cicd-pipeline` | **Date**: 2026-12-02 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md)

**Input**: Feature specification from `/specs/079-prod-cicd-pipeline/spec.md` (Notion HU 31.4: *Pipeline CI/CD en GitHub Actions para Compilación y Despliegue de Producción en Rama `main`*).

---

## Summary

Upgrade `.github/workflows/ci-cd-prod.yml` into a two-job fail-fast production release pipeline exclusively bound to `main` (plus controlled `workflow_dispatch` with channel and track selectors). A lightweight `preflight-secrets` job validates required base and channel-scoped secrets in `< 1 minute` without touching disk or printing values; `quality-build-distribute` then enforces mandatory `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, and `flutter test` gates with zero secret bindings before materializing `.env.prod` (verified for `SUPABASE_SCHEMA=vifutbolprod` and `GOOGLE_WEB_CLIENT_ID`), `GOOGLE_SERVICES_JSON_PROD` (`com.vifutbol.vifutbol`), and release keystore credentials. Every green run compiles both signed release **APK** and **App Bundle (`.aab`)** with an automatic monotonic `--build-number` (`1000 + github.run_number`), asserts non-debug cryptographic signatures, archives both artifacts for 30 days, publishes to Firebase App Distribution by default on `push` to `main` (or Google Play Console / both / build-only via `workflow_dispatch`) with Spanish release notes, and cleans up all ephemeral secret files in an `if: always()` step. The delivery includes entrypoint unification (`lib/env/main.prod.dart` → `lib/main_prod.dart`), automated Dart workflow contract tests, secret-free operational documentation (`docs/CI_CD_PRODUCTION.md`, `README.md`, `.env.prod.example`), and end-to-end live verification on `main`.

---

## Technical Context

**Language/Version**: Dart `^3.12.0` / Flutter `3.44.0` (`stable`) · Gradle Kotlin DSL (AGP `9.1.1`, Java 17 Temurin) · GitHub Actions YAML · Python 3 (stdlib JSON/env validation)

**Primary Dependencies**: `actions/checkout@v4`, `actions/setup-java@v4`, `subosito/flutter-action@v2` (`cache: true`), `actions/upload-artifact@v4`, `firebase-tools` (`npx --yes firebase-tools appdistribution:distribute`), `r0adkll/upload-google-play@v1`, `flutter_dotenv`

**Storage**: Ephemeral CI runner files only (`.env.prod`, empty `.env.dev`, `android/app/google-services.json`, `android/app/upload-keystore.jks`, `android/key.properties`, `/tmp/firebase-sa.json`), removed/restored in `if: always()` and excluded from Git

**Testing**: `flutter analyze` (0 issues), `flutter test` (full existing suite + new `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart`), Python YAML syntax validation, `git check-ignore` hygiene verification, `keytool` keystore & post-build JAR signature checks, and live GitHub Actions execution on `main`

**Target Platform**: Android production flavor (`prod`, `applicationId: com.vifutbol.vifutbol`) generating both signed release APK (`app-prod-release.apk`) and signed release App Bundle (`app-prod-release.aab`)

**Project Type**: Mobile app + CI/CD release automation

**Performance Goals**: Missing-secret preflight failure in `< 1 minute` (`SC-003`); full cached quality gate + dual signed APK/AAB build + archival + distribution in `< 20 minutes` (`SC-004`)

**Constraints**: Zero secrets committed to Git, echoed to logs, or uploaded in artifacts (`FR-005`, `SC-005`); strict isolation from `develop` / `ci-cd-dev.yml` (`FR-001`); mandatory quality gate before credential materialization or build (`FR-003`, `SC-002`); monotonic `versionCode` across consecutive releases (`Clarification Q2`); explicit user approval required before merging `develop` into `main`

**Scale/Scope**: 1 GitHub Actions workflow upgraded (`.github/workflows/ci-cd-prod.yml`), 1 entrypoint unified (`lib/env/main.prod.dart`), 1 `.env.prod.example` updated, `.gitignore` hardened, 1 automated contract test suite added, 1 dedicated runbook (`docs/CI_CD_PRODUCTION.md`) + `README.md` CI/CD section updated, and 1 live `main` release verification

---

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle (Constitution v2.0.0) | Pre-Design | Post-Design | Verification Notes |
|---|---|---|---|
| **I. La Spec Manda (Spec-Driven Development)** | PASS | PASS | Strictly derived from [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/079-prod-cicd-pipeline/spec.md) (`FR-001`–`FR-012`, `SC-001`–`SC-006`) and all 3 resolved clarifications (`Session 2026-12-02`). |
| **II. Integridad de Datos y Fuente de Verdad Transparente** | PASS | PASS | Enforces strict environment isolation (`SUPABASE_SCHEMA=vifutbolprod`, 0-byte `.env.dev` placeholder, `com.vifutbol.vifutbol`) so PROD builds can never read or mutate DEV data. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | PASS | Mandatory `flutter pub get`, `flutter gen-l10n`, `flutter analyze`, and `flutter test` run with zero secret bindings before any release build; adds `test/unit/infrastructure/prod_cicd_workflow_contract_test.dart` to test all workflow invariants automatically. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | PASS | Unifies `lib/env/main.prod.dart` as a thin forwarder to `lib/main_prod.dart`; zero domain or presentation coupling introduced. |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | PASS | No UI or RBAC behavior altered; PROD builds preserve `showEnvironmentBanner = false` and isolated production buckets. |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | PASS | Workflow YAML, job/step names, scripts, comments, Dart code, tests, and Git commits in English; visible release notes (`release-notes.txt`, `whatsnew-es-419`, `whatsnew-es-ES`) and operational docs in Spanish. |
| **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)** | PASS | PASS | Applies privacy/zero-log-leakage rules (`FR-005`, `SC-005`), guarantees genuine release keystore signing (preventing accidental debug fallback), and preserves side-by-side installability (`com.vifutbol.vifutbol` vs `com.vifutbol.vifutbol.dev`). No UI screens modified. |

---

## Project Structure

### Documentation (this feature)

```text
specs/079-prod-cicd-pipeline/
├── spec.md                                      # Feature specification + 3 clarifications
├── checklists/
│   └── requirements.md                          # Spec quality checklist (16/16 PASS)
├── plan.md                                      # This file (/speckit-plan output)
├── research.md                                  # Phase 0 technical decisions & git audit
├── data-model.md                                # Workflow invocation, 9-secret manifest, artifacts & state flow
├── quickstart.md                                # Secret-free setup, local checks & live main runbook
├── contracts/
│   └── prod-cicd-pipeline-contract.md           # Exact YAML, validation, build, distribution & test contracts
└── tasks.md                                     # Phase 2 output (/speckit-tasks — not created yet)
```

### Source Code & CI/CD Files (repository root)

```text
.github/
└── workflows/
    ├── ci-cd-dev.yml                            # Unchanged — isolated DEV pipeline on develop
    └── ci-cd-prod.yml                           # Upgraded — 2-job fail-fast PROD pipeline on main (APK + AAB, Firebase + Play Console)

lib/
├── main_prod.dart                               # Canonical PROD entrypoint (.env.prod + EnvironmentConfig.production())
└── env/
    └── main.prod.dart                           # Refactored to thin forwarder delegating to lib/main_prod.dart

docs/
├── MOBILE_GUIDELINES.md                         # Existing mobile resilience guidelines
└── CI_CD_PRODUCTION.md                          # New — secret-free production CI/CD & release runbook (9 secrets, tracks, SHA-1/SHA-256)

test/
└── unit/
    ├── domain/
    │   └── environment_entrypoints_config_test.dart  # Existing DEV/PROD EnvironmentConfig isolation tests
    └── infrastructure/
        └── prod_cicd_workflow_contract_test.dart     # New — automated contract tests verifying ci-cd-prod.yml, .gitignore & entrypoints

.env.prod.example                                # Updated — adds GOOGLE_WEB_CLIENT_ID alongside Supabase PROD keys
.gitignore                                       # Hardened — adds android/app/src/{prod,dev}/google-services.json
README.md                                        # Updated — aligns CI/CD PROD section with 9 secrets, APK+AAB & docs/CI_CD_PRODUCTION.md
```

**Structure Decision**: Extends the existing GitHub Actions + Flutter multi-entrypoint + Android Gradle `productFlavors` architecture established in `053-cicd-android-firebase-distribution`, adding zero new runtime Dart packages and keeping `ci-cd-dev.yml` completely untouched.

---

## Complexity Tracking

> No Constitution violations. Table intentionally empty.

| Violation | Why Needed | Simpler Alternative Rejected Because |
|---|---|---|
| *(none)* | — | — |
