import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/players_directory_controller.dart';
import 'package:vifutbol/application/controllers/teams_directory_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/directory_providers.dart';
import 'package:vifutbol/application/providers/fan_entity_favorites_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/player_dossier_providers.dart';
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
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_draft.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/player_dossier_repository.dart';
import 'package:vifutbol/domain/repositories/teams_repository.dart';
import 'package:vifutbol/domain/repositories/tournaments_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_player_avatar.dart';
import 'package:vifutbol/presentation/favorites/favorites_tab_view.dart';
import 'package:vifutbol/presentation/players/player_dossier_detail_screen.dart';
import 'package:vifutbol/presentation/teams/team_detail_screen.dart';
import 'package:vifutbol/presentation/teams/widgets/kick_pulse_team_crest.dart';
import 'package:vifutbol/presentation/tournaments/competition_detail_screen.dart';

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
        sessionId: 'sess-fav',
        user: user,
        sessionToken: 'tok-fav',
        authenticatedAt: DateTime(2026, 12, 1),
      ),
    );
  }
}

class _FakeLocalStorageRepository implements LocalStorageRepository {
  final Map<String, String> _store = {};

  @override
  Future<void> clearNamespace() async => _store.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async =>
      LocalStorageStatus(
        isPersistent: true,
        storageNamespace: storagePrefix,
      );

  @override
  bool get isUsingFallbackMemory => true;

  @override
  Future<String?> readString(String key) async => _store[key];

  @override
  Future<void> writeString(String key, String value) async => _store[key] = value;
}

class _FakeConnectivityRepository implements ConnectivityRepository {
  @override
  Future<NetworkConnectionStatus> checkConnectivity() async =>
      NetworkConnectionStatus.connected;

  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(NetworkConnectionStatus.connected);
}

class _InMemoryFavoritesRepository implements FanEntityFavoritesRepository {
  _InMemoryFavoritesRepository({
    List<FanFavoriteItem> initialItems = const [],
    this.throwOnLoad = false,
  }) : _items = List<FanFavoriteItem>.from(initialItems);

  final List<FanFavoriteItem> _items;
  bool throwOnLoad;

  @override
  Future<void> addFavorite(FanFavoriteItem item) async {
    _items.removeWhere((i) => i.compositeKey == item.compositeKey);
    _items.add(item);
  }

  @override
  Future<void> addFavoritesBatch(List<FanFavoriteItem> items) async {
    for (final item in items) {
      await addFavorite(item);
    }
  }

  @override
  Future<List<FanFavoriteItem>> loadFavorites(String userId) async {
    if (throwOnLoad) {
      throw const FanFavoritesFailure('Error temporal cargando favoritos');
    }
    return List<FanFavoriteItem>.from(_items);
  }

