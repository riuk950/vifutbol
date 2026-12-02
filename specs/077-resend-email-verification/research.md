# Phase 0 Research: Integración con Resend para Validación y Verificación de Correo en Registro

**Feature**: `077-resend-email-verification` ([spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/spec.md))  
**Date**: 2026-12-02  
**Notion Source**: `[Épica 31] HU 31.2: Integración con Resend para Validación y Verificación de Correo en Registro` (`4298442e-3f49-8187-a13e-c98264f982a8`)

---

## R1 — Integración SMTP de Resend en Supabase GoTrue Self-Hosted (`v2.189.0`)

- **Decision**:
  - Configurar el servidor Supabase Self-Hosted en Oracle Cloud (`/home/ubuntu/supabase/docker/.env`) conectando el servicio `auth` (`supabase/gotrue:v2.189.0`) al servidor SMTP oficial de Resend:
    - `SMTP_HOST=smtp.resend.com`
    - `SMTP_PORT=587` (STARTTLS; soportado nativamente por GoTrue sin requerir envoltura SSL legacy de puerto 465; `465` disponible como alternativa si el firewall saliente de Oracle bloqueara 587)
    - `SMTP_USER=resend`
    - `SMTP_PASS=<RESEND_API_KEY>` (inyectada directamente por el operador en `.env` del servidor Oracle Cloud, jamás rastreada en Git ni presente en `.env.dev`/`.env.prod` del cliente Flutter)
    - `SMTP_ADMIN_EMAIL=<verified_sender@domain>` (remitente del dominio verificado con SPF/DKIM/DMARC en Resend)
    - `SMTP_SENDER_NAME=ViFutbol`
    - `ENABLE_EMAIL_AUTOCONFIRM=false` (`GOTRUE_MAILER_AUTOCONFIRM=false`), aplicando uniformemente para registros manuales en la instancia compartida (`vifutboldev` y `vifutbolprod`, Clarificación **Q3 → Opción A**).
  - Recrear únicamente el servicio `auth` (`docker compose up -d --force-recreate auth`) tras respaldar `.env`.
- **Rationale**:
  - La inspección de `/home/ubuntu/supabase/docker/docker-compose.yml` confirma que `supabase-auth` ya lee `${SMTP_HOST}`, `${SMTP_PORT}`, `${SMTP_USER}`, `${SMTP_PASS}`, `${SMTP_ADMIN_EMAIL}`, `${SMTP_SENDER_NAME}` y `${ENABLE_EMAIL_AUTOCONFIRM}`, hoy apuntando al contenedor local ficticio `supabase-mail:2500` con `ENABLE_EMAIL_AUTOCONFIRM=true`.
  - Cambiar las variables estándar de `.env` evita forks o contenedores custom y mantiene secreto absoluto de `RESEND_API_KEY` en servidor (`FR-001`, `FR-013`).
- **Alternatives Considered**:
  - *GoTrue Custom Send Email Webhook + Edge Function*: Mayor latencia operacional e infraestructura extra para mantener cuando SMTP nativo de Resend (`smtp.resend.com`) soporta DKIM/SPF/DMARC, métricas de entrega en el dashboard de Resend y todas las plantillas GoTrue directamente.

---

## R2 — Plantillas Transaccionales en Español con Flujo Híbrido Enlace + Código 6 Dígitos (Q1 → Opción A)

- **Decision**:
  - Crear y versionar en el repositorio dos plantillas HTML con estética visual **ViFutbol / KickPulse** íntegramente en español:
    - `supabase/auth/templates/confirmation.html`: muestra tanto el botón principal (`{{ .ConfirmationURL }}`) para abrir ViFutbol automáticamente por enlace profundo como el bloque destacado con el código numérico de 6 dígitos (`{{ .Token }}`) para captura directa dentro de la app (`FR-003`, Q1 → Opción A).
    - `supabase/auth/templates/recovery.html`: plantilla en español para restablecimiento de contraseña (`{{ .ConfirmationURL }}` y `{{ .Token }}`).
  - Configurar en `/home/ubuntu/supabase/docker/docker-compose.yml` + `.env`:
    - Asuntos en español: `GOTRUE_MAILER_SUBJECTS_CONFIRMATION="Confirma tu correo en ViFutbol"` y `GOTRUE_MAILER_SUBJECTS_RECOVERY="Restablece tu contraseña en ViFutbol"`.
    - Montaje o endpoint interno HTTP en el servidor Oracle (`GOTRUE_MAILER_TEMPLATES_CONFIRMATION` / `GOTRUE_MAILER_TEMPLATES_RECOVERY`) verificando en `supabase-auth` que la descarga de plantilla devuelve las plantillas en español actualizadas.
    - *(Nota técnica GoTrue v2.189.0)*: GoTrue carga plantillas externas mediante URL HTTP/HTTPS (`GOTRUE_MAILER_TEMPLATES_CONFIRMATION` = URL pública o ruta estática interna servida por Kong/nginx, o file mount en contenedor estático); durante el aprovisionamiento en Oracle Cloud se servirá de forma estática limpia dentro de `volumes/proxy` o servicio nginx/caddy/Kong local y se verificará en vivo con un correo real en `T019`.
