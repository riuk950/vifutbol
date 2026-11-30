import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/teams_controller.dart';
import 'package:vifutbol/application/controllers/tournament_news_controller.dart';
import 'package:vifutbol/application/controllers/tournaments_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/teams_providers.dart';
import 'package:vifutbol/application/providers/tournament_news_providers.dart';
import 'package:vifutbol/application/providers/tournaments_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/application/use_cases/manage_teams_eligibility_use_case.dart';
import 'package:vifutbol/application/use_cases/manage_tournament_news_use_cases.dart';
import 'package:vifutbol/application/use_cases/manage_tournaments_use_case.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/connectivity_status.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/role_profile_data.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/tournament_news_category.dart';
import 'package:vifutbol/domain/entities/tournament_news_item.dart';
import 'package:vifutbol/domain/entities/tournament_rules_config.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_teams_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_tournament_news_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_tournaments_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';
import 'package:vifutbol/presentation/directories/competitions_directory_screen.dart';
import 'package:vifutbol/presentation/news/widgets/create_news_dialog.dart';
import 'package:vifutbol/presentation/panel/widgets/organizer_competitions_section.dart';
import 'package:vifutbol/presentation/panel/widgets/organizer_panel_appbar_menu.dart';
import 'package:vifutbol/presentation/panel/widgets/organizer_profile_required_dialog.dart';
import 'package:vifutbol/presentation/shell/tabs/news_tab_view.dart';
import 'package:vifutbol/presentation/shell/tabs/standings_tab_view.dart';
import 'package:vifutbol/presentation/tournaments/tournament_form_screen.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _TestAuthController extends AuthController {
  _TestAuthController({
    required super.authRepository,
    required AuthSession session,
  }) : super(authenticateUserUseCase: _MockAuthenticateUserUseCase()) {
    state = AuthFlowState(
      status: AuthStatus.authenticated,
      session: session,
    );
  }

  void updateSessionUser(UserAccount user) {
    final currentSession = state.session!;
    state = AuthFlowState(
      status: AuthStatus.authenticated,
      session: currentSession.copyWith(user: user),
    );
  }
}

class _InMemoryStorage implements LocalStorageRepository {
  _InMemoryStorage([Map<String, String>? seed]) {
    if (seed != null) _data.addAll(seed);
  }

  final Map<String, String> _data = <String, String>{};

  @override
  bool get isUsingFallbackMemory => true;

  @override
  Future<void> clearNamespace() async => _data.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async =>
      LocalStorageStatus(isPersistent: true, storageNamespace: storagePrefix);

  @override
  Future<String?> readString(String key) async => _data[key];

  @override
  Future<void> writeString(String key, String value) async {
    _data[key] = value;
  }
}

class _OnlineConnectivityRepository implements ConnectivityRepository {
  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(NetworkConnectionStatus.connected);

  @override
  Future<NetworkConnectionStatus> checkConnectivity() async =>
      NetworkConnectionStatus.connected;
}

UserAccount _buildOrganizerUser({required bool complete}) {
  if (!complete) {
    return UserAccount(
      id: 'org-1',
      fullName: 'Laura Gómez',
      email: 'laura@vifutbol.com',
      activeRole: UserRole.organizer,
      onboardingCompleted: true,
      phone: '3001234567',
      documentId: '1017123456',
      roleProfile: const RoleProfileData(
        firstName: 'Laura',
        firstSurname: 'Gómez',
        organizationName: 'Liga Central',
      ),
    );
  }

  return UserAccount(
    id: 'org-1',
    fullName: 'Laura Gómez',
    email: 'laura@vifutbol.com',
    activeRole: UserRole.organizer,
    onboardingCompleted: true,
    phone: '3001234567',
    documentId: '1017123456',
    roleProfile: RoleProfileData(
      firstName: 'Laura',
      firstSurname: 'Gómez',
      sex: 'F',
      birthDate: DateTime(1995, 4, 12),
      bloodType: 'O+',
      department: 'Antioquia',
      municipality: 'Medellín',
      organizationName: 'Liga Central',
      baseCity: 'Medellín',
      documentFrontUrl: 'documents/org-1/front.jpg',
      documentBackUrl: 'documents/org-1/back.jpg',
    ),
  );
}

ChampionshipTournament _sampleTournament() {
  return ChampionshipTournament(
    id: 'tourn-gate-1',
    name: 'Torneo Apertura Local',
    category: 'Libre',
    startDate: DateTime(2026, 5, 1),
    endDate: DateTime(2026, 9, 1),
    format: TournamentFormat.league,
    status: TournamentStatus.openRegistration,
    rules: const TournamentRulesConfig(),
    updatedAt: DateTime(2026, 4, 20),
    organizerId: 'org-1',
  );
}

