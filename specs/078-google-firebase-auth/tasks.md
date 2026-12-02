---
description: "Task list for HU 31.3: Inicio de Sesión con Google a través de Firebase Authentication"
---

# Tasks: Inicio de Sesión con Google a través de Firebase Authentication

**Input**: Design documents from `/specs/078-google-firebase-auth/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/google-firebase-auth-contract.md`, `quickstart.md`

**Tests**: Isolated repository, controller, and responsive (`320×640 @ 1.3x`) widget tests plus static secret audit and live GoTrue Google OAuth provider verification are included per `plan.md`, `quickstart.md`, and Notion HU 31.3 acceptance criteria.

**Organization**: Tasks are grouped by user story (`US1`–`US4`) and cross-cutting verification so each increment is independently testable.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`, `[US4]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Dependencies, Localization & Server Guide)

**Purpose**: Install Firebase + Google Sign-In dependencies, prepare localized Spanish UI strings, and document server-side Google OAuth configuration.

- [X] T001 Add `firebase_core`, `firebase_auth`, and `google_sign_in` dependencies to `pubspec.yaml`, run `flutter pub get`, and note the resolved `google_sign_in` major API (`^6.x` vs `^7.x`) so `DefaultGoogleFirebaseAuthDataSource` binds cleanly behind `GoogleFirebaseAuthDataSource`
- [X] T002 [P] Add 4 Spanish l10n keys (`authContinueWithGoogle`: `"Continuar con Google"`, `authErrorGoogleOffline`: `"No hay conexión a internet para iniciar sesión con Google."`, `authErrorGoogleUnavailable`: `"El inicio de sesión con Google no está disponible en este dispositivo en este momento."`, `authErrorGoogleFailed`: `"No se pudo completar el inicio de sesión con Google. Intenta nuevamente."`) to `lib/l10n/app_es.arb` and regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart` via `flutter gen-l10n`
- [X] T003 [P] Document secret-free Oracle Cloud GoTrue Google OAuth settings (`GOTRUE_EXTERNAL_GOOGLE_ENABLED=true`, `GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID`, `GOTRUE_EXTERNAL_GOOGLE_SECRET`, `GOTRUE_EXTERNAL_SKIP_NONCE_CHECK=true`) and Android/iOS Firebase setup steps in `supabase/auth/README.md`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Establish environment configuration, repository interface contract, decoupled Firebase + Google Sign-In adapter, and safe app bootstrap before implementing user stories.

**⚠️ CRITICAL**: No user story phase is complete until these domain, bootstrap, and port primitives are in place.

- [X] T004 [P] Add `GoogleAuthConfig` (`webClientId`, `iosClientId`, non-secret `toSafeDiagnosticMap`) reading `GOOGLE_WEB_CLIENT_ID` / `GOOGLE_IOS_CLIENT_ID` inside `EnvironmentConfig` in `lib/domain/entities/app_environment.dart`
- [X] T005 [P] Add `Future<AuthSession?> signInWithGoogle();` to `AuthRepository` in `lib/domain/repositories/auth_repository.dart`
- [X] T006 Create `GoogleFederatedCredentials` (redacting `idToken` and `accessToken` in `toString()`) and injectable `GoogleFirebaseAuthDataSource` (`authenticate()`, `signOut()`) + `DefaultGoogleFirebaseAuthDataSource` (`GoogleSignIn` matching resolved `google_sign_in` API + `FirebaseAuth`) inside `lib/infrastructure/auth/google_firebase_auth_data_source.dart` (`depends on T001`, `T004`)
- [X] T007 Update `lib/app_bootstrap.dart` to call `Firebase.initializeApp()` inside a test-safe `try/catch` guard and wire `GoogleFirebaseAuthDataSource` into `SupabaseAuthRepository` in `lib/application/providers/auth_providers.dart` (`depends on T001`, `T006`)

**Checkpoint**: Domain config, `AuthRepository` contract, `GoogleFirebaseAuthDataSource` port, and guarded bootstrap are ready.

---

## Phase 3: User Story 1 - Registro e inicio de sesión con Google para usuario nuevo (Priority: P1) 🎯 MVP

**Goal**: Enable new users to tap **"Continuar con Google"** on `WelcomeAuthScreen`, authenticate via Google + Firebase, exchange the Google OIDC ID token with Supabase (`signInWithIdToken`), auto-create `user_accounts` prefilled with verified email, full name, and initial Google avatar (`photo_url`), and enter `RoleOnboardingScreen` under single-flight protection.

**Independent Test**: Stub `GoogleFirebaseAuthDataSource.authenticate()` with a new user's `GoogleFederatedCredentials`, tap `Key('auth_google_sign_in_button')` in `WelcomeAuthScreen`, confirm `signInWithIdToken(provider: OAuthProvider.google, ...)` executes once (single-flight), initial `user_accounts` row receives `photo_url` + verified email, and `AuthController` transitions to `AuthStatus.needsOnboarding` (`RoleOnboardingScreen`).

### Implementation for User Story 1

- [X] T008 [US1] Implement `signInWithGoogle()` in `lib/infrastructure/auth/supabase_auth_repository.dart` (`_ensureConnectivity`, `googleAuthDataSource.authenticate()`, `client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: creds.idToken, accessToken: creds.accessToken)`, `_ensureProfileForUser` with `fallbackPhotoUrl` seeding `photo_url` on new profile inserts, and `_saveSessionToCache`) plus offline/local fallback `signInWithGoogle()` in `lib/infrastructure/auth/local_auth_repository.dart` (`depends on T005`, `T006`)
- [X] T009 [US1] Add `signInWithGoogle()` to `lib/application/use_cases/authenticate_user_use_case.dart` and `lib/application/controllers/auth_controller.dart` enforcing single-flight `isSubmitting` (not blocked by password `isLockedOut`, clearing `failedAttempts`/`lockedUntil` on success) and transitioning new users (`onboardingCompleted == false`) to `AuthStatus.needsOnboarding` (`depends on T005`, `T008`)
- [X] T010 [US1] Add the Google Sign-In button (`Key('auth_google_sign_in_button')`, `>= 44×44` dp touch target, crisp `CustomPaint` Google `G` emblem, `l10n.authContinueWithGoogle`, disabled only while `authState.isSubmitting`, `0` overflows at `320×640 @ 1.3x`) in `lib/presentation/auth/welcome_auth_screen.dart` (`depends on T002`, `T009`)

**Checkpoint**: User Story 1 (`MVP`) new-user Google sign-in → initial profile (`photo_url`) → role onboarding flow works cleanly end-to-end.

---

## Phase 4: User Story 2 - Acceso directo de usuario recurrente y vinculación de cuenta existente (Priority: P1)

**Goal**: Hydrate returning onboarded Google users directly to `AppShellScreen` with preserved active/authorized roles and automatically link Google sign-ins matching an existing email/password account (even if pending email confirmation) without duplicating `user_accounts` rows or overwriting existing custom avatars.

**Independent Test**: Invoke `signInWithGoogle()` for an existing `user_accounts` row having `onboarding_completed = true`, `active_role = 'coach'`, and a custom `photo_url`, confirming `AuthController` transitions directly to `AuthStatus.authenticated` with all roles intact and `photo_url` NOT overwritten.

### Implementation for User Story 2

- [X] T011 [US2] Harden existing/linked account profile resolution in `SupabaseAuthRepository._ensureProfileForUser` (`lib/infrastructure/auth/supabase_auth_repository.dart`) and `AuthController.signInWithGoogle()` (`lib/application/controllers/auth_controller.dart`) so existing rows preserve `full_name`, `active_role`, `authorized_roles`, `onboarding_completed`, and custom `photo_url` untouched while routing directly to `AuthStatus.authenticated` when onboarded (`depends on T008`, `T009`)

**Checkpoint**: Returning and email-linked Google users preserve existing roles/avatars and land directly in `AppShellScreen`.

---

## Phase 5: User Story 3 - Manejo resiliente de cancelación, falta de conexión y errores (Priority: P1)

**Goal**: Treat manual dismissal of the Google account chooser cleanly as a non-error cancellation preserving drafts (`draftEmail`, `draftFullName`), abort offline attempts before invoking native UI without incrementing brute-force `failedAttempts`, and present sanitized Spanish errors for transient/network issues.

**Independent Test**: Simulate (a) `authenticate()` returning `null`, (b) offline `ConnectivityRepository`, and (c) provider `AuthException` / network error; confirm zero error banner on cancel, immediate Spanish offline notice offline, and `failedAttempts == 0` across all three cases.

### Implementation for User Story 3

- [X] T012 [US3] Implement clean non-error dismissal (`null` return restores idle UI, sets `lastFailure: () => null`, preserves `draftEmail`/`draftFullName`), offline pre-check (`OfflineAuthOperationFailure`), and sanitized Spanish exception mapping (`GoogleSignInException`, `PlatformException`, `AuthException`) without incrementing `failedAttempts` across `lib/infrastructure/auth/google_firebase_auth_data_source.dart`, `lib/infrastructure/auth/supabase_auth_repository.dart`, and `lib/application/controllers/auth_controller.dart` (`depends on T006`, `T008`, `T009`)

**Checkpoint**: Cancellation, offline mode, double-tap protection, and transient errors behave deterministically in Spanish.

---

## Phase 6: User Story 4 - Cierre de sesión y eliminación de cuenta coherentes + Activación en vivo (Priority: P1)

**Goal**: Revoke Supabase, FirebaseAuth, GoogleSignIn, and local cache together on `signOut()` and `deleteAccount()`, configure Android/iOS Firebase artifacts for DEV/PROD isolation, and activate live Google OAuth credentials on Oracle Cloud GoTrue.

**Independent Test**: Call `signOut()` and `deleteAccount()` confirming `GoogleFirebaseAuthDataSource.signOut()` is invoked alongside `SupabaseClient.auth.signOut()` and cache clear; verify Android & iOS configs compile and Oracle Cloud `/auth/v1/settings` returns `external.google == true`.

### Implementation for User Story 4

- [X] T013 [US4] Update `signOut()` and `deleteAccount()` in `lib/infrastructure/auth/supabase_auth_repository.dart` to perform best-effort `googleAuthDataSource.signOut()` (`FirebaseAuth.signOut()` + `GoogleSignIn.signOut()`) in coordination with `client.auth.signOut()` and Hive cache clearing (`depends on T006`, `T008`)
- [X] T014 [US4] Configure native Firebase & Google Sign-In platform artifacts (`android/settings.gradle.kts`, conditional `com.google.gms.google-services` plugin application in `android/app/build.gradle.kts` when `google-services.json` exists, `google-services.json`, `ios/Podfile` `platform :ios, '13.0'`, `ios/Runner/GoogleService-Info.plist`, `ios/Runner/Info.plist` `REVERSED_CLIENT_ID`, public `GOOGLE_WEB_CLIENT_ID` in `.env.dev`/`.env.prod`) and enable live Google OAuth provider (`GOTRUE_EXTERNAL_GOOGLE_ENABLED=true`, `GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID`, `GOTRUE_EXTERNAL_GOOGLE_SECRET`, `GOTRUE_EXTERNAL_SKIP_NONCE_CHECK=true`) on Oracle Cloud (`/home/ubuntu/supabase/docker/.env` and `docker-compose.yml`), recreate `supabase-auth`, and verify `/auth/v1/health` (`200`) + `/auth/v1/settings` (`external.google == true`) (`depends on T003`, `T004`, `T007`)

**Checkpoint**: Tri-layer logout, mobile flavor configs, and live Oracle Cloud Google OAuth provider are configured and verified.

---

## Phase 7: Automated Tests, Security Audit & Verification Gate

**Purpose**: Full isolated test coverage, zero-secret/token audit, static analysis, full regression gate, and live backend provider check.

- [X] T015 [P] Expand `test/infrastructure/supabase_auth_repository_test.dart`, `test/infrastructure/local_auth_repository_test.dart`, `test/domain/environment_config_test.dart` (`GoogleAuthConfig` DEV/PROD & redaction), and `test/unit/application/supabase_bootstrap_resilience_test.dart` (`Firebase.initializeApp()` guarded fallback) covering `signInWithGoogle()` (new user + `photo_url` seeding, returning/linked user non-overwrite, manual cancel `null`, offline `OfflineAuthOperationFailure`, token redaction in `GoogleFederatedCredentials.toString()`, and `signOut()`/`deleteAccount()` calling `googleAuthDataSource.signOut()`) (`depends on T004`, `T007`, `T008`, `T011`, `T012`, `T013`)
- [X] T016 [P] Expand `test/application/auth_controller_test.dart` covering single-flight `signInWithGoogle()`, new-user `AuthStatus.needsOnboarding`, returning-user `AuthStatus.authenticated`, cancel preserving drafts with `lastFailure == null`, and offline/error NOT incrementing `failedAttempts` (`depends on T009`, `T011`, `T012`)
- [X] T017 [P] Expand `test/presentation/auth_flow_widget_test.dart` testing `Key('auth_google_sign_in_button')` Spanish label `"Continuar con Google"`, `>= 44×44` dp touch target, tap calling `signInWithGoogle()`, cancel/offline feedback, and `0` `RenderFlex` overflows at `320×640 @ 1.3x` (`depends on T010`, `T012`)
- [X] T018 Run static secret audit (`0` `GOCSPX-` secrets, `0` private keys, `0` logged `idToken`/`accessToken` across `lib/`, `.env*`, `android/`, `ios/`, `supabase/`), run `flutter gen-l10n`, `flutter analyze` (`0` issues), full `flutter test` suite (`100%` pass), and verify live Oracle Cloud GoTrue `/auth/v1/settings` (`depends on T014`–`T017`)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately (`T001` pubspec first or alongside `T002` ARB + `T003` README).
- **Phase 2 (Foundational)**: `T004`, `T005` run in parallel immediately; `T006` follows `T001`/`T004`; `T007` follows `T001`/`T006`; **blocks** Phases 3–6.
- **Phase 3 (US1 - MVP)**: `T008` → `T009` → `T010`.
- **Phase 4 (US2)**: `T011` (`depends on T008`, `T009`).
- **Phase 5 (US3)**: `T012` (`depends on T006`, `T008`, `T009`).
- **Phase 6 (US4)**: `T013` (tri-layer signOut/deleteAccount) and `T014` (native Android/iOS Firebase files + Oracle Cloud GoTrue Google OAuth activation once operator supplies Firebase config / Web OAuth Client ID & Secret).
- **Phase 7 (Verification)**: `T015`, `T016`, `T017` run in parallel after `T008`–`T013`; `T018` executes final gate after `T014`–`T017`.

### Parallel Opportunities

- **Setup**: `T002` (`app_es.arb`) + `T003` (`supabase/auth/README.md`) alongside/after `T001`.
- **Foundational**: `T004` (`app_environment.dart`) + `T005` (`auth_repository.dart`).
- **Tests**: `T015` (repository tests) + `T016` (`AuthController` tests) + `T017` (`WelcomeAuthScreen` widget tests).

---

## Parallel Example: Foundational & Test Phases

```bash
# Foundational in parallel:
Task: "T004 GoogleAuthConfig in lib/domain/entities/app_environment.dart"
Task: "T005 signInWithGoogle() contract in lib/domain/repositories/auth_repository.dart"

