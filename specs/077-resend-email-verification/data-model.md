# Data & Configuration Model: Verificación de Correo Electrónico con Resend

**Feature**: `077-resend-email-verification` | **Date**: 2026-12-02  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/spec.md)

---

## 1. Domain State Model (`AuthFlowState`)

Extensión sobre `lib/domain/entities/auth_flow_state.dart`:

| Campo | Tipo | Valor Inicial | Propósito y Restricciones |
|-------|------|---------------|---------------------------|
| `pendingVerificationEmail` | `String?` | `null` | Correo normalizado (`trim().toLowerCase()`) pendiente de confirmación; cuando no es nulo ni vacío, `WelcomeAuthScreen` muestra la vista de verificación pendiente |
| `pendingVerificationFromLogin` | `bool` | `false` | Distingue si se llegó por bloqueo de login (`EmailNotConfirmedFailure`) o por registro recién enviado |
| `resendCooldownUntil` | `DateTime?` | `null` | Marca temporal UTC/clock de fin del enfriamiento de 60 s; nunca se asigna si el reenvío falla por red (`FR-009`) |
| `isResendingVerification` | `bool` | `false` | Bloqueo *single-flight* mientras se ejecuta `resendVerificationEmail` |
| `isVerifyingCode` | `bool` | `false` | Bloqueo *single-flight* mientras se ejecuta `verifyEmailCode` (código de 6 dígitos) |
| `resendSuccessNotice` | `bool` | `false` | Indicador de estado puro que habilita `l10n.authPendingVerificationResendSuccess` en `PendingEmailVerificationView` (sin texto hardcodeado en el controller) |

### Propiedades Derivadas (Getters)

- `bool get isPendingEmailVerification => pendingVerificationEmail != null && pendingVerificationEmail!.trim().isNotEmpty;`
- `int get remainingResendCooldownSeconds` → `(resendCooldownUntil!.difference(clock.now()).inMilliseconds / 1000).ceil()`, acotado a `>= 0` (usando `ceil` para evitar saltos tempranos a `0` al regresar del segundo plano).
- `bool get canResendVerification => !isResendingVerification && !isVerifyingCode && remainingResendCooldownSeconds == 0;`

### Transiciones de Estado

```text
[unauthenticated]
   |-- register() sin sesión -> EmailVerificationRequiredFailure
   |       => pendingVerificationEmail = email
   |          pendingVerificationFromLogin = false
   |          resendCooldownUntil = clock.now() + 60s
   |          lastFailure = null
   |
   |-- signIn() correo no confirmado -> EmailNotConfirmedFailure
   |       => draftEmail = email, lastFailure = EmailNotConfirmedFailure
   |       -- tap CTA "Reenviar correo de verificación" (openPendingEmailVerification)
   |             => pendingVerificationEmail = email
   |                pendingVerificationFromLogin = true
   |                lastFailure = null
   |
[pendingEmailVerification]
   |-- resendVerificationEmail() [éxito]
   |       => resendCooldownUntil = clock.now() + 60s
   |          resendSuccessNotice = true
   |-- resendVerificationEmail() [fallo de red / error]
   |       => resendCooldownUntil SIN cambios, resendSuccessNotice = false, lastFailure = <AppFailure ES>
   |-- verifyEmailCode(6 dígitos) [éxito] OR deep-link vifutbol://auth-callback
   |       => pendingVerificationEmail = null, resendCooldownUntil = null, resendSuccessNotice = false
   |          status = needsOnboarding | authenticated
   |-- clearPendingEmailVerification() (volver / corregir correo)
   |       => pendingVerificationEmail = null, draftEmail preservado, resendSuccessNotice = false, lastFailure = null
```

---

## 2. Failure Hierarchy (`lib/domain/failures/app_failure.dart`)

| Clase | Padre | Disparador | Mensaje Base (ES) |
|-------|-------|------------|-------------------|
| `EmailVerificationRequiredFailure` | `AppFailure` | `registerAccount` retorna `session == null` (`GOTRUE_MAILER_AUTOCONFIRM=false`) | `'Cuenta creada. Revisa tu correo para confirmar tu cuenta antes de iniciar sesión.'` |
| `EmailNotConfirmedFailure` | `EmailVerificationRequiredFailure` | `signInWithEmail` recibe `AuthException(code: 'email_not_confirmed')` | `'Tu correo electrónico aún no está verificado. Confírmalo antes de iniciar sesión.'` |
| `InvalidCredentialsFailure` | `AppFailure` | Código 6 dígitos inválido, formato != 6 dígitos, o `otp_expired` / token inválido | `'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.'` |
| `AuthRateLimitFailure` | `AppFailure` | HTTP `429` / `over_request_rate_limit` en registro/reenvío | `'Has alcanzado el límite de intentos. Espera unos segundos e intenta de nuevo.'` |
| `OfflineAuthOperationFailure` | `AppFailure` | Sin internet al reenviar o verificar código | `'No hay conexión a internet para completar esta verificación.'` |

---

## 3. Server Mailer & Template Configuration Model (Oracle Cloud GoTrue)

| Parámetro (`/home/ubuntu/supabase/docker/.env`) | Valor en Servidor | Exposición en Git / Cliente Móvil |
|-------------------------------------------------|-------------------|-----------------------------------|
| `ENABLE_EMAIL_AUTOCONFIRM` | `false` | No (`server-only`) |
| `SMTP_HOST` | `smtp.resend.com` | Documentado en plan; valor en servidor |
| `SMTP_PORT` | `587` (o `465`) | Documentado en plan; valor en servidor |
| `SMTP_USER` | `resend` | Documentado en plan; valor en servidor |
| `SMTP_PASS` | `<RESEND_API_KEY>` | **PROHIBIDO en Git, `.env*` cliente y logs** |
| `SMTP_ADMIN_EMAIL` | `<verified_sender@domain>` | Configurado en servidor |
| `SMTP_SENDER_NAME` | `ViFutbol` | Configurado en servidor |
| `SITE_URL` | `vifutbol://auth-callback` | Público (`AndroidManifest.xml` / `Info.plist`) |
| `ADDITIONAL_REDIRECT_URLS` | `vifutbol://auth-callback,vifutbol://auth-callback/**` | Público |
| `GOTRUE_MAILER_SUBJECTS_CONFIRMATION` | `"Confirma tu correo en ViFutbol"` | Público (plantilla) |
| `GOTRUE_MAILER_SUBJECTS_RECOVERY` | `"Restablece tu contraseña en ViFutbol"` | Público (plantilla) |
| `GOTRUE_MAILER_TEMPLATES_CONFIRMATION` | URL de `supabase/auth/templates/confirmation.html` | HTML en repo + servido en Oracle |
| `GOTRUE_MAILER_TEMPLATES_RECOVERY` | URL de `supabase/auth/templates/recovery.html` | HTML en repo + servido en Oracle |
