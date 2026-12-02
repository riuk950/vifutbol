# Implementation Plan: Inicio de Sesión con Google vía Firebase Authentication (HU 31.3)

**Branch**: `078-google-firebase-auth` | **Date**: 2026-12-02 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/078-google-firebase-auth/spec.md)  
**Input**: Feature specification from `/specs/078-google-firebase-auth/spec.md`

## Summary

Integrar inicio de sesión y registro rápido con Google en ViFutbol usando `firebase_core`, `firebase_auth` y `google_sign_in` encapsulados tras un adaptador inyectable (`GoogleFirebaseAuthDataSource`), intercambiando el `idToken` OIDC de Google con Supabase Auth (`signInWithIdToken(provider: OAuthProvider.google)`) sobre la instancia GoTrue de Oracle Cloud. La solución adopta automáticamente correo verificado, nombre completo y foto inicial de Google en usuarios nuevos, vincula de forma transparente correos ya registrados preservando su rol e historial, trata la cancelación del selector sin alertas críticas, revoca de manera coordinada las sesiones de Supabase, Firebase, GoogleSignIn y caché local al cerrar sesión o eliminar cuenta, y mantiene aislamiento estricto DEV/PROD y pruebas automatizadas 100% aisladas.

## Technical Context

**Language/Version**: Dart `^3.12.0` / Flutter SDK (`flutter_localizations`, `material_ui`, `intl`)  
**Primary Dependencies**: `flutter_riverpod ^2.6.1`, `supabase_flutter ^2.18.3`, `firebase_core`, `firebase_auth`, `google_sign_in`, `connectivity_plus ^6.1.4`, `hive_flutter ^1.1.0`, `flutter_dotenv ^5.2.1`  
**Storage**: PostgreSQL (`vifutboldev.user_accounts`, `vifutbolprod.user_accounts` con `photo_url` ya provisionado en HU 31.1) + Hive local encrypted/isolated session cache  
**Testing**: `flutter_test` + `mocktail ^1.0.4` (100% aislado con mocks/fakes, sin cuentas Google ni Firebase real) + `flutter analyze`  
**Target Platform**: Android (flavors `dev`: `com.vifutbol.vifutbol.dev` / `prod`: `com.vifutbol.vifutbol`, AGP `9.1.1`, Kotlin `2.3.20`, Java `17`) e iOS (`Runner`, CocoaPods) + Oracle Cloud GoTrue `v2.189.0`  
**Project Type**: Mobile app + Oracle Cloud self-hosted Supabase backend config  
**Performance Goals**: Nuevo ingreso con Google `< 15s`; usuario recurrente `< 10s`; cancelación recupera UI `< 1s`; fallo offline `< 2s`  
**Constraints**: Área táctil mínima `44×44` dp, `0` desbordamientos en `320×640 @ 130%`, `0` secretos OAuth (`GOTRUE_EXTERNAL_GOOGLE_SECRET`) o tokens en Git/cliente/logs, bloqueo *single-flight*  
**Scale/Scope**: Integración transversal en autenticación (`domain`, `application`, `infrastructure`, `presentation`, `l10n`, `android`, `ios`, Oracle Cloud `docker-compose.yml`/`.env`)

## Constitution Check

*GATE: Checked before Phase 0 research and re-checked post Phase 1 design.*

