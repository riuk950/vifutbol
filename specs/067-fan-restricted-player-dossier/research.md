# Research: Visualización Restringida de Ficha del Jugador para Aficionado (HU 28.2)

**Feature**: `067-fan-restricted-player-dossier`  
**Date**: 2026-11-27  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/067-fan-restricted-player-dossier/spec.md)

## Decisions

### Decision 1: Reutilizar `PlayerDossierDetailScreen` consumiendo `activeUserRoleProvider`
- **Decision**: Mantener una única pantalla unificada ([player_dossier_detail_screen.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/players/player_dossier_detail_screen.dart)) para todos los roles y cambiar la lectura del rol observador de `ref.watch(authControllerProvider).session?.user.activeRole ?? UserRole.fan` a `ref.watch(activeUserRoleProvider)` ([auth_providers.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/application/providers/auth_providers.dart)).
- **Rationale**: `activeUserRoleProvider` centraliza la resolución de rol para sesiones autenticadas (`UserRole.fan`) y sesiones en modo visitante/invitado (`session == null -> UserRole.fan`), además de permitir overrides reactivos en pruebas de presentación y cambios de rol en caliente sin acoplar la pantalla a detalles de `AuthFlowState`.
- **Alternatives considered**: Crear una pantalla separada `FanPlayerDossierScreen` exclusivamente para aficionados. Se descartó porque duplicaría la estructura visual, rutas y tarjetas demográficas/tácticas ya validadas en HU 28.1.

### Decision 2: Redacción en dominio mediante `PlayerDossier.sanitizedForRole(...)` (Defensa en profundidad)
- **Decision**: Agregar el método puro `PlayerDossier sanitizedForRole(UserRole observerRole, {bool isSelf = false})` en [player_dossier.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/domain/entities/player_dossier.dart), apoyado en `PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(observerRole, isSelf: isSelf)`, e invocarlo en `PlayerDossierDetailScreen` antes de construir cualquier subárbol visual.
- **Rationale**: Cuando se navega desde listados locales (p. ej. `RegisteredPlayer.documentId` en `TeamSquadTabView` o `PlayersDirectoryScreen`), el `initialDossier` en memoria puede contener `documentId`. Aplicar `sanitizedForRole(...)` asegura que, incluso en memoria y antes del renderizado, `documentId`, `phone`, `email`, `documentFrontUrl` y `documentBackUrl` queden en `null` para `UserRole.fan` y visitantes, manteniendo las rutas `documentFrontUrl`/`documentBackUrl` inaccesibles y evitando cualquier petición accidental de URL firmada.
- **Alternatives considered**: Depender únicamente de condicionales `if (canSeeSensitive)` dentro de la UI. Se descartó porque deja los datos sensibles presentes en el objeto recibido por los métodos constructores del widget.

### Decision 3: Reutilizar RPC `vifutboldev.get_player_dossier` y política RLS de Storage ya desplegadas
- **Decision**: Reutilizar sin cambios la migración [202611270001_player_dossier_rbac_select_policies.sql](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/supabase/migrations/202611270001_player_dossier_rbac_select_policies.sql) (ya aplicada en `supabase-db`), sin crear nuevas migraciones SQL.
- **Rationale**: La función `vifutboldev.get_player_dossier(p_player_id uuid, p_document_id text)` ya otorga `EXECUTE` a `anon, authenticated, service_role` y enmascara a `NULL` las columnas `document_id`, `phone`, `email`, `document_front_url` y `document_back_url` cuando `v_is_privileged` es `false` (incluyendo `anon` y usuarios con rol `fan`). Además, la política `player_documents_organizer_coach_select` sobre `storage.objects` bloquea la lectura del bucket `player-documents` para `fan` y `anon`.
- **Alternatives considered**: Crear una RPC separada `get_public_player_dossier`. Se descartó por redundante al ya existir enmascaramiento por rol dentro de `get_player_dossier`.

### Decision 4: Matriz de pruebas dedicada para Aficionado, Visitante y Navegación Pública
- **Decision**: Ampliar [player_dossier_visibility_policy_test.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/test/unit/player_dossier_visibility_policy_test.dart) con pruebas unitarias de `PlayerDossier.sanitizedForRole` y crear [fan_restricted_player_dossier_test.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/test/widget/fan_restricted_player_dossier_test.dart) para validar:
  1. Aficionado autenticado (`UserRole.fan`): renderiza avatar, nombre, edad, demografía y perfil táctico; omite `documentId`, teléfono, correo, documentación, miniaturas y botón Editar; `verifyNever(getSignedDocumentUrl)`.
  2. Visitante sin sesión (`AuthStatus.unauthenticated`, `session == null`): idéntico comportamiento restringido y cero llamadas de URL firmada.
  3. Navegación en 1 toque desde `PlayersDirectoryScreen` y `TeamSquadTabView` con rol `UserRole.fan`.
  4. Campos opcionales faltantes en español ("No registrado" / avatar fallback) y ausencia de desbordamientos en `320×640` al `130%` de escala de texto.
  5. Cambio reactivo de rol de `UserRole.organizer` a `UserRole.fan`.
- **Rationale**: Aunque HU 28.1 ya probó el modo restringido en un escenario combinado, HU 28.2 exige verificación explícita del modo visitante (`session == null`), navegación desde `PlayersDirectoryScreen` y `TeamSquadTabView` bajo rol `fan`, y redacción en dominio.
- **Alternatives considered**: Agregar únicamente un caso extra dentro de `player_dossier_detail_screen_test.dart`. Un archivo dedicado para HU 28.2 facilita trazabilidad directa con los criterios de aceptación de `067-fan-restricted-player-dossier`.
