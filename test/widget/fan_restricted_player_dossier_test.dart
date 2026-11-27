import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/tournaments_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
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
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_draft.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/document_storage_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/player_dossier_repository.dart';
import 'package:vifutbol/domain/repositories/teams_repository.dart';
import 'package:vifutbol/domain/repositories/tournaments_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/directories/players_directory_screen.dart';
import 'package:vifutbol/presentation/navigation/app_router.dart';
import 'package:vifutbol/presentation/players/player_dossier_detail_screen.dart';
import 'package:vifutbol/presentation/teams/models/team_squad_roster.dart';
import 'package:vifutbol/presentation/teams/widgets/team_squad_tab_view.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _MockDocumentStorageRepository extends Mock
    implements DocumentStorageRepository {}

class _FakePlayerDossierRepository implements PlayerDossierRepository {
  @override
  Future<PlayerDossier> fetchDossier(PlayerDossier initialDossier) async =>
      initialDossier;
}

class _FakeLocalStorageRepository implements LocalStorageRepository {
  final Map<String, String> _store = {};

  @override
  bool get isUsingFallbackMemory => false;

  @override
  Future<void> clearNamespace() async => _store.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async {
    return LocalStorageStatus(
      isPersistent: true,
      storageNamespace: storagePrefix,
    );
  }

  @override
  Future<String?> readString(String key) async => _store[key];

  @override
  Future<void> writeString(String key, String value) async {
    _store[key] = value;
  }
}

class _FakeConnectivityRepository implements ConnectivityRepository {
  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(NetworkConnectionStatus.connected);

  @override
  Future<NetworkConnectionStatus> checkConnectivity() async =>
      NetworkConnectionStatus.connected;
}

class _FakeTournamentsRepository implements TournamentsRepository {
  _FakeTournamentsRepository(this.tournaments);

  final List<ChampionshipTournament> tournaments;

  @override
  Future<List<ChampionshipTournament>> loadTournaments() async => tournaments;

  @override
  Future<ChampionshipTournament> saveTournament(
    ChampionshipTournament tournament,
  ) async => tournament;

  @override
  Future<void> deleteTournament(String tournamentId) async {}

  @override
  Future<TournamentDraft?> loadDraft() async => null;

  @override
  Future<void> saveDraft(dynamic draft) async {}

  @override
  Future<void> clearDraft() async {}
}

class _FakeTeamsRepository implements TeamsRepository {
  _FakeTeamsRepository(this.teams);

  final List<TournamentTeam> teams;

  @override
  Future<List<TournamentTeam>> loadTeams() async => teams;

  @override
  Future<List<TournamentTeam>> loadTeamsForTournament(
    String tournamentId,
  ) async => teams.where((t) => t.tournamentId == tournamentId).toList();

  @override
  Future<TournamentTeam> saveTeam(TournamentTeam team) async => team;

  @override
  Future<void> replaceTeamsForTournament(
    String tournamentId,
    List<TournamentTeam> updatedTeams,
  ) async {}

  @override
  Future<void> deleteTeam(String teamId) async {}

  @override
  Future<List<PlayerDirectoryItem>> loadAllPlayers() async {
    final items = <PlayerDirectoryItem>[];
    for (final team in teams) {
      for (final p in team.players) {
        items.add(
          PlayerDirectoryItem(
            player: p,
            teamId: team.id,
            teamName: team.name,
            teamShortCode: team.shortCode,
            tournamentId: team.tournamentId,
            tournamentName: '',
          ),
        );
      }
    }
    return items;
  }

  @override
  Future<List<TeamDirectoryItem>> loadAllTeams() async => [];
}

class _TestAuthController extends AuthController {
  _TestAuthController({
    required super.authRepository,
    required AuthFlowState initialState,
  }) : super(authenticateUserUseCase: _MockAuthenticateUserUseCase()) {
    state = initialState;
  }
}

