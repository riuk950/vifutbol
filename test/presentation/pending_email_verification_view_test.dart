import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/auth/widgets/pending_email_verification_view.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_theme.dart';

void main() {
  Widget buildSubject({
    String email = 'jugador.prueba@vifutbol.com',
    int remainingSeconds = 42,
    bool canResend = false,
    bool isResending = false,
    bool isVerifying = false,
    bool resendSuccessNotice = false,
    AppFailure? lastFailure,
    Future<void> Function(String code)? onVerifyCode,
    Future<void> Function()? onResendEmail,
    VoidCallback? onBackToAuth,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: KickPulseTheme.darkTheme,
      locale: const Locale('es'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: PendingEmailVerificationView(
                email: email,
                remainingSeconds: remainingSeconds,
                canResend: canResend,
                isResending: isResending,
                isVerifying: isVerifying,
                resendSuccessNotice: resendSuccessNotice,
                lastFailure: lastFailure,
                onVerifyCode: onVerifyCode ?? (_) async {},
                onResendEmail: onResendEmail ?? () async {},
                onBackToAuth: onBackToAuth ?? () {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('PendingEmailVerificationView Widget Tests (HU 31.2)', () {
    testWidgets(
      'renders Spanish instructions, email text, 6-digit validation, and >= 44dp touch targets',
      (tester) async {
        String? submittedCode;
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          buildSubject(
            onVerifyCode: (code) async {
              submittedCode = code;
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Revisa tu correo'), findsOneWidget);
        expect(
          find.byKey(const Key('pending_verification_email_text')),
          findsOneWidget,
        );
        expect(find.text('jugador.prueba@vifutbol.com'), findsOneWidget);
        expect(find.text('Reenviar en 42 s'), findsOneWidget);

        for (final keyName in const [
          'pending_verification_verify_button',
          'pending_verification_resend_button',
          'pending_verification_back_button',
        ]) {
          final rect = tester.getRect(find.byKey(Key(keyName)));
          expect(rect.height, greaterThanOrEqualTo(44.0));
          expect(rect.width, greaterThanOrEqualTo(44.0));
        }

        // Submitting fewer than 6 digits triggers Spanish validation error.
        await tester.enterText(
          find.byKey(const Key('pending_verification_code_input')),
          '123',
        );
        await tester.tap(
          find.byKey(const Key('pending_verification_verify_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Ingresa el código numérico de 6 dígitos enviado a tu correo.',
          ),
          findsOneWidget,
        );
        expect(submittedCode, isNull);

        // Submitting valid 6-digit code invokes callback.
        await tester.enterText(
          find.byKey(const Key('pending_verification_code_input')),
          '654321',
        );
        await tester.tap(
          find.byKey(const Key('pending_verification_verify_button')),
        );
        await tester.pumpAndSettle();

        expect(submittedCode, '654321');
      },
    );

    testWidgets(
      'resend button respects cooldown vs enabled state and back button exits view',
      (tester) async {
        var resendCalls = 0;
        var backCalls = 0;
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Cooldown active -> tapping does not invoke onResendEmail.
        await tester.pumpWidget(
          buildSubject(
            remainingSeconds: 15,
            canResend: false,
            onResendEmail: () async {
              resendCalls++;
            },
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('pending_verification_resend_button')),
        );
        await tester.pumpAndSettle();
        expect(resendCalls, 0);

        // Cooldown expired -> button enabled and invokes onResendEmail.
        await tester.pumpWidget(
          buildSubject(
            remainingSeconds: 0,
            canResend: true,
            resendSuccessNotice: true,
            onResendEmail: () async {
              resendCalls++;
            },
            onBackToAuth: () {
              backCalls++;
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Reenviar correo de verificación'), findsOneWidget);
        expect(
          find.text(
            'Te enviamos un nuevo correo de verificación. Revisa tu bandeja de entrada.',
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('pending_verification_resend_button')),
        );
        await tester.pumpAndSettle();
        expect(resendCalls, 1);

        await tester.tap(
          find.byKey(const Key('pending_verification_back_button')),
        );
        await tester.pumpAndSettle();
        expect(backCalls, 1);
      },
    );

    testWidgets(
      'renders with zero RenderFlex overflows on compact 320x640 viewport at 1.3x text scale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          buildSubject(
            email: 'nombre.super.largo.jugador@organizacion-vifutbol.com',
            remainingSeconds: 0,
            canResend: true,
            resendSuccessNotice: true,
            lastFailure: const InvalidCredentialsFailure(
              'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.',
            ),
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const Key('pending_email_verification_view')),
          findsOneWidget,
        );
      },
    );
  });
}
