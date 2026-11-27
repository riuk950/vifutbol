# Data Model: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

## Entities & State Changes

### `TournamentTeam` (sin cambios de esquema)
- Al crearse desde `CreateTeamScreen` o `CreateTeamDialog`:
  - `tournamentId`: `''` (autónomo, sin fila en `tournament_teams`).
  - `coachId`: identificador del usuario autenticado (`authState.session?.user.id`).
- Al editarse desde `CreateTeamScreen(initialTeam: team)`:
  - `tournamentId`: se conserva intacto (`existingTeam.tournamentId`).

### Validation Rules (`ManageTeamsEligibilityUseCase`)
- **Creación por entrenador (`actorRole == UserRole.coach`, `isEdit == false`)**:
  - Si `tournament != null || team.tournamentId.trim().isNotEmpty` → `UnauthorizedRoleFailure`.
- **Inscripción a torneo**:
  - Reservada exclusivamente a `UserRole.organizer` (`enrollTeamInCompetition`, `registerOrUpdateTeam` con `UserRole.organizer`).
- **Actualización de datos institucionales (`isEdit == true`)**:
  - Permitida para el entrenador propietario (`team.coachId == actorUserId`) y para `UserRole.organizer`, preservando `existingTeam.tournamentId`.
