# Implementation Plan: Sistema de Favoritos para Aficionado (Perfil con Avatar y Sugerencias + Pestaña Favoritos en Menú Inferior)

**Branch**: `074-fan-favorites-profile-tab` | **Date**: 2026-12-01 | **Spec**: [`spec.md`](spec.md)  
**Input**: Feature specification from `/specs/074-fan-favorites-profile-tab/spec.md`

## Summary

Implementar el sistema exclusivo de **Favoritos** para el rol **Aficionado autenticado** (`!user.isGuestFan && user.activeRole == UserRole.fan`): (1) ampliar la base de datos en el esquema `vifutboldev` añadiendo `photo_url` a `vifutboldev.fan_profiles`, actualizando la RPC `complete_role_profile` y creando la tabla `vifutboldev.fan_favorites` con unicidad por usuario/objetivo, políticas RLS estrictas por propietario y rol `fan`, y eliminación en cascada vía `ON DELETE CASCADE`; (2) añadir `AppShellSection.favorites` y mostrar condicionalmente 4 pestañas en `AppShellScreen` siguiendo el orden clarificado `Partidos · Favoritos · Noticias · Perfil` únicamente al Aficionado logueado; (3) crear la pantalla `FavoritesTabView` (agrupada en Competencias y Jugadores con avatar circular, navegación al detalle/ficha pública sanitizada y estado vacío en español); (4) crear el flujo `FanProfileCompletionScreen` (`/profile/fan-profile`) con foto de avatar en cámara/galería (único requisito para `"Perfil completo"`) y selección múltiple opcional de competencias y jugadores sugeridos; y (5) exponer acciones consistentes de seguir/dejar de seguir en directorios y vistas de detalle con persistencia offline-first mediante Hive y outbox sincronizado.

## Technical Context

**Language/Version**: Dart >=3.11.0 / Flutter (SDK 3.x), PostgreSQL SQL (Supabase `vifutboldev`)  
**Primary Dependencies**: `flutter_riverpod`, `material_ui` (sistema de diseño KickPulse), `fluro`, `image_picker`, `flutter_localizations` (`app_es.arb`), `supabase_flutter` / PostgREST + Supabase Storage  
**Storage**: Almacenamiento remoto PostgreSQL/Supabase (`vifutboldev.fan_favorites`, `vifutboldev.fan_profiles.photo_url`) + Storage (`player-avatars` con RLS por `auth.uid()`) + caché local offline-first Hive (`LocalStorageRepository`) + cola outbox FIFO (`HybridRepositorySupport`)  
**Testing**: `flutter_test`, `mocktail`, verificación SQL `pg_policies` / `pg_proc` sobre contenedor DEV `supabase-db`  
**Target Platform**: iOS y Android (dispositivos móviles desde `320×640` hasta `1.3x` escala tipográfica)  
**Project Type**: Aplicación móvil Clean Architecture (Domain / Application / Infrastructure / Presentation + Supabase migrations)  
**Performance Goals**: Actualización optimista local inmediata (<1 s), deduplicación determinista e idempotente por usuario y objetivo, bloqueos por elemento en curso (`inFlightKeys`) y guardado single-flight  
**Constraints**: Tab `Favoritos` y mutaciones ocultas/bloqueadas para `Aficionado Visitante` y roles no-Aficionado; compatibilidad intacta con `vifutboldev.fan_favorite_teams`; todos los textos visibles en español en `lib/l10n/app_es.arb`; privacidad estricta de Aficionado en `PlayerDossierDetailScreen`  
**Scale/Scope**: 1 nueva tabla SQL (`vifutboldev.fan_favorites`), 1 extensión de tabla (`fan_profiles.photo_url`) + actualización RPC, 1 entidad/enum de dominio + repositorio híbrido + caso de uso + controlador, 2 vistas principales nuevas (`FavoritesTabView`, `FanProfileCompletionScreen`), 1 componente reutilizable (`FanFavoriteToggleButton`), integración en 6 pantallas existentes y cobertura completa de pruebas unitarias y widget (`320×640` @ `1.3x`)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Pre-Phase 0 | Post-Phase 1 | Justificación / Evidencia |
| --- | :---: | :---: | --- |
| **I. La Spec Manda** | PASS | PASS | Respeta `FR-001`–`FR-012`, `SC-001`–`SC-005` y ambas clarificaciones (`Q1`: perfil completo por avatar únicamente; `Q2`: orden `Partidos · Favoritos · Noticias · Perfil`). |
| **II. Integridad de Datos y Fuente de Verdad** | PASS | PASS | Clave única `(user_account_id, target_type, target_id)`, `ON DELETE CASCADE` desde `user_accounts(id)`, caché local Hive y outbox idempotente sin alterar `fan_favorite_teams`. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | PASS | Pruebas planificadas para entidad, completitud `UserAccount`, `ManageFanFavoritesUseCase`, `HybridFanEntityFavoritesRepository`, `FanEntityFavoritesController`, `AppShellScreen`, `FavoritesTabView`, `FanProfileCompletionScreen` y directorios. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | PASS | Separación estricta entre `domain` (`FanFavoriteItem`, `FanEntityFavoritesRepository`, `AppShellSection`), `application` (`ManageFanFavoritesUseCase`, `FanEntityFavoritesController`), `infrastructure` (`Hybrid/Local/Remote` + Supabase Storage) y `presentation`. |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | PASS | Tab `Favoritos` y toggle activos solo para `UserRole.fan && !isGuestFan`; visibilidad pública del jugador respetada vía `sanitizedForRole`; componentes KickPulse (`KickPulseCard`, `KickPulseBadge`, `KickPulsePlayerAvatar`, `DESIGN.md`). |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | PASS | Código, entidades, migración y pruebas en inglés; todos los textos UI visibles en español centralizados en `lib/l10n/app_es.arb`. |
| **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)** | PASS | PASS | Offline-first en favoritos, guarda de conectividad al subir avatar, single-flight, `PopScope` con cambios sin guardar, manejo de permisos denegados y pruebas en `320×640` a `130%`. |

