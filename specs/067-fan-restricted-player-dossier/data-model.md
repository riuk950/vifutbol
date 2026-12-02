# Data Model: Visualización Restringida de Ficha del Jugador para Aficionado (HU 28.2)

**Feature**: `067-fan-restricted-player-dossier`  
**Date**: 2026-11-27

## 1. `PlayerDossier` (Proyección Publicada vs. Sensible)

Definido en [player_dossier.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/domain/entities/player_dossier.dart).

| Campo | Categoría | Visible para `UserRole.fan` / Visitante | Respaldo cuando falta |
| --- | --- | --- | --- |
| `playerId` | Identificador interno | No visible en UI (clave de consulta) | — |
| `fullName` | Identidad pública | **Sí** | `'Jugador'` |
| `photoUrl` | Identidad pública | **Sí** (avatar circular) | Ícono `person_outline` sobre `surfaceSubtle` |
| `birthDate` / edad | Identidad pública y demografía | **Sí** (edad calculada + fecha `dd/MM/yyyy`) | `Edad no registrada` / `No registrado` |
| `teamName` / `teamShortCode` | Contexto deportivo | **Sí** (si está presente) | Omitido si es `null` |
| `sex` | Información demográfica | **Sí** | `No registrado` |
| `bloodType` | Información demográfica | **Sí** | `No registrado` |
| `department` | Información demográfica | **Sí** | `No registrado` |
| `municipality` | Información demográfica | **Sí** | `No registrado` |
| `primaryPosition` | Perfil táctico | **Sí** | Obligatorio (`PlayerPosition`) |
| `secondaryPositions` | Perfil táctico | **Sí** | `No registrado` |
| `shirtNumber` / `isEligible` | Contexto deportivo | Uso interno / listado | — |
| `documentId` | Identidad sensible | **NO** (anulado por `sanitizedForRole`) | N/A (oculto) |
| `phone` | Contacto privado | **NO** (anulado por `sanitizedForRole`) | N/A (oculto) |
| `email` | Contacto privado | **NO** (anulado por `sanitizedForRole`) | N/A (oculto) |
| `documentFrontUrl` | Documentación privada | **NO** (anulado por `sanitizedForRole`) | N/A (oculto) |
| `documentBackUrl` | Documentación privada | **NO** (anulado por `sanitizedForRole`) | N/A (oculto) |

## 2. Regla de Transformación: `sanitizedForRole`

```dart
PlayerDossier sanitizedForRole(UserRole observerRole, {bool isSelf = false})
```

- Si `PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(observerRole, isSelf: isSelf)` es `true` (`organizer`, `coach` o `isSelf`): retorna la instancia sin cambios.
- En caso contrario (`UserRole.fan`, visitante sin sesión, `UserRole.referee` o `UserRole.player` viendo a otro jugador): retorna una copia con:
  - `documentId: null`
  - `phone: null`
  - `email: null`
  - `documentFrontUrl: null`
  - `documentBackUrl: null`

## 3. `ObserverVisibilityContext`

Resuelto mediante `activeUserRoleProvider` ([auth_providers.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/application/providers/auth_providers.dart)):
- Sesión autenticada con `activeRole == UserRole.fan` → `UserRole.fan` (vista restringida).
- Sesión nula / visitante (`AuthStatus.unauthenticated`, `session == null`) → `UserRole.fan` (vista restringida).
- El cambio dinámico de `activeUserRoleProvider` (p. ej. de `organizer` a `fan`) reconstruye `PlayerDossierDetailScreen`, re-aplica `sanitizedForRole(observerRole)` y oculta de inmediato las secciones sensibles y documentales.
