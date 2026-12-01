# Phase 0 Research: Entorno de Base de Datos y Almacenamiento de Producción Aislado (`vifutbolprod`)

**Feature**: `076-prod-database-schema` ([spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/076-prod-database-schema/spec.md))  
**Date**: 2026-12-01  
**Notion Source**: `[Épica 31] HU 31.1: Base de Datos de Producción en Supabase Oracle con Esquema vifutbolprod basado en DEV` (`4298442e-3f49-8131-a134-e5a49386300a`)

---

## R1 — Estrategia de Aprovisionamiento SQL Modular Idempotente (`supabase/prod/`) vs Reproducción de 25 Migraciones de DEV

- **Decision**: Generar 3 scripts SQL modulares, ordenados y 100% idempotentes bajo `supabase/prod/` (`01_vifutbolprod_schema_and_tables.sql`, `02_vifutbolprod_functions_and_triggers.sql`, `03_vifutbolprod_rls_and_storage.sql`) más un script de auditoría/paridad de solo lectura (`supabase/prod/verify_vifutbolprod.sql`), acompañados por la migración de guardia en DEV `supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql`.
- **Rationale**:
  - La auditoría en vivo de `vifutboldev` (`supabase-db` en Oracle Cloud) arrojó **23 tablas** (todas con `rowsecurity = t`), **90 políticas RLS**, **21 triggers de tabla**, **1 trigger en `auth.users`** y **12 entradas en `information_schema.routines`** (11 funciones canónicas más una sobrecarga histórica de 27 parámetros de `complete_role_profile` previa a la versión final de 28 parámetros con `p_certification_document_url`).
  - Las 25 migraciones de `supabase/migrations/` contienen evolución incremental de DEV (`ALTER TABLE` encadenados, correcciones de nulabilidad en `202611190001`, migración/backfill de datos de prueba en `fan_favorites` en `202612010003`) y referencias directas a `vifutboldev` e `INSERT` hacia buckets DEV.
  - Consolidar `vifutbolprod` en 3 módulos idempotentes garantiza:
    1. Paridad exacta del estado final validado de DEV (**23 tablas**, constraints finales, índices, **11 funciones canónicas** sin sobrecargas obsoletas, **21 triggers de tabla** + **1 trigger aislado en `auth.users`**, **90 políticas RLS** + buckets PROD).
    2. Re-ejecución segura e idempotente (`CREATE SCHEMA IF NOT EXISTS`, `CREATE TABLE IF NOT EXISTS`, `CREATE OR REPLACE FUNCTION`, `DROP TRIGGER IF EXISTS ... CREATE TRIGGER`, `DROP POLICY IF EXISTS ... CREATE POLICY`, `INSERT ... ON CONFLICT DO NOTHING`) incluso con datos productivos en vivo.
    3. Cero ejecución de semillas, datos de prueba o backfills sobre `vifutbolprod`.
- **Alternatives Considered**:
  - *Reemplazar texto `vifutboldev` → `vifutbolprod` y reproducir las 25 migraciones una por una*: Rechazado porque reproduciría la firma obsoleta de 27 argumentos de `complete_role_profile`, ejecutaría bloques de limpieza/backfill heredados de DEV innecesarios sobre un esquema nuevo vacío y complicaría mantener idempotencia limpia.
  - *Dump con `pg_dump --schema vifutboldev --schema-only` sin depuración*: Rechazado porque `pg_dump` incluye definiciones con privilegios/dueños acoplados al rol exportador, omite las políticas sobre `storage.objects`/`storage.buckets` y el trigger de `auth.users`, y no produce scripts legibles e idempotentes por capa.

---

## R2 — Aislamiento del Trigger Compartido sobre `auth.users` (Clarificación Q1 → Opción A)

- **Decision**:
  1. En `lib/infrastructure/auth/supabase_auth_repository.dart`, `registerAccount` enviará `'target_schema': config.supabase.schema` dentro de `client.auth.signUp(..., data: {'full_name': trimmedName, 'target_schema': config.supabase.schema})`.
  2. Actualizar `vifutboldev.handle_new_auth_user()` mediante la migración `supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql` para que inspeccione `COALESCE(NEW.raw_user_meta_data ->> 'target_schema', 'vifutboldev')` y retorne `NEW` sin insertar cuando `target_schema = 'vifutbolprod'` (preservando `vifutboldev` cuando el metadato es `'vifutboldev'` o viene vacío por compatibilidad previa).
  3. Crear `vifutbolprod.handle_new_auth_user()` + trigger `on_auth_user_created_vifutbolprod` en `02_vifutbolprod_functions_and_triggers.sql` para que inserte en `vifutbolprod.user_accounts` **únicamente** cuando `NEW.raw_user_meta_data ->> 'target_schema' = 'vifutbolprod'`.
