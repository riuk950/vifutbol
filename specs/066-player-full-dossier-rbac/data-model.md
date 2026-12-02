# Data Model: Visualización de Ficha Completa del Jugador para Organizador y Entrenador (RBAC)

## Domain Entities

### `PlayerDossier` (`lib/domain/entities/player_dossier.dart`)
- `playerId`: `String`
- `fullName`: `String`
- `shirtNumber`: `int?`
- `primaryPosition`: `PlayerPosition`
- `secondaryPositions`: `List<String>`
- `isEligible`: `bool`
- `teamName`: `String?`
- `teamShortCode`: `String?`
- `photoUrl`: `String?` (avatar circular)
- `documentId`: `String?` (sensible — solo Organizador, Entrenador o titular)
- `phone`: `String?` (sensible)
- `email`: `String?` (sensible)
- `sex`: `String?`
- `birthDate`: `DateTime?` (para calcular edad)
- `bloodType`: `String?`
- `department`: `String?`
- `municipality`: `String?`
- `documentFrontUrl`: `String?` (ruta en bucket privado `player-documents` — sensible)
- `documentBackUrl`: `String?` (ruta en bucket privado `player-documents` — sensible)

### `PlayerDossierVisibilityPolicy` (`lib/domain/services/player_dossier_visibility_policy.dart`)
- `canViewFullDossier(UserRole observerRole, {bool isSelf = false})`: `true` si `isSelf || observerRole == UserRole.organizer || observerRole == UserRole.coach`.
- `canViewSensitiveIdentity(UserRole observerRole, {bool isSelf = false})`: igual a `canViewFullDossier` (controla `documentId`, `phone`, `email`).
- `canViewOfficialDocuments(UserRole observerRole, {bool isSelf = false})`: igual a `canViewFullDossier` (controla sección de cédula frontal/posterior y solicitud de URLs firmadas).
- `canEditProfile(UserRole observerRole, {bool isSelf = false})`: `true` únicamente si `isSelf` (siempre `false` en `PlayerDossierDetailScreen`).
