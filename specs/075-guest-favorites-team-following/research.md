# Phase 0 Research: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado

**Feature Branch**: `075-guest-favorites-team-following` | **Date**: 2026-12-01  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/075-guest-favorites-team-following/spec.md)

## Research Decisions

### 1. Visibilidad del menú de navegación inferior (`AppShellScreen`)
- **Decision**: Actualizar la condición de visibilidad en `lib/presentation/shell/app_shell_screen.dart` a:
  ```dart
  final showFavoritesTab =
      (currentUser == null && shellRole == UserRole.fan) ||
      (currentUser != null &&
          (currentUser.isGuestFan || currentUser.activeRole == UserRole.fan));
  ```
  donde `shellRole` proviene de `activeUserRoleProvider`. De este modo:
  - Visitante sin sesión (`session == null`, con rol por defecto `UserRole.fan`), `Aficionado Visitante` (`isGuestFan == true`) y `Aficionado` autenticado (`activeRole == UserRole.fan`) ven los 4 destinos en el orden exacto `Partidos · Favoritos · Noticias · Perfil`.
  - Los otros cuatro roles autenticados (`organizer`, `coach`, `referee`, `player`) y las pruebas aisladas que sobreescriben `activeUserRoleProvider` con alguno de esos roles ven únicamente 3 destinos (`Partidos · Noticias · Perfil`) y redirigen `AppShellSection.favorites` de forma segura al índice `0` (`Partidos`).
- **Rationale**: Mantiene compatibilidad total con pruebas existentes de `AppShellScreen` (que prueban 3 pestañas por rol cuando `activeUserRoleProvider` es no-aficionado) y habilita el descubrimiento de **"Favoritos"** para visitantes reales (`session == null` o `isGuestFan == true`).
- **Alternatives considered**: Mostrar **"Favoritos"** incluso para `organizer`/`coach`/`referee`/`player` fue descartado porque viola `FR-002` y las reglas de segregación de HU 30.2.

### 2. Flujo de incentivo al registro en **"Favoritos"** para visitantes (`FavoritesTabView` & `WelcomeAuthScreen`)
- **Decision**: Cuando `FavoritesTabView` detecta `user == null || user.isGuestFan`, renderiza una vista dedicada en español (`Key('favorites_guest_cta_view')`) que explica los beneficios de seguir competencias, equipos y jugadores al crear una cuenta, con un botón principal `KickPulseButton` (`Key('favorites_guest_auth_cta_button')`, protección single-flight integrada) que navega vía `Navigator.of(context).pushNamed('/auth')` a `WelcomeAuthScreen`. Adicionalmente, en `WelcomeAuthScreen`, se añade un `ref.listen<AuthFlowState>(authControllerProvider, ...)` que, si la pantalla fue apilada (`Navigator.of(context).canPop()`) y la sesión pasa a autenticada no visitante o `needsOnboarding`, regresa limpiamente a la raíz (`AuthGate`) sin dejar pantallas huérfanas ni destruir la sesión visitante si el usuario pulsa "Atrás".
- **Rationale**: Reutiliza `WelcomeAuthScreen` directamente (cumpliendo la regla de negocio de HU 30.2) sin forzar `signOut()` prematuro del visitante antes de que decida iniciar sesión o crear cuenta.
- **Alternatives considered**: Hacer `signOut()` antes de ir a `/auth` fue descartado porque si el visitante regresa sin registrarse perdería su contexto en `AppShellScreen`.

### 3. Almacenamiento unificado para Equipos y migración idempotente desde `fan_favorite_teams` (`Clarificación Q1 → C`)
- **Decision**:
  1. Ampliar `enum FanFavoriteTargetType { competition, team, player }` en `lib/domain/entities/fan_favorite_item.dart` (`fromCode` mapea `'team' => FanFavoriteTargetType.team`, `'player' => FanFavoriteTargetType.player`, default `competition`).
  2. Crear migración SQL idempotente `supabase/migrations/202612010003_fan_favorites_teams_support.sql` en el esquema `vifutboldev`:
     - Actualizar el constraint `CHECK` de `vifutboldev.fan_favorites.target_type` a `IN ('competition', 'team', 'player')` (y emitir `NOTIFY pgrst, 'reload schema'`).
     - Ejecutar un backfill idempotente `INSERT INTO vifutboldev.fan_favorites ... SELECT ... FROM vifutboldev.fan_favorite_teams fft INNER JOIN vifutboldev.user_accounts ua ON ua.id = fft.user_id LEFT JOIN vifutboldev.teams t ON t.id = fft.team_id ... ON CONFLICT (user_account_id, target_type, target_id) DO NOTHING`, conservando `vifutboldev.fan_favorite_teams` intacta para notificaciones/alertas de partidos.
  3. En cliente, añadir migración local idempotente única por usuario en `LocalFanEntityFavoritesRepository` (leyendo la clave compartida `LocalFanFavoritesRepository.favoritesStorageKey` = `'vifutbol.fan_favorites.v1'`, filtrando por `userId`, preservando `'vifutbol.fan_favorites.v1'` intacta para alertas, y registrando una bandera persistente `'vifutbol.fan_entity_favorites.legacy_teams_migrated.v1.$userId'` para evitar reimportar equipos que el usuario decida dejar de seguir después).
