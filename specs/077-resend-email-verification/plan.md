# Implementation Plan: Integración con Resend para Validación y Verificación de Correo en Registro

**Branch**: `077-resend-email-verification` | **Date**: 2026-12-02 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/spec.md)  
**Input**: Feature specification from `/specs/077-resend-email-verification/spec.md`

## Summary

Integrar **Resend** como proveedor SMTP real en Supabase Auth (GoTrue `v2.189.0` en Oracle Cloud) activando confirmación obligatoria de correo (`ENABLE_EMAIL_AUTOCONFIRM=false`) para registros manuales en `vifutboldev` y `vifutbolprod`, plantillas HTML en español con identidad ViFutbol y soporte híbrido (**enlace profundo `vifutbol://auth-callback` + código OTP de 6 dígitos**), manejo completo en el cliente Flutter (`SupabaseAuthRepository`, `LocalAuthRepository`, `AuthenticateUserUseCase`, `AuthController`, `AuthFlowState`, `WelcomeAuthScreen` + `PendingEmailVerificationView`, Android/iOS deep links, cooldown de 60 s por reloj real `clock.now()` y localización centralizada en `lib/l10n/app_es.arb`).

## Technical Context

**Language/Version**: Dart >=3.10 / Flutter 3.x + Supabase GoTrue `v2.189.0` (Docker Compose en Oracle Cloud) + HTML email templates  
**Primary Dependencies**: `flutter_riverpod`, `supabase_flutter` (`^2.18.3`, con soporte integrado `app_links` y `verifyOTP`/`resend`), `clock` (`^1.1.1`), `material_ui`, `flutter_localizations`, Resend SMTP (`smtp.resend.com`)  
**Storage**: Estado efímero de verificación en memoria (`AuthFlowState`), sesión persistida en Hive tras confirmación, plantillas HTML versionadas en `supabase/auth/templates/`, secreto SMTP almacenado exclusivamente en `/home/ubuntu/supabase/docker/.env`  
**Testing**: `flutter_test` (unit + responsive `320×640 @ 1.3x` widget tests con `clock`/mocks aislados sin envíos reales), `flutter analyze`, y verificación SMTP + plantilla en Oracle Cloud  
**Target Platform**: Android (`AndroidManifest.xml`), iOS (`Info.plist`) y servidor Supabase Linux Oracle Cloud (`supabase-auth`)  
**Project Type**: Mobile app (Clean Architecture por capas) + configuración SMTP/plantillas de autenticación  
**Performance Goals**: Reenvío single-flight sin bloqueo de UI, conteo preciso de 60 s basado en `clock.now()` resiliente a segundo plano, `0` desbordamientos a `320×640 @ 1.3x`  
**Constraints**: `RESEND_API_KEY` prohibida en Git/`.env.dev`/`.env.prod` y logs móviles; no consumir cooldown de 60 s ante fallo offline; compatibilidad total de `EmailNotConfirmedFailure extends EmailVerificationRequiredFailure` con pruebas previas  
**Scale/Scope**: ~14 archivos de código/infraestructura/configuración + plantillas HTML + actualización servidor Oracle + 5 archivos de prueba

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Evaluación Pre-Diseño | Evaluación Post-Diseño (`research.md`, `data-model.md`, `contracts/`) |
|-----------|-----------------------|----------------------------------------------------------------------|
| **I. La Spec Manda** | **PASS** — `spec.md` clarificada (Q1–Q3 Opción A) y checklist `16/16`. | **PASS** — Cada requisito `FR-001`–`FR-014` mapea directamente al diseño híbrido. |
| **II. Integridad de Datos y Fuente de Verdad** | **PASS** — Cero sesiones autenticadas prematuras; `onSessionStateChanged` sincroniza perfil al confirmar. | **PASS** — Preserva enrutamiento `target_schema` (`vifutboldev` / `vifutbolprod`) en `signUp` y reenvío. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | **PASS** — Todas las capas (`domain`, `application`, `infrastructure`, `presentation`) cubiertas con mocks aislados. | **PASS** — Pruebas unitarias de cooldown `clock` + 6 dígitos + widget `320×640 @ 1.3x` incluidas. |
| **IV. Arquitectura Limpia** | **PASS** — Contratos en `AuthRepository`, reglas en `AuthenticateUserUseCase`, estado en `AuthController`. | **PASS** — Sin fuga de tipos `supabase_flutter` a dominio ni UI. |
| **V. Segregación de Roles y Fidelidad Visual** | **PASS** — Tras confirmar redirige a `AuthGate` (`RoleOnboardingScreen` o `AppShellScreen`); UI usa tokens KickPulse. | **PASS** — `PendingEmailVerificationView` respeta `KickPulseColors`/`KickPulseButton`. |
| **VI. Convenciones de Idioma (`EN` código / `ES` UI)** | **PASS** — Símbolos, archivos, plantillas técnicas y tests en inglés; UI y correos transaccionales 100% en español. | **PASS** — Todos los textos visibles centralizados en `lib/l10n/app_es.arb`. |
| **VII. Resiliencia y Experiencia Móvil (`MOBILE_GUIDELINES.md`)** | **PASS** — Cooldown por reloj real con `WidgetsBindingObserver`, single-flight, sin cooldown falso offline, cero logs sensibles. | **PASS** — Cubre salida temporal a app de correo, error de red, expiración OTP y retorno al formulario. |