Widget _wrapWithApp({
  required List<Override> overrides,
  required Widget home,
  double textScale = 1.0,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: KickPulseTheme.darkTheme,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('es'),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
      routes: {
        '/profile/organizer-personal-data': (_) => const Scaffold(
          body: Center(
            child: Text(
              'Organizer Personal Data Screen',
              key: Key('organizer_personal_data_route_sentinel'),
            ),
          ),
        ),
        '/tournaments/form': (_) => const Scaffold(
          body: Center(
            child: Text(
              'Tournament Form Route',
              key: Key('tournament_form_route_sentinel'),
            ),
          ),
        ),
      },
      home: home,
    ),
  );
}

void main() {
  late _MockAuthRepository authRepository;

  setUp(() {
    authRepository = _MockAuthRepository();
  });

  group('isOrganizerProfileCompleteProvider (HU 29.2)', () {
    test('returns false for incomplete organizer and flips to true immediately when updated', () {
      final session = AuthSession(
        sessionId: 'sess-1',
        user: _buildOrganizerUser(complete: false),
        sessionToken: 'tok-1',
        authenticatedAt: DateTime(2026, 11, 30),
      );
      final authController = _TestAuthController(
        authRepository: authRepository,
        session: session,
      );

      final container = ProviderContainer(
        overrides: [authControllerProvider.overrideWith((_) => authController)],
      );
      addTearDown(container.dispose);

      expect(container.read(isOrganizerProfileCompleteProvider), isFalse);

      authController.updateSessionUser(_buildOrganizerUser(complete: true));

      expect(container.read(isOrganizerProfileCompleteProvider), isTrue);
    });

    test('returns true for non-organizer role regardless of organizer fields', () {
      final coach = UserAccount(
        id: 'coach-1',
        fullName: 'Carlos Pérez',
        email: 'carlos@vifutbol.com',
        activeRole: UserRole.coach,
        onboardingCompleted: true,
      );
      final authController = _TestAuthController(
        authRepository: authRepository,
        session: AuthSession(
          sessionId: 'sess-2',
          user: coach,
          sessionToken: 'tok-2',
          authenticatedAt: DateTime(2026, 11, 30),
        ),
      );

      final container = ProviderContainer(
        overrides: [authControllerProvider.overrideWith((_) => authController)],
      );
      addTearDown(container.dispose);

      expect(container.read(isOrganizerProfileCompleteProvider), isTrue);
    });
  });

  group('OrganizerProfileRequiredDialog (US1 & US2)', () {
    testWidgets(
      'displays Spanish prompt, cancels cleanly, and navigates to /profile/organizer-personal-data on Completar perfil',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: const [],
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('open_gate_btn'),
                    onPressed: () {
                      ensureOrganizerProfileComplete(
                        context,
                        isProfileComplete: false,
                        action: OrganizerRestrictedAction.createCompetition,
                      );
                    },
                    child: const Text('Trigger'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_gate_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        expect(find.text('Perfil de organizador incompleto'), findsOneWidget);
        expect(find.textContaining('crear una competición'), findsOneWidget);
        expect(find.text('Completar perfil'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_cancel_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('organizer_personal_data_route_sentinel')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('open_gate_btn')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_complete_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_personal_data_route_sentinel')),
          findsOneWidget,
        );
      },
    );
  });

  group('Competition Creation Entry-Point Gates (US1)', () {
    testWidgets(
      'OrganizerCompetitionsSection blocks both primary and empty-state buttons when profile is incomplete',
      (tester) async {
        final storage = _InMemoryStorage();
        final config = EnvironmentConfig.production();
        final tournamentsRepo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final teamsRepo = LocalTeamsRepository(storage: storage, config: config);
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-org',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-org',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        var callbackCalled = false;
        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              organizerTournamentsProvider.overrideWithValue(const []),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: tournamentsRepo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(
                    tournamentsRepo,
                  ),
                ),
              ),
              teamsControllerProvider.overrideWith(
                (_) => TeamsController(
                  teamsRepository: teamsRepo,
                  manageTeamsEligibilityUseCase: ManageTeamsEligibilityUseCase(
                    teamsRepo,
                  ),
                ),
              ),
            ],
            home: Scaffold(
              body: SingleChildScrollView(
                child: OrganizerCompetitionsSection(
                  onCreateTournament: () => callbackCalled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Primary CTA blocked
        await tester.tap(
          find.byKey(const Key('organizer_action_create_competition')),
        );
        await tester.pumpAndSettle();
        expect(callbackCalled, isFalse);
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_cancel_button')),
        );
        await tester.pumpAndSettle();

        // Empty state CTA blocked
        final emptyBtn = find.byKey(
          const Key('organizer_action_empty_create_competition'),
        );
        await tester.ensureVisible(emptyBtn);
        await tester.tap(emptyBtn);
        await tester.pumpAndSettle();
        expect(callbackCalled, isFalse);
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_cancel_button')),
        );
        await tester.pumpAndSettle();

        // Unlock immediately in same session once organizer saves complete profile
        authController.updateSessionUser(_buildOrganizerUser(complete: true));
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('organizer_action_create_competition')),
        );
        await tester.pumpAndSettle();
        expect(callbackCalled, isTrue);
      },
    );

    testWidgets(
      'CompetitionsDirectoryScreen blocks AppBar create button when organizer profile is incomplete',
      (tester) async {
        final storage = _InMemoryStorage();
        final config = EnvironmentConfig.development();
        final repo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-dir',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-dir',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              connectivityRepositoryProvider.overrideWithValue(
                _OnlineConnectivityRepository(),
              ),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: repo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(repo),
                ),
              ),
            ],
            home: const CompetitionsDirectoryScreen(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('create_tournament_from_directory_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        expect(find.byType(TournamentFormScreen), findsNothing);
      },
    );

    testWidgets(
      'StandingsTabView blocks competition creation when incomplete but still opens existing tournament edit form',
      (tester) async {
        final tournament = _sampleTournament();
        final storage = _InMemoryStorage({
          LocalTournamentsRepository.catalogStorageKey: jsonEncode([
            tournament.toJson(),
          ]),
        });
        final config = EnvironmentConfig.development();
        final repo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final teamsRepo = LocalTeamsRepository(storage: storage, config: config);
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-std',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-std',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsRepositoryProvider.overrideWithValue(repo),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: repo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(repo),
                ),
              ),
              teamsRepositoryProvider.overrideWithValue(teamsRepo),
              teamsControllerProvider.overrideWith(
                (_) => TeamsController(
                  teamsRepository: teamsRepo,
                  manageTeamsEligibilityUseCase: ManageTeamsEligibilityUseCase(
                    teamsRepo,
                  ),
                ),
              ),
            ],
            home: const Scaffold(body: StandingsTabView()),
          ),
        );
        await tester.pumpAndSettle();

        // Create is blocked with dialog
        await tester.tap(find.byKey(const Key('create_tournament_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_cancel_button')),
        );
        await tester.pumpAndSettle();

        // Edit existing tournament remains open
        final editButton = find.byKey(
          const Key('edit_tournament_rules_button'),
        );
        await tester.ensureVisible(editButton);
        await tester.tap(editButton);
        await tester.pumpAndSettle();

        expect(find.byType(TournamentFormScreen), findsOneWidget);
        expect(
          find.byKey(const Key('tournament_form_incomplete_profile_banner')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Direct TournamentFormScreen blocks create mode with Completar perfil banner, allows edit mode, and unlocks immediately in same session',
      (tester) async {
        final storage = _InMemoryStorage();
        final config = EnvironmentConfig.production();
        final repo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-form',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-form',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: repo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(repo),
                ),
              ),
            ],
            home: const TournamentFormScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tournament_form_incomplete_profile_banner')),
          findsOneWidget,
        );
        expect(find.text('Completar perfil'), findsOneWidget);
        expect(
          find.byKey(const Key('save_tournament_submit_button')),
          findsNothing,
        );

        // Tap CTA navigates directly to organizer personal data
        await tester.tap(
          find.byKey(const Key('tournament_form_complete_profile_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('organizer_personal_data_route_sentinel')),
          findsOneWidget,
        );

        // Return to form and save complete profile in session -> immediate unlock
        Navigator.of(
          tester.element(
            find.byKey(const Key('organizer_personal_data_route_sentinel')),
          ),
        ).pop();
        await tester.pumpAndSettle();

        authController.updateSessionUser(_buildOrganizerUser(complete: true));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tournament_form_incomplete_profile_banner')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('save_tournament_submit_button')),
          findsOneWidget,
        );
      },
    );
  });

  group('News Publishing Gate & Read-Only Preservation (US2)', () {
    testWidgets(
      'OrganizerPanelAppBarMenu blocks Publicar Noticia before opening CreateNewsDialog and unlocks once complete',
      (tester) async {
        final storage = _InMemoryStorage();
        final config = EnvironmentConfig.production();
        final tournamentsRepo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final newsRepo = LocalTournamentNewsRepository(
          storage: storage,
          config: config,
        );
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-news',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-news',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: tournamentsRepo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(
                    tournamentsRepo,
                  ),
                ),
              ),
              tournamentNewsControllerProvider.overrideWith(
                (_) => TournamentNewsController(
                  newsRepository: newsRepo,
                  publishUseCase: PublishTournamentNewsUseCase(
                    newsRepository: newsRepo,
                  ),
                  deleteUseCase: DeleteTournamentNewsUseCase(
                    newsRepository: newsRepo,
                  ),
                ),
              ),
            ],
            home: Scaffold(
              appBar: AppBar(actions: const [OrganizerPanelAppBarMenu()]),
              body: const SizedBox.expand(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('organizer_panel_appbar_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('organizer_menu_publish_news')));
        await tester.pumpAndSettle();

        expect(find.byType(CreateNewsDialog), findsNothing);
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        expect(
          find.textContaining('publicar una noticia oficial'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('organizer_profile_gate_complete_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('organizer_personal_data_route_sentinel')),
          findsOneWidget,
        );

        // Return and complete organizer profile -> opens CreateNewsDialog cleanly
        Navigator.of(
          tester.element(
            find.byKey(const Key('organizer_personal_data_route_sentinel')),
          ),
        ).pop();
        await tester.pumpAndSettle();

        authController.updateSessionUser(_buildOrganizerUser(complete: true));
        await tester.pump();

        await tester.tap(find.byKey(const Key('organizer_panel_appbar_menu')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('organizer_menu_publish_news')));
        await tester.pumpAndSettle();

        expect(find.byType(CreateNewsDialog), findsOneWidget);
      },
    );

    testWidgets(
      'NewsTabView read-only news viewing remains accessible for incomplete organizer',
      (tester) async {
        final tournament = _sampleTournament();
        final storage = _InMemoryStorage({
          LocalTournamentsRepository.catalogStorageKey: jsonEncode([
            tournament.toJson(),
          ]),
        });
        final config = EnvironmentConfig.production();
        final tournamentsRepo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final newsRepo = LocalTournamentNewsRepository(
          storage: storage,
          config: config,
        );
        await newsRepo.saveNewsItem(
          TournamentNewsItem(
            id: 'n-read-1',
            tournamentId: tournament.id,
            title: 'Comunicado Oficial Inauguración',
            body: 'El torneo arranca este sábado en la sede principal.',
            category: TournamentNewsCategory.general,
            publishedAt: DateTime(2026, 11, 10, 9, 0),
            authorUserId: 'org-1',
            authorName: 'Liga Central',
          ),
        );
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-news-read',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-news-read',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: tournamentsRepo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(
                    tournamentsRepo,
                  ),
                ),
              ),
              tournamentNewsControllerProvider.overrideWith(
                (_) => TournamentNewsController(
                  newsRepository: newsRepo,
                  publishUseCase: PublishTournamentNewsUseCase(
                    newsRepository: newsRepo,
                  ),
                  deleteUseCase: DeleteTournamentNewsUseCase(
                    newsRepository: newsRepo,
                  ),
                ),
              ),
            ],
            home: const Scaffold(body: NewsTabView()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Comunicado Oficial Inauguración'), findsOneWidget);
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsNothing,
        );
      },
    );
  });

  group('Compact Viewport 320x640 at 130% Text Scale (SC-004)', () {
    testWidgets(
      'OrganizerProfileRequiredDialog renders cleanly without overflow on 320x640 at 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapWithApp(
            textScale: 1.3,
            overrides: const [],
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('compact_open_gate_btn'),
                    onPressed: () {
                      ensureOrganizerProfileComplete(
                        context,
                        isProfileComplete: false,
                        action: OrganizerRestrictedAction.publishNews,
                      );
                    },
                    child: const Text('Trigger'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('compact_open_gate_btn')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('organizer_profile_required_dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('organizer_profile_gate_complete_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TournamentFormScreen incomplete banner renders cleanly without overflow on 320x640 at 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final storage = _InMemoryStorage();
        final config = EnvironmentConfig.production();
        final repo = LocalTournamentsRepository(
          storage: storage,
          config: config,
        );
        final authController = _TestAuthController(
          authRepository: authRepository,
          session: AuthSession(
            sessionId: 'sess-compact',
            user: _buildOrganizerUser(complete: false),
            sessionToken: 'tok-compact',
            authenticatedAt: DateTime(2026, 11, 30),
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            textScale: 1.3,
            overrides: [
              environmentConfigProvider.overrideWithValue(config),
              localStorageRepositoryProvider.overrideWithValue(storage),
              authControllerProvider.overrideWith((_) => authController),
              tournamentsControllerProvider.overrideWith(
                (_) => TournamentsController(
                  tournamentsRepository: repo,
                  manageTournamentsUseCase: ManageTournamentsUseCase(repo),
                ),
              ),
            ],
            home: const TournamentFormScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('tournament_form_incomplete_profile_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tournament_form_complete_profile_button')),
          findsOneWidget,
        );
      },
    );
  });
}
