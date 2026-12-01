import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/controllers/competitions_directory_controller.dart';
import 'package:vifutbol/application/controllers/players_directory_controller.dart';
import 'package:vifutbol/application/controllers/teams_directory_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/directory_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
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
import 'package:vifutbol/domain/entities/role_profile_data.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_enums.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/document_storage_repository.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';
import 'package:vifutbol/presentation/shell/tabs/fan_profile_completion_screen.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _FakeConnectivity implements ConnectivityRepository {
  NetworkConnectionStatus status = NetworkConnectionStatus.connected;

  @override
  Future<NetworkConnectionStatus> checkConnectivity() async => status;

  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged =>
      Stream.value(status);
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

class _FakeDocumentStorageRepository implements DocumentStorageRepository {
  int avatarUploadCalls = 0;
  Completer<String>? pendingUpload;

  @override
  Future<String?> getSignedDocumentUrl({
    required String storagePath,
    int expiresInSeconds = 3600,
  }) async =>
      null;

  @override
  Future<String> uploadPlayerAvatar({
    required String userId,
    required String localPath,
    String? existingPhotoUrl,
  }) async {
    avatarUploadCalls++;
    if (pendingUpload != null) {
      return pendingUpload!.future;
    }
    return 'https://cdn.vifutbol.com/avatars/$userId.png';
  }

  @override
  Future<({String frontUrl, String backUrl})> uploadPlayerIdDocuments({
    required String userId,
    String? frontLocalPath,
    String? backLocalPath,
    String? existingFrontUrl,
    String? existingBackUrl,
  }) async =>
      (frontUrl: '', backUrl: '');

  @override
  Future<String> uploadRefereeCertificationDocument({
    required String userId,
    required String localPath,
    String? existingDocumentUrl,
  }) async =>
      '';

  @override
  Future<String> uploadTeamCrest({
    required String userId,
    required String teamId,
    required String localPath,
    String? existingCrestUrl,
  }) async =>
      '';
}

class _InMemoryFavoritesRepository implements FanEntityFavoritesRepository {
  final List<FanFavoriteItem> items = [];

  @override
  Future<void> addFavorite(FanFavoriteItem item) async {
    items.removeWhere((i) => i.compositeKey == item.compositeKey);
    items.add(item);
  }

