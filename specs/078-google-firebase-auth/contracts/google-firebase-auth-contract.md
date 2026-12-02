# Contracts: Inicio de Sesión con Google (Firebase Auth + Supabase OIDC)

**Feature**: `078-google-firebase-auth` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/078-google-firebase-auth/spec.md)

---

## 1. Infrastructure Data Source Port (`lib/infrastructure/auth/google_firebase_auth_data_source.dart`)

```dart
class GoogleFederatedCredentials {
  const GoogleFederatedCredentials({
    required this.idToken,
    required this.email,
    this.accessToken,
    this.displayName,
    this.photoUrl,
  });

  final String idToken;
  final String? accessToken;
  final String email;
  final String? displayName;
  final String? photoUrl;
}

abstract class GoogleFirebaseAuthDataSource {
  /// Launches the Google account chooser, authenticates into Firebase Auth, and
  /// returns Google OIDC credentials, or `null` if the user cancels manually.
  Future<GoogleFederatedCredentials?> authenticate();

  /// Signs out from both FirebaseAuth and GoogleSignIn so the next login asks
  /// the user to pick an account again.
  Future<void> signOut();
}
```

- **Exceptions**:
  - User cancellation → returns `null` (NOT an exception).
  - Network/play-services unavailability → throws `OfflineAuthOperationFailure`.
  - Misconfiguration / missing OIDC `idToken` → throws `InvalidCredentialsFailure` with sanitized Spanish message.
  - **Privacy invariant**: `toString()` MUST redact `idToken` and `accessToken`; no `print`/`debugPrint` may emit tokens.

---

## 2. Domain & Application Contracts

### `AuthRepository` (`lib/domain/repositories/auth_repository.dart`)

```dart
/// Authenticates via federated Google account selection (backed by Firebase Auth)
/// and returns a hydrated [AuthSession], or `null` when manually cancelled.
Future<AuthSession?> signInWithGoogle();
```

### `AuthenticateUserUseCase` (`lib/application/use_cases/authenticate_user_use_case.dart`)

```dart
/// Executes federated Google sign-in via [AuthRepository].
/// Returns `null` when the user dismisses the Google account picker cleanly.
Future<AuthSession?> signInWithGoogle() => _authRepository.signInWithGoogle();
```

### `AuthController` (`lib/application/controllers/auth_controller.dart`)

```dart
/// Attempts federated Google sign-in with single-flight lock.
/// Returns `true` if authenticated, `false` if cancelled, locked/busy, or failed.
Future<bool> signInWithGoogle();
```

- Behavior invariants:
  - Returns `false` immediately if `state.isSubmitting`.
  - Not blocked by email/password brute-force lockout (`state.isLockedOut`) — users locked out of password login can still authenticate with Google; upon successful Google login, stops lockout ticker and clears `failedAttempts` and `lockedUntil`.
  - When `_useCase.signInWithGoogle()` returns `null` (cancelled): resets `isSubmitting: false`, sets `lastFailure: () => null`, preserves `draftEmail` & `draftFullName`.
  - When `_useCase.signInWithGoogle()` returns `session`: stops lockout ticker, clears `failedAttempts`, `lockedUntil`, `lastFailure`, and transitions cleanly to `AuthStatus.needsOnboarding` (new user) or `AuthStatus.authenticated` (existing onboarded user).
  - On `AppFailure` / unexpected exception: resets `isSubmitting: false`, sets sanitized `lastFailure` without incrementing brute-force `failedAttempts`.

---

## 3. Supabase Auth & Profile Adapter Contract (`lib/infrastructure/auth/supabase_auth_repository.dart`)

- **`signInWithGoogle()`**:
  1. `_ensureConnectivity('No hay conexión a internet para iniciar sesión con Google.')`
  2. `final creds = await _googleAuthDataSource?.authenticate();` -> if `null`, return `null`.
  3. `final response = await client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: creds.idToken, accessToken: creds.accessToken);`
  4. Validate `response.session != null`.
  5. `final account = await _ensureProfileForUser(session.user, fallbackFullName: creds.displayName, fallbackPhotoUrl: creds.photoUrl);`
  6. Build `AuthSession`, cache in Hive (`_saveSessionToCache`), and return it.
- **`buildInitialProfilePayload` & `_ensureProfileForUser` avatar contract**:
  - When `fetchByAuthUserId(user.id)` returns `null` (new user): persist `'photo_url': resolvedPhotoUrl` when non-empty (`creds.photoUrl` or `userMetadata['avatar_url']` / `userMetadata['picture']`).
  - When `fetchByAuthUserId(user.id)` returns an existing row (linked or returning user): never overwrite existing profile `full_name`, `active_role`, `authorized_roles`, `onboarding_completed`, or customized `photo_url`.
- **`signOut()` & `deleteAccount()`**:
  - Always invoke best-effort `await _googleAuthDataSource?.signOut()` cleanly alongside `client.auth.signOut()` and storage cleanup.

---

## 4. Oracle Cloud GoTrue & Mobile Platform Contracts

### Oracle Cloud Server (`/home/ubuntu/supabase/docker/.env` & `docker-compose.yml`)

```dotenv
GOTRUE_EXTERNAL_GOOGLE_ENABLED=true
GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID=<WEB_AND_NATIVE_CLIENT_IDS_COMMA_SEPARATED>
GOTRUE_EXTERNAL_GOOGLE_SECRET=<WEB_CLIENT_SECRET_SERVER_ONLY>
GOTRUE_EXTERNAL_SKIP_NONCE_CHECK=true
```

### Android & iOS Platform Artifacts

| Platform | Configuration | Purpose |
|----------|---------------|---------|
| Android | `com.google.gms.google-services` plugin (`4.4.2`) + `google-services.json` (`com.vifutbol.vifutbol.dev` & `com.vifutbol.vifutbol`) + debug/release SHA-1 & SHA-256 in Firebase Console | Enables Play Services Google Sign-In & Firebase Auth across DEV & PROD flavors |
| iOS | `GoogleService-Info.plist` + `CFBundleURLTypes` (`REVERSED_CLIENT_ID` alongside `vifutbol`) + `platform :ios, '13.0'` in `ios/Podfile` | Enables Google Sign-In redirect & Firebase Auth on iOS |

---

## 5. UI Widget Keys & Localization Contract (`lib/l10n/app_es.arb`)

| Key / Identifier | Value / Target | Purpose |
|------------------|----------------|---------|
| `Key('auth_google_sign_in_button')` | `KickPulseButton` (`>= 44×44` dp, `isFullWidth: true`) | Primary Google Sign-In CTA in `WelcomeAuthScreen` (hidden inside `PendingEmailVerificationView`, shown cleanly alongside email/password & guest fan) |
| `authContinueWithGoogle` | `"Continuar con Google"` | Localized Spanish label on the Google button |
| `authErrorGoogleOffline` | `"No hay conexión a internet para iniciar sesión con Google."` | Offline error copy |
| `authErrorGoogleUnavailable` | `"El inicio de sesión con Google no está disponible en este dispositivo en este momento."` | Unconfigured/unavailable fallback |
| `authErrorGoogleFailed` | `"No se pudo completar el inicio de sesión con Google. Intenta nuevamente."` | Generic sanitized failure copy |
