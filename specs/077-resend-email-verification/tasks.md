---
description: "Task list for HU 31.2: Integración con Resend para Validación y Verificación de Correo en Registro"
---

# Tasks: Integración con Resend para Validación y Verificación de Correo en Registro

**Input**: Design documents from `/specs/077-resend-email-verification/`  
**Prerequisites**: `plan.md` (required), `spec.md` (required for user stories), `research.md`, `data-model.md`, `contracts/resend-email-verification-contract.md`, `quickstart.md`

**Tests**: Explicit unit, controller (`clock`), and responsive (`320×640` @ `1.3x`) widget tests plus static secret audit and live GoTrue/Resend verification are included per `plan.md`, `quickstart.md`, and Notion HU 31.2 acceptance criteria.

**Organization**: Tasks are grouped by user story (`US1`–`US4`) and cross-cutting verification so each increment is independently testable.

## Format: `[ID] [P?] [Story?] Description with file path`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (`[US1]`, `[US2]`, `[US3]`, `[US4]`; omitted in Setup, Foundational, and Polish phases)
- Exact file paths are included in every task description.

---

## Phase 1: Setup (Localization & Spanish Email Templates)

**Purpose**: Prepare centralized Spanish UI strings and KickPulse-branded Spanish HTML templates before modifying auth logic or server configuration.

- [X] T001 Add 13 Spanish l10n keys (`authPendingVerificationTitle`, `authPendingVerificationSubtitle`, `authPendingVerificationSpamHint`, `authPendingVerificationCodeLabel`, `authPendingVerificationCodeHint`, `authPendingVerificationCodeAction`, `authPendingVerificationCodeInvalidError`, `authPendingVerificationResendAction`, `authPendingVerificationResendCooldown` with `{seconds}` placeholder, `authPendingVerificationResendSuccess`, `authPendingVerificationBackAction`, `authEmailNotConfirmedCta`, `authEmailVerifiedSuccess`) in `lib/l10n/app_es.arb` and regenerate `lib/l10n/app_localizations.dart` and `lib/l10n/app_localizations_es.dart` via `flutter gen-l10n`
- [X] T002 [P] Create KickPulse-branded Spanish HTML templates `supabase/auth/templates/confirmation.html` (rendering both `{{ .ConfirmationURL }}` deep-link button and prominent 6-digit `{{ .Token }}` code block) and `supabase/auth/templates/recovery.html` (`{{ .ConfirmationURL }}` + `{{ .Token }}`), plus secret-free Oracle Cloud GoTrue SMTP deployment guide `supabase/auth/README.md`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Define domain failures, repository contracts, `AuthFlowState` cooldown/OTP fields, and native Android/iOS deep-link URI registrations required across User Stories 1–4.

**⚠️ CRITICAL**: No user story phase is complete until these domain and platform primitives are in place.

- [X] T003 [P] Add `EmailNotConfirmedFailure extends EmailVerificationRequiredFailure` in `lib/domain/failures/app_failure.dart` and add `resendVerificationEmail({required String email})` and `verifyEmailOtp({required String email, required String code})` contracts to `AuthRepository` in `lib/domain/repositories/auth_repository.dart`
- [X] T004 [P] Extend `AuthFlowState` in `lib/domain/entities/auth_flow_state.dart` with `pendingVerificationEmail`, `pendingVerificationFromLogin`, `resendCooldownUntil`, `isResendingVerification`, `isVerifyingCode`, `resendSuccessNotice` (`bool`, default `false` — UI renders `l10n.authPendingVerificationResendSuccess`), plus computed getters `isPendingEmailVerification`, `remainingResendCooldownSeconds` (wall-clock `ceil` over `clock.now()`), and `canResendVerification` (updating `copyWith`, `==`, `hashCode`)
- [X] T005 [P] Configure custom deep-link URI scheme `vifutbol://auth-callback` in `android/app/src/main/AndroidManifest.xml` (`ACTION_VIEW`, `DEFAULT`, `BROWSABLE`, `android:scheme="vifutbol"`, `android:host="auth-callback"`) and `ios/Runner/Info.plist` (`CFBundleURLTypes` with `CFBundleURLSchemes` `['vifutbol']`)

**Checkpoint**: Domain model, failure types, and mobile deep-link schemes ready.

---

## Phase 3: User Story 1 - Registro con correo electrónico y envío obligatorio de verificación en español (Priority: P1) 🎯 MVP

**Goal**: Require email confirmation on signup, pass `vifutbol://auth-callback` + `target_schema`, transition `AuthController.register()` cleanly into `PendingEmailVerificationView`, and allow offline/local repository compatibility.