void main() {
  late _MockAuthRepository authRepository;
  late _MockDocumentStorageRepository storageRepository;

  final oneByOnePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  setUpAll(() {
    AppRouter.setupRouter();
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    storageRepository = _MockDocumentStorageRepository();
  });

  _TestAuthController buildAuthenticatedController(UserRole role) {
    return _TestAuthController(
      authRepository: authRepository,
      initialState: AuthFlowState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          sessionId: 's-fan-1',
          user: UserAccount(
            id: 'fan-user-1',
            fullName: 'Aficionado Prueba',
            email: 'fan@vifutbol.com',
            activeRole: role,
          ),
          sessionToken: 'tok-fan-1',
          authenticatedAt: DateTime(2026, 11, 27),
        ),
      ),
    );
  }

  _TestAuthController buildGuestController() {
    return _TestAuthController(
      authRepository: authRepository,
      initialState: const AuthFlowState(
        status: AuthStatus.unauthenticated,
        session: null,
      ),
    );
  }

  PlayerDossier buildFullPlayerDossier({String? photoUrl}) {
    return PlayerDossier(
      playerId: 'p-fan-1',
      fullName: 'Luis Díaz',
      teamName: 'Atlético Caribe',
      teamShortCode: 'ATC',
      shirtNumber: 7,
      primaryPosition: PlayerPosition.forward,
      secondaryPositions: const ['EI', 'DC'],
      documentId: '1045678901',
      phone: '+57 3005551234',
      email: 'lucho@example.com',
      photoUrl: photoUrl,
      sex: 'M',
      birthDate: DateTime(1997, 1, 13),
      bloodType: 'O+',
      department: 'La Guajira',
      municipality: 'Barrancas',
      documentFrontUrl: 'player-docs/p-fan-1/front.jpg',
      documentBackUrl: 'player-docs/p-fan-1/back.jpg',
    );
  }

  Widget wrapDossierScreen({
    required _TestAuthController controller,
    required PlayerDossier dossier,
    List<Override> extraOverrides = const [],
  }) {
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((_) => controller),
        documentStorageRepositoryProvider.overrideWithValue(storageRepository),
        playerDossierRepositoryProvider.overrideWithValue(
          _FakePlayerDossierRepository(),
        ),
        ...extraOverrides,
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateRoute: AppRouter.router.generator,
        home: PlayerDossierDetailScreen(initialDossier: dossier),
      ),
    );
  }

  void expectRestrictedPublicDossier() {
    expect(find.text('Ficha del Jugador'), findsOneWidget);
    expect(find.byKey(const Key('player_dossier_avatar')), findsOneWidget);
    expect(find.byKey(const Key('player_dossier_full_name')), findsOneWidget);
    expect(find.text('Luis Díaz'), findsOneWidget);
    expect(find.byKey(const Key('player_dossier_age')), findsOneWidget);
    expect(find.textContaining('años'), findsOneWidget);
    expect(
      find.byKey(const Key('player_dossier_demographics_card')),
      findsOneWidget,
    );
    expect(find.text('Información Demográfica'), findsOneWidget);
    expect(find.text('La Guajira'), findsOneWidget);
    expect(find.text('Barrancas'), findsOneWidget);
    expect(find.text('O+'), findsOneWidget);
    expect(
      find.byKey(const Key('player_dossier_tactical_card')),
      findsOneWidget,
    );
    expect(find.text('Perfil Táctico'), findsOneWidget);
    expect(find.text('Delantero'), findsOneWidget);
    expect(find.text('EI'), findsOneWidget);
    expect(find.text('DC'), findsOneWidget);

    // Strictly hidden sensitive fields, document previews, and edit controls
    expect(find.byKey(const Key('player_dossier_document_id')), findsNothing);
    expect(find.byKey(const Key('player_dossier_phone')), findsNothing);
    expect(find.byKey(const Key('player_dossier_email')), findsNothing);
    expect(
      find.byKey(const Key('player_dossier_documentation_card')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('player_dossier_front_doc_thumbnail')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('player_dossier_back_doc_thumbnail')),
      findsNothing,
    );
    expect(find.textContaining('1045678901'), findsNothing);
    expect(find.textContaining('+57 3005551234'), findsNothing);
    expect(find.textContaining('lucho@example.com'), findsNothing);
    expect(find.textContaining('Editar'), findsNothing);

    verifyNever(
      () => storageRepository.getSignedDocumentUrl(
        storagePath: any(named: 'storagePath'),
      ),
    );
  }

  group('HU 28.2 — Fan & Guest Restricted Player Dossier', () {
    testWidgets(
      'authenticated UserRole.fan sees only avatar, name, age, demographics, and tactical profile without signed URL calls',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('fan_dossier_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final avatarFile = File('${tempDir.path}/avatar.png')
          ..writeAsBytesSync(oneByOnePng);

        await tester.pumpWidget(
          wrapDossierScreen(
            controller: buildAuthenticatedController(UserRole.fan),
            dossier: buildFullPlayerDossier(photoUrl: avatarFile.path),
          ),
        );
        await tester.pumpAndSettle();

        expectRestrictedPublicDossier();
      },
    );

    testWidgets(
      'unauthenticated guest session defaults to Fan restricted visibility and never requests signed URLs',
      (tester) async {
        await tester.pumpWidget(
          wrapDossierScreen(
            controller: buildGuestController(),
            dossier: buildFullPlayerDossier(),
          ),
        );
        await tester.pumpAndSettle();

        expectRestrictedPublicDossier();
      },
    );

    testWidgets(
      'reactive role switch from organizer to fan immediately hides documentId, contact, and documentation card',
      (tester) async {
        final roleStateProvider = StateProvider<UserRole>(
          (_) => UserRole.organizer,
        );
        final tempDir = Directory.systemTemp.createTempSync('role_switch_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final frontFile = File('${tempDir.path}/front.png')
          ..writeAsBytesSync(oneByOnePng);
        final backFile = File('${tempDir.path}/back.png')
          ..writeAsBytesSync(oneByOnePng);

        final dossier = PlayerDossier(
          playerId: 'p-switch',
          fullName: 'Luis Díaz',
          primaryPosition: PlayerPosition.forward,
          documentId: '1045678901',
          phone: '+57 3005551234',
          email: 'lucho@example.com',
          birthDate: DateTime(1997, 1, 13),
          documentFrontUrl: frontFile.path,
          documentBackUrl: backFile.path,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeUserRoleProvider.overrideWith(
                (ref) => ref.watch(roleStateProvider),
              ),
              documentStorageRepositoryProvider.overrideWithValue(
                storageRepository,
              ),
              playerDossierRepositoryProvider.overrideWithValue(
                _FakePlayerDossierRepository(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: PlayerDossierDetailScreen(initialDossier: dossier),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('player_dossier_document_id')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_dossier_documentation_card')),
          findsOneWidget,
        );

        final container = ProviderScope.containerOf(
          tester.element(find.byType(PlayerDossierDetailScreen)),
        );
        container.read(roleStateProvider.notifier).state = UserRole.fan;
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('player_dossier_document_id')),
          findsNothing,
        );
        expect(find.byKey(const Key('player_dossier_phone')), findsNothing);
        expect(find.byKey(const Key('player_dossier_email')), findsNothing);
        expect(
          find.byKey(const Key('player_dossier_documentation_card')),
          findsNothing,
        );
      },
    );

    testWidgets(
      '1-tap navigation from PlayersDirectoryScreen as UserRole.fan opens restricted PlayerDossierDetailScreen',
      (tester) async {
        final tournament = ChampionshipTournament(
          id: 't-1',
          name: 'Copa Liga 2026',
          category: 'Libre',
          format: TournamentFormat.league,
          status: TournamentStatus.inProgress,
          startDate: DateTime(2026, 3, 1),
          endDate: DateTime(2026, 6, 30),
          updatedAt: DateTime(2026, 3, 1),
        );
        final team = TournamentTeam(
          id: 'team-1',
          tournamentId: 't-1',
          name: 'Atlético Norte',
          shortCode: 'ATN',
          players: const [
            RegisteredPlayer(
              id: 'p-1',
              fullName: 'James Rodríguez',
              documentId: 'DOC-SECRET-1',
              shirtNumber: 10,
              position: PlayerPosition.midfielder,
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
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
              activeUserRoleProvider.overrideWith((_) => UserRole.fan),
              tournamentsControllerProvider.overrideWith((ref) {
                return TournamentsController(
                  tournamentsRepository: _FakeTournamentsRepository([tournament]),
                  manageTournamentsUseCase: ref.watch(
                    manageTournamentsUseCaseProvider,
                  ),
                );
              }),
              teamsRepositoryProvider.overrideWithValue(
                _FakeTeamsRepository([team]),
              ),
              documentStorageRepositoryProvider.overrideWithValue(
                storageRepository,
              ),
              playerDossierRepositoryProvider.overrideWithValue(
                _FakePlayerDossierRepository(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              onGenerateRoute: AppRouter.router.generator,
              home: const PlayersDirectoryScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('player_item_p-1')));
        await tester.pumpAndSettle();

        expect(find.byType(PlayerDossierDetailScreen), findsOneWidget);
        expect(find.text('James Rodríguez'), findsOneWidget);
        expect(
          find.byKey(const Key('player_dossier_document_id')),
          findsNothing,
        );
        expect(find.textContaining('DOC-SECRET-1'), findsNothing);
        expect(
          find.byKey(const Key('player_dossier_documentation_card')),
          findsNothing,
        );
        verifyNever(
          () => storageRepository.getSignedDocumentUrl(
            storagePath: any(named: 'storagePath'),
          ),
        );
      },
    );

    testWidgets(
      '1-tap navigation from TeamSquadTabView as UserRole.fan opens restricted PlayerDossierDetailScreen',
      (tester) async {
        final squadTeam = TournamentTeam(
          id: 'team-squad-1',
          tournamentId: 'tour-1',
          name: 'Deportivo Sur',
          shortCode: 'DPS',
          players: const [
            RegisteredPlayer(
              id: 'p-sq-1',
              fullName: 'Daniel Muñoz',
              documentId: 'DOC-SECRET-2',
              shirtNumber: 21,
              position: PlayerPosition.defender,
              isEligible: true,
            ),
          ],
        );
        final roster = TeamSquadRoster.fromCatalog(
          teamId: 'team-squad-1',
          teams: [squadTeam],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeUserRoleProvider.overrideWith((_) => UserRole.fan),
              teamSquadRosterProvider(
                'team-squad-1',
              ).overrideWithValue(roster),
              documentStorageRepositoryProvider.overrideWithValue(
                storageRepository,
              ),
              playerDossierRepositoryProvider.overrideWithValue(
                _FakePlayerDossierRepository(),
              ),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              onGenerateRoute: AppRouter.router.generator,
              home: const Scaffold(
                body: TeamSquadTabView(teamId: 'team-squad-1'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('team_squad_player_item_p-sq-1')));
        await tester.pumpAndSettle();

        expect(find.byType(PlayerDossierDetailScreen), findsOneWidget);
        expect(find.text('Daniel Muñoz'), findsOneWidget);
        expect(
          find.byKey(const Key('player_dossier_document_id')),
          findsNothing,
        );
        expect(find.textContaining('DOC-SECRET-2'), findsNothing);
        expect(
          find.byKey(const Key('player_dossier_documentation_card')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'renders Spanish fallback states and avoids overflow at 320x640 with 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const minimalDossier = PlayerDossier(
          playerId: 'p-min-fan',
          fullName: 'Jugador Invitado',
          primaryPosition: PlayerPosition.goalkeeper,
          documentId: '999888777',
          documentFrontUrl: 'private/front.jpg',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(
                (_) => buildGuestController(),
              ),
              documentStorageRepositoryProvider.overrideWithValue(
                storageRepository,
              ),
              playerDossierRepositoryProvider.overrideWithValue(
                _FakePlayerDossierRepository(),
              ),
            ],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.3),
              ),
              child: MaterialApp(
                locale: const Locale('es'),
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                home: const PlayerDossierDetailScreen(
                  initialDossier: minimalDossier,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.person_outline), findsOneWidget);
        expect(find.text('Edad no registrada'), findsOneWidget);
        expect(find.text('No registrado'), findsWidgets);
        expect(
          find.byKey(const Key('player_dossier_document_id')),
          findsNothing,
        );
        expect(find.textContaining('999888777'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