  @override
  Future<void> removeFavorite({
    required String userId,
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) async {
    _items.removeWhere(
      (i) => i.targetType == targetType && i.targetId == targetId,
    );
  }

  @override
  Stream<List<FanFavoriteItem>> watchFavorites(String userId) async* {
    yield await loadFavorites(userId);
  }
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

class _FakeTeamsRepository implements TeamsRepository {
  _FakeTeamsRepository({this.teamDirectory = const [], this.teams = const []});
  final List<TeamDirectoryItem> teamDirectory;
  final List<TournamentTeam> teams;

  @override
  Future<void> deleteTeam(String teamId) async {}

  @override
  Future<List<PlayerDirectoryItem>> loadAllPlayers() async => const [];

  @override
  Future<List<TeamDirectoryItem>> loadAllTeams() async => teamDirectory;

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

class _PiiPlayerDossierRepository implements PlayerDossierRepository {
  @override
  Future<PlayerDossier> fetchDossier(PlayerDossier initialDossier) async {
    return PlayerDossier(
      playerId: initialDossier.playerId,
      fullName: initialDossier.fullName,
      shirtNumber: 10,
      primaryPosition: initialDossier.primaryPosition,
      teamName: initialDossier.teamName,
      teamShortCode: initialDossier.teamShortCode,
      photoUrl: initialDossier.photoUrl,
      documentId: 'CC-9988776655',
      phone: '3112223344',
      email: 'secreto@jugador.com',
      documentFrontUrl: 'private/front.jpg',
      documentBackUrl: 'private/back.jpg',
    );
  }
}

void main() {
  final fanUser = UserAccount(
    id: 'fan-1',
    fullName: 'Aficionado Uno',
    email: 'fan1@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );
  final now = DateTime(2026, 12, 1, 10, 0);

  Widget buildHarness({
    required _InMemoryFavoritesRepository repository,
    UserAccount? user,
    List<ChampionshipTournament> tournaments = const [],
    List<TeamDirectoryItem> teams = const [],
    List<TournamentTeam> enrolledTeams = const [],
    List<PlayerDirectoryItem> players = const [],
    double textScaleFactor = 1.0,
    Map<String, WidgetBuilder>? routes,
  }) {
    final activeUser = user ?? fanUser;
    return ProviderScope(
      overrides: [
        environmentConfigProvider.overrideWithValue(
          EnvironmentConfig.development(),
        ),
        localStorageRepositoryProvider.overrideWithValue(
          _FakeLocalStorageRepository(),
        ),
        connectivityRepositoryProvider.overrideWithValue(
          _FakeConnectivityRepository(),
        ),
        authControllerProvider.overrideWith(
          (_) => _TestAuthController(activeUser),
        ),
        fanEntityFavoritesRepositoryProvider.overrideWithValue(repository),
        tournamentsRepositoryProvider.overrideWithValue(
          _FakeTournamentsRepository(tournaments),
        ),
        teamsRepositoryProvider.overrideWithValue(
          _FakeTeamsRepository(teamDirectory: teams, teams: enrolledTeams),
        ),
        teamsDirectoryControllerProvider.overrideWith(
          (_) => TeamsDirectoryController(initialTeams: teams),
        ),
        playersDirectoryControllerProvider.overrideWith(
          (_) => PlayersDirectoryController(initialPlayers: players),
        ),
        playerDossierRepositoryProvider.overrideWithValue(
          _PiiPlayerDossierRepository(),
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
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScaleFactor)),
            child: child!,
          );
        },
        home: const Scaffold(body: FavoritesTabView()),
      ),
    );
  }

  testWidgets('renders empty state and navigates via /competitions, /teams, and /players shortcuts', (
    tester,
  ) async {
    final repo = _InMemoryFavoritesRepository();
    await tester.pumpWidget(
      buildHarness(
        repository: repo,
        routes: {
          '/competitions': (_) => Scaffold(
                appBar: AppBar(),
                body: const Text('CompetitionsDir'),
              ),
          '/teams': (_) => Scaffold(
                appBar: AppBar(),
                body: const Text('TeamsDir'),
              ),
          '/players': (_) => Scaffold(
                appBar: AppBar(),
                body: const Text('PlayersDir'),
              ),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorites_empty_state')), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('favorites_explore_competitions_button')),
    );
    await tester.pumpAndSettle();
    expect(find.text('CompetitionsDir'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorites_explore_teams_button')));
    await tester.pumpAndSettle();
    expect(find.text('TeamsDir'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorites_explore_players_button')));
    await tester.pumpAndSettle();
    expect(find.text('PlayersDir'), findsOneWidget);
  });

  testWidgets('visitor / guest mode shows Spanish incentive view and routes CTA to /auth with 0 writes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _InMemoryFavoritesRepository();
    final guestUser = UserAccount.guestFan(id: 'guest-cta');

    await tester.pumpWidget(
      buildHarness(
        repository: repo,
        user: guestUser,
        textScaleFactor: 1.3,
        routes: {
          '/auth': (_) => const Scaffold(body: Text('WelcomeAuthRoute')),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('favorites_guest_cta_view')), findsOneWidget);
    expect(find.text('Guarda tus favoritos en un solo lugar'), findsOneWidget);
    expect(
      find.byKey(const Key('favorites_guest_auth_cta_button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('favorites_guest_auth_cta_button')));
    await tester.pumpAndSettle();

    expect(find.text('WelcomeAuthRoute'), findsOneWidget);
    expect(await repo.loadFavorites(guestUser.id), isEmpty);
  });

  testWidgets('displays grouped competitions and players with circular avatar, unfollows cleanly, and protects 320x640 @ 1.3x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _InMemoryFavoritesRepository(
      initialItems: [
        FanFavoriteItem(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.competition,
          targetId: 't-1',
          targetName: 'Copa Metropolitana Sub-20',
          targetSubtitle: 'Liga · En curso',
          createdAt: now,
          updatedAt: now,
        ),
        FanFavoriteItem(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.player,
          targetId: 'p-1',
          targetName: 'Mateo Valencia',
          targetSubtitle: 'Atlético Sur (AS)',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      buildHarness(
        repository: repo,
        textScaleFactor: 1.3,
        tournaments: [
          ChampionshipTournament(
            id: 't-1',
            name: 'Copa Metropolitana Sub-20',
            category: 'Sub-20',
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 12, 20),
            format: TournamentFormat.league,
            status: TournamentStatus.inProgress,
            updatedAt: now,
          ),
        ],
        players: const [
          PlayerDirectoryItem(
            player: RegisteredPlayer(
              id: 'p-1',
              fullName: 'Mateo Valencia',
              documentId: 'CC-9988776655',
              shirtNumber: 10,
              position: PlayerPosition.midfielder,
              isEligible: true,
            ),
            teamId: 'team-1',
            teamName: 'Atlético Sur',
            teamShortCode: 'AS',
            tournamentId: 't-1',
            tournamentName: 'Copa Metropolitana Sub-20',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('favorites_competitions_header')), findsOneWidget);
    expect(find.byKey(const Key('favorite_competition_card_t-1')), findsOneWidget);
    expect(find.byKey(const Key('favorites_players_header')), findsOneWidget);
    expect(find.byKey(const Key('favorite_player_card_p-1')), findsOneWidget);
    expect(find.byType(KickPulsePlayerAvatar), findsOneWidget);

    // Unfollow competition and verify feedback + empty competitions section
    await tester.tap(
      find.byKey(const Key('favorite_remove_competition_t-1')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('favorite_competition_card_t-1')), findsNothing);
    expect(find.text('Eliminado de tus favoritos.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('navigates from FavoritesTabView to CompetitionDetailScreen and sanitized PlayerDossierDetailScreen without PII', (
    tester,
  ) async {
    final repo = _InMemoryFavoritesRepository(
      initialItems: [
        FanFavoriteItem(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.competition,
          targetId: 't-1',
          targetName: 'Copa Metropolitana',
          createdAt: now,
          updatedAt: now,
        ),
        FanFavoriteItem(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.player,
          targetId: 'p-1',
          targetName: 'Mateo Valencia',
          targetSubtitle: 'Atlético Sur (AS)',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      buildHarness(
        repository: repo,
        tournaments: [
          ChampionshipTournament(
            id: 't-1',
            name: 'Copa Metropolitana',
            category: 'Libre',
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 12, 20),
            format: TournamentFormat.league,
            status: TournamentStatus.inProgress,
            updatedAt: now,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_player_card_p-1')));
    await tester.pumpAndSettle();

    expect(find.byType(PlayerDossierDetailScreen), findsOneWidget);
    expect(find.text('Mateo Valencia'), findsOneWidget);
    expect(find.textContaining('CC-9988776655'), findsNothing);
    expect(find.textContaining('3112223344'), findsNothing);
    expect(find.textContaining('secreto@jugador.com'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_competition_card_t-1')));
    await tester.pumpAndSettle();
    expect(find.byType(CompetitionDetailScreen), findsOneWidget);
  });

  testWidgets('shows error state with retry button when loading favorites fails', (
    tester,
  ) async {
    final repo = _InMemoryFavoritesRepository(throwOnLoad: true);
    await tester.pumpWidget(buildHarness(repository: repo));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorites_error_state')), findsOneWidget);

    repo.throwOnLoad = false;
    await tester.tap(find.byKey(const Key('favorites_retry_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('favorites_empty_state')), findsOneWidget);
  });

  testWidgets('displays Equipos section with circular KickPulseTeamCrest, navigates to TeamDetailScreen, unfollows cleanly at 320x640 @ 1.3x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _InMemoryFavoritesRepository(
      initialItems: [
        FanFavoriteItem(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.team,
          targetId: 'club-1',
          targetName: 'Leones del Valle FC',
          targetSubtitle: 'LVL',
          createdAt: now,
          updatedAt: now,
        ),
      ],
    );

    await tester.pumpWidget(
      buildHarness(
        repository: repo,
        textScaleFactor: 1.3,
        teams: [
          TeamDirectoryItem(
            id: 'club-1',
            name: 'Leones del Valle FC',
            shortCode: 'LVL',
            categoryLabel: 'Libre',
            updatedAt: now,
          ),
        ],
        enrolledTeams: [
          TournamentTeam(
            id: 'club-1',
            name: 'Leones del Valle FC',
            shortCode: 'LVL',
            updatedAt: now,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('favorites_teams_header')), findsOneWidget);
    expect(find.byKey(const Key('favorite_team_card_club-1')), findsOneWidget);
    expect(find.byKey(const Key('favorite_team_crest_club-1')), findsOneWidget);
    expect(find.byType(KickPulseTeamCrest), findsOneWidget);

    await tester.tap(find.byKey(const Key('favorite_team_card_club-1')));
    await tester.pumpAndSettle();
    expect(find.byType(TeamDetailScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('team_detail_back_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('favorite_remove_team_club-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('favorite_team_card_club-1')), findsNothing);
    expect(find.byKey(const Key('favorites_empty_state')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
