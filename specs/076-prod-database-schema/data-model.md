# Data Model & Infrastructure Inventory: Entorno `vifutbolprod`

**Feature**: `076-prod-database-schema` | **Date**: 2026-12-01  
**Source of Truth Audited**: Esquema en vivo `vifutboldev` (`supabase-db`) + 25 migraciones en `supabase/migrations/`

---

## 1. Inventario de Entidades en `vifutbolprod` (23 Tablas · 100% RLS Habilitado)

Todas las tablas se crean en el esquema `vifutbolprod` vacías (`0` registros iniciales), con llaves primarias UUID/text idénticas a `vifutboldev`, restricciones `CHECK`, índices únicos/compuestos y llaves foráneas `ON DELETE CASCADE` / `ON DELETE SET NULL`.

### A. Identidad, Cuentas y Perfiles por Rol (5 tablas)

| Tabla (`vifutbolprod.*`) | Propósito | Relaciones Clave | RLS (`rowsecurity = true`) |
|--------------------------|-----------|------------------|---------------------------|
| `user_accounts` | Cuenta unificada multi-rol del usuario (`auth_user_id -> auth.users(id)`) | Referenciada `ON DELETE CASCADE` por todas las tablas satélite y operativas | SELECT / INSERT / UPDATE propietario (`auth.uid() = auth_user_id`), SELECT RBAC restringido |
| `organizer_profiles` | Datos personales y cédula del rol `Organizador` (`user_account_id PK/FK`) | FK -> `user_accounts(id) ON DELETE CASCADE` | Propietario autenticado (`current_user_account_id()`) |
| `coach_profiles` | Licencia técnica, identidad y documentos del rol `Entrenador` (`user_account_id PK/FK`) | FK -> `user_accounts(id) ON DELETE CASCADE` | Propietario autenticado (`current_user_account_id()`) |
| `fan_profiles` | Avatar y perfil del rol `Aficionado` (`user_account_id PK/FK`) | FK -> `user_accounts(id) ON DELETE CASCADE` | Propietario autenticado (`current_user_account_id()`) |
| `players` | Ficha deportiva, identidad completa y documentos del rol `Jugador` (y perfiles vinculados) | FK opcional -> `user_accounts(id) ON DELETE SET NULL`; FK -> `teams` | Público/autenticado para campos deportivos públicos; propietario/Organizador/Entrenador según RPC `get_player_dossier` |

### B. Competencias, Sedes y Auditoría (6 tablas)

| Tabla (`vifutbolprod.*`) | Propósito | Relaciones Clave | RLS (`rowsecurity = true`) |
|--------------------------|-----------|------------------|---------------------------|
| `tournaments` | Torneos y ligas creados por `Organizador` (con `rules_config` jsonb) | FK -> `user_accounts(id)` (`organizer_id`) | Lectura pública (`anon`/`authenticated`), escritura solo `Organizador` propietario |
| `sports_venues` | Sedes deportivas y geolocalización | `organizer_id` -> `user_accounts(id)` | Lectura pública/autenticada, gestión por `Organizador` |
| `venue_pitches` | Canchas y superficies por sede | FK -> `sports_venues(id) ON DELETE CASCADE` | Lectura pública/autenticada, gestión por `Organizador` |
| `rule_audit_entries` | Auditoría inmutable de cambios reglamentarios en torneos | FK -> `tournaments(id) ON DELETE CASCADE` | Lectura autenticada / `Organizador` propietario |
| `tournament_news` | Noticias y comunicados oficiales por torneo o generales | FK -> `tournaments(id)`, `author_account_id` -> `user_accounts(id)` | Lectura pública, publicación exclusiva de `Organizador` con perfil completo |
| `season_honor_rolls` | Cuadro de honor y distinciones por temporada | FK -> `tournaments(id) ON DELETE CASCADE` | Lectura pública, gestión por `Organizador` |

### C. Equipos, Inscripciones y Solicitudes (4 tablas)

