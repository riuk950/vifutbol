import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/role_profile_data.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/document_storage_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/shell/tabs/organizer_personal_data_summary_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/profile_tab_view.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _MockDocumentStorageRepository extends Mock
    implements DocumentStorageRepository {}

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

  setUp(() {
    authRepository = _MockAuthRepository();
    storageRepository = _MockDocumentStorageRepository();
  });

  _TestAuthController buildController(UserAccount user) {
    return _TestAuthController(
      authRepository: authRepository,
      initialState: AuthFlowState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          sessionId: 's-org-sum-1',
          user: user,
          sessionToken: 'tok-org-sum-1',
          authenticatedAt: DateTime(2026, 11, 30),
        ),
      ),
    );
  }

  Widget wrapSummary({
    required _TestAuthController controller,
    Map<String, WidgetBuilder> routes = const {},
    double textScale = 1.0,
  }) {
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((_) => controller),
        documentStorageRepositoryProvider.overrideWithValue(storageRepository),
      ],
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routes: routes,
          home: const OrganizerPersonalDataSummaryScreen(),
        ),
      ),
    );
  }

  Widget wrapProfileTab({
    required _TestAuthController controller,
    Map<String, WidgetBuilder> routes = const {},
  }) {
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((_) => controller),
        documentStorageRepositoryProvider.overrideWithValue(storageRepository),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routes: routes,
        home: const Scaffold(body: ProfileTabView()),
      ),
    );
  }

  testWidgets(
    'renders organizer summary cards, signed thumbnails, zoom viewer, Edit navigation, and zero overflow at 320x640 / 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tempDir = Directory.systemTemp.createTempSync('org_sum_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final docFile = File('${tempDir.path}/doc.png')
        ..writeAsBytesSync(oneByOnePng);

      when(
        () => storageRepository.getSignedDocumentUrl(
          storagePath: any(named: 'storagePath'),
          expiresInSeconds: any(named: 'expiresInSeconds'),
        ),
      ).thenAnswer((_) async => docFile.path);

      final organizer = UserAccount(
        id: 'org-sum-1',
        fullName: 'Carlos Martínez',
        email: 'carlos.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3001112233',
        documentId: '1020304050',
        roleProfile: RoleProfileData(
          firstName: 'Carlos',
          firstSurname: 'Martínez',
          sex: 'male',
          birthDate: DateTime(1990, 6, 20),
          bloodType: 'O+',
          department: 'Antioquia',
          municipality: 'Medellín',
          organizationName: 'Liga Metropolitana',
          baseCity: 'Medellín',
          documentFrontUrl: 'organizer/front.png',
          documentBackUrl: 'organizer/back.png',
        ),
      );

      var navigatedToEdit = false;
      await tester.pumpWidget(
        wrapSummary(
          controller: buildController(organizer),
          textScale: 1.3,
          routes: {
            '/profile/organizer-personal-data': (_) {
              navigatedToEdit = true;
              return const Scaffold(body: Text('Editar Organizador'));
            },
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('organizer_summary_header_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('organizer_summary_demographics_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('organizer_summary_organization_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('organizer_summary_documentation_card')),
        findsOneWidget,
      );

      expect(find.text('Carlos Martínez'), findsOneWidget);
      expect(find.text('CC: 1020304050'), findsOneWidget);
      expect(find.text('Liga Metropolitana'), findsNWidgets(2));
      expect(find.text('Medellín'), findsWidgets);

      final frontThumb = find.byKey(
        const ValueKey('organizer_summary_doc_front_preview'),
      );
      await tester.ensureVisible(frontThumb);
      await tester.tap(frontThumb);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('organizer_summary_viewer_close_button')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey('organizer_summary_viewer_close_button')),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('organizer_summary_edit_action')),
      );
      await tester.pumpAndSettle();
      expect(navigatedToEdit, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProfileTabView routes incomplete organizer to form',
    (tester) async {
      final incompleteOrganizer = UserAccount(
        id: 'org-inc',
        fullName: 'Org Incompleto',
        email: 'inc.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
      );

      var routedToForm = false;
      await tester.pumpWidget(
        wrapProfileTab(
          controller: buildController(incompleteOrganizer),
          routes: {
            '/profile/organizer-personal-data': (_) {
              routedToForm = true;
              return const Scaffold(body: Text('Formulario Organizador'));
            },
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Datos incompletos'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('profile_complete_action_button')),
      );
      await tester.pumpAndSettle();
      expect(routedToForm, isTrue);
    },
  );

  testWidgets(
    'ProfileTabView routes complete organizer to summary',
    (tester) async {
      final completeOrganizer = UserAccount(
        id: 'org-comp',
        fullName: 'Org Completo',
        email: 'comp.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3001112233',
        documentId: '1020304050',
        roleProfile: RoleProfileData(
          firstName: 'Org',
          firstSurname: 'Completo',
          sex: 'M',
          birthDate: DateTime(1985, 2, 10),
          bloodType: 'O+',
          department: 'Antioquia',
          municipality: 'Medellín',
          organizationName: 'Liga Metropolitana',
          baseCity: 'Medellín',
          documentFrontUrl: 'organizer/front.png',
          documentBackUrl: 'organizer/back.png',
        ),
      );

      var routedToSummary = false;
      await tester.pumpWidget(
        wrapProfileTab(
          controller: buildController(completeOrganizer),
          routes: {
            '/profile/organizer-personal-data/summary': (_) {
              routedToSummary = true;
              return const Scaffold(body: Text('Resumen Organizador'));
            },
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perfil completo'), findsOneWidget);
      final tile = find.byKey(
        const Key('profile_organizer_personal_data_tile'),
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(routedToSummary, isTrue);
    },
  );
}
