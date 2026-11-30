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
import 'package:vifutbol/infrastructure/auth/supabase_auth_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/shell/tabs/organizer_personal_data_screen.dart';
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
    required AuthSession session,
  }) : super(authenticateUserUseCase: _MockAuthenticateUserUseCase()) {
    state = AuthFlowState(status: AuthStatus.authenticated, session: session);
  }

  void updateSessionUser(UserAccount user) {
    state = AuthFlowState(
      status: AuthStatus.authenticated,
      session: state.session!.copyWith(user: user),
    );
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
    when(
      () => storageRepository.getSignedDocumentUrl(
        storagePath: any(named: 'storagePath'),
        expiresInSeconds: any(named: 'expiresInSeconds'),
      ),
    ).thenAnswer((_) async => null);
  });

  UserAccount buildOrganizer({String? photoUrl}) {
    return UserAccount(
      id: 'org-disp-1',
      fullName: 'Carlos Méndez',
      email: 'carlos.org@vifutbol.com',
      activeRole: UserRole.organizer,
      authorizedRoles: {UserRole.organizer},
      onboardingCompleted: true,
      phone: '3101112233',
      documentId: '1020304050',
      roleProfile: RoleProfileData(
        firstName: 'Carlos',
        firstSurname: 'Méndez',
        sex: 'M',
        birthDate: DateTime(1990, 8, 15),
        bloodType: 'O+',
        department: 'Antioquia',
        municipality: 'Envigado',
        organizationName: 'Liga Metropol',
        baseCity: 'Envigado',
        documentFrontUrl: 'org-disp-1/front.jpg',
        documentBackUrl: 'org-disp-1/back.jpg',
        photoUrl: photoUrl,
      ),
    );
  }

  _TestAuthController buildController(UserAccount user) {
    return _TestAuthController(
      authRepository: authRepository,
      session: AuthSession(
        sessionId: 'sess-avatar-1',
        user: user,
        sessionToken: 'tok-avatar-1',
        authenticatedAt: DateTime(2026, 11, 30),
      ),
    );
  }

  Widget wrapWidget({
    required _TestAuthController controller,
    required Widget child,
    double textScale = 1.0,
    Map<String, WidgetBuilder> routes = const {},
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
          home: Scaffold(body: child),
        ),
      ),
    );
  }

  group('SupabaseAuthRepository Organizer photo_url Hydration (HU 29.4)', () {
    test('hydrates organizer photoUrl from role_profile and user_accounts fallback', () {
      final fromRoleProfile = SupabaseAuthRepository.mapRowToUserAccount({
        'id': 'acc-1',
        'full_name': 'Carlos Méndez',
        'email': 'carlos@vifutbol.com',
        'active_role': 'organizer',
        'authorized_roles': ['organizer', 'fan'],
        'onboarding_completed': true,
        'role_profile': {
          'organization_name': 'Liga Metropol',
          'photo_url': 'https://cdn.test/player-avatars/acc-1/avatar.jpg?t=123',
        },
      });
      expect(
        fromRoleProfile.photoUrl,
        'https://cdn.test/player-avatars/acc-1/avatar.jpg?t=123',
      );

      final fromAccountFallback = SupabaseAuthRepository.mapRowToUserAccount({
        'id': 'acc-2',
        'full_name': 'Laura Gómez',
        'email': 'laura@vifutbol.com',
        'active_role': 'organizer',
        'authorized_roles': ['organizer'],
        'onboarding_completed': true,
        'photo_url': 'https://cdn.test/player-avatars/acc-2/avatar.jpg?t=456',
        'role_profile': {
          'organization_name': 'Liga Norte',
        },
      });
      expect(
        fromAccountFallback.photoUrl,
        'https://cdn.test/player-avatars/acc-2/avatar.jpg?t=456',
      );
    });
  });

  group('Organizer Avatar Reactive Display in ProfileTabView & Summary (US2)', () {
    testWidgets(
      'ProfileTabView renders generic fallback initially and reactively switches to local FileImage when organizer saves avatar',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('org_prof_tab_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final avatarFile = File('${tempDir.path}/org_avatar.png')
          ..writeAsBytesSync(oneByOnePng);

        final controller = buildController(buildOrganizer(photoUrl: null));
        await tester.pumpWidget(
          wrapWidget(controller: controller, child: const ProfileTabView()),
        );
        await tester.pumpAndSettle();

        var avatar = tester.widget<CircleAvatar>(
          find.byKey(const ValueKey('profile_identity_avatar')),
        );
        expect(avatar.backgroundImage, isNull);

        controller.updateSessionUser(
          buildOrganizer(photoUrl: avatarFile.path),
        );
        await tester.pumpAndSettle();

        avatar = tester.widget<CircleAvatar>(
          find.byKey(const ValueKey('profile_identity_avatar')),
        );
        expect(avatar.backgroundImage, isA<FileImage>());
        expect((avatar.backgroundImage as FileImage).file.path, avatarFile.path);
      },
    );

    testWidgets(
      'OrganizerPersonalDataSummaryScreen renders local circular avatar, organization name, fallback when missing, and Edit navigation',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('org_sum_avatar_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final avatarFile = File('${tempDir.path}/sum_avatar.png')
          ..writeAsBytesSync(oneByOnePng);

        final controller = buildController(
          buildOrganizer(photoUrl: avatarFile.path),
        );

        await tester.pumpWidget(
          wrapWidget(
            controller: controller,
            routes: {
              '/profile/organizer-personal-data': (_) => const Scaffold(
                body: Center(
                  child: Text(
                    'Edit Route',
                    key: Key('summary_to_edit_sentinel'),
                  ),
                ),
              ),
            },
            child: const OrganizerPersonalDataSummaryScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final summaryAvatar = tester.widget<CircleAvatar>(
          find.byKey(const ValueKey('organizer_summary_avatar')),
        );
        expect(summaryAvatar.backgroundImage, isA<FileImage>());
        expect(
          find.byKey(const ValueKey('organizer_summary_organization_name')),
          findsOneWidget,
        );
        expect(find.text('Liga Metropol'), findsWidgets);

        // Fallback when photoUrl is absent
        controller.updateSessionUser(buildOrganizer(photoUrl: null));
        await tester.pumpAndSettle();
        final fallbackAvatar = tester.widget<CircleAvatar>(
          find.byKey(const ValueKey('organizer_summary_avatar')),
        );
        expect(fallbackAvatar.backgroundImage, isNull);

        // Edit CTA navigates cleanly
        await tester.tap(
          find.byKey(const ValueKey('organizer_summary_edit_action')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('summary_to_edit_sentinel')),
          findsOneWidget,
        );
      },
    );
  });

  group('Compact 320x640 @ 130% Text Scale Accessibility (SC-005)', () {
    testWidgets(
      'Form avatar card, ProfileTabView identity card, and Summary header render with zero overflow at 320x640 and 1.3x scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tempDir = Directory.systemTemp.createTempSync('org_compact_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final avatarFile = File('${tempDir.path}/compact_avatar.png')
          ..writeAsBytesSync(oneByOnePng);

        final controller = buildController(
          buildOrganizer(photoUrl: avatarFile.path),
        );

        // 1. Form screen
        await tester.pumpWidget(
          wrapWidget(
            controller: controller,
            textScale: 1.3,
            child: const OrganizerPersonalDataScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('organizer_form_profile_avatar')),
          findsOneWidget,
        );

        // 2. ProfileTabView
        await tester.pumpWidget(
          wrapWidget(
            controller: controller,
            textScale: 1.3,
            child: const ProfileTabView(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('profile_identity_avatar')),
          findsOneWidget,
        );

        // 3. Summary Screen
        await tester.pumpWidget(
          wrapWidget(
            controller: controller,
            textScale: 1.3,
            child: const OrganizerPersonalDataSummaryScreen(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('organizer_summary_avatar')),
          findsOneWidget,
        );
      },
    );
  });
}