- **Rationale**: Garantiza experiencia 100% en español desde el asunto hasta el pie de página e implementa sin ambigüedad la Opción A híbrida (`{{ .ConfirmationURL }}` + `{{ .Token }}`) cubriendo tanto teléfonos que abren el deep link como usuarios que leen su correo en otro equipo.
- **Alternatives Considered**:
  - *Solo enlace web o solo OTP*: Descartado por Clarificación Q1 → Opción A.

---

## R3 — Deep Link Móvil (`vifutbol://auth-callback`), `verifyOTP` y Puente Reactivo `onSessionStateChanged`

- **Decision**:
  1. Registrar el esquema personalizado `vifutbol://auth-callback` (unificado con el nombre del producto y sin colisiones) en:
     - `android/app/src/main/AndroidManifest.xml`: `<intent-filter>` con `ACTION_VIEW`, `CATEGORY_DEFAULT`, `CATEGORY_BROWSABLE`, `<data android:scheme="vifutbol" android:host="auth-callback" />`.
     - `ios/Runner/Info.plist`: `CFBundleURLTypes` registrando `CFBundleURLSchemes` = `['vifutbol']`.
     - Oracle Cloud GoTrue `.env`: `SITE_URL=vifutbol://auth-callback` y `ADDITIONAL_REDIRECT_URLS=vifutbol://auth-callback,vifutbol://auth-callback/**`.
  2. En `lib/infrastructure/auth/supabase_auth_repository.dart`:
     - Pasar `emailRedirectTo: 'vifutbol://auth-callback'` en `client.auth.signUp(...)` y en `resendVerificationEmail(...)` (`client.auth.resend(type: OtpType.signup, email: normalizedEmail, emailRedirectTo: 'vifutbol://auth-callback')`).
     - Añadir `verifyEmailOtp({required String email, required String code})` invocando `client.auth.verifyOTP(type: OtpType.signup, email: normalizedEmail, token: cleanCode)` y luego `_ensureProfileForUser` + `_saveSessionToCache`.
     - **Hallazgo crítico en `onSessionStateChanged` (`supabase_auth_repository.dart:574`)**: actualmente maneja `signedOut`, `tokenRefreshed` y `userUpdated`, pero ignora `AuthChangeEvent.signedIn` (`default: return;`). Al volver por el enlace profundo `vifutbol://auth-callback`, `supabase_flutter` (`^2.18.3` via `app_links`) dispara `AuthChangeEvent.signedIn`; por tanto, debemos agregar `case AuthChangeEvent.signedIn:` (idempotente respecto a `AuthController._handleRemoteSessionChange` para no sobrescribir un perfil ya hidratado o re-ejecutar innecesariamente cuando ya coincide la misma sesión).
- **Rationale**: Completa el ciclo híbrido (Q1 → Opción A): tanto el click en el enlace profundo desde Android/iOS como la captura manual del código de 6 dígitos en pantalla activan la sesión en `AuthController` y limpian cualquier estado de verificación pendiente hacia `needsOnboarding` / `authenticated`.
- **Alternatives Considered**:
  - *Universal Links HTTPS (`https://vifutbol.../auth/callback`)*: Requiere hosting web en dominio para `assetlinks.json` / `apple-app-site-association`; el esquema nativo `vifutbol://auth-callback` funciona de inmediato en Android e iOS sin servidor frontend adicional.

---

## R4 — Modelo de Fallos, Cooldown de 60 s en Reloj Real (`clock.now()`) y Single-Flight

