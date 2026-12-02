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

## Google OAuth (Firebase Auth + Supabase OIDC — HU 31.3)

ViFutbol uses Google Sign-In + Firebase Authentication on mobile and exchanges the verified **Google OIDC ID token** (`signInWithIdToken(provider: OAuthProvider.google, ...)`) with Oracle Cloud GoTrue.

> **Security invariant**: `GOTRUE_EXTERNAL_GOOGLE_SECRET` MUST reside strictly in server `/home/ubuntu/supabase/docker/.env` and NEVER in Git, `.env.dev`, `.env.prod`, or mobile binaries.

### Required Server Variables (`/home/ubuntu/supabase/docker/.env`)

```dotenv
GOTRUE_EXTERNAL_GOOGLE_ENABLED=true
GOTRUE_EXTERNAL_GOOGLE_CLIENT_ID=<WEB_CLIENT_ID>,<ANDROID_CLIENT_ID>,<IOS_CLIENT_ID>
GOTRUE_EXTERNAL_GOOGLE_SECRET=<GOOGLE_WEB_CLIENT_SECRET>
GOTRUE_EXTERNAL_SKIP_NONCE_CHECK=true
```

Verify provider activation after recreating `supabase-auth`:

```bash
curl -fsS https://supabase.artbusinesstechnology.com/auth/v1/settings -H "apikey: <ANON_KEY>"
# Expected: "external": { ..., "google": true }
```

### Mobile Platform Configuration

- **Client `.env.dev` / `.env.prod`**: Supply public non-secret `GOOGLE_WEB_CLIENT_ID` (used as `serverClientId` on Android so `idToken` is always issued) and optional `GOOGLE_IOS_CLIENT_ID`.
- **Android**: Place `google-services.json` (with debug & release SHA-1/SHA-256 registered in Firebase Console for `com.vifutbol.vifutbol.dev` and `com.vifutbol.vifutbol`) in `android/app/` (or flavor dirs `android/app/src/dev/` and `android/app/src/prod/`).
- **iOS**: Place `GoogleService-Info.plist` in `ios/Runner/` and add `REVERSED_CLIENT_ID` under `CFBundleURLTypes` in `ios/Runner/Info.plist`.