| Principle | Status | Verification Notes |
|-----------|--------|--------------------|
| I. La Spec Manda | PASS | Toda la arquitectura responde 1:1 a `FR-001`–`FR-013` y decisiones aclaradas Q1–Q3 en `spec.md`. |
| II. Integridad de Datos y Fuente de Verdad | PASS | Reutiliza `auth.users` + `user_accounts` (`photo_url` ya existente) sin duplicar usuarios al vincular por correo verificado ni sobrescribir avatares/roles existentes. |
| III. Pruebas Automatizadas como Puerta de Calidad | PASS | Puerto `GoogleFirebaseAuthDataSource` desacoplado permite pruebas aisladas de repositorio, controlador, bootstrap y widget (`320×640 @ 130%`). |
| IV. Arquitectura Limpia | PASS | `domain/` y `application/` permanecen 100% libres de `firebase_auth`/`google_sign_in`; todo vive detrás de `AuthRepository` y `GoogleFirebaseAuthDataSource`. |
| V. Segregación de Roles y KickPulse | PASS | Nuevos usuarios entran como `needsOnboarding` (`RoleOnboardingScreen`); usuarios recurrentes conservan su rol autorizado; botón cumple tokens `KickPulseButton` y `>= 44×44` dp. |
| VI. Convenciones de Idioma | PASS | Código, pruebas y artefactos técnicos en inglés; todo texto visible en español centralizado en `lib/l10n/app_es.arb`. |
| VII. Resiliencia Móvil (`MOBILE_GUIDELINES.md`) | PASS | Cubre offline pre-check, cancelación limpia sin error, *single-flight*, conservación de borradores, segundo plano, aislamiento DEV/PROD y cero secretos en logs. |

*Post-Phase 1 Re-check*: PASS (cero violaciones, sin `Complexity Tracking` requerido).

## Project Structure

### Documentation (this feature)

```text
specs/078-google-firebase-auth/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
└── contracts/
    └── google-firebase-auth-contract.md
```

### Source Code (repository root)

```text
pubspec.yaml                                                  # Add firebase_core, firebase_auth, google_sign_in
lib/
├── app_bootstrap.dart                                        # Guarded Firebase.initializeApp() with test-safe fallback
├── domain/
│   ├── entities/app_environment.dart                         # GoogleAuthConfig (webClientId / iosClientId, non-secret)
│   └── repositories/auth_repository.dart                     # Future<AuthSession?> signInWithGoogle()
├── application/
│   ├── providers/auth_providers.dart                         # Wire GoogleFirebaseAuthDataSource into SupabaseAuthRepository
│   ├── use_cases/authenticate_user_use_case.dart             # signInWithGoogle()
│   └── controllers/auth_controller.dart                      # Single-flight signInWithGoogle(), clean cancel handling
├── infrastructure/
│   └── auth/
│       ├── google_firebase_auth_data_source.dart             # New injectable Firebase + GoogleSignIn port & default impl
│       ├── supabase_auth_repository.dart                     # signInWithIdToken, photo_url seed, tri-layer signOut/deleteAccount
│       └── local_auth_repository.dart                        # Fallback offline/local signInWithGoogle() support
├── l10n/
│   └── app_es.arb                                            # authContinueWithGoogle + Spanish Google error messages
└── presentation/
    └── auth/
        └── welcome_auth_screen.dart                          # Key('auth_google_sign_in_button') with custom Google 'G' badge

android/
├── settings.gradle.kts                                       # com.google.gms.google-services plugin declaration
├── app/build.gradle.kts                                      # Apply google-services plugin for dev/prod flavors
└── app/google-services.json                                  # Provided securely during live activation (gitignored or public client config per flavor)

ios/
├── Podfile                                                   # Minimum iOS platform >= 13.0 for Firebase Auth
└── Runner/
    ├── Info.plist                                            # CFBundleURLTypes with REVERSED_CLIENT_ID
    └── GoogleService-Info.plist                              # Provided during live activation

supabase/auth/
└── README.md                                                 # Document GOTRUE_EXTERNAL_GOOGLE_* server configuration (secret-free)

test/
├── application/auth_controller_test.dart
├── infrastructure/local_auth_repository_test.dart
├── infrastructure/supabase_auth_repository_test.dart
└── presentation/auth_flow_widget_test.dart
```

**Structure Decision**: Extends the existing Clean Architecture layers (`domain`, `application`, `infrastructure`, `presentation`) plus Android/iOS native Firebase config and Oracle Cloud GoTrue environment settings, keeping tests isolated via `GoogleFirebaseAuthDataSource` dependency injection.

## Complexity Tracking

> No Constitution Check violations; table intentionally omitted/empty.
