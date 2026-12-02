import 'package:clock/clock.dart';

import '../failures/app_failure.dart';
import 'auth_session.dart';

/// Represents the high-level authentication lifecycle status.
enum AuthStatus {
  /// Session is being hydrated from local storage.
  initializing,

  /// No authenticated session active; user must log in or continue as guest.
  unauthenticated,

  /// Account exists but has not completed required role onboarding.
  needsOnboarding,

  /// Fully authenticated session with completed role onboarding.
  authenticated,
}

/// Immutable state modeling the complete authentication flow.
class AuthFlowState {
  const AuthFlowState({
    this.status = AuthStatus.initializing,
    this.session,
    this.isSubmitting = false,
    this.failedAttempts = 0,
    this.lockedUntil,
    this.draftEmail = '',
    this.draftFullName = '',
    this.lastFailure,
    this.pendingVerificationEmail,
    this.pendingVerificationFromLogin = false,
    this.resendCooldownUntil,
    this.isResendingVerification = false,
    this.isVerifyingCode = false,
    this.resendSuccessNotice = false,
  });

  /// Current authentication stage.
  final AuthStatus status;

  /// Active authentication session, if any.
  final AuthSession? session;

  /// Single-flight in-progress operation flag to prevent double-tap submissions.
  final bool isSubmitting;

  /// Counter of consecutive failed login attempts.
  final int failedAttempts;

  /// Timestamp until which login attempts are locked out (60-second brute-force guard).
  final DateTime? lockedUntil;

  /// Preserved draft email to retain user input across app backgrounding.
  final String draftEmail;

  /// Preserved draft full name to retain registration input across app backgrounding.
  final String draftFullName;

  /// Last failure encountered during an auth operation, if any.
  final AppFailure? lastFailure;

  /// Target email awaiting verification (from signup or unverified login CTA).
  final String? pendingVerificationEmail;

  /// Indicates whether pending verification was opened from an unverified login attempt.
  final bool pendingVerificationFromLogin;

  /// Wall-clock timestamp until which resending verification email is cooled down.
  final DateTime? resendCooldownUntil;

  /// Single-flight flag while re-sending the verification email.
  final bool isResendingVerification;

  /// Single-flight flag while verifying the 6-digit OTP code.
  final bool isVerifyingCode;

  /// Indicates whether a verification email resend succeeded in the current view.
  final bool resendSuccessNotice;

  /// Convenience getter checking if login attempts are currently locked out.
  bool get isLockedOut {
    final lock = lockedUntil;
    if (lock == null) return false;
    return clock.now().isBefore(lock);
  }

  /// Remaining seconds in brute-force lockout window.
  int get remainingLockoutSeconds {
    final lock = lockedUntil;
    if (lock == null) return 0;
    final diff = lock.difference(clock.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  /// True when the flow is awaiting email verification for [pendingVerificationEmail].
  bool get isPendingEmailVerification =>
      pendingVerificationEmail != null &&
      pendingVerificationEmail!.trim().isNotEmpty;

  /// Remaining seconds in the wall-clock 60-second resend cooldown.
  int get remainingResendCooldownSeconds {
    final until = resendCooldownUntil;
    if (until == null) return 0;
    final remainingMs = until.difference(clock.now()).inMilliseconds;
    if (remainingMs <= 0) return 0;
    return (remainingMs / 1000).ceil();
  }

  /// True when resending a verification email is permitted.
  bool get canResendVerification =>
      !isResendingVerification && remainingResendCooldownSeconds == 0;

  /// Returns true if a valid authenticated user or guest session is present.
  bool get isAuthenticated =>
      status == AuthStatus.authenticated && session != null;

  /// Returns true if currently operating as a guest fan.
  bool get isGuestFan => session?.isGuestFan ?? false;

  AuthFlowState copyWith({
    AuthStatus? status,
    AuthSession? Function()? session,
    bool? isSubmitting,
    int? failedAttempts,
    DateTime? Function()? lockedUntil,
    String? draftEmail,
    String? draftFullName,
    AppFailure? Function()? lastFailure,
    String? pendingVerificationEmail,
    bool clearPendingVerificationEmail = false,
    bool? pendingVerificationFromLogin,
    DateTime? resendCooldownUntil,
    bool clearResendCooldownUntil = false,
    bool? isResendingVerification,
    bool? isVerifyingCode,
    bool? resendSuccessNotice,
  }) {
    return AuthFlowState(
      status: status ?? this.status,
      session: session != null ? session() : this.session,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockedUntil: lockedUntil != null ? lockedUntil() : this.lockedUntil,
      draftEmail: draftEmail ?? this.draftEmail,
      draftFullName: draftFullName ?? this.draftFullName,
      lastFailure: lastFailure != null ? lastFailure() : this.lastFailure,
      pendingVerificationEmail: clearPendingVerificationEmail
          ? null
          : (pendingVerificationEmail ?? this.pendingVerificationEmail),
      pendingVerificationFromLogin:
          pendingVerificationFromLogin ?? this.pendingVerificationFromLogin,
      resendCooldownUntil: clearResendCooldownUntil
          ? null
          : (resendCooldownUntil ?? this.resendCooldownUntil),
      isResendingVerification:
          isResendingVerification ?? this.isResendingVerification,
      isVerifyingCode: isVerifyingCode ?? this.isVerifyingCode,
      resendSuccessNotice: resendSuccessNotice ?? this.resendSuccessNotice,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthFlowState &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          session == other.session &&
          isSubmitting == other.isSubmitting &&
          failedAttempts == other.failedAttempts &&
          lockedUntil == other.lockedUntil &&
          draftEmail == other.draftEmail &&
          draftFullName == other.draftFullName &&
          lastFailure == other.lastFailure &&
          pendingVerificationEmail == other.pendingVerificationEmail &&
          pendingVerificationFromLogin == other.pendingVerificationFromLogin &&
          resendCooldownUntil == other.resendCooldownUntil &&
          isResendingVerification == other.isResendingVerification &&
          isVerifyingCode == other.isVerifyingCode &&
          resendSuccessNotice == other.resendSuccessNotice;

  @override
  int get hashCode => Object.hash(
    status,
    session,
    isSubmitting,
    failedAttempts,
    lockedUntil,
    draftEmail,
    draftFullName,
    lastFailure,
    pendingVerificationEmail,
    pendingVerificationFromLogin,
    resendCooldownUntil,
    isResendingVerification,
    isVerifyingCode,
    resendSuccessNotice,
  );
}
