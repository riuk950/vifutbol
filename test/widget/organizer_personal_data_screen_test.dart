import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/auth_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
import 'package:vifutbol/application/use_cases/authenticate_user_use_case.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/colombian_id_scan_result.dart';
import 'package:vifutbol/domain/entities/player_personal_enums.dart';
import 'package:vifutbol/domain/entities/role_profile_data.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';
import 'package:vifutbol/domain/repositories/auth_repository.dart';
import 'package:vifutbol/domain/repositories/colombian_id_scanner_service.dart';
import 'package:vifutbol/domain/repositories/document_storage_repository.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/shell/tabs/organizer_personal_data_screen.dart';
import 'package:vifutbol/presentation/shell/widgets/id_document_capture_card.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockAuthenticateUserUseCase extends Mock
    implements AuthenticateUserUseCase {}

class _MockDocumentStorageRepository extends Mock
    implements DocumentStorageRepository {}

class _MockColombianIdScannerService extends Mock
    implements ColombianIdScannerService {}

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
  late _MockColombianIdScannerService scannerService;

  final oneByOnePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  );

  setUpAll(() {
    registerFallbackValue(UserRole.organizer);
    registerFallbackValue(const RoleProfileData());
  });

  setUp(() {
    authRepository = _MockAuthRepository();
    storageRepository = _MockDocumentStorageRepository();
    scannerService = _MockColombianIdScannerService();

    when(
      () => storageRepository.getSignedDocumentUrl(
        storagePath: any(named: 'storagePath'),
        expiresInSeconds: any(named: 'expiresInSeconds'),
      ),
    ).thenAnswer((_) async => null);
  });

  Widget wrapScreen({
    required _TestAuthController controller,
    double textScale = 1.0,
    Future<String?> Function(ImageSource source)? avatarPickerOverride,
  }) {
    return ProviderScope(
      overrides: [
        authControllerProvider.overrideWith((_) => controller),
        documentStorageRepositoryProvider.overrideWithValue(storageRepository),
        colombianIdScannerServiceProvider.overrideWithValue(scannerService),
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
          home: OrganizerPersonalDataScreen(
            avatarPickerOverride: avatarPickerOverride,
          ),
        ),
      ),
    );
  }

  _TestAuthController buildController(UserAccount user) {
    return _TestAuthController(
      authRepository: authRepository,
      initialState: AuthFlowState(
        status: AuthStatus.authenticated,
        session: AuthSession(
          sessionId: 's-org-1',
          user: user,
          sessionToken: 'tok-org-1',
          authenticatedAt: DateTime(2026, 11, 30),
        ),
      ),
    );
  }

  testWidgets(
    'renders ID capture card, organization section, pre-fills partial organizer profile, and blocks missing photos/fields',
    (tester) async {
      final partialOrganizer = UserAccount(
        id: 'org-1',
        fullName: 'Pedro Organizador',
        email: 'pedro.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3001112233',
        roleProfile: const RoleProfileData(
          organizationName: 'Liga Norte',
          baseCity: 'Barranquilla',
        ),
      );

      await tester.pumpWidget(
        wrapScreen(controller: buildController(partialOrganizer)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(IdDocumentCaptureCard), findsOneWidget);
      expect(find.text('Datos de la Organización'), findsOneWidget);
      expect(find.text('Liga Norte'), findsOneWidget);
      expect(find.text('Barranquilla'), findsOneWidget);

      final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Debes capturar ambas caras de tu cédula (frente y reverso) para continuar',
        ),
        findsOneWidget,
      );
      expect(
        find.text('El número de documento es obligatorio'),
        findsOneWidget,
      );
      verifyNever(
        () => authRepository.updateRoleProfile(
          userId: any(named: 'userId'),
          role: any(named: 'role'),
          fullName: any(named: 'fullName'),
          phone: any(named: 'phone'),
          documentId: any(named: 'documentId'),
          roleProfile: any(named: 'roleProfile'),
        ),
      );
    },
  );

  testWidgets(
    'rejects under-18 birth date with clear Spanish validation message',
    (tester) async {
      final now = DateTime.now();
      final minorOrganizer = UserAccount(
        id: 'org-minor',
        fullName: 'Joven Org',
        email: 'joven.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3001112233',
        documentId: '1020304050',
        roleProfile: RoleProfileData(
          firstName: 'Joven',
          firstSurname: 'Org',
          sex: 'M',
          birthDate: DateTime(now.year - 16, 1, 15),
          bloodType: 'O+',
          department: 'Antioquia',
          municipality: 'Medellín',
          organizationName: 'Liga Juvenil',
          baseCity: 'Medellín',
          documentFrontUrl: 'org/front.jpg',
          documentBackUrl: 'org/back.jpg',
        ),
      );

      await tester.pumpWidget(
        wrapScreen(controller: buildController(minorOrganizer)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Debes ser mayor de edad (mínimo 18 años)'),
        findsOneWidget,
      );

      final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      verifyNever(
        () => authRepository.updateRoleProfile(
          userId: any(named: 'userId'),
          role: any(named: 'role'),
          fullName: any(named: 'fullName'),
          phone: any(named: 'phone'),
          documentId: any(named: 'documentId'),
          roleProfile: any(named: 'roleProfile'),
        ),
      );
    },
  );

  testWidgets(
    'dual scan autocompletes fields, uploads both ID sides privately, enforces single-flight, and saves organization fields',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('org_form_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final frontFile = File('${tempDir.path}/front.png')
        ..writeAsBytesSync(oneByOnePng);
      final backFile = File('${tempDir.path}/back.png')
        ..writeAsBytesSync(oneByOnePng);

      when(() => scannerService.captureDocumentPhoto(isFront: true))
          .thenAnswer((_) async => frontFile.path);
      when(() => scannerService.captureDocumentPhoto(isFront: false))
          .thenAnswer((_) async => backFile.path);
      when(
        () => scannerService.scanDocumentImages(
          frontImagePath: frontFile.path,
          backImagePath: backFile.path,
        ),
      ).thenAnswer(
        (_) async => ColombianIdScanResult(
          documentId: '1020304050',
          firstName: 'Carlos',
          secondName: 'Andrés',
          firstSurname: 'Martínez',
          secondSurname: 'Gómez',
          sex: PlayerSex.male,
          birthDate: DateTime(1988, 4, 12),
          bloodType: BloodType.oPositive,
        ),
      );

      final uploadCompleter = Completer<({String frontUrl, String backUrl})>();
      when(
        () => storageRepository.uploadPlayerIdDocuments(
          userId: 'org-2',
          frontLocalPath: frontFile.path,
          backLocalPath: backFile.path,
          existingFrontUrl: null,
          existingBackUrl: null,
        ),
      ).thenAnswer((_) => uploadCompleter.future);

      final organizer = UserAccount(
        id: 'org-2',
        fullName: 'Carlos',
        email: 'carlos.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3004445566',
        roleProfile: const RoleProfileData(
          department: 'Antioquia',
          municipality: 'Medellín',
          organizationName: 'Liga Metropolitana',
          baseCity: 'Medellín',
        ),
      );

      when(
        () => authRepository.updateRoleProfile(
          userId: 'org-2',
          role: UserRole.organizer,
          fullName: 'Carlos Andrés Martínez Gómez',
          phone: '3004445566',
          documentId: '1020304050',
          roleProfile: any(named: 'roleProfile'),
        ),
      ).thenAnswer(
        (_) async => organizer.copyWith(
          fullName: 'Carlos Andrés Martínez Gómez',
          documentId: '1020304050',
          roleProfile: RoleProfileData(
            firstName: 'Carlos',
            secondName: 'Andrés',
            firstSurname: 'Martínez',
            secondSurname: 'Gómez',
            sex: 'M',
            birthDate: DateTime(1988, 4, 12),
            bloodType: 'O+',
            department: 'Antioquia',
            municipality: 'Medellín',
            organizationName: 'Liga Metropolitana',
            baseCity: 'Medellín',
            documentFrontUrl: 'org-2/front.png',
            documentBackUrl: 'org-2/back.png',
          ),
        ),
      );

      await tester.pumpWidget(
        wrapScreen(controller: buildController(organizer)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('player_form_scan_id_button')));
      await tester.pumpAndSettle();

      expect(find.text('1020304050'), findsOneWidget);
      expect(find.text('Carlos'), findsOneWidget);
      expect(find.text('Martínez'), findsOneWidget);

      final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.tap(saveBtn);
      await tester.pump();

      verify(
        () => storageRepository.uploadPlayerIdDocuments(
          userId: 'org-2',
          frontLocalPath: frontFile.path,
          backLocalPath: backFile.path,
          existingFrontUrl: null,
          existingBackUrl: null,
        ),
      ).called(1);

      uploadCompleter.complete((
        frontUrl: 'org-2/front.png',
        backUrl: 'org-2/back.png',
      ));
      await tester.pumpAndSettle();

      verify(
        () => authRepository.updateRoleProfile(
          userId: 'org-2',
          role: UserRole.organizer,
          fullName: 'Carlos Andrés Martínez Gómez',
          phone: '3004445566',
          documentId: '1020304050',
          roleProfile: any(named: 'roleProfile'),
        ),
      ).called(1);
    },
  );

  testWidgets(
    'shows Spanish camera permission guidance when permission is denied',
    (tester) async {
      when(() => scannerService.captureDocumentPhoto(isFront: true))
          .thenThrow(const CameraPermissionDeniedFailure());

      final organizer = UserAccount(
        id: 'org-perm',
        fullName: 'Org Permisos',
        email: 'perm@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
      );

      await tester.pumpWidget(
        wrapScreen(controller: buildController(organizer)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('player_form_scan_id_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('player_form_camera_permission_banner')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'preserves inputs and shows offline error banner when upload fails offline, and renders cleanly at 320x640 / 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final completeEditOrganizer = UserAccount(
        id: 'org-3',
        fullName: 'Laura Org',
        email: 'laura.org@vifutbol.com',
        activeRole: UserRole.organizer,
        authorizedRoles: {UserRole.organizer},
        onboardingCompleted: true,
        phone: '3007778899',
        documentId: '1099887766',
        roleProfile: RoleProfileData(
          firstName: 'Laura',
          firstSurname: 'Ríos',
          sex: 'F',
          birthDate: DateTime(1992, 3, 20),
          bloodType: 'A+',
          department: 'Cundinamarca',
          municipality: 'Chía',
          organizationName: 'Torneos Sabana',
          baseCity: 'Chía',
          documentFrontUrl: 'org-3/front.png',
          documentBackUrl: 'org-3/back.png',
        ),
      );

      when(
        () => storageRepository.uploadPlayerIdDocuments(
          userId: 'org-3',
          frontLocalPath: null,
          backLocalPath: null,
          existingFrontUrl: 'org-3/front.png',
          existingBackUrl: 'org-3/back.png',
        ),
      ).thenThrow(const OfflineAuthOperationFailure());

      await tester.pumpWidget(
        wrapScreen(
          controller: buildController(completeEditOrganizer),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('organizer_personal_data_error_banner')),
        findsOneWidget,
      );
      expect(find.text('Laura'), findsOneWidget);
      expect(find.text('1099887766'), findsOneWidget);
      expect(find.text('Torneos Sabana'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  group('Organizer Avatar Selection, Validation & Upload (HU 29.4)', () {
    UserAccount buildCompleteOrganizer() => UserAccount(
      id: 'org-avatar-1',
      fullName: 'Laura Ríos',
      email: 'laura.org@vifutbol.com',
      activeRole: UserRole.organizer,
      authorizedRoles: {UserRole.organizer},
      onboardingCompleted: true,
      phone: '3007778899',
      documentId: '1099887766',
      roleProfile: RoleProfileData(
        firstName: 'Laura',
        firstSurname: 'Ríos',
        sex: 'F',
        birthDate: DateTime(1992, 3, 20),
        bloodType: 'A+',
        department: 'Cundinamarca',
        municipality: 'Chía',
        organizationName: 'Torneos Sabana',
        baseCity: 'Chía',
        documentFrontUrl: 'org-avatar-1/front.png',
        documentBackUrl: 'org-avatar-1/back.png',
      ),
    );

    testWidgets(
      'picks avatar via camera/gallery, previews FileImage, allows replacing, uploads via uploadPlayerAvatar, and persists photoUrl',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('org_avatar_pick_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final camFile = File('${tempDir.path}/cam_avatar.jpg')
          ..writeAsBytesSync(oneByOnePng);
        final galleryFile = File('${tempDir.path}/gallery_avatar.png')
          ..writeAsBytesSync(oneByOnePng);

        final organizer = buildCompleteOrganizer();
        const uploadedUrl =
            'https://example.supabase.co/storage/v1/object/public/player-avatars/org-avatar-1/avatar.jpg?t=9999';

        when(
          () => storageRepository.uploadPlayerIdDocuments(
            userId: 'org-avatar-1',
            frontLocalPath: null,
            backLocalPath: null,
            existingFrontUrl: 'org-avatar-1/front.png',
            existingBackUrl: 'org-avatar-1/back.png',
          ),
        ).thenAnswer(
          (_) async => (
            frontUrl: 'org-avatar-1/front.png',
            backUrl: 'org-avatar-1/back.png',
          ),
        );

        when(
          () => storageRepository.uploadPlayerAvatar(
            userId: 'org-avatar-1',
            localPath: galleryFile.path,
            existingPhotoUrl: null,
          ),
        ).thenAnswer((_) async => uploadedUrl);

        when(
          () => authRepository.updateRoleProfile(
            userId: any(named: 'userId'),
            role: any(named: 'role'),
            fullName: any(named: 'fullName'),
            phone: any(named: 'phone'),
            documentId: any(named: 'documentId'),
            roleProfile: any(named: 'roleProfile'),
          ),
        ).thenAnswer(
          (inv) async => organizer.copyWith(
            roleProfile: inv.namedArguments[#roleProfile] as RoleProfileData,
          ),
        );

        final controller = buildController(organizer);
        await tester.pumpWidget(
          wrapScreen(
            controller: controller,
            avatarPickerOverride: (source) async =>
                source == ImageSource.camera ? camFile.path : galleryFile.path,
          ),
        );
        await tester.pumpAndSettle();

        // Pick via camera first
        await tester.tap(
          find.byKey(const Key('organizer_avatar_camera_button')),
        );
        await tester.pumpAndSettle();

        var avatarWidget = tester.widget<CircleAvatar>(
          find.byKey(const Key('organizer_form_profile_avatar')),
        );
        expect(avatarWidget.backgroundImage, isA<FileImage>());
        expect((avatarWidget.backgroundImage as FileImage).file.path, camFile.path);

        // Replace via gallery before saving
        await tester.tap(
          find.byKey(const Key('organizer_avatar_gallery_button')),
        );
        await tester.pumpAndSettle();

        avatarWidget = tester.widget<CircleAvatar>(
          find.byKey(const Key('organizer_form_profile_avatar')),
        );
        expect(
          (avatarWidget.backgroundImage as FileImage).file.path,
          galleryFile.path,
        );

        final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        verify(
          () => storageRepository.uploadPlayerAvatar(
            userId: 'org-avatar-1',
            localPath: galleryFile.path,
            existingPhotoUrl: null,
          ),
        ).called(1);

        final captured =
            verify(
              () => authRepository.updateRoleProfile(
                userId: any(named: 'userId'),
                role: UserRole.organizer,
                fullName: any(named: 'fullName'),
                phone: any(named: 'phone'),
                documentId: any(named: 'documentId'),
                roleProfile: captureAny(named: 'roleProfile'),
              ),
            ).captured.single as RoleProfileData;

        expect(captured.photoUrl, uploadedUrl);
      },
    );

    testWidgets(
      'rejects unsupported extension and oversized >5MB avatar without losing form fields',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('org_avatar_val_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final pdfFile = File('${tempDir.path}/not_an_image.pdf')
          ..writeAsBytesSync(oneByOnePng);
        final hugeFile = File('${tempDir.path}/huge_avatar.jpg')
          ..writeAsBytesSync(List<int>.filled(5 * 1024 * 1024 + 10, 1));

        var pickCall = 0;
        final controller = buildController(buildCompleteOrganizer());
        await tester.pumpWidget(
          wrapScreen(
            controller: controller,
            avatarPickerOverride: (_) async {
              pickCall++;
              return pickCall == 1 ? pdfFile.path : hugeFile.path;
            },
          ),
        );
        await tester.pumpAndSettle();

        // Unsupported format
        await tester.tap(
          find.byKey(const Key('organizer_avatar_gallery_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_avatar_permission_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('JPG, PNG o WebP'), findsOneWidget);
        expect(find.text('Torneos Sabana'), findsOneWidget);

        // Oversized (> 5 MB)
        await tester.tap(
          find.byKey(const Key('organizer_avatar_gallery_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_avatar_permission_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('5 MB'), findsOneWidget);
        expect(find.text('Laura'), findsOneWidget);
      },
    );

    testWidgets(
      'shows permission banner on camera/gallery denial while preserving entered form fields',
      (tester) async {
        final controller = buildController(buildCompleteOrganizer());
        await tester.pumpWidget(
          wrapScreen(
            controller: controller,
            avatarPickerOverride: (source) async {
              if (source == ImageSource.camera) {
                throw PlatformException(code: 'camera_access_denied');
              }
              throw PlatformException(code: 'photo_access_denied');
            },
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('organizer_avatar_camera_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('organizer_avatar_permission_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Permiso de cámara denegado'), findsOneWidget);
        expect(find.text('Laura'), findsOneWidget);
        expect(find.text('Torneos Sabana'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('organizer_avatar_gallery_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Permiso de galería denegado'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'falls back to local avatar path when uploadPlayerAvatar throws OfflineAuthOperationFailure',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('org_avatar_off_');
        addTearDown(() => tempDir.deleteSync(recursive: true));
        final camFile = File('${tempDir.path}/offline_avatar.jpg')
          ..writeAsBytesSync(oneByOnePng);
        final organizer = buildCompleteOrganizer();

        when(
          () => storageRepository.uploadPlayerIdDocuments(
            userId: 'org-avatar-1',
            frontLocalPath: null,
            backLocalPath: null,
            existingFrontUrl: 'org-avatar-1/front.png',
            existingBackUrl: 'org-avatar-1/back.png',
          ),
        ).thenAnswer(
          (_) async => (
            frontUrl: 'org-avatar-1/front.png',
            backUrl: 'org-avatar-1/back.png',
          ),
        );
        when(
          () => storageRepository.uploadPlayerAvatar(
            userId: 'org-avatar-1',
            localPath: camFile.path,
            existingPhotoUrl: null,
          ),
        ).thenThrow(const OfflineAuthOperationFailure());
        when(
          () => authRepository.updateRoleProfile(
            userId: any(named: 'userId'),
            role: any(named: 'role'),
            fullName: any(named: 'fullName'),
            phone: any(named: 'phone'),
            documentId: any(named: 'documentId'),
            roleProfile: any(named: 'roleProfile'),
          ),
        ).thenAnswer(
          (inv) async => organizer.copyWith(
            roleProfile: inv.namedArguments[#roleProfile] as RoleProfileData,
          ),
        );

        final controller = buildController(organizer);
        await tester.pumpWidget(
          wrapScreen(
            controller: controller,
            avatarPickerOverride: (_) async => camFile.path,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('organizer_avatar_camera_button')),
        );
        await tester.pumpAndSettle();

        final saveBtn = find.byKey(const Key('organizer_save_profile_button'));
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        final captured =
            verify(
              () => authRepository.updateRoleProfile(
                userId: any(named: 'userId'),
                role: UserRole.organizer,
                fullName: any(named: 'fullName'),
                phone: any(named: 'phone'),
                documentId: any(named: 'documentId'),
                roleProfile: captureAny(named: 'roleProfile'),
              ),
            ).captured.single as RoleProfileData;

        expect(captured.photoUrl, camFile.path);
      },
    );
  });
}
