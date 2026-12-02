# Quickstart Validation Guide: `vifutbolprod` en Supabase Oracle Cloud + Cliente PROD

**Feature**: `076-prod-database-schema`  
**Contract Reference**: [prod-schema-provisioning-contract.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/076-prod-database-schema/contracts/prod-schema-provisioning-contract.md)  
**Data Model Reference**: [data-model.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/076-prod-database-schema/data-model.md)

---

## 1. Prerrequisitos

- Acceso SSH al servidor Supabase Oracle Cloud (`ubuntu@157.137.227.250`, contenedor `supabase-db` y `supabase-rest`).
- Archivo `.env.prod` local (no versionado) con `SUPABASE_URL`, `SUPABASE_ANON_KEY` y `SUPABASE_SCHEMA=vifutbolprod`.
- SDK de Flutter/Dart operativo para ejecutar análisis estático y pruebas.

---

## 2. Aprovisionamiento de `vifutbolprod` y Verificación de Idempotencia

1. Aplicar la migración de guardia en DEV (`202612010004_guard_dev_auth_trigger_for_prod.sql`) seguida de `01_vifutbolprod_schema_and_tables.sql`, `02_vifutbolprod_functions_and_triggers.sql` y `03_vifutbolprod_rls_and_storage.sql` sobre `supabase-db`.
2. Re-ejecutar `01` → `02` → `03` por **segunda vez** confirmando código de salida `0`, cero errores y cero duplicados.
3. Ejecutar `supabase/prod/verify_vifutbolprod.sql` confirmando:
   - `23` tablas en `vifutbolprod`, todas con `rowsecurity = true` y `0` filas iniciales.
   - `90` políticas RLS y `3` buckets dedicados (`player-avatars-prod`, `player-documents-prod`, `team-crests-prod`).
   - `0` referencias textuales a `vifutboldev` dentro de las definiciones en `pg_proc` de `vifutbolprod`.

---

## 3. Exposición PostgREST en Oracle Cloud y Sonda HTTP

1. En `/home/ubuntu/supabase/docker/.env`, actualizar `PGRST_DB_SCHEMAS` añadiendo `vifutbolprod` junto a `vifutboldev`, y recrear el contenedor `supabase-rest` (`docker compose up -d --force-recreate rest`).
2. Ejecutar una sonda `GET /rest/v1/tournaments?select=id&limit=1` con `Accept-Profile: vifutbolprod` y otra con `Accept-Profile: vifutboldev`: ambas deben devolver `200 OK`, devolviendo `[]` en `vifutbolprod` sin afectar `vifutboldev`.
3. Verificar que intentar leer sin sesión tablas protegidas (`user_accounts`, `organizer_profiles`, `fan_favorites`) retorne `[]` / rechazo según RLS.

---

## 4. Validación del Cliente Flutter (`EnvironmentConfig` + Providers + Cero Hardcodes)

1. Confirmar mediante búsqueda estática en `lib/` que no exista ninguna referencia en runtime hardcoded a `vifutboldev` ni a los nombres de bucket DEV (`player-avatars`, `player-documents`, `team-crests`) fuera de los getters de `EnvironmentConfig` (y sus valores por defecto en modo `development`).
2. Ejecutar análisis estático y pruebas unitarias/widget de configuración y repositorios:
   ```bash
   flutter analyze
   flutter test test/domain/environment_config_test.dart \
     test/unit/domain/environment_entrypoints_config_test.dart \
     test/unit/infrastructure/supabase_config_test.dart \
     test/unit/application/supabase_providers_test.dart \
     test/application/auth_providers_test.dart \
     test/infrastructure/supabase_auth_repository_test.dart \
     test/unit/team_crest_storage_test.dart
   ```
3. Ejecutar la suite completa `flutter test` confirmando `100%` de pruebas aprobadas sin regresiones.

---

## 5. Prueba de Humo E2E en Producción + Limpieza Final

1. Ejecutar la app o cliente de verificación con `lib/env/main.prod.dart` (`--dart-define-from-file=.env.prod`), registrar un usuario sintético con correo exclusivo de humo (`smoke-prod-<timestamp>@vifutbol.test`, sin reutilizar cuentas existentes de DEV antes de invocar `delete_my_account`) y confirmar en `supabase-db` que:
   - Se creó `1` fila en `vifutbolprod.user_accounts` y `0` filas nuevas en `vifutboldev.user_accounts`.
2. Completar perfil y subir/leer un activo de prueba confirmando escritura únicamente en `vifutbolprod` y en `*-prod` Storage.
3. Invocar eliminación de cuenta (`delete_my_account`) y confirmar mediante `verify_vifutbolprod.sql` que `vifutbolprod` vuelve a estado limpio (`0` usuarios y `0` registros sintéticos) antes de cerrar HU 31.1.