# Test suites in parallel after T013:
Task: "T015 Infrastructure signInWithGoogle + tri-layer logout tests"
Task: "T016 AuthController signInWithGoogle unit tests"
Task: "T017 WelcomeAuthScreen Google button & 320x640@1.3x widget tests"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`–`T003`).
2. Complete **Phase 2: Foundational** (`T004`–`T007`).
3. Complete **Phase 3: User Story 1** (`T008`–`T010`).
4. **STOP and VALIDATE**: Confirm **"Continuar con Google"** button, new-user `signInWithIdToken`, `photo_url` seeding, and navigation to role onboarding work in isolation.

### Incremental Delivery

1. Deliver **US1 (MVP)**: Google Sign-In + Firebase + Supabase OIDC exchange for new users (`T008`–`T010`).
2. Deliver **US2**: Returning & email-linked user hydration without duplicate profiles or overwriting custom avatars (`T011`).
3. Deliver **US3**: Clean non-error cancel, offline guard, single-flight lock, and Spanish error messages (`T012`).
4. Deliver **US4**: Tri-layer `signOut`/`deleteAccount` revocation + live Android/iOS/Oracle Cloud GoTrue Google OAuth activation (`T013`–`T014`).
5. Finish **Phase 7**: Isolated tests + zero-secret audit + `flutter analyze` + `flutter test` + live `/auth/v1/settings` check (`T015`–`T018`).
