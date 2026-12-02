import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/application/controllers/tournaments_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/teams_providers.dart';
import 'package:vifutbol/application/providers/tournaments_providers.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/connectivity_status.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_draft.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/teams_repository.dart';
import 'package:vifutbol/domain/repositories/tournaments_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_player_avatar.dart';
import 'package:vifutbol/presentation/directories/players_directory_screen.dart';
import 'package:vifutbol/presentation/panel/widgets/coach_positional_roster_section.dart';
import 'package:vifutbol/presentation/teams/models/team_squad_roster.dart';
import 'package:vifutbol/presentation/teams/widgets/team_squad_tab_view.dart';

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
    return [
      for (final team in teams)
        for (final p in team.players)
          PlayerDirectoryItem(
            player: p,
            teamId: team.id,
            teamName: team.name,
            teamShortCode: team.shortCode,
            tournamentId: team.tournamentId,
            tournamentName: '',
          ),
    ];
  }

  @override
  Future<List<TeamDirectoryItem>> loadAllTeams() async => [];
}

void main() {
  final oneByOnePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  group('KickPulsePlayerAvatar widget', () {
    testWidgets('renders local file image when offline local file exists', (
      tester,
    ) async {
      final tempDir = Directory.systemTemp.createTempSync('avatar_local_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final avatarFile = File('${tempDir.path}/player.png')
        ..writeAsBytesSync(oneByOnePng);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KickPulsePlayerAvatar(
              fullName: 'Luis Díaz',
              photoUrl: avatarFile.path,
              radius: 20,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);
      final image = tester.widget<Image>(imageFinder);
      expect(image.image, isA<FileImage>());
      expect(image.fit, BoxFit.cover);
    });

    testWidgets(
      'falls back cleanly to uppercase initials or person icon when photo is null, empty, or missing locally',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  KickPulsePlayerAvatar(
                    key: Key('avatar_two_words'),
                    fullName: 'James Rodríguez',
                    photoUrl: null,
                  ),
                  KickPulsePlayerAvatar(
                    key: Key('avatar_missing_local'),
                    fullName: 'Falcao',
                    photoUrl: '/nonexistent/path/avatar.png',
                  ),
                  KickPulsePlayerAvatar(
                    key: Key('avatar_blank_name'),
                    fullName: '   ',
                    photoUrl: '',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('JR'), findsOneWidget);
        expect(find.text('F'), findsOneWidget);
        expect(find.byIcon(Icons.person_outline), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('HU 28.3 — List & Squad surfaces replace #N with KickPulsePlayerAvatar', () {
    testWidgets(
      'PlayersDirectoryScreen renders player avatar instead of #shirtNumber and has zero overflow at 320x640',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tempDir = Directory.systemTemp.createTempSync('dir_avatar_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final avatarFile = File('${tempDir.path}/p1.png')
          ..writeAsBytesSync(oneByOnePng);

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
          players: [
            RegisteredPlayer(
              id: 'p-with-photo',
              fullName: 'Luis Díaz',
              documentId: 'DOC-1',
              shirtNumber: 7,
              position: PlayerPosition.forward,
              photoUrl: avatarFile.path,
            ),
            const RegisteredPlayer(
              id: 'p-no-photo',
              fullName: 'Daniel Muñoz',
              documentId: 'DOC-2',
              shirtNumber: 21,
              position: PlayerPosition.defender,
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
                home: const PlayersDirectoryScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('player_avatar_p-with-photo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_avatar_p-no-photo')),
          findsOneWidget,
        );
        expect(find.text('DM'), findsOneWidget);
        expect(find.text('#7'), findsNothing);
        expect(find.text('#21'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TeamSquadTabView & CoachPositionalRosterSection render KickPulsePlayerAvatar keeping ascending shirtNumber order without #N badges',
      (tester) async {
        final squadTeam = TournamentTeam(
          id: 'team-squad-av',
          tournamentId: 'tour-1',
          name: 'Deportivo Sur',
          shortCode: 'DPS',
          players: const [
            RegisteredPlayer(
              id: 'p-19',
              fullName: 'Jugador Diecinueve',
              documentId: 'DOC-19',
              shirtNumber: 19,
              position: PlayerPosition.midfielder,
              isEligible: true,
            ),
            RegisteredPlayer(
              id: 'p-5',
              fullName: 'Jugador Cinco',
              documentId: 'DOC-5',
              shirtNumber: 5,
              position: PlayerPosition.midfielder,
              isEligible: true,
            ),
          ],
        );
        final roster = TeamSquadRoster.fromCatalog(
          teamId: 'team-squad-av',
          teams: [squadTeam],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              teamSquadRosterProvider('team-squad-av').overrideWithValue(roster),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: TeamSquadTabView(teamId: 'team-squad-av'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('team_squad_player_avatar_p-5')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('team_squad_player_avatar_p-19')),
          findsOneWidget,
        );
        expect(find.text('#5'), findsNothing);
        expect(find.text('#19'), findsNothing);

        final p5Y = tester.getTopLeft(find.text('Jugador Cinco')).dy;
        final p19Y = tester.getTopLeft(find.text('Jugador Diecinueve')).dy;
        expect(p5Y, lessThan(p19Y));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              teamSquadRosterProvider('team-squad-av').overrideWithValue(roster),
            ],
            child: MaterialApp(
              locale: const Locale('es'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: CoachPositionalRosterSection(teamId: 'team-squad-av'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('coach_roster_player_avatar_p-5')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('coach_roster_player_avatar_p-19')),
          findsOneWidget,
        );
        expect(find.text('#5'), findsNothing);
        expect(find.text('#19'), findsNothing);
      },
    );
  });
}
