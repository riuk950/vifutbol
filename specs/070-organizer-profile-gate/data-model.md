# Data Model & State Transitions: Organizer Profile Gate (HU 29.2)

**Feature Branch**: `070-organizer-profile-gate` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md)

This feature introduces no new database tables or persisted domain models; it derives an operational gate from `UserAccount` (HU 29.1) and models the restricted UI/application action semantics.

---

## 1. Existing Authoritative Entity (Reused from HU 29.1)

### `UserAccount` (`lib/domain/entities/user_account.dart`)

- **`isProfileCompleteForActiveRole`** (`bool` getter):
  When `activeRole == UserRole.organizer` and `isGuestFan == false`, returns `true` iff all 13 mandatory organizer criteria are satisfied:
  1. `phone` non-empty
  2. `documentId` non-empty
  3. `roleProfile.firstName` non-empty
  4. `roleProfile.firstSurname` non-empty
  5. `roleProfile.sex` non-empty
  6. `roleProfile.birthDate != null`
  7. `PlayerPersonalDataUtils.calculateAge(roleProfile.birthDate!) >= 18`
  8. `roleProfile.bloodType` non-empty
  9. `roleProfile.department` non-empty
  10. `roleProfile.municipality` non-empty
  11. `roleProfile.organizationName` non-empty
  12. `roleProfile.baseCity` non-empty
  13. `roleProfile.documentFrontUrl` non-empty **AND** `roleProfile.documentBackUrl` non-empty

---

## 2. Derived Gate State & Presentation Enum

### `OrganizerRestrictedAction` (`lib/presentation/panel/widgets/organizer_profile_required_dialog.dart`)

| Value | Description | Trigger Entry Points | Target Unblocked Flow |
| --- | --- | --- | --- |
| `createCompetition` | Creating a new championship tournament | `OrganizerCompetitionsSection`, `CompetitionsDirectoryScreen`, `StandingsTabView` (`initialTournament == null`), direct `/tournaments/form` | `TournamentFormScreen` (create mode) + `TournamentsController.saveTournament` |
| `publishNews` | Creating/publishing an official news item | `OrganizerPanelAppBarMenu` | `CreateNewsDialog` + `TournamentNewsController.publishNews` |

### `isOrganizerProfileCompleteProvider` (`lib/application/providers/auth_providers.dart`)

- **Type**: `Provider<bool>`
- **Derivation Rules**:
  - Reads `authControllerProvider`.
  - Let `user = authState.session?.user`.
  - If `user == null` → `true` (unauthenticated/isolated test harness fallback; role capability checks handle unauthenticated actions elsewhere).
  - If `user.activeRole != UserRole.organizer` → `true` (organizer-specific gate only evaluates organizer sessions).
  - Otherwise → `user.isProfileCompleteForActiveRole`.

---

## 3. Business Validation Rules

| Layer | Operation | Condition to Allow | Failure on Violation |
| --- | --- | --- | --- |
| Application (`ManageTournamentsUseCase.saveTournament`) | Create tournament (`existingTournament == null`) | `actorRole == UserRole.organizer` **AND** `isOrganizerProfileComplete == true` | Throws `UnauthorizedRoleFailure('Debes completar tus datos personales y fotos de cédula antes de crear una competición.')` |
| Application (`ManageTournamentsUseCase.saveTournament`) | Edit tournament (`existingTournament != null`) | `actorRole == UserRole.organizer` (profile completeness **not** required for edits) | Only normal role/lifecycle validations apply |
| Application (`PublishTournamentNewsUseCase.execute`) | Publish news | `userRole == UserRole.organizer` **AND** `isOrganizerProfileComplete == true` | Throws `UnauthorizedRoleFailure('Debes completar tus datos personales y fotos de cédula antes de publicar una noticia.')` |
| Presentation (`TournamentFormScreen`) | Direct open at `/tournaments/form` | `_isEditMode == true` **OR** `isOrganizerProfileComplete == true` | Renders `tournament_form_incomplete_profile_banner` with `"Completar perfil"` button instead of allowing creation save |
| Presentation (Buttons & Menus) | Tap Create Competition / Publish News | `isOrganizerProfileComplete == true` | Opens `OrganizerProfileRequiredDialog` with `"Cancelar"` and `"Completar perfil"` (`-> /profile/organizer-personal-data`) |

---

## 4. Session State Transitions (Unlock Lifecycle)

```text
[Organizer Session: Incomplete Profile]
   │  (user.isProfileCompleteForActiveRole == false)
   ├── Tap Create Competition / Publish News
   │     └─► OrganizerProfileRequiredDialog shown (no form opened, 0 records created)
   │           ├── Tap "Cancelar" / close ─► Stay on current screen, no side effects
   │           └── Tap "Completar perfil" ─► Push '/profile/organizer-personal-data'
   │
   ├── Direct navigation '/tournaments/form' (create mode)
   │     └─► Shows 'tournament_form_incomplete_profile_banner'
   │           └── Tap "Completar perfil" ─► Push '/profile/organizer-personal-data'
   │
   └── Direct controller/use-case call (saveTournament new / publishNews)
         └─► Rejects with UnauthorizedRoleFailure, 0 records persisted

[Organizer saves all 13 fields + front/back ID photos in OrganizerPersonalDataScreen]
   │  AuthController updates session.user
   ▼
[isOrganizerProfileCompleteProvider recomputes == true immediately]
   │
   └── Same active session (no app restart)
         ├── OrganizerCompetitionsSection / StandingsTabView / CompetitionsDirectoryScreen -> opens /tournaments/form
         ├── TournamentFormScreen (if popped back or re-entered) -> renders form & allows saveTournament
         └── OrganizerPanelAppBarMenu -> opens CreateNewsDialog & allows publishNews
```
