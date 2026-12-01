# Implementation Plan: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado

**Branch**: `075-guest-favorites-team-following` | **Date**: 2026-12-01 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/075-guest-favorites-team-following/spec.md)

**Input**: Feature specification from `/specs/075-guest-favorites-team-following/spec.md`

## Summary

Extender el sistema de Favoritos introducido en HU 30.1 para:
1. Mostrar la pestaña **"Favoritos"** (`Partidos · Favoritos · Noticias · Perfil`) también a usuarios visitantes o sin sesión iniciada (`session == null` o `isGuestFan == true`), presentándoles una pantalla de incentivo en español con un botón single-flight hacia el flujo de autenticación (`WelcomeAuthScreen`), mientras los roles autenticados `organizer`, `coach`, `referee` y `player` siguen viendo solo 3 pestañas (`Partidos · Noticias · Perfil`).
2. Incorporar **Equipos** (tanto clubes autónomos sin torneo asignado como equipos inscritos en competencias) dentro del sistema unificado de Favoritos (`FanFavoriteTargetType.team`), con migración idempotente de equipos seguidos previamente en `fan_favorite_teams` (`Q1 → Opción C`), renderizado con escudo circular (`KickPulseTeamCrest`) y navegación al detalle en `FavoritesTabView`, sugerencias opcionales de equipos en `FanProfileCompletionScreen`, e integración de `FanFavoriteToggleButton` en `TeamsDirectoryScreen` y `TeamDetailScreen` (incluyendo aviso en español con acción directa *"Iniciar sesión"* cuando un visitante intenta seguir desde directorios o detalle per `Q2 → Opción A`).

## Technical Context

**Language/Version**: Dart >=3.10.0 / Flutter SDK >=3.38.0  
**Primary Dependencies**: `flutter_riverpod`, `fluro`, `material_ui`, `supabase_flutter`, `flutter_localizations`, `uuid`, `intl`  
**Storage**: Hive local persistence (`LocalStorageRepository`, `LocalFanEntityFavoritesRepository`) + PostgreSQL DEV Supabase schema `vifutboldev` (`fan_favorites` with RLS & `ON DELETE CASCADE`) + offline FIFO sync outbox (`SyncOutboxEntityType.fanEntityFavorite`)  
**Testing**: `flutter_test`, `mocktail` (unit tests for domain/use-case/controller/repository + responsive widget tests at `320×640` @ `1.3x`)  
**Target Platform**: Android & iOS mobile devices  
**Project Type**: Mobile application (Clean Architecture: `domain` / `application` / `infrastructure` / `presentation`)  
**Performance Goals**: Instant optimistic UI response (<100ms local cache write + 60 fps `KickPulseTeamCrest` vector/photo rendering) and non-blocking async cloud sync  
**Constraints**: Offline-first resilience, single-flight anti-double-tap protection, `if (!mounted) return;` guards on async `.autoDispose` controllers, strict Fan-only write authorization, 100% Spanish localized UI (`lib/l10n/app_es.arb`), zero overflows at `320×640` @ `1.3x`  
**Scale/Scope**: Updates ~12 existing production files, adds 1 idempotent SQL migration, updates/adds 8 unit & widget test files

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

1. **I. La Spec Manda (`spec-driven`)**: PASS — `spec.md` fue validado (`16/16` checklist) y clarificado (`Q1 → C`, `Q2 → A`) antes de diseñar este plan.
2. **II. Integridad de Datos y Fuente de Verdad**: PASS — Unifica Competencias, Equipos y Jugadores bajo `vifutboldev.fan_favorites` (`uq_fan_favorites_user_target`, `ON DELETE CASCADE`), migra de forma idempotente desde `vifutboldev.fan_favorite_teams` sin duplicados y previene escrituras de visitantes (`0` registros locales/remotos inválidos).
3. **III. Pruebas Automatizadas como Puerta de Calidad**: PASS — Incluye cobertura completa unitaria (entidad, migración local, caso de uso, controlador, repositorio híbrido, `.autoDispose` safety) y de widgets (modo visitante CTA -> `/auth`, 4 vs 3 tabs por rol, seguir/listar/quitar equipos con `KickPulseTeamCrest`, aviso con acción de login para visitantes, chips sugeridos en perfil y layout `320×640` @ `1.3x`).
4. **IV. Arquitectura Limpia y Separación de Responsabilidades**: PASS — `FanFavoriteTargetType` y `FanFavoriteItem` permanecen puros en `lib/domain/`; `ManageFanFavoritesUseCase` y `FanEntityFavoritesController` coordinan autorización/estado en `lib/application/`; `HybridFanEntityFavoritesRepository` y la migración SQL encapsulan persistencia en `lib/infrastructure/` y `supabase/migrations/`.
5. **V. Segregación de Roles y Fidelidad al Sistema de Diseño**: PASS — Exclusividad de escritura para `UserRole.fan` autenticado; visitantes obtienen descubrimiento + invitación a registrarse; los 4 roles operativos mantienen ocultos tab y botones de seguir; UI alineada a `KickPulseColors`, `KickPulseTypography`, `KickPulseButton` y `KickPulseTeamCrest`.
6. **VI. Convenciones de Idioma y Nomenclatura**: PASS — Código técnico, identificadores, SQL y pruebas en inglés; 100% de cadenas visibles en español centralizadas en `lib/l10n/app_es.arb`.
7. **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)**: PASS — Single-flight en botones y CTA de autenticación, recuperación offline del outbox y fallback vectorial de `KickPulseTeamCrest`, descarte seguro tras `dispose()`, accesibilidad semántica y cero desbordamientos en `320×640` a `130%`.

