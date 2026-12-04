import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/auth_flow_state.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/role_profile_data.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/failures/app_failure.dart';
import '../../domain/repositories/auth_repository.dart';
import '../use_cases/authenticate_user_use_case.dart';
import '../use_cases/delete_account_use_case.dart';

/// StateNotifier orchestrating authentication flows, role onboarding,
/// brute-force lockout timers, and form draft preservation.
class AuthController extends StateNotifier<AuthFlowState> {
  AuthController({
    required this.authRepository,
    required this.authenticateUserUseCase,
    DeleteAccountUseCase? deleteAccountUseCase,
    this._onClearPushToken,
  }) : deleteAccountUseCase =
           deleteAccountUseCase ?? DeleteAccountUseCase(authRepository),
       super(const AuthFlowState()) {
    _subscribeToSessionChanges();
    initialize();
  }

  static const Duration resendCooldownDuration = Duration(seconds: 60);

  final AuthRepository authRepository;
  final AuthenticateUserUseCase authenticateUserUseCase;
  final DeleteAccountUseCase deleteAccountUseCase;
  final Future<void> Function()? _onClearPushToken;
  Timer? _lockoutTicker;
  Timer? _resendCooldownTicker;
  StreamSubscription<AuthSession?>? _sessionStateSubscription;

  void _subscribeToSessionChanges() {
    try {
      final dynamic stream = authRepository.onSessionStateChanged;
      if (stream is Stream<AuthSession?>) {
        _sessionStateSubscription = stream.listen(_handleRemoteSessionChange);
      }
    } catch (_) {
      // Allows isolated tests with unstubbed AuthRepository mocks to run safely.
    }
  }

  void _handleRemoteSessionChange(AuthSession? updatedSession) {
    if (!mounted) return;
    if (updatedSession == null) {
      _lockoutTicker?.cancel();
      _stopResendCooldownTicker();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        session: () => null,
        isSubmitting: false,
      );
      return;
    }

    final currentSession = state.session;
    if (!state.isPendingEmailVerification &&
        currentSession != null &&
        currentSession.sessionId == updatedSession.sessionId &&
        currentSession.user == updatedSession.user) {
      return;
    }

