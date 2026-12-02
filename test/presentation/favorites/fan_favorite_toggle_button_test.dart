import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/competitions_directory_controller.dart';
import 'package:vifutbol/application/controllers/players_directory_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/directory_providers.dart';
import 'package:vifutbol/application/providers/fan_entity_favorites_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/connectivity_status.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';
import 'package:vifutbol/presentation/directories/competitions_directory_screen.dart';
import 'package:vifutbol/presentation/directories/players_directory_screen.dart';
import 'package:vifutbol/presentation/favorites/widgets/fan_favorite_toggle_button.dart';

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
        sessionId: 'sess-tog',
        user: user,
        sessionToken: 'tok-tog',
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

class _FakeConnectivity implements ConnectivityRepository {
  @override
  Future<NetworkConnectionStatus> checkConnectivity() async =>
      NetworkConnectionStatus.connected;

  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(NetworkConnectionStatus.connected);
}

class _RecordingFavoritesRepository implements FanEntityFavoritesRepository {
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

void main() {
  final authFan = UserAccount(
    id: 'fan-1',
    fullName: 'Aficionado Activo',
    email: 'fan@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );
  final guestFan = UserAccount.guestFan(id: 'guest-1');
  final now = DateTime(2026, 12, 1, 10, 0);

  Widget wrapWidget({
    UserAccount? user,
    UserRole activeRoleOverride = UserRole.fan,
    required _RecordingFavoritesRepository repository,
    required Widget child,
    List<ChampionshipTournament> tournaments = const [],
    List<PlayerDirectoryItem> players = const [],
    double textScaleFactor = 1.0,
    Map<String, WidgetBuilder>? routes,
  }) {
    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        environmentConfigProvider.overrideWithValue(
          EnvironmentConfig.development(),
        ),
        localStorageRepositoryProvider.overrideWithValue(_FakeLocalStorage()),
        connectivityRepositoryProvider.overrideWithValue(_FakeConnectivity()),
        if (user != null)
          authControllerProvider.overrideWith((_) => _TestAuthController(user))
        else
          activeUserRoleProvider.overrideWith((_) => activeRoleOverride),
        fanEntityFavoritesRepositoryProvider.overrideWithValue(repository),
        competitionsDirectoryControllerProvider.overrideWith(
          (_) => CompetitionsDirectoryController(
            initialTournaments: tournaments,
          ),
        ),
        playersDirectoryControllerProvider.overrideWith(
          (_) => PlayersDirectoryController(initialPlayers: players),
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

  testWidgets('authenticated Fan toggles follow/unfollow and persists state', (
    tester,
  ) async {
    final repo = _RecordingFavoritesRepository();
    await tester.pumpWidget(
      wrapWidget(
        user: authFan,
        repository: repo,
        child: const Scaffold(
          body: FanFavoriteToggleButton(
            targetType: FanFavoriteTargetType.competition,
            targetId: 't-1',
            targetName: 'Copa Valle',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggleFinder = find.byKey(
      const Key('fan_favorite_toggle_competition_t-1'),
    );
    expect(toggleFinder, findsOneWidget);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();
    expect(repo.items, hasLength(1));
    expect(repo.writeCount, 1);
    expect(find.text('Agregado a tus favoritos.'), findsOneWidget);

    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();
    expect(repo.items, isEmpty);
    expect(repo.writeCount, 2);
    expect(find.text('Eliminado de tus favoritos.'), findsOneWidget);
  });

  testWidgets('Guest Fan and unauthenticated sessions trigger Spanish login SnackBar with Iniciar sesión action and 0 writes', (
    tester,
  ) async {
    final repo = _RecordingFavoritesRepository();
    for (final sessionUser in <UserAccount?>[guestFan, null]) {
      await tester.pumpWidget(
        wrapWidget(
          user: sessionUser,
          repository: repo,
          routes: {
            '/auth': (_) => const Scaffold(body: Text('AuthWelcome')),
          },
          child: const Scaffold(
            body: FanFavoriteToggleButton(
              targetType: FanFavoriteTargetType.team,
              targetId: 'team-1',
              targetName: 'Club Demo',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('fan_favorite_toggle_team_team-1')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Inicia sesión como Aficionado para guardar competencias, equipos y jugadores favoritos.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('favorites_guest_login_snack_action')),
        findsOneWidget,
      );
      expect(repo.writeCount, 0);
      expect(repo.items, isEmpty);

      await tester.tap(
        find.byKey(const Key('favorites_guest_login_snack_action')),
      );
      await tester.pumpAndSettle();
      expect(find.text('AuthWelcome'), findsOneWidget);
    }
  });

  testWidgets('non-Fan roles (organizer, coach, referee, player) hide toggle button completely', (
    tester,
  ) async {
    final repo = _RecordingFavoritesRepository();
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
        wrapWidget(
          user: nonFan,
          repository: repo,
          child: const Scaffold(
            body: FanFavoriteToggleButton(
              targetType: FanFavoriteTargetType.competition,
              targetId: 't-1',
              targetName: 'Copa Valle',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('fan_favorite_toggle_competition_t-1')),
        findsNothing,
      );
    }
  });

  testWidgets('CompetitionsDirectoryScreen and PlayersDirectoryScreen cards render cleanly at 320x640 @ 1.3x for Fan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = _RecordingFavoritesRepository();
    final sampleTournament = ChampionshipTournament(
      id: 't-100',
      name: 'Torneo Relámpago Nocturno Metropolitano',
      category: 'Sub-20',
      startDate: DateTime(2026, 11, 1),
      endDate: DateTime(2026, 12, 20),
      format: TournamentFormat.league,
      status: TournamentStatus.inProgress,
      updatedAt: now,
    );
    const samplePlayer = PlayerDirectoryItem(
      player: RegisteredPlayer(
        id: 'p-100',
        fullName: 'Santiago Hernández Córdoba',
        documentId: 'CC-123',
        shirtNumber: 10,
        position: PlayerPosition.midfielder,
        isEligible: true,
      ),
      teamId: 'team-100',
      teamName: 'Deportivo Medellín Norte',
      teamShortCode: 'DMN',
      tournamentId: 't-100',
      tournamentName: 'Torneo Relámpago',
    );

    await tester.pumpWidget(
      wrapWidget(
        user: authFan,
        repository: repo,
        textScaleFactor: 1.3,
        tournaments: [sampleTournament],
        child: const CompetitionsDirectoryScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('fan_favorite_toggle_competition_t-100')),
      findsOneWidget,
    );

    await tester.pumpWidget(
      wrapWidget(
        user: authFan,
        repository: repo,
        textScaleFactor: 1.3,
        players: const [samplePlayer],
        child: const PlayersDirectoryScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const Key('fan_favorite_toggle_player_p-100')),
      findsOneWidget,
    );
  });
}
