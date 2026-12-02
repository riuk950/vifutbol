# Contracts: Integración Resend, Verificación Híbrida y Deep Link

**Feature**: `077-resend-email-verification` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/spec.md)

---

## 1. Domain & Application Contracts (`lib/domain/` & `lib/application/`)

### `AuthRepository` (`lib/domain/repositories/auth_repository.dart`)

```dart
/// Re-dispatches a verification email for a pending email/password account.
Future<void> resendVerificationEmail({required String email});

/// Verifies a pending email address using the 6-digit numeric code sent by email
/// and returns the hydrated authenticated session.
Future<AuthSession> verifyEmailOtp({
  required String email,
  required String code,
});
```

### `AuthenticateUserUseCase` (`lib/application/use_cases/authenticate_user_use_case.dart`)

- `static bool isValidVerificationCode(String code)` → `RegExp(r'^\d{6}$').hasMatch(code.trim())`
- `Future<void> resendVerificationEmail({required String email})`: normaliza `trim().toLowerCase()`, valida `isValidEmail` (si es inválido lanza `InvalidCredentialsFailure`), y delega a `_authRepository.resendVerificationEmail(email: normalizedEmail)`.
- `Future<AuthSession> verifyEmailCode({required String email, required String code})`: normaliza correo y código (`trim()`), valida email y 6 dígitos (si es inválido lanza `InvalidCredentialsFailure('Ingresa el código numérico de 6 dígitos enviado a tu correo.')`), y delega a `_authRepository.verifyEmailOtp`.

### `AuthController` (`lib/application/controllers/auth_controller.dart`)

- `void openPendingEmailVerification({required String email, bool fromLogin = true})`
- `void clearPendingEmailVerification()`
- `void syncResendCooldown()` — recalcula ticks al volver del segundo plano (`AppLifecycleState.resumed`) y detiene timer al llegar a `0`.
- `Future<bool> resendVerificationEmail({required String email})` — *single-flight* (`isResendingVerification`), verifica `canResendVerification`, en éxito fija `resendCooldownUntil = clock.now().add(Duration(seconds: 60))` + `resendSuccessNotice = true` (para que la UI renderice `l10n.authPendingVerificationResendSuccess`); en fallo (`AppFailure`) NO toca `resendCooldownUntil` y deja `resendSuccessNotice = false`.
- `Future<bool> verifyEmailCode({required String email, required String code})` — *single-flight* (`isVerifyingCode`); en éxito limpia estado pendiente/cooldown y transiciona a `needsOnboarding` o `authenticated`.

---

## 2. Supabase GoTrue Client Contract (`lib/infrastructure/auth/supabase_auth_repository.dart`)

- **`authRedirectUrl` constante**: `'vifutbol://auth-callback'`
- **`registerAccount`**:
  ```dart
  await client.auth.signUp(
    email: normalizedEmail,
    password: password,
    emailRedirectTo: authRedirectUrl,
    data: {'full_name': trimmedName, 'target_schema': schema},
  );
  ```
- **`resendVerificationEmail`**:
  ```dart
  await client.auth.resend(
    type: OtpType.signup,
    email: normalizedEmail,
    emailRedirectTo: authRedirectUrl,
  );
  ```
- **`verifyEmailOtp`**:
  ```dart
  final response = await client.auth.verifyOTP(
    type: OtpType.signup,
    email: normalizedEmail,
    token: cleanCode,
  );
  // Requires response.session != null -> _ensureProfileForUser -> _buildAuthSession -> _saveSessionToCache
  ```
- **`signInWithEmail` error mapping**:
  - `AuthException(code: 'email_not_confirmed')` or message matching `'email not confirmed'` → throws `EmailNotConfirmedFailure` (subtype of `EmailVerificationRequiredFailure`).
  - Expired/invalid OTP code → throws `InvalidCredentialsFailure('El código de verificación es inválido o ya expiró. Solicita un correo nuevo.')`.