| Tabla (`vifutbolprod.*`) | Propósito | Relaciones Clave | RLS (`rowsecurity = true`) |
|--------------------------|-----------|------------------|---------------------------|
| `teams` | Clubes autónomos (`crest_url`, `delegate_*`, `founded_date`, colores) | `owner_user_account_id` -> `user_accounts(id)` | Lectura pública, escritura `Entrenador`/`Organizador` propietario |
| `tournament_teams` | Inscripción y estado de elegibilidad de equipos en torneos | FK -> `tournaments(id)`, `teams(id)` | Lectura pública, gestión `Organizador` / `Entrenador` |
| `team_join_requests` | Solicitudes de ingreso de jugadores a equipos y aprobación del entrenador | FK -> `teams(id)`, `players(id)`, `user_accounts(id)` | Jugador solicitante y Entrenador del equipo (`respond_team_join_request`) |
| `player_internal_trackings` | Evaluaciones e historial interno privado del cuerpo técnico | FK -> `players(id)`, `teams(id)` | Restringido estrictamente a `Entrenador` |

### D. Partidos, Convocatorias y Arbitraje (5 tablas)

| Tabla (`vifutbolprod.*`) | Propósito | Relaciones Clave | RLS (`rowsecurity = true`) |
|--------------------------|-----------|------------------|---------------------------|
| `matches` | Programación, marcadores, sede/cancha y estado de partidos | FK -> `tournaments(id)`, `teams` (local/visitante), `sports_venues` | Lectura pública; creación/edición `Organizador` propietario o `Árbitro` asignado según política |
| `match_referees` | Asignación de terna arbitral por partido | FK -> `matches(id) ON DELETE CASCADE`, `user_accounts(id)` | Lectura autenticada; gestión `Organizador` |
| `match_lineup_convocations` | Convocatorias y alineaciones por partido | FK -> `matches(id)`, `teams(id)`, `players(id)` | Gestión `Entrenador`, lectura participante |
| `digital_match_reports` | Acta arbitral digital y observaciones del árbitro | FK -> `matches(id) ON DELETE CASCADE`, `referee_account_id` | Escritura estricta para `Árbitro` asignado (`is_assigned_referee_for_match`) |
| `match_events` | Goles, tarjetas, sustituciones e incidencias oficiales | FK -> `matches(id) ON DELETE CASCADE`, `digital_match_reports` | Escritura estricta para `Árbitro` asignado; lectura pública |

### E. Favoritos y Alertas de Aficionado (3 tablas)

| Tabla (`vifutbolprod.*`) | Propósito | Relaciones Clave | RLS (`rowsecurity = true`) |
|--------------------------|-----------|------------------|---------------------------|
| `fan_favorites` | Favoritos unificados del `Aficionado` (`target_type IN ('competition','team','player')`) | FK -> `user_accounts(id) ON DELETE CASCADE`, único `(user_account_id, target_type, target_id)` | Propietario `Aficionado` no visitante (`fan_favorites_*_owner_fan`) |
| `fan_favorite_teams` | Suscripción heredada de seguimiento/alertas por equipo | FK -> `user_accounts(id) ON DELETE CASCADE` | Propietario autenticado |
| `match_live_alerts` | Alertas en vivo y notificaciones arbitrales asignadas | FK -> `user_accounts(id) ON DELETE CASCADE`, `matches(id)` | Destinatario propietario |

---

## 2. Funciones Canónicas (11) y Triggers (22) en `vifutbolprod`

### Funciones en `vifutbolprod` (todas con `SET search_path = ''` cuando son `SECURITY DEFINER` o referencias explícitas `vifutbolprod.*`)