## Project Structure

### Documentation (this feature)

```text
specs/077-resend-email-verification/
├── spec.md                                            # Especificación clarificada (Q1, Q2, Q3)
├── checklists/requirements.md                         # Checklist 16/16 PASS
├── research.md                                        # Decisiones R1–R5 (Phase 0)
├── data-model.md                                      # AuthFlowState extendido, fallos y config GoTrue (Phase 1)
├── contracts/
│   └── resend-email-verification-contract.md          # Contratos Dart, GoTrue, Deep Link, Widget Keys & HTML (Phase 1)
├── quickstart.md                                      # Validación local + Oracle Cloud + humo real (Phase 1)
├── plan.md                                            # Este documento
└── tasks.md                                           # Pendiente (/speckit-tasks)
```

### Source Code & Infrastructure (repository root)

```text
supabase/auth/
├── templates/
│   ├── confirmation.html                              # Plantilla HTML ViFutbol en español ({{ .ConfirmationURL }} + {{ .Token }})
│   └── recovery.html                                  # Plantilla HTML recuperación de contraseña en español
└── README.md                                          # Guía de variables SMTP Resend, subjects, URLs y despliegue seguro sin secretos

android/app/src/main/AndroidManifest.xml               # Intent-filter deep link vifutbol://auth-callback
ios/Runner/Info.plist                                  # CFBundleURLTypes para esquema vifutbol

lib/
├── l10n/
│   ├── app_es.arb                                     # Claves l10n en español para verificación pendiente, OTP 6 dígitos y cooldown
│   ├── app_localizations.dart                         # Generado vía flutter gen-l10n
│   └── app_localizations_es.dart                      # Generado vía flutter gen-l10n
├── domain/
│   ├── entities/auth_flow_state.dart                  # pendingVerificationEmail, resendCooldownUntil, isResendingVerification, isVerifyingCode, resendSuccessNotice
│   ├── failures/app_failure.dart                      # EmailNotConfirmedFailure extends EmailVerificationRequiredFailure
│   └── repositories/auth_repository.dart              # resendVerificationEmail + verifyEmailOtp
├── application/
│   ├── use_cases/authenticate_user_use_case.dart      # Validación 6 dígitos + resendVerificationEmail + verifyEmailCode
│   └── controllers/auth_controller.dart               # Single-flight resend + cooldown 60s clock.now() + verifyEmailCode + syncResendCooldown
├── infrastructure/auth/
│   ├── supabase_auth_repository.dart                  # emailRedirectTo vifutbol://auth-callback, resend, verifyOTP, EmailNotConfirmedFailure, signedIn event
│   └── local_auth_repository.dart                     # Soporte resendVerificationEmail / verifyEmailOtp para modo local/tests
└── presentation/auth/
    ├── welcome_auth_screen.dart                       # WidgetsBindingObserver + integración PendingEmailVerificationView + CTA en error EmailNotConfirmedFailure
    └── widgets/
        └── pending_email_verification_view.dart       # UI dedicada responsive (320x640 @ 1.3x), input código 6 dígitos, reenvío cooldown 60s y volver

test/
├── infrastructure/
│   ├── supabase_auth_repository_test.dart             # emailRedirectTo, target_schema, EmailNotConfirmedFailure, resend, verifyOTP, signedIn
│   ├── auth/supabase_auth_repository_test.dart        # Cobertura adicional de mapeo y estado de repositorio auth
│   └── local_auth_repository_test.dart                # Comportamiento offline/local coherente
├── application/
│   └── auth_controller_test.dart                      # Cooldown 60s con fake clock, single-flight, offline sin cooldown, verifyEmailCode 6 dígitos
└── presentation/
    ├── auth_flow_widget_test.dart                     # Signup pendiente -> PendingEmailVerificationView, login no confirmado -> CTA reenvío
    └── pending_email_verification_view_test.dart      # Render 320x640 @ 1.3x sin overflows, ingreso 6 dígitos, cooldown 60s, volver/corregir correo
```

**Structure Decision**: Se preserva intacta la arquitectura Clean en `lib/` y el árbol de pruebas en `test/`, añadiendo un único directorio `supabase/auth/` (separado de `supabase/migrations/` y `supabase/prod/`) para las plantillas HTML transaccionales de GoTrue y su guía de despliegue sin exponer secretos.

## Complexity Tracking

No hay violaciones a los 7 principios de `.specify/memory/constitution.md` (`0` excepciones).
