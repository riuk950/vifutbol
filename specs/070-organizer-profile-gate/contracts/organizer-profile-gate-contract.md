# Contract: Organizer Profile Gate for Competitions & News (HU 29.2)

**Feature Branch**: `070-organizer-profile-gate` | **Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/070-organizer-profile-gate/spec.md)

## 1. Application Provider Contract

**File**: `lib/application/providers/auth_providers.dart`

```dart
/// Reactive provider indicating whether the active organizer user meets all
/// completeness requirements to create competitions or publish news.
///
/// Returns `true` when there is no active session (preserving isolated UI
/// widget tests) or when the active role is not [UserRole.organizer].
final isOrganizerProfileCompleteProvider = Provider<bool>((ref) {
  final authState = ref.watch(authControllerProvider);
  final user = authState.session?.user;
  if (user == null || user.activeRole != UserRole.organizer) {
    return true;
  }
  return user.isProfileCompleteForActiveRole;
});
```

---

## 2. Use Case & Controller Defensive Contracts

### 2.1 `ManageTournamentsUseCase` (`lib/application/use_cases/manage_tournaments_use_case.dart`)

```dart
Future<ChampionshipTournament> saveTournament({
  required ChampionshipTournament tournament,
  required UserRole actorRole,
  ChampionshipTournament? existingTournament,
  bool confirmCriticalRuleOverride = false,
  String? auditReason,
  bool isOrganizerProfileComplete = true,
}) async
```

- **Precondition**: Executed right after `_ensureOrganizerPermission(actorRole)`.
- **Rule**: If `actorRole == UserRole.organizer && existingTournament == null && !isOrganizerProfileComplete`, throw:
  ```dart
  const UnauthorizedRoleFailure(
    'Debes completar tus datos personales y fotos de cédula antes de crear una competición.',
  );
  ```
- **Edit Exemption**: When `existingTournament != null`, completeness is NOT re-gated.

### 2.2 `TournamentsController` (`lib/application/controllers/tournaments_controller.dart`)

```dart
Future<bool> saveTournament({
  required ChampionshipTournament tournament,
  required UserRole actorRole,
  ChampionshipTournament? existingTournament,
  bool confirmCriticalRuleOverride = false,
  String? auditReason,
  List<String>? venueIds,
  bool isOrganizerProfileComplete = true,
}) async
```

- Forwards `isOrganizerProfileComplete: isOrganizerProfileComplete` to `manageTournamentsUseCase.saveTournament(...)`.
- On `UnauthorizedRoleFailure`, returns `false` and exposes the failure on `state.lastFailure`.

### 2.3 `PublishTournamentNewsUseCase` (`lib/application/use_cases/manage_tournament_news_use_cases.dart`)

```dart
Future<TournamentNewsItem> execute({
  required TournamentNewsItem newsItem,
  required UserRole userRole,
  ChampionshipTournament? tournament,
  bool isOrganizerProfileComplete = true,
}) async
```

- **Precondition**: Evaluated right after `userRole != UserRole.organizer` check.
- **Rule**: If `userRole == UserRole.organizer && !isOrganizerProfileComplete`, throw:
  ```dart
  const UnauthorizedRoleFailure(
    'Debes completar tus datos personales y fotos de cédula antes de publicar una noticia.',
  );
  ```

### 2.4 `TournamentNewsController` (`lib/application/controllers/tournament_news_controller.dart`)

```dart
Future<bool> publishNews({
  required TournamentNewsItem item,
  required UserRole userRole,
  bool isOrganizerProfileComplete = true,
}) async
```

- Forwards `isOrganizerProfileComplete: isOrganizerProfileComplete` to `publishUseCase.execute(...)`.
- On failure, sets `state.errorMessage` and returns `false`.

---

## 3. Presentation Dialog & Navigation Contract

**File**: `lib/presentation/panel/widgets/organizer_profile_required_dialog.dart`

### Public API

```dart
enum OrganizerRestrictedAction {
  createCompetition,
  publishNews,
}

class OrganizerProfileRequiredDialog extends StatelessWidget {
  const OrganizerProfileRequiredDialog({
    super.key,
    required this.action,
  });

  final OrganizerRestrictedAction action;

  static Future<bool?> show(
    BuildContext context, {
    required OrganizerRestrictedAction action,
  });
}

/// Returns `true` immediately if [isProfileComplete] is `true`.
/// Otherwise shows [OrganizerProfileRequiredDialog], navigates to
/// `/profile/organizer-personal-data` if the user taps `"Completar perfil"`,
/// and returns `false` to block the restricted creation flow.
Future<bool> ensureOrganizerProfileComplete(
  BuildContext context, {
  required bool isProfileComplete,
  required OrganizerRestrictedAction action,
});
```