1. `vifutbolprod.set_updated_at()` — Trigger helper compartido en 20 tablas operativas.
2. `vifutbolprod.current_user_account_id()` — Resuelve el `id` en `vifutbolprod.user_accounts` asociado a `auth.uid()`.
3. `vifutbolprod.current_user_has_role(allowed_roles text[])` — Verifica autorización activa/autorizada en `vifutbolprod.user_accounts`.
4. `vifutbolprod.is_assigned_referee_for_match(p_match_id uuid)` — Valida si el usuario autenticado es árbitro asignado al partido.
5. `vifutbolprod.handle_new_auth_user()` — `AFTER INSERT ON auth.users`: inserta en `vifutbolprod.user_accounts` **solo si** `NEW.raw_user_meta_data ->> 'target_schema' = 'vifutbolprod'`.
6. `vifutbolprod.complete_role_profile(28 params)` — Única firma canónica (incluyendo `p_document_front_url`, `p_document_back_url`, `p_photo_url`, `p_certification_document_url`), operando exclusivamente sobre `vifutbolprod.user_accounts`, `vifutbolprod.organizer_profiles`, `vifutbolprod.coach_profiles`, `vifutbolprod.fan_profiles` y `vifutbolprod.players`.
7. `vifutbolprod.delete_my_account()` — Elimina media personal de `('player-avatars-prod', 'player-documents-prod')` únicamente y borra la cuenta en `vifutbolprod.user_accounts` + `auth.users` cuando pertenece a PROD.
8. `vifutbolprod.get_player_dossier(p_player_id uuid, p_document_id text)` — RBAC sobre ficha técnica del jugador en `vifutbolprod`.
9. `vifutbolprod.notify_referee_match_assigned()` — Trigger `AFTER INSERT OR UPDATE` sobre `vifutbolprod.matches` hacia `vifutbolprod.match_live_alerts`.
10. `vifutbolprod.respond_team_join_request(p_request_id uuid, p_accept boolean)` — Aceptación/rechazo atómico de solicitudes de ingreso en `vifutbolprod`.
11. `vifutbolprod.search_registered_players(p_query text)` — Búsqueda segura de jugadores en `vifutbolprod.players`.

### Regla de Guardia Cruzada sobre `auth.users`

- `on_auth_user_created_vifutboldev`: ejecuta `vifutboldev.handle_new_auth_user()`, que retorna inmediatamente si `raw_user_meta_data ->> 'target_schema' = 'vifutbolprod'`.
- `on_auth_user_created_vifutbolprod`: ejecuta `vifutbolprod.handle_new_auth_user()`, que inserta en `vifutbolprod.user_accounts` únicamente si `raw_user_meta_data ->> 'target_schema' = 'vifutbolprod'`.

---

## 3. Almacenamiento Aislado de Producción (`storage.buckets` + `storage.objects`)

| Bucket PROD | Contraparte DEV (intacta) | Visibilidad (`public`) | Límite | Tipos MIME permitidos | Política RLS `storage.objects` |
|-------------|---------------------------|------------------------|--------|-----------------------|--------------------------------|
| `player-avatars-prod` | `player-avatars` | `true` | `5 MB` | `image/jpeg`, `image/png`, `image/webp` | SELECT público; INSERT/UPDATE/DELETE solo propietario (`auth.uid()`) |
| `player-documents-prod` | `player-documents` | `false` | `5 MB` | `image/jpeg`, `image/png`, `image/webp`, `application/pdf` | SELECT: propietario **o** `Organizador`/`Entrenador` activo verificado en `vifutbolprod.user_accounts` y `vifutbolprod.players`; INSERT/UPDATE/DELETE solo propietario |
| `team-crests-prod` | `team-crests` | `true` | `5 MB` | `image/jpeg`, `image/png`, `image/webp` | SELECT público; INSERT/UPDATE/DELETE solo usuario autenticado propietario de ruta |

---

## 4. Modelo de Configuración en Cliente (`EnvironmentConfig`)

| Propiedad / Getter | `AppEnvironment.development` | `AppEnvironment.production` |
|--------------------|------------------------------|-----------------------------|
| `appName` | `'vifutbol DEV'` | `'vifutbol'` |
| `localStoragePrefix` | `'vifutbol_dev'` (Hive aislado) | `'vifutbol_prod'` (Hive aislado) |
| `supabase.schema` | `_resolveEnvVar('SUPABASE_SCHEMA', defaultValue: 'vifutboldev')` | `_resolveEnvVar('SUPABASE_SCHEMA', defaultValue: 'vifutbolprod')` |
| `avatarsBucket` | `'player-avatars'` | `'player-avatars-prod'` |
| `documentsBucket` | `'player-documents'` | `'player-documents-prod'` |
| `teamCrestsBucket` | `'team-crests'` | `'team-crests-prod'` |
| Validación cruzada | Rechaza `localStoragePrefix` con `'prod'` o `schema` con `'prod'` | Rechaza `localStoragePrefix` con `'dev'`, `schema` con `'dev'`, URLs `dev-*`, y rechaza host compartido `supabase.artbusinesstechnology.com` si `schema != 'vifutbolprod'` |