*Post-Design Re-check*: All 7 gates remain PASS with zero violations or complexity waivers needed.

## Project Structure

### Documentation (this feature)

```text
specs/075-guest-favorites-team-following/
├── spec.md
├── checklists/
│   └── requirements.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   └── guest-favorites-and-team-following-contract.md
└── plan.md
```

### Source Code (repository root)

```text
supabase/migrations/
└── 202612010003_fan_favorites_teams_support.sql         # NEW: allow 'team' + idempotent backfill from fan_favorite_teams

lib/
├── l10n/
│   ├── app_es.arb                                       # MODIFY: add Spanish strings for visitor CTA, teams section & team suggestions
│   ├── app_localizations.dart                           # REGENERATE
│   └── app_localizations_es.dart                        # REGENERATE
├── domain/entities/
│   └── fan_favorite_item.dart                           # MODIFY: add FanFavoriteTargetType.team & parser
├── infrastructure/repositories/
│   ├── local_fan_entity_favorites_repository.dart       # MODIFY: idempotent one-time local migration from legacy fan_favorite_teams cache
│   └── hybrid_fan_entity_favorites_repository.dart      # MODIFY: resolve team target_type cleanly on fetch/upsert
├── application/controllers/
│   └── fan_entity_favorites_controller.dart             # MODIFY: add teams getter & support team suggestions/toggle
├── application/providers/
│   └── fan_entity_favorites_providers.dart              # MODIFY: wire one-time legacy local migration cleanly
└── presentation/
    ├── auth/
    │   └── welcome_auth_screen.dart                     # MODIFY: pop cleanly back to AuthGate when pushed from visitor CTA
    ├── shell/
    │   ├── app_shell_screen.dart                        # MODIFY: show Favoritos tab for visitor/unauthenticated + authenticated Fan
    │   └── tabs/
    │       └── fan_profile_completion_screen.dart       # MODIFY: add optional Equipos sugeridos FilterChips section
    ├── favorites/
    │   ├── favorites_tab_view.dart                      # MODIFY: add visitor CTA view, Equipos section (KickPulseTeamCrest -> TeamDetailScreen), /teams empty shortcut
    │   └── widgets/
    │       └── fan_favorite_toggle_button.dart          # MODIFY: show follow button for unauthenticated/guest with Spanish SnackBar + "Iniciar sesión" action
    ├── directories/
    │   └── teams_directory_screen.dart                  # MODIFY: integrate FanFavoriteToggleButton on team cards (320x640 @ 1.3x safe)
    └── teams/
        └── team_detail_screen.dart                      # MODIFY: integrate FanFavoriteToggleButton in AppBar actions

test/
├── domain/entities/fan_favorite_item_test.dart          # MODIFY: verify FanFavoriteTargetType.team roundtrip
├── application/use_cases/manage_fan_favorites_use_case_test.dart  # MODIFY: verify team follow & batch suggestions gate
├── application/controllers/fan_entity_favorites_controller_test.dart # MODIFY: verify teams getter & team toggle
├── infrastructure/sync/hybrid_fan_entity_favorites_repository_test.dart # MODIFY: verify legacy local team migration + offline team sync
└── presentation/
    ├── app_shell_widget_test.dart                       # MODIFY: verify visitor/unauthenticated 4 tabs & non-fan 3 tabs
    ├── favorites/favorites_tab_view_test.dart           # MODIFY: verify visitor CTA -> /auth, Equipos section crest + nav + unfollow, /teams shortcut
    ├── favorites/fan_favorite_toggle_button_test.dart   # MODIFY: verify unauthenticated/guest SnackBar + "Iniciar sesión" action, 0 writes
    ├── shell/fan_profile_completion_screen_test.dart    # MODIFY: verify Equipos sugeridos save & preselection
    └── teams/teams_directory_team_favorites_test.dart   # NEW: verify TeamsDirectoryScreen & TeamDetailScreen heart toggle & 320x640 @ 1.3x layout
```

**Structure Decision**: Mantiene exactamente la arquitectura limpia existente en capas `domain` / `application` / `infrastructure` / `presentation` y extiende los artefactos introducidos en HU 30.1 sin duplicar repositorios ni tablas paralelas de favoritos.

## Complexity Tracking

No Constitution violations requiring justification.
