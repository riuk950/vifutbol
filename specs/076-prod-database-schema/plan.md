# Implementation Plan: Entorno de Base de Datos y Almacenamiento de Producción Aislado (`vifutbolprod`)

**Branch**: `076-prod-database-schema` | **Date**: 2026-12-01 | **Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/076-prod-database-schema/spec.md)  
**Input**: Feature specification from `/specs/076-prod-database-schema/spec.md`

## Summary

Aprovisionar y habilitar el entorno productivo **100% aislado** `vifutbolprod` sobre la instancia Supabase Self-Hosted en Oracle Cloud (`157.137.227.250`) tomando como línea base exacta las **23 tablas**, **90 políticas RLS**, **11 funciones canónicas**, **21 triggers de tabla** y **3 categorías de almacenamiento activo** validadas en `vifutboldev`. Se implementa:
1. **Base de datos modular idempotente (`supabase/prod/`)** en 3 scripts ordenados + verificador de paridad, junto con una migración de guardia en DEV (`202612010004_guard_dev_auth_trigger_for_prod.sql`) para enrutar `auth.users` por `raw_user_meta_data ->> 'target_schema'` (**Clarificación Q1 → Opción A**).
2. **Contenedores Storage dedicados a producción** (`player-avatars-prod`, `player-documents-prod`, `team-crests-prod`) con políticas RLS propietarias/RBAC sobre `vifutbolprod` y limpieza exclusiva dentro de `vifutbolprod.delete_my_account()` (**Clarificación Q2 → Opción A**).
3. **Exposición PostgREST en Oracle Cloud** añadiendo `vifutbolprod` a `PGRST_DB_SCHEMAS` sin interrumpir `vifutboldev`.
4. **Desbloqueo real de producción en el cliente Flutter**: actualizar `EnvironmentConfig.production()` (schema default `'vifutbolprod'`, buckets `*-prod` dinámicos y validación estricta de aislamiento), pasar `target_schema` en `signUp`, parametrizar buckets en `SupabaseDocumentStorageRepository` y `PostgrestTeamsRemoteDataSource`, y eliminar las 3 compuertas legadas `config.environment == AppEnvironment.development` en `auth_providers.dart`, `document_scanner_providers.dart` y `sync_providers.dart` conservando fallback seguro a Hive local cuando no haya credenciales configuradas.

## Technical Context

**Language/Version**: Dart >=3.10 / Flutter 3.x + PostgreSQL 15 PL/pgSQL (Supabase Self-Hosted en Oracle Cloud)  
**Primary Dependencies**: `flutter_riverpod`, `supabase_flutter`, `flutter_dotenv`, `hive_flutter`, `http`, `docker compose` (PostgREST + GoTrue + Storage en servidor Oracle)  
**Storage**: Esquema PostgreSQL `vifutbolprod` (23 tablas con RLS), 3 buckets Storage dedicados (`player-avatars-prod`, `player-documents-prod`, `team-crests-prod`) y Hive local aislado con prefijo `vifutbol_prod`  
**Testing**: `flutter_test`, `flutter analyze`, scripts SQL de paridad (`verify_vifutbolprod.sql`) y sondas HTTP PostgREST `200 OK`  
**Target Platform**: Android / iOS (`lib/env/main.prod.dart` + `.env.prod`) y servidor Linux Oracle Cloud (`supabase-db` / `supabase-rest`)  
**Project Type**: Mobile app (Clean Architecture por capas: `domain` / `application` / `infrastructure` / `presentation`) + infraestructura Supabase SQL/Docker  
**Performance Goals**: Arranque offline-first inmediato sin bloqueo de UI, sonda healthcheck HTTP <= 5s, aprovisionamiento SQL idempotente < 10s  
**Constraints**: Cero credenciales/secretos en Git, `0` registros de prueba iniciales en `vifutbolprod`, `0` llamadas cruzadas entre `vifutboldev` y `vifutbolprod`, tolerancia a tests sin `.env.prod` mediante fallback Hive local, mensajes de error al usuario en español sin exponer infraestructura  
**Scale/Scope**: 23 tablas, 90 políticas RLS, 11 funciones canónicas, 22 triggers, 3 buckets PROD, 10 archivos Dart/test principales y 4 scripts SQL

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Evaluación Pre-Diseño | Evaluación Post-Diseño (`research.md`, `data-model.md`, `contracts/`) |
|-----------|-----------------------|----------------------------------------------------------------------|
| **I. La Spec Manda** | **PASS** — `spec.md` + `clarify` (Q1/Q2) completos y `requirements.md` 16/16. | **PASS** — Cada artefacto SQL/Dart mapea 1:1 a `FR-001`–`FR-014`. |
| **II. Integridad de Datos y Fuente de Verdad** | **PASS** — Replicación completa de FKs `ON DELETE CASCADE`, triggers y RPCs atómicas. | **PASS** — `verify_vifutbolprod.sql` verifica 23 tablas, constraints, triggers e inicio en `0` filas; `localStoragePrefix` (`vifutbol_prod`) aísla Hive. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | **PASS** — Incluye tests de `EnvironmentConfig`, providers, `signUp` y buckets. | **PASS** — Se actualizan y amplían suites en `test/` + `flutter analyze` + `flutter test` completo + prueba de humo limpia. |
| **IV. Arquitectura Limpia** | **PASS** — `EnvironmentConfig` sigue en `domain`, inyección en `application/providers`, detalles en `infrastructure`. | **PASS** — `SupabaseDocumentStorageRepository` y `PostgrestTeamsRemoteDataSource` reciben nombres de bucket por constructor sin acoplar `domain`. |
| **V. Segregación de Roles y Fidelidad Visual** | **PASS** — RLS y RPCs (`complete_role_profile`, `get_player_dossier`, `delete_my_account`) replican los 5 roles. | **PASS** — Las 90 políticas RLS y RBAC sobre `player-documents-prod` consultan exclusivamente `vifutbolprod.user_accounts`. |
| **VI. Convenciones de Idioma (`EN` código / `ES` UI)** | **PASS** — SQL, identificadores, migraciones, tests y commits en inglés; mensajes de error UI en español. | **PASS** — Verificado en contratos y planes de prueba. |
| **VII. Resiliencia y Experiencia Móvil (`MOBILE_GUIDELINES.md`)** | **PASS** — Conserva fallback offline Hive y single-flight en outbox/auth sin filtrar secretos en logs (`toSafeDiagnosticMap`). | **PASS** — `EnvironmentConfig.production()` sin credenciales no rompe arranque local ni tests widget. |

