# Phase 0 Research: Inicio de Sesión con Google vía Firebase Authentication + Supabase OIDC

**Feature**: `078-google-firebase-auth` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/078-google-firebase-auth/spec.md)

## R1 — Hybrid Firebase Authentication + Supabase OIDC Exchange (`signInWithIdToken`)

- **Decision**: Authenticate the user natively through `google_sign_in` (`GoogleSignIn.instance` / `GoogleSignIn`), pass the Google OAuth credentials (`accessToken`, `idToken`) into `firebase_auth` (`FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(...))`), and exchange the **Google OIDC `idToken`** (not the Firebase ID token) with Oracle Cloud Supabase GoTrue via `client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: googleIdToken, accessToken: googleAccessToken)`. On Oracle Cloud GoTrue (`supabase/gotrue:v2.189.0`), enable `GOTRUE_EXTERNAL_GOOGLE_ENABLED=true`, configure the Google Web/iOS/Android OAuth client IDs in `GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID`, set `GOTRUE_EXTERNAL_GOOGLE_SECRET` exclusively on server `.env`, and set `GOTRUE_EXTERNAL_SKIP_NONCE_CHECK=true` for native mobile Sign-In compatibility.
- **Rationale**:
  1. Meets Notion HU 31.3's explicit Firebase Authentication (`firebase_core` + `firebase_auth` + `google_sign_in`) requirement while preserving ViFutbol's authoritative Postgres/RLS security model in `vifutboldev.user_accounts` and `vifutbolprod.user_accounts` anchored on `auth.uid()`.
  2. GoTrue natively verifies Google OIDC ID tokens (`https://accounts.google.com`) via `POST /auth/v1/token?grant_type=id_token`, automatically creates or links the `auth.users` identity by verified email (`email_confirmed_at` set automatically, satisfying Clarified Decision Q2 Option A without duplicating users), and returns a standard Supabase JWT usable across every PostgREST query, RPC (`complete_role_profile`, `delete_my_account`), and Storage bucket RLS policy.
  3. Requiring `serverClientId` (Google Web OAuth Client ID) on Android guarantees `GoogleSignInAuthentication.idToken` is always issued by Play Services.
- **Alternatives considered**:
  - *Pure browser OAuth PKCE redirect (`signInWithOAuth(OAuthProvider.google)`)*: Rejected because HU 31.3 mandates native Firebase Authentication + Google Sign-In picker UX rather than external browser tabs.
  - *Signing into Supabase using Firebase's own ID token*: Rejected because GoTrue's `signInWithIdToken` only supports OIDC `OAuthProvider.google` tokens issued with Google's `aud`/`iss` claims (`accounts.google.com`); passing a Firebase JWT fails audience verification.

## R2 — Decoupled `GoogleFirebaseAuthDataSource` & Safe Bootstrap Initialization

- **Decision**: Introduce an injectable port `GoogleFirebaseAuthDataSource` in `lib/infrastructure/auth/google_firebase_auth_data_source.dart` exposing `Future<GoogleFederatedCredentials?> authenticate()` and `Future<void> signOut()`, with a concrete `DefaultGoogleFirebaseAuthDataSource` encapsulating `GoogleSignIn`, `FirebaseAuth`, and `GoogleSignInException`/PlatformException mapping. Update `lib/app_bootstrap.dart` to initialize `Firebase.initializeApp()` inside a guarded `try/catch` (skipping cleanly when platform config files are absent in headless tests).
- **Rationale**:
  1. Preserves Clean Architecture (Constitution IV): `domain/` and `application/` depend zero percent on `firebase_core`, `firebase_auth`, or `google_sign_in`.
  2. Allows 100% isolated unit and widget tests (`Constitution III`) by overriding/mocking `GoogleFirebaseAuthDataSource` or `AuthRepository` with `mocktail` — zero method-channel setup or real Google accounts needed in CI/tests.
- **Alternatives considered**:
  - *Calling `FirebaseAuth.instance` and `GoogleSignIn` directly inside `SupabaseAuthRepository`*: Rejected because static plugin singletons make isolated unit testing brittle and violate dependency inversion.

## R3 — New-User Initial Profile Hydration & Avatar Adoption (Clarified Decision Q3 Option A)

- **Decision**: Reuse the already-deployed `photo_url text` column on `vifutboldev.user_accounts` and `vifutbolprod.user_accounts` (verified in `supabase/prod/01_vifutbolprod_schema_and_tables.sql` line 437 and `SupabaseAuthRepository.mapRowToUserAccount` line 378). Extend `SupabaseAuthRepository.buildInitialProfilePayload` and `_ensureProfileForUser` with `String? fallbackPhotoUrl` so that:
  - For a **brand-new user** (`fetchByAuthUserId` returns `null`), `photo_url` is seeded with `fallbackPhotoUrl` (plus GoTrue `userMetadata['avatar_url'] ?? userMetadata['picture']` fallback).
  - For an **existing or email-linked user** (`fetchByAuthUserId` returns an existing row), existing `full_name`, `active_role`, `authorized_roles`, `onboarding_completed`, and any custom `photo_url` are preserved intact; `fallbackPhotoUrl` is never allowed to overwrite a user's existing profile picture.
