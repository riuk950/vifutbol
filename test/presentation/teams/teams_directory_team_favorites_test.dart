import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/teams_directory_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/directory_providers.dart';
import 'package:vifutbol/application/providers/fan_entity_favorites_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/teams_providers.dart';
import 'package:vifutbol/application/providers/tournaments_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/connectivity_status.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_draft.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/teams_repository.dart';
import 'package:vifutbol/domain/repositories/tournaments_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';
import 'package:vifutbol/presentation/directories/teams_directory_screen.dart';
import 'package:vifutbol/presentation/teams/team_detail_screen.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _TestAuthController extends AuthController {
  _TestAuthController(UserAccount user)
      : super(
          authRepository: _MockAuthRepository(),
          authenticateUserUseCase: _MockAuthenticateUserUseCase(),
        ) {
    state = AuthFlowState(
      status: AuthStatus.authenticated,
      session: AuthSession(
        sessionId: 'sess-t',
        user: user,
        sessionToken: 'tok-t',
        authenticatedAt: DateTime(2026, 12, 1),
      ),
    );
  }
}

class _FakeLocalStorage implements LocalStorageRepository {
  final Map<String, String> _store = {};

  @override
  Future<void> clearNamespace() async => _store.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async =>
      LocalStorageStatus(isPersistent: true, storageNamespace: storagePrefix);

  @override
  bool get isUsingFallbackMemory => true;

  @override
  Future<String?> readString(String key) async => _store[key];

  @override
  Future<void> writeString(String key, String value) async => _store[key] = value;
}

class _FakeConnectivity implements ConnectivityRepository {
  @override
  Future<NetworkConnectionStatus> checkConnectivity() async =>
      NetworkConnectionStatus.connected;

  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(NetworkConnectionStatus.connected);
}

class _RecordingFavoritesRepo implements FanEntityFavoritesRepository {
  final List<FanFavoriteItem> items = [];
  int writeCount = 0;

  @override
  Future<void> addFavorite(FanFavoriteItem item) async {
    writeCount++;
    items.removeWhere((i) => i.compositeKey == item.compositeKey);
    items.add(item);
  }

  @override
  Future<void> addFavoritesBatch(List<FanFavoriteItem> batch) async {
    writeCount++;
    for (final item in batch) {
      items.removeWhere((i) => i.compositeKey == item.compositeKey);
      items.add(item);
    }
  }

  @override
  Future<List<FanFavoriteItem>> loadFavorites(String userId) async =>
      List<FanFavoriteItem>.from(items);

  @override
  Future<void> removeFavorite({
    required String userId,
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) async {
    writeCount++;
    items.removeWhere(
      (i) => i.targetType == targetType && i.targetId == targetId,
    );
  }

  @override
  Stream<List<FanFavoriteItem>> watchFavorites(String userId) =>
      Stream.value(List<FanFavoriteItem>.from(items));
}

class _FakeTeamsRepository implements TeamsRepository {
  _FakeTeamsRepository({this.directoryTeams = const [], this.teams = const []});
  final List<TeamDirectoryItem> directoryTeams;
  final List<TournamentTeam> teams;

  @override
  Future<void> deleteTeam(String teamId) async {}

  @override
  Future<List<PlayerDirectoryItem>> loadAllPlayers() async => const [];

  @override
  Future<List<TeamDirectoryItem>> loadAllTeams() async => directoryTeams;

  @override
  Future<List<TournamentTeam>> loadTeams() async => teams;

  @override
  Future<List<TournamentTeam>> loadTeamsForTournament(
    String tournamentId,
  ) async =>
      teams.where((t) => t.tournamentId == tournamentId).toList();

  @override
  Future<void> replaceTeamsForTournament(
    String tournamentId,
    List<TournamentTeam> teams,
  ) async {}

  @override
  Future<TournamentTeam> saveTeam(TournamentTeam team) async => team;
}

class _FakeTournamentsRepository implements TournamentsRepository {
  _FakeTournamentsRepository(this.tournaments);
  final List<ChampionshipTournament> tournaments;

  @override
  Future<void> clearDraft() async {}

  @override
  Future<void> deleteTournament(String tournamentId) async {}

  @override
  Future<TournamentDraft?> loadDraft() async => null;

  @override
  Future<List<ChampionshipTournament>> loadTournaments() async => tournaments;

  @override
  Future<void> saveDraft(TournamentDraft draft) async {}

