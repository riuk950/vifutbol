# Data Model: Inicio de Sesión y Registro con Cuenta de Google

**Feature**: `078-google-firebase-auth` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/078-google-firebase-auth/spec.md)

## 1. Domain & Configuration Models

### `GoogleFederatedCredentials` (`lib/infrastructure/auth/google_firebase_auth_data_source.dart`)

| Field | Type | Nullable | Constraints & Redaction |
|-------|------|----------|-------------------------|
| `idToken` | `String` | No | Non-empty Google OIDC JWT sent to Supabase `signInWithIdToken` (`[REDACTED]` in `toString()`) |
| `accessToken` | `String?` | Yes | Optional Google OAuth access token (`[REDACTED]` in `toString()`) |
| `email` | `String` | No | Trimmed & lowercased Google-verified email |
| `displayName` | `String?` | Yes | Optional trimmed display name from Google profile |
| `photoUrl` | `String?` | Yes | Optional HTTPS avatar URL from Google profile |

### `GoogleAuthConfig` (`lib/domain/entities/app_environment.dart`)

| Field | Env Key | Purpose | Secret? |
|-------|---------|---------|---------|
| `webClientId` | `GOOGLE_WEB_CLIENT_ID` | Passed as `serverClientId` to `GoogleSignIn` so Android returns `idToken` matching GoTrue's allowed Google Client IDs | No (public OAuth client ID) |
| `iosClientId` | `GOOGLE_IOS_CLIENT_ID` | Optional explicit iOS client ID when overriding `GoogleService-Info.plist` | No (public OAuth client ID) |

> **Security invariant**: `GOTRUE_EXTERNAL_GOOGLE_SECRET` MUST reside exclusively on Oracle Cloud `/home/ubuntu/supabase/docker/.env` and MUST NEVER appear in `.env.dev`, `.env.prod`, `lib/`, or tracked repo files.

---

## 2. Database Profile Model (`user_accounts` — DEV & PROD Schemas)

Existing schema verified in `vifutboldev.user_accounts` and `vifutbolprod.user_accounts` (no DDL migration required):

| Column | New Google User Behavior | Linked / Returning User Behavior |
|--------|--------------------------|----------------------------------|
| `id` / `auth_user_id` | Bound to Supabase `auth.users.id` created/linked by `signInWithIdToken` | Preserved existing `user_accounts.id` & `auth_user_id` |
| `email` | Lowercased Google verified email | Matched via `auth_user_id` (`auth.users` linked by verified email) |
| `full_name` | `userMetadata['full_name']` -> `credentials.displayName` -> email prefix fallback (`>= 2` chars) -> `'Usuario KickPulse'` | Preserved untouched |
| `photo_url` | Populated from `credentials.photoUrl` (fallback `userMetadata['avatar_url'] ?? userMetadata['picture']`) if non-empty | Preserved untouched if already set; never overwrites customized user avatar |
| `active_role` | `'fan'` (initial default before onboarding) | Preserved existing role (`organizer`, `coach`, `referee`, `player`, `fan`) |
| `authorized_roles` | `['fan']` | Preserved existing authorized roles |
| `onboarding_completed` | `false` (routes to `RoleOnboardingScreen`) | `true` routes directly to `AppShellScreen`; `false` routes to `RoleOnboardingScreen` |

---

## 3. State Transitions (`AuthFlowState` & Coordinated Sessions)

```text
Unauthenticated (Idle)
  └─ tap "Continuar con Google" [AuthController.signInWithGoogle()]
       ├─ isSubmitting == true          ──▶ Ignore (single-flight lock)
       ├─ Connectivity == disconnected  ──▶ Failure: OfflineAuthOperationFailure (drafts intact, failedAttempts unchanged)
       ├─ User cancels Google picker    ──▶ Cancelled: session == null -> Idle (isSubmitting=false, lastFailure=null, drafts intact)
       ├─ Provider / Network / Config   ──▶ Failure: sanitized Spanish AppFailure (isSubmitting=false, failedAttempts unchanged)
       └─ Success (AuthSession):
            ├─ !user.onboardingCompleted ──▶ AuthStatus.needsOnboarding (RoleOnboardingScreen)
            └─ user.onboardingCompleted  ──▶ AuthStatus.authenticated (AppShellScreen)

Sign-Out / Account Deletion
  ├─ DeleteAccountUseCase (if deleting) -> delete_my_account RPC + storage cleanup
  ├─ GoogleFirebaseAuthDataSource.signOut() -> FirebaseAuth.signOut() + GoogleSignIn.signOut()
  ├─ SupabaseClient.auth.signOut()
  └─ Hive local session clear
       └─ Result: Next tap on "Continuar con Google" ALWAYS shows account picker.
```

---

## 4. Oracle Cloud GoTrue Google OAuth Matrix

| Setting | Value / Behavior | Scope |
|---------|------------------|-------|
| `GOTRUE_EXTERNAL_GOOGLE_ENABLED` | `true` | Shared Oracle Cloud `supabase-auth` |
| `GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID` | Comma-separated Google OAuth Client IDs (Web Client ID used as Android `serverClientId` + iOS Client ID + Android Client ID if distinct) | Shared Oracle Cloud `supabase-auth` |
| `GOTRUE_EXTERNAL_GOOGLE_SECRET` | Web OAuth Client Secret (server `.env` only, `chmod 600`) | Server-only secret |
| `GOTRUE_EXTERNAL_SKIP_NONCE_CHECK` | `true` (allows native Android/iOS Sign-In without nonce mismatch) | Shared Oracle Cloud `supabase-auth` |
| `GOOGLE_WEB_CLIENT_ID` / `GOOGLE_IOS_CLIENT_ID` | Flavor-isolated public client IDs in `.env.dev` / `.env.prod` | Client DEV & PROD isolated |
