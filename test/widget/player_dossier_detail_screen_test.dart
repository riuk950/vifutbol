import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
import 'package:vifutbol/application/providers/player_dossier_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/document_storage_repository.dart';
import 'package:vifutbol/domain/repositories/player_dossier_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/navigation/app_router.dart';
import 'package:vifutbol/presentation/players/player_dossier_detail_screen.dart';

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

  _TestAuthController buildController(UserRole role) {
    return _TestAuthController(
      authRepository: authRepository,
      initialState: AuthFlowState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          sessionId: 's-dossier-1',
          user: UserAccount(
            id: 'observer-1',
            fullName: 'Observador Prueba',
            email: 'obs@vifutbol.com',
            activeRole: role,
          ),
          sessionToken: 'tok-dossier-1',
          authenticatedAt: DateTime(2026, 11, 27),
        ),
      ),
    );
  }

  PlayerDossier buildSampleDossier({
    String? frontPath,
    String? backPath,
    bool minimal = false,
  }) {
    if (minimal) {
      return const PlayerDossier(
        playerId: 'p-min',
        fullName: 'Jugador Nuevo',
        primaryPosition: PlayerPosition.defender,
      );
    }
    return PlayerDossier(
      playerId: 'p-1',
      fullName: 'Luis Díaz',
      teamName: 'Atlético Caribe',
      teamShortCode: 'ATC',
      shirtNumber: 7,
      primaryPosition: PlayerPosition.forward,
      secondaryPositions: const ['EI', 'DC'],
      documentId: '1045678901',
      phone: '+57 3005551234',
      email: 'lucho@example.com',
      sex: 'M',
      birthDate: DateTime(1997, 1, 13),
      bloodType: 'O+',
      department: 'La Guajira',
      municipality: 'Barrancas',
      documentFrontUrl: frontPath,
      documentBackUrl: backPath,
    );
  }

  Widget wrapScreen({
    required UserRole role,
    required PlayerDossier dossier,
  }) {
    final controller = buildController(role);
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((_) => controller),
        documentStorageRepositoryProvider.overrideWithValue(storageRepository),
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
        home: PlayerDossierDetailScreen(initialDossier: dossier),
      ),
    );
  }

  group('PlayerDossierDetailScreen RBAC & UI', () {
    testWidgets(
      'organizer sees full identity, demographics, tactical positions, and ID documents without edit button',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('dossier_org_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final frontFile = File('${tempDir.path}/front.png')
          ..writeAsBytesSync(oneByOnePng);
        final backFile = File('${tempDir.path}/back.png')
          ..writeAsBytesSync(oneByOnePng);

        await tester.pumpWidget(
          wrapScreen(
            role: UserRole.organizer,
            dossier: buildSampleDossier(
              frontPath: frontFile.path,
              backPath: backFile.path,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ficha del Jugador'), findsOneWidget);
        expect(find.text('Luis Díaz'), findsOneWidget);
        expect(find.byKey(const Key('player_dossier_document_id')), findsOneWidget);
        expect(find.text('CC: 1045678901'), findsOneWidget);
        expect(find.byKey(const Key('player_dossier_phone')), findsOneWidget);
        expect(find.byKey(const Key('player_dossier_email')), findsOneWidget);
        expect(
          find.byKey(const Key('player_dossier_demographics_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_dossier_tactical_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_dossier_documentation_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_dossier_front_doc_thumbnail')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('player_dossier_back_doc_thumbnail')),
          findsOneWidget,
        );
        expect(find.textContaining('Editar'), findsNothing);
      },
    );

    testWidgets(
      'coach can tap document thumbnail to open zoom viewer dialog and close it',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('dossier_coach_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final frontFile = File('${tempDir.path}/front.png')
          ..writeAsBytesSync(oneByOnePng);

        await tester.pumpWidget(
          wrapScreen(
            role: UserRole.coach,
            dossier: buildSampleDossier(frontPath: frontFile.path),
          ),
        );
        await tester.pumpAndSettle();

        final frontThumb = find.byKey(
          const Key('player_dossier_front_doc_thumbnail'),
        );
        await tester.ensureVisible(frontThumb);
        await tester.tap(frontThumb);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('player_dossier_zoom_viewer')),
          findsOneWidget,
        );
        expect(find.byType(InteractiveViewer), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('player_dossier_zoom_close_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('player_dossier_zoom_viewer')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'fan, referee, and other players see restricted view and never request signed URLs',
      (tester) async {
        for (final role in [UserRole.fan, UserRole.referee, UserRole.player]) {
          await tester.pumpWidget(
            wrapScreen(
              role: role,
              dossier: buildSampleDossier(
                frontPath: 'user-1/front.jpg',
                backPath: 'user-1/back.jpg',
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Luis Díaz'), findsOneWidget);
          expect(
            find.byKey(const Key('player_dossier_demographics_card')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('player_dossier_tactical_card')),
            findsOneWidget,
          );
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
          verifyNever(
            () => storageRepository.getSignedDocumentUrl(
              storagePath: any(named: 'storagePath'),
            ),
          );
        }
      },
    );

    testWidgets(
      'shows retry control when signed document URL fails and retries on tap',
      (tester) async {
        var calls = 0;
        final tempDir = Directory.systemTemp.createTempSync('dossier_retry_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final frontFile = File('${tempDir.path}/front_resolved.png')
          ..writeAsBytesSync(oneByOnePng);

        when(
          () => storageRepository.getSignedDocumentUrl(
            storagePath: 'p-1/front.jpg',
          ),
        ).thenAnswer((_) async {
          calls++;
          if (calls == 1) {
            throw Exception('Network error');
          }
          return frontFile.path;
        });

        await tester.pumpWidget(
          wrapScreen(
            role: UserRole.organizer,
            dossier: buildSampleDossier(frontPath: 'p-1/front.jpg'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Reintentar'), findsOneWidget);
        await tester.ensureVisible(find.text('Reintentar'));
        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(calls, 2);
        expect(
          find.byKey(const Key('player_dossier_front_doc_thumbnail')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders missing optional fields gracefully and avoids overflow at 320x640 with 1.3x text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = buildController(UserRole.organizer);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith((_) => controller),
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
                home: PlayerDossierDetailScreen(
                  initialDossier: buildSampleDossier(minimal: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('No registrado'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'navigating via /players/dossier route renders PlayerDossierDetailScreen',
      (tester) async {
        final controller = buildController(UserRole.coach);
        const item = PlayerDirectoryItem(
          player: RegisteredPlayer(
            id: 'p-nav',
            fullName: 'Juan Cuadrado',
            documentId: '98765432',
            position: PlayerPosition.midfielder,
            shirtNumber: 11,
          ),
          teamId: 'team-dim',
          teamName: 'Medellín FC',
          teamShortCode: 'DIM',
          tournamentId: 't-1',
          tournamentName: 'Liga',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith((_) => controller),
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
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          '/players/dossier',
                          arguments: PlayerDossier.fromDirectoryItem(item),
                        );
                      },
                      child: const Text('Ver ficha'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Ver ficha'));
        await tester.pumpAndSettle();

        expect(find.byType(PlayerDossierDetailScreen), findsOneWidget);
        expect(find.text('Juan Cuadrado'), findsOneWidget);
        expect(find.text('CC: 98765432'), findsOneWidget);
      },
    );
  });
}