    _stopResendCooldownTicker();
    state = state.copyWith(
      status: updatedSession.user.onboardingCompleted
          ? AuthStatus.authenticated
          : AuthStatus.needsOnboarding,
      session: () => updatedSession,
      isSubmitting: false,
      clearPendingVerificationEmail: true,
      pendingVerificationFromLogin: false,
      clearResendCooldownUntil: true,
      isResendingVerification: false,
      isVerifyingCode: false,
      resendSuccessNotice: false,
      lastFailure: () => null,
    );
  }

  @override
  void dispose() {
    _lockoutTicker?.cancel();
    _stopResendCooldownTicker();
    unawaited(_sessionStateSubscription?.cancel());
    super.dispose();
  }

  /// Restores any persisted session upon app initialization.
  Future<void> initialize() async {
    try {
      final session = await authRepository.restoreSession();
      if (session == null) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          session: () => null,
          isSubmitting: false,
        );
        return;
      }

      if (!session.user.onboardingCompleted) {
        state = state.copyWith(
          status: AuthStatus.needsOnboarding,
          session: () => session,
          isSubmitting: false,
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          session: () => session,
          isSubmitting: false,
        );
      }
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        session: () => null,
        isSubmitting: false,
      );
    }
  }

  /// Updates non-sensitive drafts during user typing or app backgrounding.
  void updateDrafts({String? email, String? fullName}) {
    state = state.copyWith(
      draftEmail: email ?? state.draftEmail,
      draftFullName: fullName ?? state.draftFullName,
    );
  }

  /// Attempts to sign in with email and password.
  /// Enforces single-flight lock, credential validation, and 60s brute-force lockout.
  Future<bool> signIn({required String email, required String password}) async {
    if (state.isSubmitting) return false;

    if (state.isLockedOut) {
      state = state.copyWith(
        lastFailure: () => AuthRateLimitFailure(
          retryAfterSeconds: state.remainingLockoutSeconds,
          message:
              'Acceso temporalmente bloqueado. Intenta nuevamente en ${state.remainingLockoutSeconds} segundos.',
        ),
      );
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      draftEmail: email,
      lastFailure: () => null,
    );

    try {
      final session = await authenticateUserUseCase.signIn(
        email: email,
        password: password,
      );

      _lockoutTicker?.cancel();
      _stopResendCooldownTicker();
      state = state.copyWith(
        status: session.user.onboardingCompleted
            ? AuthStatus.authenticated
            : AuthStatus.needsOnboarding,
        session: () => session,
        isSubmitting: false,
        failedAttempts: 0,
        lockedUntil: () => null,
        draftEmail: '',
        lastFailure: () => null,
        clearPendingVerificationEmail: true,
        pendingVerificationFromLogin: false,
        clearResendCooldownUntil: true,
        isResendingVerification: false,
        isVerifyingCode: false,
        resendSuccessNotice: false,
      );
      return true;
    } on EmailNotConfirmedFailure catch (e) {
      // Unverified email login is NOT a wrong password attempt; preserve draftEmail
      // and do not advance the brute-force lockout counter.
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isSubmitting: false,
        draftEmail: email.trim().toLowerCase(),
        lastFailure: () => e,
      );
      return false;
    } on InvalidCredentialsFailure catch (e) {
      final newFailures = state.failedAttempts + 1;
      DateTime? lockoutTime;

      if (newFailures >= 5) {
        lockoutTime = clock.now().add(const Duration(seconds: 60));
        _startLockoutTicker();
      }

      state = state.copyWith(
        isSubmitting: false,
        failedAttempts: newFailures,
        lockedUntil: () => lockoutTime,
        lastFailure: () => lockoutTime != null
            ? const AuthRateLimitFailure(
                retryAfterSeconds: 60,
                message:
                    'Has alcanzado 5 intentos fallidos consecutivos. Acceso bloqueado por 60 segundos.',
              )
            : e,
      );
      return false;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'Error inesperado al iniciar sesión. Intenta de nuevo.',
        ),
      );
      return false;
    }
  }

  /// Registers a new user account.
  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (state.isSubmitting) return false;

    state = state.copyWith(
      isSubmitting: true,
      draftFullName: fullName,
      draftEmail: email,
      lastFailure: () => null,
    );

    try {
      final session = await authenticateUserUseCase.register(
        fullName: fullName,
        email: email,
        password: password,
      );

      _stopResendCooldownTicker();
      state = state.copyWith(
        status: AuthStatus.needsOnboarding,
        session: () => session,
        isSubmitting: false,
        failedAttempts: 0,
        lockedUntil: () => null,
        draftFullName: '',
        draftEmail: '',
        lastFailure: () => null,
        clearPendingVerificationEmail: true,
        pendingVerificationFromLogin: false,
        clearResendCooldownUntil: true,
        isResendingVerification: false,
        isVerifyingCode: false,
        resendSuccessNotice: false,
      );
      return true;
    } on EmailVerificationRequiredFailure {
      final normalizedEmail = email.trim().toLowerCase();
      final cooldownUntil = clock.now().add(resendCooldownDuration);
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isSubmitting: false,
        draftEmail: normalizedEmail,
        lastFailure: () => null,
        pendingVerificationEmail: normalizedEmail,
        pendingVerificationFromLogin: false,
        resendCooldownUntil: cooldownUntil,
        isResendingVerification: false,
        isVerifyingCode: false,
        resendSuccessNotice: false,
      );
      _startResendCooldownTicker();
      return false;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'Error al registrar la cuenta. Intenta de nuevo.',
        ),
      );
      return false;
    }
  }

  /// Opens the dedicated pending-email-verification view, preserving cooldown if active.
  void openPendingEmailVerification({
    required String email,
    bool fromLogin = true,
  }) {
    final trimmed = email.trim().toLowerCase();
    final resolvedEmail = trimmed.isNotEmpty
        ? trimmed
        : state.draftEmail.trim().toLowerCase();
    if (resolvedEmail.isEmpty) return;

    state = state.copyWith(
      pendingVerificationEmail: resolvedEmail,
      pendingVerificationFromLogin: fromLogin,
      draftEmail: resolvedEmail,
      lastFailure: () => null,
      resendSuccessNotice: false,
    );
    if (state.remainingResendCooldownSeconds > 0) {
      _startResendCooldownTicker();
    }
  }

  /// Exits the pending-email-verification view so the user can edit email or sign in.
  void clearPendingEmailVerification() {
    _stopResendCooldownTicker();
    state = state.copyWith(
      clearPendingVerificationEmail: true,
      pendingVerificationFromLogin: false,
      clearResendCooldownUntil: true,
      isResendingVerification: false,
      isVerifyingCode: false,
      resendSuccessNotice: false,
      lastFailure: () => null,
    );
  }

  /// Re-syncs the 60s wall-clock cooldown counter (e.g. on timer tick or app resume).
  void syncResendCooldown() {
    if (!mounted) return;
    if (state.resendCooldownUntil == null) {
      _stopResendCooldownTicker();
      return;
    }
    if (state.remainingResendCooldownSeconds <= 0) {
      _stopResendCooldownTicker();
      state = state.copyWith(clearResendCooldownUntil: true);
    } else {
      state = state.copyWith();
    }
  }

  /// Re-dispatches the verification email enforcing single-flight and 60s cooldown.
  Future<bool> resendVerificationEmail({required String email}) async {
    if (state.isResendingVerification || !state.canResendVerification) {
      return false;
    }

    state = state.copyWith(
      isResendingVerification: true,
      resendSuccessNotice: false,
      lastFailure: () => null,
    );

    try {
      await authenticateUserUseCase.resendVerificationEmail(email: email);
      final cooldownUntil = clock.now().add(resendCooldownDuration);
      if (!mounted) return false;
      state = state.copyWith(
        isResendingVerification: false,
        resendCooldownUntil: cooldownUntil,
        resendSuccessNotice: true,
        lastFailure: () => null,
      );
      _startResendCooldownTicker();
      return true;
    } on AppFailure catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isResendingVerification: false,
        resendSuccessNotice: false,
        lastFailure: () => e,
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      state = state.copyWith(
        isResendingVerification: false,
        resendSuccessNotice: false,
        lastFailure: () => const OfflineAuthOperationFailure(
          'No se pudo reenviar el correo de verificación. Intenta nuevamente.',
        ),
      );
      return false;
    }
  }

  /// Verifies the pending account using the 6-digit numeric code sent by email.
  Future<bool> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    if (state.isVerifyingCode) return false;

    state = state.copyWith(
      isVerifyingCode: true,
      lastFailure: () => null,
    );

    try {
      final session = await authenticateUserUseCase.verifyEmailCode(
        email: email,
        code: code,
      );
      _lockoutTicker?.cancel();
      _stopResendCooldownTicker();
      if (!mounted) return false;
      state = state.copyWith(
        status: session.user.onboardingCompleted
            ? AuthStatus.authenticated
            : AuthStatus.needsOnboarding,
        session: () => session,
        isSubmitting: false,
        failedAttempts: 0,
        lockedUntil: () => null,
        draftFullName: '',
        draftEmail: '',
        lastFailure: () => null,
        clearPendingVerificationEmail: true,
        pendingVerificationFromLogin: false,
        clearResendCooldownUntil: true,
        isResendingVerification: false,
        isVerifyingCode: false,
        resendSuccessNotice: false,
      );
      return true;
    } on AppFailure catch (e) {
      if (!mounted) return false;
      state = state.copyWith(
        isVerifyingCode: false,
        lastFailure: () => e,
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      state = state.copyWith(
        isVerifyingCode: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'No se pudo verificar el código. Inténtalo de nuevo.',
        ),
      );
      return false;
    }
  }

  /// Attempts federated Google sign-in with single-flight protection.
  /// Not blocked by password lockout; returns `false` on cancel or error.
  Future<bool> signInWithGoogle() async {
    if (state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, lastFailure: () => null);

    try {
      final session = await authenticateUserUseCase.signInWithGoogle();
      if (!mounted) return false;

      if (session == null) {
        // User manually dismissed the Google account chooser.
        state = state.copyWith(isSubmitting: false, lastFailure: () => null);
        return false;
      }

      _lockoutTicker?.cancel();
      _stopResendCooldownTicker();
      state = state.copyWith(
        status: session.user.onboardingCompleted
            ? AuthStatus.authenticated
            : AuthStatus.needsOnboarding,
        session: () => session,
        isSubmitting: false,
        failedAttempts: 0,
        lockedUntil: () => null,
        draftFullName: '',
        draftEmail: '',
        lastFailure: () => null,
        clearPendingVerificationEmail: true,
        pendingVerificationFromLogin: false,
        clearResendCooldownUntil: true,
        isResendingVerification: false,
        isVerifyingCode: false,
        resendSuccessNotice: false,
      );
      return true;
    } on AppFailure catch (e) {
      if (!mounted) return false;
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      if (!mounted) return false;
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
        ),
      );
      return false;
    }
  }

  /// Authenticates immediately as an offline guest fan.
  Future<bool> continueAsGuestFan() async {
    if (state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, lastFailure: () => null);

    try {
      final session = await authenticateUserUseCase.continueAsGuestFan();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: () => session,
        isSubmitting: false,
        failedAttempts: 0,
        lockedUntil: () => null,
        draftFullName: '',
        draftEmail: '',
        lastFailure: () => null,
      );
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'No se pudo iniciar el modo aficionado invitado.',
        ),
      );
      return false;
    }
  }

  /// Completes the sports role onboarding process.
  Future<bool> completeRoleOnboarding({
    required UserRole selectedRole,
    String? authorizationCode,
  }) async {
    final currentSession = state.session;
    if (currentSession == null) return false;
    if (state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, lastFailure: () => null);

    try {
      final updatedUser = await authRepository.completeRoleOnboarding(
        userId: currentSession.user.id,
        selectedRole: selectedRole,
        authorizationCode: authorizationCode,
      );

      final updatedSession = currentSession.copyWith(user: updatedUser);

      state = state.copyWith(
        status: AuthStatus.authenticated,
        session: () => updatedSession,
        isSubmitting: false,
        lastFailure: () => null,
      );
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const InvalidCredentialsFailure(
          'Error al completar el onboarding de rol.',
        ),
      );
      return false;
    }
  }

  /// Switches active role among authorized roles.
  Future<bool> switchActiveRole(UserRole targetRole) async {
    final currentSession = state.session;
    if (currentSession == null) return false;

    try {
      final updatedUser = await authRepository.switchActiveRole(
        userId: currentSession.user.id,
        targetRole: targetRole,
      );

      final updatedSession = currentSession.copyWith(user: updatedUser);
      state = state.copyWith(
        session: () => updatedSession,
        lastFailure: () => null,
      );
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        lastFailure: () =>
            const UnauthorizedRoleFailure('Error al cambiar de rol deportivo.'),
      );
      return false;
    }
  }

  /// Updates personal contact/document data and role-specific profile fields.
  Future<bool> updateRoleProfile({
    required UserRole role,
    String? fullName,
    String? phone,
    String? documentId,
    RoleProfileData? roleProfile,
  }) async {
    final currentSession = state.session;
    if (currentSession == null) return false;
    if (state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, lastFailure: () => null);

    try {
      final updatedUser = await authRepository.updateRoleProfile(
        userId: currentSession.user.id,
        role: role,
        fullName: fullName,
        phone: phone,
        documentId: documentId,
        roleProfile: roleProfile,
      );

      final updatedSession = currentSession.copyWith(user: updatedUser);
      state = state.copyWith(
        session: () => updatedSession,
        isSubmitting: false,
        lastFailure: () => null,
      );
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const OfflineAuthOperationFailure(
          'No se pudo guardar tu perfil. Intenta nuevamente.',
        ),
      );
      return false;
    }
  }

  /// Permanently deletes the authenticated user account in cascade across
  /// cloud and local storage, enforcing single-flight execution.
  Future<bool> deleteAccount() async {
    final currentSession = state.session;
    if (currentSession == null || currentSession.user.isGuestFan) {
      return false;
    }
    if (state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, lastFailure: () => null);

    try {
      if (_onClearPushToken != null) {
        try {
          await _onClearPushToken();
        } catch (_) {}
      }
      await deleteAccountUseCase(user: currentSession.user);
      _lockoutTicker?.cancel();
      _stopResendCooldownTicker();
      state = const AuthFlowState(
        status: AuthStatus.unauthenticated,
        session: null,
        isSubmitting: false,
        lastFailure: null,
      );
      return true;
    } on AppFailure catch (e) {
      state = state.copyWith(isSubmitting: false, lastFailure: () => e);
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        lastFailure: () => const OfflineAuthOperationFailure(
          'No se pudo eliminar tu cuenta en este momento. Tus datos locales se mantuvieron intactos; intenta nuevamente más tarde.',
        ),
      );
      return false;
    }
  }

  /// Logs out the user and clears stored session.
  Future<void> signOut() async {
    _lockoutTicker?.cancel();
    _stopResendCooldownTicker();
    if (_onClearPushToken != null) {
      try {
        await _onClearPushToken();
      } catch (_) {}
    }
    try {
      await authRepository.signOut();
    } catch (_) {}

    state = const AuthFlowState(status: AuthStatus.unauthenticated);
  }

  void _startLockoutTicker() {
    _lockoutTicker?.cancel();
    _lockoutTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!state.isLockedOut) {
        timer.cancel();
        state = state.copyWith(
          lockedUntil: () => null,
          failedAttempts: 0,
          lastFailure: () => null,
        );
      } else {
        // Trigger state refresh for countdown rendering
        state = state.copyWith();
      }
    });
  }

  void _startResendCooldownTicker() {
    _resendCooldownTicker?.cancel();
    _resendCooldownTicker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => syncResendCooldown(),
    );
  }

  void _stopResendCooldownTicker() {
    _resendCooldownTicker?.cancel();
    _resendCooldownTicker = null;
  }
}