  @override
  Future<void> addFavoritesBatch(List<FanFavoriteItem> batch) async {
    for (final item in batch) {
      await addFavorite(item);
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
    items.removeWhere(
      (i) => i.targetType == targetType && i.targetId == targetId,
    );
  }

  @override
  Stream<List<FanFavoriteItem>> watchFavorites(String userId) =>
      Stream.value(List<FanFavoriteItem>.from(items));
}

void main() {
  setUpAll(() {
    registerFallbackValue(UserRole.fan);
    registerFallbackValue(const RoleProfileData());
  });

  final fanUser = UserAccount(
    id: 'fan-1',
    fullName: 'Sofía Fan',
    email: 'sofia@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );
  final now = DateTime(2026, 12, 1, 10, 0);

  late _MockAuthRepository authRepository;
  late _MockAuthenticateUserUseCase authUseCase;
  late _FakeConnectivity connectivity;
  late _FakeDocumentStorageRepository documentStorage;
  late _InMemoryFavoritesRepository favoritesRepo;

  setUp(() {
    authRepository = _MockAuthRepository();
    authUseCase = _MockAuthenticateUserUseCase();
    connectivity = _FakeConnectivity();
    documentStorage = _FakeDocumentStorageRepository();
    favoritesRepo = _InMemoryFavoritesRepository();

    when(
      () => authRepository.updateRoleProfile(
        userId: any(named: 'userId'),
        role: any(named: 'role'),
        fullName: any(named: 'fullName'),
        phone: any(named: 'phone'),
        documentId: any(named: 'documentId'),
        roleProfile: any(named: 'roleProfile'),
      ),
    ).thenAnswer((invocation) async {
      final profile =
          invocation.namedArguments[#roleProfile] as RoleProfileData?;
      return fanUser.copyWith(roleProfile: profile);
    });
  });

  Widget buildTestApp({
    required Future<String?> Function(ImageSource source)? avatarPicker,
    List<ChampionshipTournament> tournaments = const [],
    List<TeamDirectoryItem> teams = const [],
    List<PlayerDirectoryItem> players = const [],
    double textScaleFactor = 1.0,
    bool wrapWithHomeLauncher = false,
  }) {
    final authController = AuthController(
      authRepository: authRepository,
      authenticateUserUseCase: authUseCase,
    )
      ..state = AuthFlowState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          sessionId: 'sess-1',
          user: fanUser,
          sessionToken: 'tok-1',
          authenticatedAt: now,
        ),
      );

    final screen = FanProfileCompletionScreen(
      avatarPickerOverride: avatarPicker,
    );

    return ProviderScope(
      overrides: [
        environmentConfigProvider.overrideWithValue(
          EnvironmentConfig.development(),
        ),
        localStorageRepositoryProvider.overrideWithValue(_FakeLocalStorage()),
        connectivityRepositoryProvider.overrideWithValue(connectivity),
        documentStorageRepositoryProvider.overrideWithValue(documentStorage),
        authControllerProvider.overrideWith((_) => authController),
        fanEntityFavoritesRepositoryProvider.overrideWithValue(favoritesRepo),
        competitionsDirectoryControllerProvider.overrideWith(
          (_) => CompetitionsDirectoryController(
            initialTournaments: tournaments,
          ),
        ),
        teamsDirectoryControllerProvider.overrideWith(
          (_) => TeamsDirectoryController(initialTeams: teams),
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
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScaleFactor)),
            child: child!,
          );
        },
        home: wrapWithHomeLauncher
            ? Builder(
                builder: (ctx) => Scaffold(
                  body: ElevatedButton(
                    key: const Key('open_fan_profile'),
                    onPressed: () {
                      Navigator.of(ctx).push(
                        MaterialPageRoute<bool>(builder: (_) => screen),
                      );
                    },
                    child: const Text('Abrir'),
                  ),
                ),
              )
            : screen,
      ),
    );
  }

  testWidgets('validates required avatar, invalid format, and >5 MB size', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('fan_val_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final badExt = File('${tempDir.path}/bad.gif')..writeAsBytesSync([1, 2, 3]);
    final tooBig = File('${tempDir.path}/huge.jpg')
      ..writeAsBytesSync(List<int>.filled(5 * 1024 * 1024 + 10, 1));

    var nextPath = badExt.path;
    await tester.pumpWidget(
      buildTestApp(avatarPicker: (_) async => nextPath),
    );
    await tester.pumpAndSettle();

    // Missing avatar error on save
    await tester.tap(find.byKey(const Key('fan_profile_save_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('fan_profile_avatar_error_banner')), findsOneWidget);
    expect(documentStorage.avatarUploadCalls, 0);

    // Invalid format
    await tester.tap(find.byKey(const Key('fan_avatar_gallery_button')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('JPG, PNG o WebP'),
      findsWidgets,
    );

    // Too large
    nextPath = tooBig.path;
    await tester.tap(find.byKey(const Key('fan_avatar_gallery_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('5 MB'), findsWidgets);
  });

  testWidgets('uploads avatar + optional suggested favorites, pops cleanly, and verifies 320x640 @ 1.3x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tempDir = Directory.systemTemp.createTempSync('fan_save_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final avatarFile = File('${tempDir.path}/avatar.png')
      ..writeAsBytesSync([1, 2, 3, 4]);

    await tester.pumpWidget(
      buildTestApp(
        textScaleFactor: 1.3,
        wrapWithHomeLauncher: true,
        avatarPicker: (_) async => avatarFile.path,
        tournaments: [
          ChampionshipTournament(
            id: 't-10',
            name: 'Torneo Relámpago',
            category: 'Libre',
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 12, 20),
            format: TournamentFormat.league,
            updatedAt: now,
          ),
        ],
        teams: [
          TeamDirectoryItem(
            id: 'team-1',
            name: 'Leones FC',
            shortCode: 'LFC',
            updatedAt: now,
          ),
        ],
        players: const [
          PlayerDirectoryItem(
            player: RegisteredPlayer(
              id: 'p-10',
              fullName: 'Carlos Mina',
              documentId: 'CC-1',
              shirtNumber: 9,
              position: PlayerPosition.forward,
            ),
            teamId: 'team-1',
            teamName: 'Leones FC',
            teamShortCode: 'LFC',
            tournamentId: 't-10',
            tournamentName: 'Torneo Relámpago',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_fan_profile')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('fan_avatar_camera_button')));
    await tester.pumpAndSettle();

    final compChip = find.byKey(const Key('fan_suggestion_competition_t-10'));
    await tester.ensureVisible(compChip);
    await tester.tap(compChip);
    await tester.pumpAndSettle();

    final teamChip = find.byKey(const Key('fan_suggestion_team_team-1'));
    await tester.ensureVisible(teamChip);
    await tester.tap(teamChip);
    await tester.pumpAndSettle();

    final playerChip = find.byKey(const Key('fan_suggestion_player_p-10'));
    await tester.ensureVisible(playerChip);
    await tester.tap(playerChip);
    await tester.pumpAndSettle();

    final saveBtn = find.byKey(const Key('fan_profile_save_button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(documentStorage.avatarUploadCalls, 1);
    expect(favoritesRepo.items, hasLength(3));
    expect(
      favoritesRepo.items.any((i) => i.targetType == FanFavoriteTargetType.team),
      isTrue,
    );
    expect(find.byKey(const Key('open_fan_profile')), findsOneWidget);
  });

  testWidgets('completes Fan profile with avatar only when suggestions list is empty', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('fan_only_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final avatarFile = File('${tempDir.path}/only.webp')
      ..writeAsBytesSync([5, 6, 7]);

    await tester.pumpWidget(
      buildTestApp(
        wrapWithHomeLauncher: true,
        avatarPicker: (_) async => avatarFile.path,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_fan_profile')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fan_profile_suggestions_empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('fan_avatar_gallery_button')));
    await tester.pumpAndSettle();

    final saveBtn = find.byKey(const Key('fan_profile_save_button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(documentStorage.avatarUploadCalls, 1);
    expect(favoritesRepo.items, isEmpty);
    expect(find.byKey(const Key('open_fan_profile')), findsOneWidget);
  });

  testWidgets('preserves selections and shows offline banner when disconnected during avatar upload', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('fan_offline_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final avatarFile = File('${tempDir.path}/off.jpg')
      ..writeAsBytesSync([1, 2, 3]);

    connectivity.status = NetworkConnectionStatus.disconnected;

    await tester.pumpWidget(
      buildTestApp(
        avatarPicker: (_) async => avatarFile.path,
        tournaments: [
          ChampionshipTournament(
            id: 't-77',
            name: 'Copa Offline',
            category: 'Libre',
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 12, 20),
            format: TournamentFormat.league,
            updatedAt: now,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('fan_avatar_gallery_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('fan_suggestion_competition_t-77')));
    await tester.pumpAndSettle();

    final saveBtn = find.byKey(const Key('fan_profile_save_button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fan_profile_error_banner')), findsOneWidget);
    expect(documentStorage.avatarUploadCalls, 0);
    final chip = tester.widget<FilterChip>(
      find.byKey(const Key('fan_suggestion_competition_t-77')),
    );
    expect(chip.selected, isTrue);
  });

  testWidgets('prompts PopScope unsaved changes confirmation and locks double-tap save', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('fan_pop_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final avatarFile = File('${tempDir.path}/pop.jpg')
      ..writeAsBytesSync([1, 2, 3]);
    documentStorage.pendingUpload = Completer<String>();

    await tester.pumpWidget(
      buildTestApp(
        wrapWithHomeLauncher: true,
        avatarPicker: (_) async => avatarFile.path,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_fan_profile')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('fan_avatar_camera_button')));
    await tester.pumpAndSettle();

    // Attempt back navigation -> shows confirmation dialog
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('¿Descartar cambios?'), findsOneWidget);

    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(find.byType(FanProfileCompletionScreen), findsOneWidget);

    // Double-tap save executes single-flight upload
    final saveBtn = find.byKey(const Key('fan_profile_save_button'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pump();
    await tester.tap(saveBtn);
    await tester.pump();
    expect(documentStorage.avatarUploadCalls, 1);

    documentStorage.pendingUpload!.complete(
      'https://cdn.vifutbol.com/avatars/fan-1.jpg',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open_fan_profile')), findsOneWidget);
  });
}