**Independent Test**: Submit registration in `WelcomeAuthScreen` when backend returns `session == null` (`EmailVerificationRequiredFailure`), confirm navigation switches cleanly into `PendingEmailVerificationView` displaying the registered email, inbox/spam instructions, 6-digit input, and 60s initial cooldown without granting an authenticated session or overflowing at `320×640 @ 1.3x`.

### Implementation for User Story 1

- [X] T006 [US1] Update `lib/infrastructure/auth/supabase_auth_repository.dart` (`authRedirectUrl = 'vifutbol://auth-callback'`) to pass `emailRedirectTo: authRedirectUrl` with `data: {'full_name': trimmedName, 'target_schema': schema}` in `registerAccount()`, implement `resendVerificationEmail` (`client.auth.resend(type: OtpType.signup, email: normalizedEmail, emailRedirectTo: authRedirectUrl)`), implement `verifyEmailOtp` (`client.auth.verifyOTP(type: OtpType.signup, email: normalizedEmail, token: cleanCode)` + `_ensureProfileForUser` + `_saveSessionToCache`), map `email_not_confirmed` → `EmailNotConfirmedFailure` and invalid/expired OTP → Spanish `InvalidCredentialsFailure`; implement matching `resendVerificationEmail` and `verifyEmailOtp` in `lib/infrastructure/auth/local_auth_repository.dart` (`depends on T003`)
- [X] T007 [US1] Extend `lib/application/use_cases/authenticate_user_use_case.dart` with `isValidVerificationCode` (`^\d{6}$`), `resendVerificationEmail`, and `verifyEmailCode`, and update `register()` in `lib/application/controllers/auth_controller.dart` so catching `EmailVerificationRequiredFailure` transitions into pending-verification state (`pendingVerificationEmail`, `pendingVerificationFromLogin: false`, `resendCooldownUntil: clock.now() + 60s`, clearing `lastFailure`) (`depends on T003`, `T004`, `T006`)
- [X] T008 [US1] Create `lib/presentation/auth/widgets/pending_email_verification_view.dart` (`Key('pending_email_verification_view')`, `Key('pending_verification_email_text')`, `Key('pending_verification_code_input')`, `Key('pending_verification_verify_button')`, `Key('pending_verification_resend_button')`, `Key('pending_verification_back_button')`, `>= 44×44` dp touch targets, `0` overflows at `320×640 @ 1.3x`) and render it in `lib/presentation/auth/welcome_auth_screen.dart` whenever `authState.isPendingEmailVerification` is `true` (`depends on T001`, `T004`, `T007`)

**Checkpoint**: User Story 1 (`MVP`) signup → pending verification screen works cleanly end-to-end.

---

## Phase 4: User Story 2 - Bloqueo de inicio de sesión con correo sin verificar y acceso directo al reenvío (Priority: P1)

**Goal**: Block unverified login attempts with a clear Spanish `EmailNotConfirmedFailure` (without triggering brute-force lockout) and offer a direct CTA opening `PendingEmailVerificationView` prefilled with the entered email.

**Independent Test**: Attempt sign-in with an unconfirmed account (`EmailNotConfirmedFailure`), confirm brute-force failure count is NOT incremented, verify Spanish error + `Key('auth_open_verification_cta')` render in `WelcomeAuthScreen`, and tapping opens `PendingEmailVerificationView` with the email prefilled.

### Implementation for User Story 2

- [X] T009 [US2] Update `signIn()` and add `openPendingEmailVerification({required String email, bool fromLogin = true})` and `clearPendingEmailVerification()` in `lib/application/controllers/auth_controller.dart` so `EmailNotConfirmedFailure` preserves `draftEmail` without incrementing `failedAttempts` and allows entering/exiting `PendingEmailVerificationView` cleanly (`depends on T007`)
- [X] T010 [US2] Update the failure feedback banner in `lib/presentation/auth/welcome_auth_screen.dart` so `EmailNotConfirmedFailure` renders a direct button `Key('auth_open_verification_cta')` (`l10n.authEmailNotConfirmedCta`) triggering `openPendingEmailVerification(email: _emailController.text)` (`depends on T001`, `T008`, `T009`)

**Checkpoint**: Unverified login blocking and direct transition to resend/verification view work seamlessly.

---

## Phase 5: User Story 3 - Reenvío de correo de verificación con enfriamiento (60 s) y protección anti-duplicados (Priority: P1)

**Goal**: Provide single-flight `resendVerificationEmail` with an accurate 60-second wall-clock cooldown (`clock.now()`) synchronized across app backgrounding/foregrounding and never falsely started on offline/network errors.

**Independent Test**: Tap resend rapidly twice (verify 1 remote call), verify 60s countdown persists accurately across app background/foreground (`WidgetsBindingObserver`), verify offline resend failure preserves `0` cooldown, and verify automatic button re-enable at `0`.

