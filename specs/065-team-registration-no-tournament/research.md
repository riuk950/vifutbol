# Research: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

## 1. Eliminación del selector de campeonato en `CreateTeamScreen` y `CreateTeamDialog`

- **Decision**: Remover `_selectedTournamentId`, la llamada a `tournamentsControllerProvider.notifier.loadCatalog()` en `CreateTeamScreen.initState()`, el `ref.watch(tournamentsControllerProvider)` y el `DropdownButtonFormField` (`create_team_tournament_dropdown`) tanto de `CreateTeamScreen` como de `CreateTeamDialog`.
- **Rationale**: Garantiza cero campos de asignación a competencia en todos los flujos de registro de equipos, elimina llamadas innecesarias al catálogo de torneos al abrir el formulario y evita por completo el error RLS `42501` en `tournament_teams` cuando un entrenador registra un club.
- **Alternatives considered**: Ocultar el selector solo para `UserRole.coach`; descartado porque la HU indica explícitamente quitar la sección en `CreateTeamScreen` y `CreateTeamDialog` y dejar la inscripción exclusivamente en la gestión de competiciones del Organizador.

## 2. Preservación de `tournamentId` en modo edición (`FR-006`)

- **Decision**: En `TeamsController.updateTeam(...)`, al editar un equipo existente (`existingTeam`), preservar `existingTeam.tournamentId` sin alterarlo (si el parámetro `tournament` no se proporciona, mantener `existingTeam.tournamentId` en lugar de sobreescribirlo con `''`).
- **Rationale**: Un equipo ya inscrito por un Organizador puede ser editado en sus datos institucionales (nombre, delegado, colores, escudo) por su entrenador propietario sin perder su inscripción actual.

## 3. Regla RBAC en `ManageTeamsEligibilityUseCase` (`FR-003`)

- **Decision**: En `ManageTeamsEligibilityUseCase.registerOrUpdateTeam(...)`, si `actorRole == UserRole.coach && !isEdit && (tournament != null || team.tournamentId.trim().isNotEmpty)`, lanzar `UnauthorizedRoleFailure('Solo el organizador puede inscribir equipos a un campeonato')`.
- **Rationale**: Garantiza en la capa de dominio/aplicación que ningún entrenador pueda inscribir un equipo directamente a un torneo mediante `createTeam` / `registerOrUpdateTeam`, dejando la inscripción exclusivamente a `UserRole.organizer` (por ejemplo, `enrollTeamInCompetition` / `AddTeamsToCompetitionModal`).
- **Impact on existing tests**: Revisar y actualizar los tests existentes de `ManageTeamsEligibilityUseCase` o widgets que registraban equipos con `actorRole: UserRole.coach` pasando un `tournament` directo para alinearlos con la nueva regla RBAC (usando `UserRole.organizer` para inscripción directa a torneo y `tournament: null` para creación autónoma de `coach`).

## 4. Retorno automático y actualización inmediata al Panel Técnico (`FR-005`)

- **Decision**:
  1. En `CreateTeamScreen._handleSubmit()`, tras un `createTeam` o `updateTeam` exitoso:
     - Invocar `ref.read(teamsDirectoryControllerProvider.notifier).refreshTeams()` en segundo plano/asíncrono (sin bloquear ni fallar si el provider no está montado en un test aislado, envuelto en `try/catch`).
     - Mostrar el `SnackBar` de confirmación en español.
     - Si el usuario es `UserRole.coach` y `Navigator.of(context).canPop()` es verdadero, retornar con `Navigator.of(context).pop(true)`.
  2. En `CoachPanelContent` (al abrir `/teams/create` o `/teams/edit`), `await Navigator.of(context).pushNamed(...)`: si el resultado es `true` (o al volver), ejecutar `ref.read(teamsControllerProvider.notifier).loadTeams()` para asegurar hidratación inmediata y reactiva del Panel Técnico (aunque `createTeam` ya actualizó `state.teams` y `selectedTeamId` inmediatamente!).
  3. En `TeamsDirectoryScreen._openCreateTeamScreen`, si el usuario es `UserRole.coach` y el resultado de `pushNamed('/teams/create')` es `true`, refrescar el directorio y navegar a `/panel` para cumplir `US2` escenario 2.
- **Rationale**: Garantiza que tanto desde `/panel` como desde `/teams`, el entrenador regrese automáticamente al Panel Técnico viendo su nuevo equipo seleccionado y actualizado al instante.
