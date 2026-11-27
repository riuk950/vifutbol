# Contracts: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

## 1. Use Case Contract (`ManageTeamsEligibilityUseCase.registerOrUpdateTeam`)
- Cuando `actorRole == UserRole.coach && !isEdit && (tournament != null || team.tournamentId.trim().isNotEmpty)`: lanza `UnauthorizedRoleFailure`.
- Cuando `tournament == null && team.tournamentId.trim().isEmpty`: permite a `coach` y `organizer` crear un equipo autónomo con todas las validaciones institucionales vigentes (nombre ≥ 3 único normalizado, sigla 2–4, colores distintos, fecha de creación no futura).

## 2. Controller Contract (`TeamsController`)
- `createTeam(...)`: cuando `actorRole == UserRole.coach`, no envía torneo (`tournament: null`), guarda el equipo, recarga `teams` y selecciona `selectedTeamId = saved.id`.
- `updateTeam(...)`: conserva `existingTeam.tournamentId` cuando `tournament == null` (evitando desinscribir accidentalmente equipos ya inscritos al editarlos desde el Panel Técnico).

## 3. UI Contracts
- **`CreateTeamScreen`**:
  - No renderiza `create_team_tournament_dropdown` ni importa/observa `tournamentsControllerProvider`.
  - No llama `loadCatalog()` en `initState()`.
  - Tras guardar exitosamente, refresca el directorio de equipos (si está disponible), muestra el `SnackBar` de confirmación en español y retorna `true` vía `Navigator.of(context).pop(true)`.
- **`CreateTeamDialog`**:
  - No renderiza selector de torneo; crea equipos autónomos (`tournament: null`).
- **`CoachPanelContent`**:
  - Al pulsar "Registrar equipo" o "Registrar otro equipo" (o "Editar"), espera el retorno de la navegación y, si es exitoso, asegura que el Panel Técnico muestre inmediatamente el equipo recién creado/actualizado.
- **`TeamsDirectoryScreen`**:
  - Al pulsar "Registrar equipo" como `UserRole.coach`, si el registro retorna `true`, refresca el directorio y navega a `/panel`.
