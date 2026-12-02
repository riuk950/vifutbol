import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../domain/entities/app_environment.dart';
import '../../domain/failures/app_failure.dart';

/// Verified federated OIDC credentials obtained from Google Sign-In + Firebase Auth.
/// Tokens are always redacted in [toString] to prevent log leakage.
class GoogleFederatedCredentials {
  const GoogleFederatedCredentials({
    required this.idToken,
    required this.email,
    this.accessToken,
    this.displayName,
    this.photoUrl,
  });

  final String idToken;
  final String? accessToken;
  final String email;
  final String? displayName;
  final String? photoUrl;

  @override
  String toString() {
    return 'GoogleFederatedCredentials('
        'email: $email, '
        'displayName: $displayName, '
        'hasPhotoUrl: ${photoUrl != null && photoUrl!.isNotEmpty}, '
        'idToken: [REDACTED], '
        'accessToken: ${accessToken != null && accessToken!.isNotEmpty ? "[REDACTED]" : "[EMPTY]"}'
        ')';
  }
}

/// Port encapsulating native Google Sign-In + FirebaseAuth interactions so domain,
/// application, and repository tests stay 100% isolated from native platform plugins.
abstract class GoogleFirebaseAuthDataSource {
  /// Prompts the user to pick a Google account, links credentials into FirebaseAuth
  /// when Firebase is initialized, and returns the Google OIDC tokens, or `null`
  /// if the user manually dismisses/cancels the picker.
  Future<GoogleFederatedCredentials?> authenticate();

  /// Revokes/clears active FirebaseAuth and GoogleSignIn sessions so subsequent
  /// sign-in attempts re-open the account chooser cleanly.
  Future<void> signOut();
}

/// Default mobile adapter wrapping `google_sign_in` (`^6.x`) and `firebase_auth`.
class DefaultGoogleFirebaseAuthDataSource
    implements GoogleFirebaseAuthDataSource {
  DefaultGoogleFirebaseAuthDataSource({
    this.googleAuthConfig = const GoogleAuthConfig.empty(),
    GoogleSignIn? googleSignIn,
    firebase_auth.FirebaseAuth? firebaseAuth,
  }) : _injectedGoogleSignIn = googleSignIn,
       _injectedFirebaseAuth = firebaseAuth;

  final GoogleAuthConfig googleAuthConfig;
  final GoogleSignIn? _injectedGoogleSignIn;
  final firebase_auth.FirebaseAuth? _injectedFirebaseAuth;
  GoogleSignIn? _cachedGoogleSignIn;

  GoogleSignIn get _googleSignIn {
    if (_injectedGoogleSignIn != null) return _injectedGoogleSignIn;
    return _cachedGoogleSignIn ??= GoogleSignIn(
      scopes: const ['email', 'profile'],
      serverClientId: googleAuthConfig.hasWebClientId
          ? googleAuthConfig.webClientId.trim()
          : null,
      clientId:
          (Platform.isIOS || Platform.isMacOS) &&
              googleAuthConfig.hasIosClientId
          ? googleAuthConfig.iosClientId.trim()
          : null,
    );
  }

  firebase_auth.FirebaseAuth? get _firebaseAuthOrNull {
    if (_injectedFirebaseAuth != null) return _injectedFirebaseAuth;
    try {
      if (Firebase.apps.isNotEmpty) {
        return firebase_auth.FirebaseAuth.instance;
      }
    } catch (_) {
      // Safe fallback when Firebase native configuration is absent.
    }
    return null;
  }

  @override
  Future<GoogleFederatedCredentials?> authenticate() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        // User manually dismissed the Google account chooser.
        return null;
      }

      final googleAuth = await account.authentication;
      final idToken = googleAuth.idToken?.trim();
      if (idToken == null || idToken.isEmpty) {
        throw const InvalidCredentialsFailure(
          'No se pudo obtener el token de verificación de Google. Verifica la configuración e inténtalo de nuevo.',
        );
      }

      final firebaseAuth = _firebaseAuthOrNull;
      if (firebaseAuth != null) {
        final credential = firebase_auth.GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: idToken,
        );
        await firebaseAuth.signInWithCredential(credential);
      }

      final displayName = account.displayName?.trim();
      final photoUrl = account.photoUrl?.trim();

      return GoogleFederatedCredentials(
        idToken: idToken,
        accessToken: googleAuth.accessToken,
        email: account.email.trim().toLowerCase(),
        displayName: displayName == null || displayName.isEmpty
            ? null
            : displayName,
        photoUrl: photoUrl == null || photoUrl.isEmpty ? null : photoUrl,
      );
    } on AppFailure {
      rethrow;
    } on PlatformException catch (error) {
      final code = error.code.toLowerCase();
      final msg = (error.message ?? '').toLowerCase();
      if (code.contains('cancel') ||
          code == 'sign_in_canceled' ||
          msg.contains('canceled') ||
          msg.contains('cancelled')) {
        return null;
      }
      if (code == 'network_error' || msg.contains('network')) {
        throw const OfflineAuthOperationFailure(
          'No hay conexión a internet para iniciar sesión con Google.',
        );
      }
      throw const InvalidCredentialsFailure(
        'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
      );
    } on firebase_auth.FirebaseAuthException catch (error) {
      final code = error.code.toLowerCase();
      if (code == 'network-request-failed') {
        throw const OfflineAuthOperationFailure(
          'No hay conexión a internet para iniciar sesión con Google.',
        );
      }
      throw const InvalidCredentialsFailure(
        'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
      );
    } catch (_) {
      throw const InvalidCredentialsFailure(
        'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuthOrNull?.signOut();
    } catch (_) {
      // Best-effort Firebase sign-out; continue clearing GoogleSignIn session.
    }
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignore plugin unavailability when offline or in non-Google sessions.
    }
  }
}