- **Rationale**:
  - Respeta al 100% la Opción A elegida en `/speckit-clarify`: el alta sigue siendo atómica en servidor sin requerir llamadas extra del cliente para crear la fila inicial de `user_accounts`, mantiene total compatibilidad regresiva en DEV/pruebas existentes y prepara sin fricción el terreno para **HU 31.2** (Resend email verification) y **HU 31.3** (Google Sign-In).
- **Alternatives Considered**:
  - *Trigger único centralizado leyendo ambos esquemas*: Rechazado porque acoplaría `vifutboldev` con `vifutbolprod`; con dos funciones independientes filtradas por `target_schema`, cada esquema es autónomo.
  - *Eliminar triggers en `auth.users` y delegar todo a `_ensureProfileForUser` en Dart*: Rechazado en Q1 porque rompe la atomicidad en registros con confirmación pendiente (`session == null`).

---

## R3 — Contenedores Storage Dedicados para Producción (Clarificación Q2 → Opción A)

- **Decision**:
  1. Provisionar **3 contenedores (buckets) independientes en `storage.buckets`** exclusivos para producción:
     - `player-avatars-prod` (`public = true`, límite `5 MB`, MIME `image/jpeg`, `image/png`, `image/webp`)
     - `player-documents-prod` (`public = false`, límite `5 MB`, MIME `image/jpeg`, `image/png`, `image/webp`, `application/pdf`; lectura restringida a propietario `{userId}/...`, `{userId}_...` u `Organizador`/`Entrenador` activos en **`vifutbolprod.user_accounts`** y **`vifutbolprod.players`**)
     - `team-crests-prod` (`public = true`, límite `5 MB`, MIME `image/jpeg`, `image/png`, `image/webp`)
  2. Mantener intactos los 3 buckets de DEV (`player-avatars`, `player-documents`, `team-crests`). *(Nota de auditoría: existe un bucket legado `image_team` vacío/en desuso en la instancia; DEV ni PROD lo utilizan en `lib/` ni en políticas RLS vigentes, por lo que no se duplica).*
  3. En `vifutbolprod.delete_my_account()`, eliminar únicamente objetos personales en `('player-avatars-prod', 'player-documents-prod')`.
  4. Parametrizar los nombres de bucket desde `EnvironmentConfig` (`avatarsBucket`, `documentsBucket`, `teamCrestsBucket`) inyectándolos en `SupabaseDocumentStorageRepository` (`document_scanner_providers.dart`) y en `PostgrestTeamsRemoteDataSource` (`teams_providers.dart`), eliminando el literal fijo `'team-crests'` de `lib/infrastructure/repositories/hybrid_teams_repository.dart:209`.
- **Rationale**: Cumple la Opción A aprobada en Q2 y `FR-008`–`FR-009`, evitando cualquier colisión de archivos o políticas RBAC cruzadas entre cuentas DEV y PROD.
- **Alternatives Considered**:
  - *Mismos buckets con prefijos `prod/` vs `dev/`*: Descartado por el usuario en Q2 para evitar alterar políticas y datos existentes de DEV.

---

## R4 — Eliminación de Bloqueos Legados `AppEnvironment.development` y Validación de URL/Esquema en PROD