  @override
  Future<ChampionshipTournament> saveTournament(
    ChampionshipTournament tournament,
  ) async =>
      tournament;
}

void main() {
  final now = DateTime(2026, 12, 1, 10, 0);
  final authFan = UserAccount(
    id: 'fan-1',
    fullName: 'Aficionado Uno',
    email: 'fan@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );
  final guestFan = UserAccount.guestFan(id: 'guest-1');

  final autonomousDirTeam = TeamDirectoryItem(
    id: 'club-auto',
    name: 'Real Valle Independiente',
    shortCode: 'RVI',
    crestShape: TeamCrestShape.circle,
    tournamentCount: 0,
    playerCount: 14,
    updatedAt: now,
  );
  final enrolledDirTeam = TeamDirectoryItem(
    id: 'club-cup',
    name: 'Atlético Metropolitana FC',
    shortCode: 'AMF',
    crestShape: TeamCrestShape.shield,
    categoryLabel: 'Libre',
    tournamentCount: 1,
    playerCount: 18,
    updatedAt: now,
  );

  final tournament = ChampionshipTournament(
    id: 't-1',
    name: 'Copa Metropolitana',
    category: 'Libre',
    startDate: DateTime(2026, 11, 1),
    endDate: DateTime(2026, 12, 20),
    format: TournamentFormat.league,
    updatedAt: now,
  );

  final enrolledTeams = [
    TournamentTeam(
      id: 'club-auto',
      name: 'Real Valle Independiente',
      shortCode: 'RVI',
      updatedAt: now,
    ),
    TournamentTeam(
      id: 'club-cup',
      tournamentId: 't-1',
      name: 'Atlético Metropolitana FC',
      shortCode: 'AMF',
      eligibilityStatus: TeamEligibilityStatus.eligible,
      updatedAt: now,
    ),
  ];

  Widget buildApp({
    UserAccount? user,
    UserRole roleOverride = UserRole.fan,
    required _RecordingFavoritesRepo favoritesRepo,
    required Widget child,
    double textScaleFactor = 1.0,
    Map<String, WidgetBuilder>? routes,
  }) {
    final dirTeams = [autonomousDirTeam, enrolledDirTeam];
    return ProviderScope(
      overrides: [
        environmentConfigProvider.overrideWithValue(
          EnvironmentConfig.development(),
        ),
        localStorageRepositoryProvider.overrideWithValue(_FakeLocalStorage()),
        connectivityRepositoryProvider.overrideWithValue(_FakeConnectivity()),
        if (user != null)
          authControllerProvider.overrideWith((_) => _TestAuthController(user))
        else
          activeUserRoleProvider.overrideWith((_) => roleOverride),
        fanEntityFavoritesRepositoryProvider.overrideWithValue(favoritesRepo),
        teamsRepositoryProvider.overrideWithValue(
          _FakeTeamsRepository(directoryTeams: dirTeams, teams: enrolledTeams),
        ),
        tournamentsRepositoryProvider.overrideWithValue(
          _FakeTournamentsRepository([tournament]),
        ),
        teamsDirectoryControllerProvider.overrideWith(
          (_) => TeamsDirectoryController(initialTeams: dirTeams),
        ),
      ],
      child: MaterialApp(
        theme: KickPulseTheme.darkTheme,
        locale: const Locale('es'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routes: routes ?? const {},
        builder: (context, inner) {
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScaleFactor)),
            child: inner!,
          );
        },
        home: child,
      ),
    );
  }

  testWidgets('authenticated Fan follows autonomous & enrolled teams from TeamsDirectoryScreen and TeamDetailScreen without 320x640 @ 1.3x overflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final favRepo = _RecordingFavoritesRepo();
    await tester.pumpWidget(
      buildApp(
        user: authFan,
        favoritesRepo: favRepo,
        textScaleFactor: 1.3,
        child: const TeamsDirectoryScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('fan_favorite_toggle_team_club-auto')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('fan_favorite_toggle_team_club-cup')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('fan_favorite_toggle_team_club-auto')),
    );
    await tester.pumpAndSettle();
    expect(favRepo.items, hasLength(1));
    expect(favRepo.items.single.targetType, FanFavoriteTargetType.team);
    expect(favRepo.items.single.targetId, 'club-auto');

    // Open TeamDetailScreen for the same autonomous team & unfollow from AppBar action
    await tester.tap(find.byKey(const Key('team_item_club-auto')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TeamDetailScreen), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('fan_favorite_toggle_team_club-auto')),
    );
    await tester.pumpAndSettle();
    expect(favRepo.items, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('visitor taps team follow button -> shows Spanish SnackBar with Iniciar sesión action -> /auth and 0 writes', (
    tester,
  ) async {
    final favRepo = _RecordingFavoritesRepo();
    await tester.pumpWidget(
      buildApp(
        user: guestFan,
        favoritesRepo: favRepo,
        routes: {
          '/auth': (_) => const Scaffold(body: Text('AuthScreenRoute')),
        },
        child: const TeamDetailScreen(teamId: 'club-cup'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('fan_favorite_toggle_team_club-cup')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('favorites_guest_login_snack_action')),
      findsOneWidget,
    );
    expect(favRepo.writeCount, 0);

    await tester.tap(
      find.byKey(const Key('favorites_guest_login_snack_action')),
    );
    await tester.pumpAndSettle();
    expect(find.text('AuthScreenRoute'), findsOneWidget);
  });

  testWidgets('non-fan authenticated roles hide team follow controls on directory and detail screens', (
    tester,
  ) async {
    final favRepo = _RecordingFavoritesRepo();
    for (final role in [
      UserRole.organizer,
      UserRole.coach,
      UserRole.referee,
      UserRole.player,
    ]) {
      final nonFan = UserAccount(
        id: 'u-${role.name}',
        fullName: 'User ${role.name}',
        email: '${role.name}@vifutbol.com',
        activeRole: role,
      );
      await tester.pumpWidget(
        buildApp(
          user: nonFan,
          favoritesRepo: favRepo,
          child: const TeamsDirectoryScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('fan_favorite_toggle_team_club-auto')),
        findsNothing,
      );

      await tester.pumpWidget(
        buildApp(
          user: nonFan,
          favoritesRepo: favRepo,
          child: const TeamDetailScreen(teamId: 'club-cup'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('fan_favorite_toggle_team_club-cup')),
        findsNothing,
      );
    }
  });
}