### Widget Keys & Visual Requirements

| Component | Key | Behavior / Token Constraint |
| --- | --- | --- |
| Guided Dialog | `Key('organizer_profile_required_dialog')` | `KickPulseColors.surfaceElevated`, `SingleChildScrollView`, title `Row` with `Expanded` + `TextOverflow.ellipsis` (safe at `320×640` & `1.3x` scale) |
| Cancel Button | `Key('organizer_profile_gate_cancel_button')` | `TextButton` closing dialog with `false` (`l10n.actionCancel`) |
| Complete Profile Button | `Key('organizer_profile_gate_complete_button')` | Closes dialog with `true`, then `Navigator.of(context).pushNamed('/profile/organizer-personal-data')` (`l10n.organizerProfileGateCompleteAction`) |
| Direct Form Guard Banner | `Key('tournament_form_incomplete_profile_banner')` | Shown in `TournamentFormScreen` when `!_isEditMode && !isOrganizerProfileComplete` |
| Direct Form Guard CTA | `Key('tournament_form_complete_profile_button')` | Navigates to `/profile/organizer-personal-data` |

### Navigation Target

- Route Name: `'/profile/organizer-personal-data'` (registered in `lib/presentation/navigation/app_router.dart`, renders `OrganizerPersonalDataScreen`).

---

## 4. Localization Contract (`lib/l10n/app_es.arb`)

| ARB Key | Spanish Text |
| --- | --- |
| `organizerProfileGateDialogTitle` | `Perfil de organizador incompleto` |
| `organizerProfileGateCompetitionMessage` | `Antes de crear una competición, debes completar tus datos personales y cargar las fotos frontal y posterior de tu cédula.` |
| `organizerProfileGateNewsMessage` | `Antes de publicar una noticia oficial, debes completar tus datos personales y cargar las fotos frontal y posterior de tu cédula.` |
| `organizerProfileGateCompleteAction` | `Completar perfil` |
| `organizerIncompleteProfileCompetitionError` | `Debes completar tus datos personales y fotos de cédula antes de crear una competición.` |
| `organizerIncompleteProfileNewsError` | `Debes completar tus datos personales y fotos de cédula antes de publicar una noticia.` |

---

## 5. UI Caller Wiring Matrix

| File | Method / Widget | Guard Applied |
| --- | --- | --- |
| `lib/presentation/panel/widgets/organizer_competitions_section.dart` | `_handleCreate(BuildContext context)` | Awaits `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)` before callback / `pushNamed('/tournaments/form')` |
| `lib/presentation/directories/competitions_directory_screen.dart` | `_openCreateTournament(BuildContext context)` | Awaits `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)` before pushing `TournamentFormScreen` |
| `lib/presentation/shell/tabs/standings_tab_view.dart` | `_openTournamentForm(BuildContext context, WidgetRef ref, {initialTournament})` | When `initialTournament == null`, awaits `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.createCompetition)`; edit mode bypasses gate |
| `lib/presentation/tournaments/tournament_form_screen.dart` | `build` & `_handleSave` | In create mode (`!_isEditMode`), watches `isOrganizerProfileCompleteProvider`: renders `tournament_form_incomplete_profile_banner` when `false`, guards `_handleSave`, and passes `isOrganizerProfileComplete` to `saveTournament(...)` |
| `lib/presentation/panel/widgets/organizer_panel_appbar_menu.dart` | `_handlePublishNews(BuildContext context, WidgetRef ref, AppLocalizations l10n)` | Awaits `ensureOrganizerProfileComplete(..., action: OrganizerRestrictedAction.publishNews)` before `CreateNewsDialog.show(...)`; passes `isOrganizerProfileComplete` to `publishNews(...)` |
| `lib/presentation/shell/tabs/news_tab_view.dart` & `lib/presentation/news/tournament_news_feed_view.dart` | Read-only news feed | Audited: no create trigger present; reading/filtering remains unrestricted |