### Implementation for User Story 3

- [X] T011 [US3] Implement `resendVerificationEmail({required String email})` and `syncResendCooldown()` in `lib/application/controllers/auth_controller.dart` enforcing single-flight (`isResendingVerification`), wall-clock 60-second cooldown (`resendCooldownUntil = clock.now().add(Duration(seconds: 60))` and `resendSuccessNotice = true` set ONLY on success, untouched on offline/transient failures), 1-second ticker cleanup in `dispose()`, and add `WidgetsBindingObserver` (`AppLifecycleState.resumed` → `syncResendCooldown()`) in `lib/presentation/auth/welcome_auth_screen.dart` (`depends on T007`, `T008`, `T009`)

**Checkpoint**: Resend cooldown and lifecycle resilience behave deterministically.

---

## Phase 6: User Story 4 - Confirmación exitosa del correo, acceso completo y correos transaccionales en español (Priority: P1)

**Goal**: Complete hybrid confirmation via 6-digit in-app code OR deep link (`vifutbol://auth-callback`), route verified users directly to role onboarding or main shell, and activate live Resend SMTP + Spanish templates on Oracle Cloud GoTrue.

**Independent Test**: Verify 6-digit code in `PendingEmailVerificationView` AND simulate `AuthChangeEvent.signedIn` deep-link session event confirming immediate transition to `needsOnboarding` / `authenticated` with pending state cleared; confirm Oracle Cloud `supabase-auth` healthy with Resend SMTP and Spanish templates.

### Implementation for User Story 4

- [X] T012 [US4] Implement `verifyEmailCode({required String email, required String code})` (single-flight `isVerifyingCode`, clearing pending state & cooldown and transitioning to `needsOnboarding`/`authenticated`) in `lib/application/controllers/auth_controller.dart`, add `case AuthChangeEvent.signedIn:` in `SupabaseAuthRepository.onSessionStateChanged` (`lib/infrastructure/auth/supabase_auth_repository.dart`) idempotently for deep-link completion, and update `AuthController._handleRemoteSessionChange` to clear pending verification state/timers while ignoring redundant emissions matching the already-active `sessionId` and `user` (`depends on T006`, `T007`, `T011`)
- [X] T013 [US4] Configure live Resend SMTP (`SMTP_HOST=smtp.resend.com`, `SMTP_PORT=587`, `SMTP_USER=resend`, `SMTP_PASS`, `SMTP_ADMIN_EMAIL`, `SMTP_SENDER_NAME=ViFutbol`, `ENABLE_EMAIL_AUTOCONFIRM=false`), `SITE_URL=vifutbol://auth-callback`, `ADDITIONAL_REDIRECT_URLS=vifutbol://auth-callback,vifutbol://auth-callback/**`, Spanish subjects (`GOTRUE_MAILER_SUBJECTS_CONFIRMATION`, `GOTRUE_MAILER_SUBJECTS_RECOVERY`), and served Spanish HTML templates (`supabase/auth/templates/confirmation.html`, `recovery.html`) on Oracle Cloud (`/home/ubuntu/supabase/docker/.env` and `docker-compose.yml`, requesting verified sender & Resend API key from operator securely without writing secrets to Git), recreate `supabase-auth`, and verify `/auth/v1/health` + template HTTP `200` (`depends on T002`, `T005`, `T012`)

**Checkpoint**: Hybrid verification works end-to-end in app and against Oracle Cloud GoTrue + Resend.

---

## Phase 7: Automated Tests, Security Audit & Live E2E Verification

**Purpose**: Full isolated test coverage across infrastructure, application controller, and responsive UI (`320×640 @ 1.3x`), secret hygiene audit, full regression gate, and live email verification smoke test.