- **Decision**:
  1. En `lib/domain/failures/app_failure.dart`: añadir `class EmailNotConfirmedFailure extends EmailVerificationRequiredFailure` con mensaje en español `'Tu correo electrónico aún no está verificado. Confírmalo para iniciar sesión.'`.
     - Ventaja: preserva compatibilidad con todas las pruebas previas que validan `isA<EmailVerificationRequiredFailure>()` y permite distinguir exactamente un **registro recién enviado** (`EmailVerificationRequiredFailure`) de un **intento de login bloqueado por correo no confirmado** (`EmailNotConfirmedFailure`) (`US2`, `FR-005`).
  2. En `SupabaseAuthRepository._mapAuthException`:
     - Separar `code == 'email_not_confirmed' || msg.contains('email not confirmed')` → `EmailNotConfirmedFailure()`.
     - Mapear errores de código inválido o expirado (`code == 'otp_expired' || msg.contains('expired') || msg.contains('invalid token') || msg.contains('otp')`) → `InvalidCredentialsFailure('El código de verificación es inválido o ya expiró. Solicita un correo nuevo.')`.
  3. En `lib/domain/entities/auth_flow_state.dart` y `lib/application/controllers/auth_controller.dart`:
     - Al fallar `register()` con `EmailVerificationRequiredFailure` → establecer `pendingVerificationEmail = email`, `pendingVerificationFromLogin = false`, y `resendCooldownUntil = clock.now().add(Duration(seconds: 60))` (porque GoTrue acaba de despachar el correo inicial de verificación) + iniciar ticker periódico de 1 s que limpia automáticamente al llegar a `0`.
     - Al fallar `signIn()` con `EmailNotConfirmedFailure` → conservar `draftEmail = email`, `lastFailure = EmailNotConfirmedFailure(...)`, permitiendo al usuario pulsar el CTA directo en el banner de error (`openPendingEmailVerification(email: ...)`).
     - En `resendVerificationEmail({required String email})`: guard single-flight (`if (state.isResendingVerification || !state.canResendVerification) return false;`); si tiene éxito, fijar `resendCooldownUntil = clock.now().add(Duration(seconds: 60))` y `verificationNotice`; si falla por red u otro error (`OfflineAuthOperationFailure`, etc.), **NO** modificar `resendCooldownUntil` (`FR-009`).
     - En `verifyEmailCode({required String email, required String code})`: validar formato de 6 dígitos (`^\d{6}$`) en `AuthenticateUserUseCase`, bloquear con `isVerifyingCode` (*single-flight*), y al completar, transicionar a `needsOnboarding` / `authenticated` limpiando `pendingVerificationEmail`, `resendCooldownUntil` y `lastFailure`.
- **Rationale**: Usar `DateTime? resendCooldownUntil` con `clock.now()` garantiza precisión exacta tras cambiar a la app de correo electrónico o reiniciar ticker en `AppLifecycleState.resumed` (`FR-006`, `SC-003`, `MOBILE_GUIDELINES.md`).
- **Alternatives Considered**:
  - *Solo un entero decremental en memoria sin timestamp*: Se desincronizaría cuando el sistema operativo suspende timers en segundo plano.

---

## R5 — Interfaz Responsiva (`PendingEmailVerificationView`) y Localización Centralizada (`app_es.arb`)

- **Decision**:
  - Agregar todas las cadenas visibles en español en `lib/l10n/app_es.arb` (regenerando `app_localizations*.dart` vía `flutter gen-l10n`).
  - Crear `lib/presentation/auth/widgets/pending_email_verification_view.dart` usando tokens `KickPulseColors`, `KickPulseTypography`, `KickPulseRadiiSpacing` y `KickPulseButton` (`>= 44×44` dp touch targets, `0` overflows en `320×640 @ 1.3x` con `SingleChildScrollView` y botones adaptativos).
  - Integrar en `lib/presentation/auth/welcome_auth_screen.dart`:
    - Escuchar ciclo de vida (`WidgetsBindingObserver` -> `AppLifecycleState.resumed` llama `syncResendCooldown()`).
    - Cuando `authState.isPendingEmailVerification` es `true`, renderizar `PendingEmailVerificationView`.
    - Cuando `authState.lastFailure is EmailNotConfirmedFailure`, mostrar dentro de la tarjeta de error un botón de acción secundario/directo (`Key('auth_open_verification_cta')`) para abrir `PendingEmailVerificationView` con el correo ingresado.
    - Al volver (`clearPendingEmailVerification()`), regresar limpiamente al formulario conservando `draftEmail` sin dejar sesiones parciales (`FR-010`).
- **Rationale**: Mantiene `WelcomeAuthScreen` modular, testable en aislamiento y 100% conforme con `DESIGN.md` y accesibilidad compacta `320×640 @ 1.3x`.