- **Decision**:
  1. **Hallazgo crítico en `lib/domain/entities/app_environment.dart`**:
     - `EnvironmentConfig.production()` hoy usa `defaultValue: 'public'` para `SUPABASE_SCHEMA`; debe cambiarse a **`'vifutbolprod'`**.
     - `_validateSupabase(AppEnvironment.production, ...)` actualmente rechaza cualquier URL que contenga `'supabase.artbusinesstechnology.com'`. Dado que DEV y PROD residen en el **mismo servidor Supabase self-hosted en Oracle Cloud** (`https://supabase.artbusinesstechnology.com`) aislados por esquema (`vifutboldev` vs `vifutbolprod`) y buckets (`*-prod`), esta regla bloquearía el arranque en producción.
     - **Solución segura**: actualizar `_validateSupabase` para que en `production`:
       - Siga rechazando explícitamente cualquier `schema` que contenga `'dev'` o sea `'public'` si se exige aislamiento? *(Cuidado: algunos tests existentes como `supabase_providers_test.dart:114` y `auth_providers_test.dart:116` pasan `schema: 'public'` explícitamente a `SupabaseConfig(...)`, y `supabase_config_test.dart:90` espera que `EnvironmentConfig.production` rechace `https://supabase.artbusinesstechnology.com` **cuando** no está aislado — ¡ver detalle abajo!)*
       - **Análisis exacto de compatibilidad con pruebas existentes**:
         - `test/unit/infrastructure/supabase_config_test.dart:88-98` evalúa `() => EnvironmentConfig.production(supabase: const SupabaseConfig(url: 'https://supabase.artbusinesstechnology.com', anonKey: 'prod-key'))` sin pasar `schema` (toma default `'public'` en el constructor de `SupabaseConfig`), esperando `throwsA(isA<EnvironmentValidationFailure>())`!
         - Por tanto, en `_validateSupabase(AppEnvironment.production, config)`:
           - Si `url` contiene `dev-` o `.contains('dev')`, **siempre rechazar**.
           - Si `url` es el host compartido `supabase.artbusinesstechnology.com`, **permitirlo únicamente cuando `config.schema == 'vifutbolprod'`** (y rechazarlo si `config.schema` es `'public'` o contiene `'dev'`)! De ese modo:
             1) `EnvironmentConfig.production()` con `SUPABASE_SCHEMA=vifutbolprod` sobre `https://supabase.artbusinesstechnology.com` pasa la validación y exige aislamiento estricto de esquema;
             2) El test existente `supabase_config_test.dart:90` (`SupabaseConfig(url: 'https://supabase.artbusinesstechnology.com', ...)` con `schema: 'public'` por defecto) sigue lanzando `EnvironmentValidationFailure` sin romper regresiones;
             3) Cualquier intento de pasar `schema` con `'dev'` o `localStoragePrefix` con `'dev'` en `production` sigue fallando.
       - Revisar también `test/unit/application/supabase_providers_test.dart:107` (`expect(prodConfig.supabase.schema, 'public')`): actualizar este test para reflejar el nuevo contrato de HU 31.1 (`expect(prodConfig.supabase.schema, 'vifutbolprod')`).
  2. **Hallazgo crítico de 3 compuertas que deshabilitaban Supabase en PROD**:
     - `lib/application/providers/auth_providers.dart:23`: `if (config.environment == AppEnvironment.development && config.supabase.isConfigured && supabaseClient != null)`
     - `lib/application/providers/document_scanner_providers.dart:27`: `if (config.environment == AppEnvironment.development && config.supabase.isConfigured && supabaseClient != null)`
     - `lib/application/providers/sync_providers.dart:33`: `return config.environment == AppEnvironment.development && config.supabase.isConfigured && client != null;`
     - **Solución**: Reemplazar la condición `config.environment == AppEnvironment.development &&` por **`config.supabase.isConfigured && client != null`** (habilitando Supabase remoto en `development` **y** `production` siempre que exista configuración válida, y cayendo de forma segura a los repositorios locales Hive cuando no esté configurado o en tests sin `.env.prod`).
     - *(Nota sobre `auth_providers_test.dart:109`)*: el test `'uses LocalAuthRepository in production environment regardless of client'` deberá actualizarse al nuevo comportamiento esperado (`uses SupabaseAuthRepository when production SupabaseConfig is configured and falls back to LocalAuthRepository when unconfigured or offline`), validado explícitamente dentro de la especificación de HU 31.1.
  3. **Auditoría de los otros `AppEnvironment` gates**:
     - `lib/infrastructure/auth/supabase_auth_repository.dart:738/798`, `local_auth_repository.dart:172/221` y `role_onboarding_screen.dart:42`: gobiernan reglas de negocio correctas de PROD (ej. código de autorización obligatorio en PROD para Organizador/Árbitro) — **se conservan**.
     - `lib/presentation/shell/tabs/venues_tab_view.dart:118`: oculta botones de seed demo en PROD (`if (envConfig.environment == AppEnvironment.development)`) — **se conserva** (`FR-002`: PROD sin semillas de prueba).
- **Alternatives Considered**:
  - *Contratar un segundo proyecto en Supabase Cloud separado para PROD*: Fuera del alcance de HU 31.1 ("Base de Datos de Producción en Supabase Oracle con Esquema `vifutbolprod` basado en DEV"), aunque `EnvironmentConfig.production()` seguirá soportando cualquier URL HTTPS externa si se migra en el futuro.

---

## R5 — Exposición PostgREST en Oracle Cloud y Configuración de Entorno sin Secretos

- **Decision**:
  1. En `/home/ubuntu/supabase/docker/.env` (servidor Oracle Cloud `157.137.227.250`), actualizar `PGRST_DB_SCHEMAS=public,graphql_public,vifutboldev,vifutbolprod` y recrear el servicio `rest` (`docker compose up -d --force-recreate rest`) verificando que `vifutboldev` y `vifutbolprod` respondan `200 OK` vía `Accept-Profile`.
  2. Actualizar `.env.prod.example` (sin secretos reales) para documentar `SUPABASE_URL`, `SUPABASE_ANON_KEY` y `SUPABASE_SCHEMA=vifutbolprod` junto con el comando de ejecución `--flavor prod --target lib/env/main.prod.dart --dart-define-from-file=.env.prod`.
  3. Actualizar el archivo local ignorado `.env.prod` (verificado en `.gitignore` bajo `.env.*`, nunca rastreado en Git) con `SUPABASE_SCHEMA=vifutbolprod` para pruebas de humo reales desde `main.prod.dart`.
- **Alternatives Considered**:
  - *Exponer únicamente `vifutbolprod` removiendo `vifutboldev`*: Inaceptable porque interrumpiría el entorno activo de desarrollo (`FR-004`).