- [X] T014 [P] Expand `test/infrastructure/supabase_auth_repository_test.dart`, verify `test/infrastructure/auth/supabase_auth_repository_test.dart`, and update `test/infrastructure/local_auth_repository_test.dart` testing `emailRedirectTo: 'vifutbol://auth-callback'` + `target_schema` in `registerAccount`, `EmailNotConfirmedFailure` mapping on unconfirmed `signInWithEmail`, `resendVerificationEmail`, `verifyEmailOtp` (valid, invalid/expired, offline), and `AuthChangeEvent.signedIn` deep-link session emission (`depends on T006`, `T012`)
- [X] T015 [P] Expand `test/application/auth_controller_test.dart` covering pending verification transition on signup, unverified login preserving `draftEmail` without brute-force increment, single-flight `resendVerificationEmail`, wall-clock 60s cooldown via `withClock` + `syncResendCooldown`, zero false cooldown on offline failure, `verifyEmailCode` 6-digit validation & session routing, and `clearPendingEmailVerification` (`depends on T007`, `T009`, `T011`, `T012`)
- [X] T016 [P] Expand `test/presentation/auth_flow_widget_test.dart` and create `test/presentation/pending_email_verification_view_test.dart` testing signup → `PendingEmailVerificationView`, unverified-login `Key('auth_open_verification_cta')`, 6-digit code submit & validation error, resend cooldown display/disable, back-to-auth edit flow, Spanish localization, and `0` `RenderFlex` overflows at `320×640 @ 1.3x` (`depends on T008`, `T010`, `T011`, `T012`)
- [X] T017 Audit tracked files, `.env*` client files, and `lib/` confirming `0` Resend API keys, `0` SMTP passwords, and `0` logged confirmation tokens/URLs (`depends on T013`)
- [X] T018 Run `flutter gen-l10n`, `flutter analyze` (`0` errors, `0` warnings), and full `flutter test` suite confirming `100%` pass rate and `0` regressions (`depends on T014`–`T017`)
- [X] T019 Execute live end-to-end verification against Oracle Cloud GoTrue + Resend (`vifutboldev`/`vifutbolprod`): verify pending signup creates unconfirmed user with `session == null`, Resend dispatches Spanish email with link & 6-digit code from verified sender, unverified login rejects with `email_not_confirmed`, confirmation + session hydration succeed cleanly, and synthetic test account is cleaned up (`depends on T013`, `T018`)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Phase 1 (Setup)**: Starts immediately (`T001` l10n + `T002` HTML templates/README in parallel).
- **Phase 2 (Foundational)**: `T003`, `T004`, `T005` run in parallel right away; **blocks** Phases 3–6.
- **Phase 3 (US1 - MVP)**: `T006` → `T007` → `T008`.
- **Phase 4 (US2)**: `T009` → `T010` (depends on `T007`/`T008`).
- **Phase 5 (US3)**: `T011` (depends on `T007`–`T009`).
- **Phase 6 (US4)**: `T012` (app OTP + deep-link completion) and `T013` (Oracle Cloud Resend SMTP & templates) — `T013` can run alongside `T014`–`T016` once operator supplies verified Resend sender & API key for server `.env`.
- **Phase 7 (Verification)**: `T014`, `T015`, `T016` run in parallel once app changes `T006`–`T012` finish; followed by `T017` → `T018` → `T019`.

### Parallel Opportunities

- **Setup**: `T001` (`app_es.arb` + `flutter gen-l10n`) + `T002` (`supabase/auth/templates/*.html` + `README.md`).
- **Foundational**: `T003` (`app_failure.dart` + `auth_repository.dart`) + `T004` (`auth_flow_state.dart`) + `T005` (`AndroidManifest.xml` + `Info.plist`).
- **Tests**: `T014` (repository tests) + `T015` (`AuthController` tests) + `T016` (`WelcomeAuthScreen` & `PendingEmailVerificationView` widget tests).

---

## Parallel Example: Setup & Foundational + Test Phase

```bash
# Setup + Foundational in parallel:
Task: "T001 Spanish l10n keys in lib/l10n/app_es.arb"
Task: "T002 Spanish HTML templates in supabase/auth/templates/"
Task: "T003 EmailNotConfirmedFailure + AuthRepository verification methods"
Task: "T004 AuthFlowState cooldown & pending verification fields"
Task: "T005 vifutbol://auth-callback deep link in AndroidManifest.xml & Info.plist"

# Test suites in parallel after T012:
Task: "T014 Infrastructure auth repository tests"
Task: "T015 AuthController unit & clock cooldown tests"
Task: "T016 WelcomeAuthScreen & PendingEmailVerificationView widget tests"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete **Phase 1: Setup** (`T001`–`T002`).
2. Complete **Phase 2: Foundational** (`T003`–`T005`).
3. Complete **Phase 3: User Story 1** (`T006`–`T008`).
4. **STOP and VALIDATE**: Confirm pending registration displays `PendingEmailVerificationView` in Spanish without premature session creation or compact overflow.

### Incremental Delivery

1. Deliver **US1 (MVP)**: Signup pending flow + base resend/OTP repository plumbing (`T006`–`T008`).
2. Deliver **US2**: Unverified login blocking + direct resend CTA (`T009`–`T010`).
3. Deliver **US3**: 60s wall-clock cooldown + lifecycle sync + single-flight lock (`T011`).
4. Deliver **US4**: 6-digit OTP verification + `vifutbol://auth-callback` deep link + Oracle Cloud Resend SMTP & Spanish templates (`T012`–`T013`).
5. Finish **Phase 7**: Isolated test suites + zero-secret audit + `flutter analyze` + full `flutter test` + live Resend verification (`T014`–`T019`).