- **Rationale**: Unifica Competencias, Equipos y Jugadores bajo una sola tabla RLS estricta (`fan_favorites` con `ON DELETE CASCADE`), un solo outbox (`SyncOutboxEntityType.fanEntityFavorite`), soporta equipos autónomos (`tournamentId` opcional), y cumple exactamente `Q1 → Opción C` sin duplicados.
- **Alternatives considered**: Adaptar `fan_favorite_teams` para aceptar `tournament_id` nulo habría roto su clave única/FK por torneo y habría duplicado flujos entre dos repositorios.

### 4. Invitación con acción directa al pulsar seguir en modo visitante (`Clarificación Q2 → A`)
- **Decision**: Actualizar `lib/presentation/favorites/widgets/fan_favorite_toggle_button.dart` para que tanto `user.isGuestFan` como `user == null` (mientras `activeRole == UserRole.fan` y fuera de pruebas aisladas sin override) muestren el botón de seguir (`Icons.favorite_border`) y al pulsarlo limpien SnackBars previos y muestren un `SnackBar` en español con `SnackBarAction(key: const Key('favorites_guest_login_snack_action'), label: l10n.favoritesGuestLoginAction, onPressed: () => Navigator.of(context).pushNamed('/auth'))`, garantizando `0` llamadas de escritura al repositorio/controlador. Los roles autenticados `organizer`, `coach`, `referee` y `player` continúan recibiendo `const SizedBox.shrink()`.
- **Rationale**: Cumple exactamente `Q2 → Opción A` reutilizando un único widget transversal en Competencias, Equipos y Jugadores.
- **Alternatives considered**: Abrir un diálogo modal completo o redirigir sin aviso al pulsar un corazón añadiría fricción excesiva.

### 5. Resolución unificada de identificador de equipo y escudo circular con respaldo (`KickPulseTeamCrest`)
- **Decision**:
  - `TeamsDirectoryScreen` utiliza el `id` maestro de `TeamDirectoryItem`, mientras que `TeamDetailScreen(teamId: ...)` puede recibir ya sea un `TeamDirectoryItem.id` o un `TournamentTeam.id` inscrito cuyo club maestro comparte `id` o nombre normalizado. Para garantizar coherencia entre `TeamsDirectoryScreen`, `TeamDetailScreen` y `FavoritesTabView`:
    - `TeamDetailScreen` resuelve el identificador canónico de seguimiento usando el club del catálogo (`teamsDirectoryControllerProvider`) cuando existe coincidencia o `team.id` directamente (tanto para equipos autónomos como inscritos).
    - En `FavoritesTabView`, la nueva sección **"Equipos"** (`favorites_teams_header` / `favorite_team_card_${item.targetId}`) observa `teamsDirectoryControllerProvider` únicamente cuando `favState.teams.isNotEmpty` (evitando lecturas one-shot `ref.read` sobre `.autoDispose`), hidrata `shortCode`, `crestShape`, `primaryColorHex`, `secondaryColorHex` y `crestUrl`, y renderiza `KickPulseTeamCrest(size: 40.0)`. Si no existe conexión o el equipo aún no está en catálogo, genera un código corto determinista de 2-3 letras desde `item.targetSubtitle` / `item.targetName` con escudo circular vectorial (`KickPulseTeamCrest` fallback).
- **Rationale**: Garantiza estado sincronizado del botón corazón entre directorio, detalle y **"Favoritos"** incluso offline o con imágenes caídas.

### 6. Sugerencias de equipos en `FanProfileCompletionScreen` y diseño compacto (`320×640` @ `1.3x`)
- **Decision**: Extender `FanProfileCompletionScreen` con una tercera subsección opcional de `FilterChip`s (`l10n.fanProfileSuggestionsTeamsTitle`) alimentada por `teamsDirectoryControllerProvider.allTeams`, preseleccionando `existingFavorites.teams` y guardando adiciones/eliminaciones junto con Competencias y Jugadores al pulsar **"Guardar perfil"** (manteniendo válido el guardado solo con avatar si no hay sugerencias o ninguna marcada). En `TeamsDirectoryScreen` y `TeamDetailScreen`, ajustar filas/acciones con `Flexible`/`Wrap` para asegurar `0` desbordamientos a `320×640` @ `1.3x`.
- **Rationale**: Reutiliza exactamente el patrón verificado en HU 30.1 eliminando duplicación lógica.