## Project Structure

### Documentation (this feature)

```text
specs/074-fan-favorites-profile-tab/
├── plan.md                                            # Este archivo (/speckit-plan)
├── research.md                                        # Phase 0: decisiones técnicas y alternativas
├── data-model.md                                      # Phase 1: entidades, tabla SQL, RLS y estados
├── quickstart.md                                      # Phase 1: guía de validación automatizada, SQL y E2E
├── contracts/
│   └── fan-favorites-and-profile-contract.md          # Phase 1: contratos de dominio, app, UI y RLS
└── checklists/
    └── requirements.md                                # Checklist de calidad de especificación
```

### Source Code (repository root)

```text
supabase/
└── migrations/
    └── 202612010002_fan_favorites_and_profile_avatar.sql        # fan_profiles.photo_url, complete_role_profile, tabla/RLS fan_favorites

lib/
├── l10n/
│   └── app_es.arb                                               # Cadenas UI en español para Favoritos y Perfil Aficionado
├── domain/
│   ├── entities/
│   │   ├── app_shell_section.dart                               # Añadir sección favorites
│   │   ├── fan_favorite_item.dart                               # Nuevo: FanFavoriteTargetType + FanFavoriteItem
│   │   ├── sync_status.dart                                     # Añadir SyncOutboxEntityType.fanEntityFavorite
│   │   └── user_account.dart                                    # Actualizar isProfileCompleteForActiveRole para UserRole.fan (solo avatar)
│   └── repositories/
│       └── fan_entity_favorites_repository.dart                 # Nuevo: contrato del repositorio de favoritos (competencia/jugador)
├── application/
│   ├── use_cases/
│   │   └── manage_fan_favorites_use_case.dart                   # Nuevo: validación rol Aficionado logueado, toggle e idempotencia
│   ├── controllers/
│   │   └── fan_entity_favorites_controller.dart                 # Nuevo: estado reactivo, guarda doble toque, caché por usuario
│   └── providers/
│       ├── fan_entity_favorites_providers.dart                  # Nuevo: wiring repositorios/useCase/controller
│       └── sync_bootstrap_provider.dart                         # Registrar eager hydration y refresh para fanEntityFavorite
├── infrastructure/
│   ├── auth/
│   │   └── supabase_auth_repository.dart                        # Seleccionar y coalescer fan_profiles.photo_url al hidratar perfil
│   ├── repositories/
│   │   ├── local_fan_entity_favorites_repository.dart           # Nuevo: persistencia Hive + stream broadcast
│   │   └── hybrid_fan_entity_favorites_repository.dart          # Nuevo: remoto vifutboldev.fan_favorites + soporte offline/outbox
│   └── sync/
│       └── supabase_cloud_sync_service.dart                     # Añadir SyncOutboxEntityType.fanEntityFavorite => prioridad 5
└── presentation/
    ├── navigation/
    │   └── app_router.dart                                      # Registrar ruta /profile/fan-profile (+ alias /favorites)
    ├── shell/
    │   ├── app_shell_screen.dart                                # Tab condicional Favoritos en pos 1 solo si activeRole == fan && !isGuest
    │   └── tabs/
    │       ├── profile_tab_view.dart                            # Enlazar CTA/tile de Aficionado a /profile/fan-profile
    │       └── fan_profile_completion_screen.dart               # Nuevo: avatar (cámara/galería <=5MB) + sugerencias + PopScope
    ├── sync/
    │   └── sync_status_bottom_sheet.dart                        # Añadir SyncOutboxEntityType.fanEntityFavorite => l10n.syncEntityFavorite
    ├── favorites/
    │   ├── favorites_tab_view.dart                              # Nuevo: tab Favoritos (Competencias, Jugadores, estado vacío)
    │   └── widgets/
    │       └── fan_favorite_toggle_button.dart                  # Nuevo: botón seguir/dejar de seguir exclusivo para Aficionado
    ├── directories/
    │   ├── competitions_directory_screen.dart                   # Integrar FanFavoriteToggleButton
    │   └── players_directory_screen.dart                        # Integrar FanFavoriteToggleButton
    ├── tournaments/
    │   └── competition_detail_screen.dart                       # Integrar FanFavoriteToggleButton
    └── players/
        └── player_dossier_detail_screen.dart                    # Integrar FanFavoriteToggleButton

test/
├── domain/
│   ├── entities/user_account_test.dart                          # Actualizar test de completitud de Aficionado (solo avatar)
│   └── entities/fan_favorite_item_test.dart                     # Nuevo: serialización e identidad compuesta
├── application/
│   ├── app_shell_controller_test.dart                           # Actualizar índice fuera de rango (5) y probar AppShellSection.favorites
│   ├── use_cases/manage_fan_favorites_use_case_test.dart        # Nuevo: rol/sesión, rechazo visitante/otros roles, lote sugerencias
│   └── controllers/fan_entity_favorites_controller_test.dart    # Nuevo: single-flight, estado reactivo
├── infrastructure/
│   └── sync/hybrid_fan_entity_favorites_repository_test.dart    # Nuevo: offline cache + cola outbox + idempotencia
└── presentation/
    ├── app_shell_widget_test.dart                               # Verificar 4 tabs Aficionado logueado vs 3 tabs Visitante/otros roles + 320x640
    ├── favorites/
    │   ├── fan_favorite_toggle_button_test.dart                 # Nuevo: comportamiento por rol (Aficionado/Visitante/otros) y tarjetas compactas
    │   └── favorites_tab_view_test.dart                         # Nuevo: estado vacío, agrupaciones, navegación, unfollow, 320x640 @ 1.3x
    ├── shell/fan_profile_completion_screen_test.dart            # Nuevo: avatar, sugerencias, offline guard, PopScope, 320x640 @ 1.3x
    └── shell/profile_tab_view_test.dart                         # Verificar navegación Aficionado a /profile/fan-profile y "Perfil completo"
```

**Structure Decision**: Se respeta integralmente la arquitectura limpia por capas existente (`domain`, `application`, `infrastructure`, `presentation`, `supabase/migrations`, `test/`), aislando los nuevos favoritos polimórficos (`fan_favorites`) respecto de `fan_favorite_teams` para evitar regresiones en alertas de equipos.

## Complexity Tracking

> Sin violaciones constitucionales ni excepciones de complejidad requeridas.
