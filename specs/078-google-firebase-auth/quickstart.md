# Quickstart Validation Guide: Inicio de Sesión con Google (HU 31.3)

**Feature**: `078-google-firebase-auth` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/078-google-firebase-auth/spec.md)

## Scenario 1: Automated Isolated Test Suite & Static Analysis

1. Regenerate Spanish localization artifacts and verify zero analysis errors/warnings:
   - Run `flutter gen-l10n`
   - Run `flutter analyze` → expected: `No issues found!`
2. Run isolated repository, controller, bootstrap, and responsive widget tests:
   - Run `flutter test` → expected: `100%` pass rate covering:
     - `SupabaseAuthRepository.signInWithGoogle`: online check, `GoogleFirebaseAuthDataSource.authenticate()` returning `null` (cancel) vs credentials, `client.auth.signInWithIdToken(provider: OAuthProvider.google, ...)`, new-user `photo_url` seeding, existing-user non-overwrite preservation, `signOut()`/`deleteAccount()` revoking Google/Firebase session.
     - `LocalAuthRepository.signInWithGoogle`: online/offline behavior and local fallback account hydration.
     - `AuthController.signInWithGoogle`: single-flight lock, clean cancel preserving `draftEmail`/`draftFullName`, offline/failure not incrementing `failedAttempts`, routing to `needsOnboarding` vs `authenticated`.
     - `WelcomeAuthScreen`: `Key('auth_google_sign_in_button')` rendered in Spanish (`"Continuar con Google"`), `>= 44×44` dp target, tap calls `signInWithGoogle()`, `0` `RenderFlex` overflows at `320×640 @ 1.3x` text scaling.

## Scenario 2: Static Secret & Log Hygiene Audit

Confirm across tracked source, `.env*`, Android/iOS config, and `specs/` that:
- Zero Google OAuth Client Secrets (`GOCSPX-...`), Firebase service-account private keys, or real `idToken`/`accessToken` values appear in `lib/`, `test/`, `.env.dev`, `.env.prod`, `android/`, or `ios/`.
- `GoogleFederatedCredentials.toString()` redacts `idToken` and `accessToken`.

## Scenario 3: Live Oracle Cloud GoTrue Google Provider Check

Once Firebase/Google Cloud OAuth credentials are configured on `/home/ubuntu/supabase/docker/.env` and `supabase-auth` is recreated:
1. Verify `docker compose ps auth` is `Up (healthy)` and `https://supabase.artbusinesstechnology.com/auth/v1/health` returns `200`.
2. Query `GET https://supabase.artbusinesstechnology.com/auth/v1/settings` and verify `"external": { ..., "google": true }` is enabled.

## Scenario 4: On-Device Manual Acceptance Walkthrough

1. Build & launch DEV (`dev` flavor) or PROD (`prod` flavor) with internet enabled.
2. Tap **"Continuar con Google"** and dismiss the account selector → verify spinner clears in `< 1s` without an error banner.
3. Turn off connectivity and tap **"Continuar con Google"** → verify immediate Spanish offline message without triggering native picker.
4. Reconnect, select a brand-new Google account → verify automatic creation of `user_accounts` row (with initial `photo_url` if available) and arrival at role onboarding (`RoleOnboardingScreen`).
5. Complete role onboarding, sign out from profile tab, tap **"Continuar con Google"** again → verify Google account picker reappears cleanly, and signing back into the same account routes directly to the main shell (`AppShellScreen`) with preserved role.
