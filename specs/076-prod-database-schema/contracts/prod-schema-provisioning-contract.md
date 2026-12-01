# Contracts: Aprovisionamiento, Exposición y Enrutamiento de Producción (`vifutbolprod`)

**Feature**: `076-prod-database-schema` | **Date**: 2026-12-01  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/076-prod-database-schema/spec.md)

---

## 1. Provisioning Execution & Idempotency Contract

El aprovisionamiento sobre la base de datos PostgreSQL de Supabase Oracle Cloud (`supabase-db`) debe ejecutarse en el orden estricto siguiente y sin credenciales codificadas:

1. **Pre-condición en DEV** (solo en la instancia compartida con `vifutboldev`):  
   `supabase/migrations/202612010004_guard_dev_auth_trigger_for_prod.sql`
2. **Estructura Base PROD (`vifutbolprod`)**:  
   `supabase/prod/01_vifutbolprod_schema_and_tables.sql`
3. **Funciones, RPCs y Triggers PROD**:  
   `supabase/prod/02_vifutbolprod_functions_and_triggers.sql`
4. **Privilegios Mínimos, 90 Políticas RLS y 3 Buckets PROD**:  
   `supabase/prod/03_vifutbolprod_rls_and_storage.sql`
5. **Auditoría de Paridad (Solo Lectura)**:  
   `supabase/prod/verify_vifutbolprod.sql`

### Invariantes de Contrato
- Ejecutar `01` → `02` → `03` **2 veces consecutivas** debe finalizar con código de salida `0`, `0` duplicados, `0` semillas y conservación intacta de registros productivos existentes.
- `verify_vifutbolprod.sql` debe comprobar:
  - `vifutbolprod` existe y contiene las **23 tablas** equivalentes a `vifutboldev`.
  - `0` tablas de `vifutbolprod` tienen `rowsecurity = false`.
  - Cantidad de políticas RLS en `vifutbolprod` = `vifutboldev` (**90**).
  - Las 11 funciones canónicas y 21 triggers de tabla + `on_auth_user_created_vifutbolprod` existen y apuntan exclusivamente a `vifutbolprod` (cero referencias textuales a `vifutboldev` dentro de las definiciones en `pg_proc` de `vifutbolprod`).
  - Los 3 buckets (`player-avatars-prod`, `player-documents-prod`, `team-crests-prod`) existen con sus límites/visibilidad esperados.
  - Todas las tablas operativas de `vifutbolprod` inician con `0` filas.

---

## 2. Shared Authentication Routing Contract (`auth.users`)

El cliente móvil al invocar `SupabaseAuthRepository.registerAccount(...)` **SIEMPRE** debe enviar el campo resuelto `schema` (`schema = schema ?? config.supabase.schema`):

```json
{
  "full_name": "<trimmedName>",
  "target_schema": "<this.schema>"
}
```

### Tabla de Decisión de Triggers `AFTER INSERT ON auth.users`

| `NEW.raw_user_meta_data ->> 'target_schema'` | `on_auth_user_created_vifutboldev` (`vifutboldev.handle_new_auth_user`) | `on_auth_user_created_vifutbolprod` (`vifutbolprod.handle_new_auth_user`) |
|---------------------------------------------|-----------------------------------------------------------------------|-------------------------------------------------------------------------|
| `'vifutbolprod'` | **No-op** (retorna `NEW`, `0` escrituras en DEV) | **Inserta** fila inicial en `vifutbolprod.user_accounts` (`ON CONFLICT (auth_user_id) DO NOTHING`) |
| `'vifutboldev'` | **Inserta** fila inicial en `vifutboldev.user_accounts` | **No-op** (retorna `NEW`, `0` escrituras en PROD) |
| `NULL` o ausente (legado DEV) | **Inserta** fila inicial en `vifutboldev.user_accounts` | **No-op** (retorna `NEW`, `0` escrituras en PROD) |

---

## 3. PostgREST HTTP & Health Probe Contract

- En Oracle Cloud (`docker/.env` de `/home/ubuntu/supabase/docker`), la variable de esquemas expuestos debe incluir `vifutbolprod`:
  `PGRST_DB_SCHEMAS=public,graphql_public,vifutboldev,vifutbolprod`
- Toda petición del cliente móvil compilado con `lib/env/main.prod.dart` usa:
  - Header `Accept-Profile: vifutbolprod` (lecturas/RPC)
  - Header `Content-Profile: vifutbolprod` (escrituras)
  - Headers estándar `apikey` + `Authorization`
- Health probe contractual (`SupabaseHealthClient.checkHealth`):
  - Endpoint: `GET <SUPABASE_URL>/rest/v1/tournaments?select=id&limit=1` con `Accept-Profile: vifutbolprod`.
  - Respuesta esperada: HTTP `200 OK` (`[]` en entorno limpio).

---

## 4. Storage Bucket Isolation & Client Injection Contract

- `EnvironmentConfig` expone los nombres exactos de bucket según `environment`:
  - `avatarsBucket`: `'player-avatars-prod'` (PROD) / `'player-avatars'` (DEV)
  - `documentsBucket`: `'player-documents-prod'` (PROD) / `'player-documents'` (DEV)
  - `teamCrestsBucket`: `'team-crests-prod'` (PROD) / `'team-crests'` (DEV)
- Ningún repositorio en `lib/infrastructure/` ni provider en `lib/application/providers/` puede hardcodear `'player-avatars'`, `'player-documents'`, `'team-crests'` ni `'vifutboldev'` al operar en runtime; deben recibir el valor desde `EnvironmentConfig`.
- `vifutbolprod.delete_my_account()` solo elimina archivos de `storage.objects` donde `bucket_id IN ('player-avatars-prod', 'player-documents-prod')`.

---

## 5. Production Activation & Offline Fallback Contract

- En `auth_providers.dart` (`authRepositoryProvider`), `document_scanner_providers.dart` (`documentStorageRepositoryProvider`) y `sync_providers.dart` (`isRemoteCloudSyncEnabledProvider`), el modo remoto Supabase se activa **para cualquier `AppEnvironment` (`development` o `production`)** siempre que:
  `config.supabase.isConfigured && supabaseClient != null`
- Si `SUPABASE_URL` o `SUPABASE_ANON_KEY` están vacíos (ej. pruebas de unidad/widget sin `.env.prod` o ejecución offline inicial sin configurar), cada provider conserva su fallback determinista a los adaptadores locales (`LocalAuthRepository`, `LocalDocumentStorageRepository`, `Local*Repository` con namespace Hive `vifutbol_prod` completamente separado de `vifutbol_dev`).
