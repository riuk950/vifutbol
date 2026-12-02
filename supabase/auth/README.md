# Oracle Cloud GoTrue + Resend SMTP Configuration Guide

This directory stores versioned, **secret-free** Spanish transactional HTML templates (`templates/confirmation.html`, `templates/recovery.html`) and deployment documentation for the self-hosted Supabase GoTrue (`supabase-auth`) instance on Oracle Cloud.

> **Security invariant**: NEVER commit Resend API keys (`re_*`) or real SMTP credentials into this repository or client `.env*` files. Inject them exclusively in the server-side `/home/ubuntu/supabase/docker/.env`.

## Required Server Environment Variables (`/home/ubuntu/supabase/docker/.env`)

```dotenv
# SMTP (Resend)
SMTP_HOST=smtp.resend.com
SMTP_PORT=587
SMTP_USER=resend
SMTP_PASS=<RESEND_API_KEY>
SMTP_ADMIN_EMAIL=<VERIFIED_SENDER_EMAIL>
SMTP_SENDER_NAME=ViFutbol

# Verification & Deep Link Redirects
ENABLE_EMAIL_AUTOCONFIRM=false
SITE_URL=vifutbol://auth-callback
ADDITIONAL_REDIRECT_URLS=vifutbol://auth-callback,vifutbol://auth-callback/**

# Spanish Transactional Email Subjects & Templates
GOTRUE_MAILER_SUBJECTS_CONFIRMATION=Confirma tu correo en ViFutbol
GOTRUE_MAILER_SUBJECTS_RECOVERY=Restablece tu contraseña en ViFutbol
GOTRUE_MAILER_TEMPLATES_CONFIRMATION=<PUBLIC_OR_INTERNAL_URL_TO>/confirmation.html
GOTRUE_MAILER_TEMPLATES_RECOVERY=<PUBLIC_OR_INTERNAL_URL_TO>/recovery.html
```

## Serving HTML Templates to `supabase-auth`

GoTrue (`supabase/gotrue`) loads custom mailer templates over HTTP(S). Copy `templates/confirmation.html` and `templates/recovery.html` to the Oracle Cloud reverse proxy / static container (e.g., `/home/ubuntu/supabase/docker/volumes/auth-templates/`) and expose them cleanly on an internal or public HTTP route (verify HTTP `200` from inside the `supabase-auth` container).

## Applying Changes on Oracle Cloud

1. Update `/home/ubuntu/supabase/docker/.env` and ensure `docker-compose.yml` passes `GOTRUE_MAILER_SUBJECTS_*` and `GOTRUE_MAILER_TEMPLATES_*` to the `auth` service.
2. Recreate the auth service:
   ```bash
   cd /home/ubuntu/supabase/docker
   docker compose up -d --force-recreate auth
   ```
3. Verify health and template reachability:
   ```bash
   curl -fsS http://localhost:9999/health || docker compose exec auth wget -qO- http://localhost:9999/health
   ```
