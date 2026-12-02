# Quickstart Validation Guide: Resend Email Verification (HU 31.2)

**Feature**: `077-resend-email-verification`  
**Contracts**: [resend-email-verification-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/contracts/resend-email-verification-contract.md)  
**Data Model**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/077-resend-email-verification/data-model.md)

---

## 1. Validación Local Estática y de Pruebas Automatizadas

1. Regenerar localización en español y verificar análisis estático limpio:
   ```bash
   flutter gen-l10n
   flutter analyze
   ```
2. Ejecutar las pruebas unitarias y de widget focalizadas (repositorios, controller con cooldown `clock.now()` de 60 s, fallback local, bloqueo por `EmailNotConfirmedFailure`, envío/validación 6 dígitos y responsividad `320×640 @ 1.3x`):
   ```bash
   flutter test test/infrastructure/supabase_auth_repository_test.dart \
     test/infrastructure/auth/supabase_auth_repository_test.dart \
     test/infrastructure/local_auth_repository_test.dart \
     test/application/auth_controller_test.dart \
     test/presentation/auth_flow_widget_test.dart \
     test/presentation/pending_email_verification_view_test.dart
   ```
3. Ejecutar la suite completa del repositorio confirmando `100%` de pruebas aprobadas y `0` regresiones:
   ```bash
   flutter test
   ```

---

## 2. Verificación de Secretos e Higiene de Repositorio

1. Confirmar mediante auditoría estática que `RESEND_API_KEY` / `SMTP_PASS` y credenciales SMTP reales no aparecen en ningún archivo rastreado ni en `.env.dev` / `.env.prod` / `lib/` (`0` coincidencias).
2. Confirmar que `confirmation.html` y `recovery.html` están en español correcto y renderizan tanto `{{ .ConfirmationURL }}` como `{{ .Token }}`.

---

## 3. Verificación en Servidor Oracle Cloud (Resend SMTP + GoTrue)

1. Confirmar en Oracle Cloud (`/home/ubuntu/supabase/docker/.env` y `docker compose up -d --force-recreate auth`) que:
   - `ENABLE_EMAIL_AUTOCONFIRM=false`, `SMTP_HOST=smtp.resend.com`, `SMTP_USER=resend`, `SMTP_ADMIN_EMAIL` (remitente verificado) y `SITE_URL=vifutbol://auth-callback` están activos.
   - `supabase-auth` responde `healthy` en `/auth/v1/health`.
   - Los endpoints de las plantillas `confirmation.html` y `recovery.html` devuelven HTTP `200` en español.

---

## 4. Prueba de Humo E2E Real con Correo Electrónico (DEV/PROD) + Limpieza

1. Registrar una cuenta real con correo accesible:
   - Verificar que `POST /auth/v1/signup` crea usuario pendiente (`session == null`, `email_confirmed_at IS NULL`) y **Resend** entrega el correo en español desde el remitente oficial de ViFutbol mostrando botón y código de 6 dígitos.
2. Intentar iniciar sesión antes de confirmar:
   - Verificar rechazo (`email_not_confirmed`) y aparición del aviso en español + CTA de reenvío en `WelcomeAuthScreen`.
3. Probar reenvío + cooldown de 60 s y completar la confirmación mediante el código de 6 dígitos (o deep link `vifutbol://auth-callback`), verificando acceso autenticado a onboarding/panel y limpieza limpia del usuario de prueba si se usó correo sintético antes de cerrar HU 31.2.