## Project Structure

### Documentation (this feature)

```text
specs/076-prod-database-schema/
├── spec.md                                            # Especificación clarificada (Q1 + Q2)
├── checklists/requirements.md                         # Checklist 16/16 PASS
├── research.md                                        # Decisiones R1–R5 (Phase 0)
├── data-model.md                                      # Inventario 23 tablas, 11 RPCs, 3 buckets (Phase 1)
├── contracts/
│   └── prod-schema-provisioning-contract.md           # Contratos SQL, Auth, PostgREST y Storage (Phase 1)
├── quickstart.md                                      # Guía reproducible de verificación E2E (Phase 1)
├── plan.md                                            # Este documento
└── tasks.md                                           # Pendiente (/speckit-tasks)
```

### Source Code & Infrastructure (repository root)

```text
.env.prod.example                                                      # Actualizar plantilla PROD (agregar SUPABASE_SCHEMA=vifutbolprod, sin secretos)
.env.prod                                                              # Archivo local ignorado en git: añadir SUPABASE_SCHEMA=vifutbolprod para smoke E2E

supabase/
├── migrations/
│   └── 202612010004_guard_dev_auth_trigger_for_prod.sql               # Guardia en vifutboldev.handle_new_auth_user para ignorar target_schema='vifutbolprod'
└── prod/
    ├── 01_vifutbolprod_schema_and_tables.sql                          # Esquema vifutbolprod + 23 tablas + PK/FK/CHECK + índices
    ├── 02_vifutbolprod_functions_and_triggers.sql                     # 11 funciones canónicas + 21 triggers + trigger auth.users filtrado por vifutbolprod
    ├── 03_vifutbolprod_rls_and_storage.sql                            # Privilegios mínimos + 90 políticas RLS + 3 buckets *-prod y storage.objects RLS
    └── verify_vifutbolprod.sql                                        # Auditoría read-only de paridad estructural, RLS, funciones, triggers y conteo 0 filas

lib/
├── domain/entities/app_environment.dart                               # Default SUPABASE_SCHEMA='vifutbolprod', getters avatarsBucket/documentsBucket/teamCrestsBucket, validación URL/esquema PROD
├── application/providers/
│   ├── auth_providers.dart                                            # Activar SupabaseAuthRepository en PROD cuando SupabaseConfig esté configurado
│   ├── document_scanner_providers.dart                                # Activar SupabaseDocumentStorageRepository en PROD inyectando buckets *-prod
│   ├── sync_providers.dart                                            # Activar hybrid cloud sync en PROD cuando SupabaseConfig esté configurado
│   └── teams_providers.dart                                           # Pasar teamCrestsBucket de EnvironmentConfig a PostgrestTeamsRemoteDataSource
└── infrastructure/
    ├── auth/supabase_auth_repository.dart                             # Enviar data: {'full_name': ..., 'target_schema': schema} (resolved via schema ?? config.supabase.schema) en client.auth.signUp()
    ├── repositories/hybrid_teams_repository.dart                      # Inyectar teamCrestBucketName en PostgrestTeamsRemoteDataSource (eliminar literal 'team-crests')
    └── storage/supabase_document_storage_repository.dart              # Mantener defaults dev para compatibilidad unitaria y aceptar buckets parametrizados desde EnvironmentConfig

test/
├── unit/domain/environment_entrypoints_config_test.dart               # Validar schema 'vifutbolprod' y buckets *-prod en EnvironmentConfig.production()
├── unit/infrastructure/supabase_config_test.dart                      # Validar aceptación de host compartido con schema='vifutbolprod' y rechazo si schema='public' o 'dev'
├── unit/application/supabase_providers_test.dart                      # Actualizar aserción schema default de EnvironmentConfig.production() a 'vifutbolprod'
├── application/auth_providers_test.dart                               # Verificar SupabaseAuthRepository activo en PROD configurado + fallback LocalAuthRepository sin credenciales
├── unit/application/document_scanner_providers_test.dart              # Verificar SupabaseDocumentStorageRepository en PROD con buckets *-prod (nuevo o ampliado)
├── unit/application/sync_providers_test.dart                          # Verificar isRemoteCloudSyncEnabledProvider == true en PROD configurado y false sin config
└── infrastructure/supabase_auth_repository_test.dart                  # Verificar que signUp envía target_schema del entorno activo
```

**Structure Decision**: Se mantiene intacta la arquitectura Clean existente bajo `lib/`, `test/` y `supabase/migrations/`, añadiendo únicamente la carpeta dedicada `supabase/prod/` para los artefactos consolidados e idempotentes de aprovisionamiento de producción (evitando contaminar el historial de migraciones de DEV con duplicados de las 25 migraciones).

## Complexity Tracking

No hay violaciones a los 7 principios de `.specify/memory/constitution.md` (`0` excepciones requeridas).