- **`onSessionStateChanged`**:
  - Listens to `AuthChangeEvent.signedIn`, `AuthChangeEvent.tokenRefreshed`, `AuthChangeEvent.userUpdated` (bridging deep-link return into `AuthController`) and `AuthChangeEvent.signedOut`.
  - `AuthController._handleRemoteSessionChange` MUST clear pending verification state/timer (`pendingVerificationEmail`, `resendCooldownUntil`, `isVerifyingCode`, `isResendingVerification`, `resendSuccessNotice`) and deduplicate idempotently when the incoming `AuthSession` matches the currently active `sessionId` and `user`.
  - **Privacy invariant**: `print`/`debugPrint` MUST NEVER emit verification URLs, tokens, 6-digit OTPs, or Resend credentials.

---

## 3. Deep Link Platform Contract (`Android`, `iOS` & GoTrue)

| Plataforma | Archivo / Configuración | Contrato Obligatorio |
|------------|-------------------------|----------------------|
| Android | `android/app/src/main/AndroidManifest.xml` | `<intent-filter>` en `.MainActivity` (`android:launchMode="singleTop"`) con `ACTION_VIEW`, `DEFAULT`, `BROWSABLE`, `android:scheme="vifutbol"`, `android:host="auth-callback"` |
| iOS | `ios/Runner/Info.plist` | `<key>CFBundleURLTypes</key>` con `<string>vifutbol</string>` en `CFBundleURLSchemes` |
| GoTrue | Oracle Cloud `/home/ubuntu/supabase/docker/.env` | `SITE_URL=vifutbol://auth-callback` y `ADDITIONAL_REDIRECT_URLS=vifutbol://auth-callback,vifutbol://auth-callback/**` |

---

## 4. UI Widget Keys & Localization Contract (`lib/l10n/app_es.arb`)

### Widget Keys (`WelcomeAuthScreen` + `PendingEmailVerificationView`)

| Key | Widget | Responsabilidad |
|-----|--------|-----------------|
| `Key('pending_email_verification_view')` | Contenedor principal de espera | Vista dedicada tras registro pendiente o CTA desde error de login |
| `Key('pending_verification_email_text')` | `Text` | Muestra claramente el correo electrónico destinatario |
| `Key('pending_verification_code_input')` | `TextFormField` | Campo numérico (6 dígitos, teclado numérico) |
| `Key('pending_verification_verify_button')` | `KickPulseButton` | Confirma código de 6 dígitos (*single-flight*, >= 44×44 dp) |
| `Key('pending_verification_resend_button')` | `KickPulseButton` | Reenvía correo vía Resend o muestra cuenta regresiva de 60 s |
| `Key('pending_verification_back_button')` | `TextButton` | Regresa al formulario para corregir correo o iniciar sesión |
| `Key('auth_open_verification_cta')` | `TextButton` / botón en error | Visible cuando `lastFailure is EmailNotConfirmedFailure` para abrir la vista de reenvío/verificación |

### Nuevas Claves Requeridas en `lib/l10n/app_es.arb`

- `authPendingVerificationTitle`, `authPendingVerificationSubtitle`, `authPendingVerificationSpamHint`, `authPendingVerificationCodeLabel`, `authPendingVerificationCodeHint`, `authPendingVerificationCodeAction`, `authPendingVerificationCodeInvalidError`, `authPendingVerificationResendAction`, `authPendingVerificationResendCooldown` (con placeholder `{seconds}`), `authPendingVerificationResendSuccess`, `authPendingVerificationBackAction`, `authEmailNotConfirmedCta`, `authEmailVerifiedSuccess`.

---

## 5. Resend HTML Templates Contract (`supabase/auth/templates/`)

- `confirmation.html`: español natural, identidad ViFutbol/KickPulse, botón principal `<a href="{{ .ConfirmationURL }}">Confirmar mi correo</a>` + bloque visible con el código `{{ .Token }}` + nota de expiración e ignorar si no solicitó la cuenta.
- `recovery.html`: español natural, identidad ViFutbol/KickPulse, botón `<a href="{{ .ConfirmationURL }}">Restablecer contraseña</a>` + código alternativo `{{ .Token }}`.