- **Rationale**: Zero SQL migration required in DEV or PROD! Verified that `SupabaseAuthRepository.mapRowToUserAccount` already falls back to `row['photo_url']` into `RoleProfileData(photoUrl: topLevelPhotoUrl)` when no role-specific table photo overrides it.
- **Alternatives considered**:
  - *Downloading Google avatar bytes and re-uploading into Supabase Storage during sign-in*: Rejected because it adds unnecessary network failure points, latency, and storage churn on initial onboarding before the user has even selected a role.

## R4 — Non-Error Account-Chooser Cancellation, Offline Guard & Single-Flight Lock

- **Decision**:
  - Define `AuthRepository.signInWithGoogle()` and `AuthenticateUserUseCase.signInWithGoogle()` returning `Future<AuthSession?>` where `null` indicates clean manual cancellation by the user (`GoogleSignIn.signIn() == null` or `GoogleSignInExceptionCode.canceled`).
  - `SupabaseAuthRepository.signInWithGoogle()` calls `_ensureConnectivity(...)` **before** touching `GoogleSignIn` or `FirebaseAuth` so offline taps fail in < 2s with `OfflineAuthOperationFailure`.
  - `AuthController.signInWithGoogle()` enforces single-flight (`if (state.isSubmitting) return false;`), clears `lastFailure` on cancellation (`session == null`) without changing `failedAttempts` or `draftEmail`/`draftFullName`, and does NOT increment brute-force lockout counters on offline/Google failures.
- **Rationale**: Prevents double-tap race conditions (`FR-003`), handles offline field conditions cleanly (`FR-004`), and keeps dismissal friction-free (`FR-009`).
- **Alternatives considered**:
  - *Throwing a `CancelledAuthFailure` exception and suppressing it in the controller*: Rejected because returning nullable `AuthSession?` models cancellation cleanly as a first-class non-error outcome.

## R5 — Coordinated Tri-Layer Sign-Out & Account Deletion

- **Decision**: Inject optional `GoogleFirebaseAuthDataSource?` into `SupabaseAuthRepository` (defaulting cleanly when omitted in existing tests). Update both `signOut()` and `deleteAccount()` to run best-effort `await _googleAuthDataSource?.signOut()` (`FirebaseAuth.signOut()` + `GoogleSignIn.signOut()`) in addition to `client.auth.signOut()` and clearing Hive session cache.
- **Rationale**: Guarantees that logging out (or deleting an account) forgets the last selected Google account across Firebase, Google Sign-In, Supabase, and local storage so re-tapping **"Continuar con Google"** always prompts the Google account chooser (`US4` / `FR-011`).
- **Alternatives considered**:
  - *Calling `googleSignIn.disconnect()` on every sign-out*: `disconnect()` revokes OAuth consent grant completely (requiring consent re-acceptance on Google), whereas `googleSignIn.signOut()` + `firebaseAuth.signOut()` reliably clears the cached active Google account so the picker reappears without unnecessary consent friction (can fall back gracefully if user isn't signed in with Google).

## R6 — Flavor-Isolated Android/iOS Configuration & KickPulse UI

- **Decision**:
  - **Android** (`dev`: `com.vifutbol.vifutbol.dev`, `prod`: `com.vifutbol.vifutbol`, AGP `9.1.1`, Kotlin `2.3.20`): Register `id("com.google.gms.google-services")` (`4.4.2`) in `android/settings.gradle.kts` & `android/app/build.gradle.kts`, and place `google-services.json` supporting both flavor application IDs (or flavor-scoped `android/app/src/dev/` & `android/app/src/prod/`) once obtained from Firebase Console, with debug and release SHA-1/SHA-256 registered. Do NOT block CI or local Gradle if `google-services.json` is absent until provided (or guard/document clearly; activate live once user provides `google-services.json` & `GoogleService-Info.plist` + Google OAuth Web Client ID/Secret).
  - **iOS**: Add `GoogleService-Info.plist` to `ios/Runner/` (`Runner.xcodeproj`) and register the reversed client ID URL scheme (`CFBundleURLTypes`) alongside existing `vifutbol` scheme in `ios/Runner/Info.plist`; ensure `ios/Podfile` sets `platform :ios, '13.0'`+ if required by `firebase_auth`.
  - **Client Env Config**: Add non-secret `GoogleAuthConfig` (`webClientId`, `iosClientId`) read from `GOOGLE_WEB_CLIENT_ID` / `GOOGLE_IOS_CLIENT_ID` in `.env.dev` / `.env.prod` (never putting Google Client Secret in `.env.dev`/`.env.prod`).
  - **UI**: Add Google sign-in button (`Key('auth_google_sign_in_button')`) inside `WelcomeAuthScreen` using `KickPulseButton` (`variant: KickPulseButtonVariant.secondary`, `>= 44×44` dp, `CustomPaint` crisp vector Google `G` emblem avoiding missing asset issues, `l10n.authContinueWithGoogle`, disabled while `authState.isLockedOut || authState.isSubmitting`? Wait: check UX — only disable while `isSubmitting`; keep responsive at `320×640 @ 1.3x`).
- **Rationale**: Aligns cleanly with ViFutbol's existing Android product flavors (`dev` / `prod`), prevents storing OAuth secrets on client devices, and requires zero external SVG/PNG binary dependencies for the Google emblem.
- **Alternatives considered**:
  - *Hardcoding `serverClientId` directly in Dart source*: Rejected because DEV and PROD flavors may use separate Firebase/Google Cloud projects; reading `GOOGLE_WEB_CLIENT_ID` from `EnvironmentConfig` enforces DEV/PROD isolation cleanly.
