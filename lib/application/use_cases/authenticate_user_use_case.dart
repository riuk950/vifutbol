import '../../domain/entities/auth_session.dart';
import '../../domain/failures/app_failure.dart';
import '../../domain/repositories/auth_repository.dart';

/// Use case encapsulating authentication validation and execution rules.
class AuthenticateUserUseCase {
  const AuthenticateUserUseCase(this._authRepository);

  final AuthRepository _authRepository;

  static final RegExp _emailRegExp = RegExp(
    r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
  );
  static final RegExp _verificationCodeRegExp = RegExp(r'^\d{6}$');

  /// Validates format of email string.
  bool isValidEmail(String email) {
    return _emailRegExp.hasMatch(email.trim());
  }

  /// Validates 6-digit numeric email verification OTP code.
  static bool isValidVerificationCode(String code) {
    return _verificationCodeRegExp.hasMatch(code.trim());
  }

  /// Validates password meets security minimum length (8 characters).
  bool isValidPassword(String password) {
    return password.length >= 8;
  }

  /// Validates full name meets minimum length (2 characters).
  bool isValidFullName(String fullName) {
    return fullName.trim().length >= 2;
  }

  /// Authenticates using email and password after checking format constraints.
  Future<AuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    if (!isValidEmail(trimmedEmail)) {
      throw const InvalidCredentialsFailure(
        'El formato del correo electrónico no es válido.',
      );
    }
    if (!isValidPassword(password)) {
      throw const InvalidCredentialsFailure(
        'La contraseña debe tener al menos 8 caracteres.',
      );
    }

    return _authRepository.signInWithEmail(
      email: trimmedEmail,
      password: password,
    );
  }

  /// Registers a new user account after validating all registration fields.
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedEmail = email.trim().toLowerCase();

    if (!isValidFullName(trimmedName)) {
      throw const InvalidCredentialsFailure(
        'El nombre completo debe tener al menos 2 caracteres.',
      );
    }
    if (!isValidEmail(trimmedEmail)) {
      throw const InvalidCredentialsFailure(
        'El formato del correo electrónico no es válido.',
      );
    }
    if (!isValidPassword(password)) {
      throw const InvalidCredentialsFailure(
        'La contraseña debe tener al menos 8 caracteres.',
      );
    }

    return _authRepository.registerAccount(
      fullName: trimmedName,
      email: trimmedEmail,
      password: password,
    );
  }

  /// Initiates guest fan access, operating offline without credentials.
  Future<AuthSession> continueAsGuestFan() async {
    return _authRepository.continueAsGuestFan();
  }

  /// Authenticates via federated Google account selection (backed by Firebase Auth).
  /// Returns `null` if the user cancels the account chooser manually.
  Future<AuthSession?> signInWithGoogle() async {
    return _authRepository.signInWithGoogle();
  }

  /// Re-dispatches the email verification message for a pending account.
  Future<void> resendVerificationEmail({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!isValidEmail(normalizedEmail)) {
      throw const InvalidCredentialsFailure(
        'El formato del correo electrónico no es válido.',
      );
    }
    return _authRepository.resendVerificationEmail(email: normalizedEmail);
  }

  /// Verifies a pending account using the 6-digit numeric OTP code sent by email.
  Future<AuthSession> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final cleanCode = code.trim();
    if (!isValidEmail(normalizedEmail)) {
      throw const InvalidCredentialsFailure(
        'El formato del correo electrónico no es válido.',
      );
    }
    if (!isValidVerificationCode(cleanCode)) {
      throw const InvalidCredentialsFailure(
        'Ingresa el código numérico de 6 dígitos enviado a tu correo.',
      );
    }
    return _authRepository.verifyEmailOtp(
      email: normalizedEmail,
      code: cleanCode,
    );
  }
}
