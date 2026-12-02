import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import 'package:supabase_flutter/supabase_flutter.dart' as gotrue show User;

import '../../domain/entities/app_environment.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/entities/role_profile_data.dart';
import '../../domain/entities/user_account.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/failures/app_failure.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/connectivity_repository.dart';
import '../../domain/repositories/local_storage_repository.dart';
import 'google_firebase_auth_data_source.dart';
import 'local_auth_repository.dart';

/// Abstraction over PostgREST queries targeting `vifutboldev.user_accounts`
/// to keep [SupabaseAuthRepository] cleanly testable without mocking builders.
abstract class SupabaseUserProfileDataSource {
  /// Fetches a `user_accounts` row matching [authUserId], or `null` if absent.
  Future<Map<String, dynamic>?> fetchByAuthUserId(String authUserId);

  /// Idempotently upserts a profile row keyed on `auth_user_id` and returns it.
  Future<Map<String, dynamic>> upsertProfile(Map<String, dynamic> payload);

  /// Updates the role selection and onboarding status for [authUserId].
  Future<Map<String, dynamic>> updateRoleState({
    required String authUserId,
    required String activeRole,
    required List<String> authorizedRoles,
    required bool onboardingCompleted,
  });

  /// Atomically persists active/authorized roles, personal contact/document
  /// fields, and role-specific profile or player/referee document linking.
  Future<Map<String, dynamic>> completeRoleProfile({
    required String activeRole,
    required List<String> authorizedRoles,
    required bool onboardingCompleted,
    String? fullName,
    String? phone,
    String? documentId,
    RoleProfileData? roleProfile,
  });

  /// Fetches hydrated role-specific satellite profile attributes for [userAccountId].
  Future<Map<String, dynamic>?> fetchRoleProfileDetails(String userAccountId);

  /// Executes the server-side cascade deletion RPC (`delete_my_account`)
  /// for the currently authenticated user.
  Future<void> deleteAccount();
}

class _PostgrestUserProfileDataSource implements SupabaseUserProfileDataSource {
  _PostgrestUserProfileDataSource({
    required this.client,
    required this.schema,
    this.avatarsBucket = 'player-avatars',
    this.documentsBucket = 'player-documents',
  });

  final SupabaseClient client;
  final String schema;
  final String avatarsBucket;
  final String documentsBucket;

  @override
  Future<Map<String, dynamic>?> fetchByAuthUserId(String authUserId) {
    return client
        .schema(schema)
        .from('user_accounts')
        .select()
        .eq('auth_user_id', authUserId)
        .maybeSingle();
  }

  @override
  Future<Map<String, dynamic>> upsertProfile(Map<String, dynamic> payload) {
    return client
        .schema(schema)
        .from('user_accounts')
        .upsert(payload, onConflict: 'auth_user_id')
        .select()
        .single();
  }

  @override
  Future<Map<String, dynamic>> updateRoleState({
    required String authUserId,
    required String activeRole,
    required List<String> authorizedRoles,
    required bool onboardingCompleted,
  }) {
    return client
        .schema(schema)
        .from('user_accounts')
        .update({
          'active_role': activeRole,
          'authorized_roles': authorizedRoles,
          'onboarding_completed': onboardingCompleted,
        })
        .eq('auth_user_id', authUserId)
        .select()
        .single();
  }

  @override
  Future<Map<String, dynamic>> completeRoleProfile({
    required String activeRole,
    required List<String> authorizedRoles,
    required bool onboardingCompleted,
    String? fullName,
    String? phone,
    String? documentId,
    RoleProfileData? roleProfile,
  }) async {
    final result = await client.schema(schema).rpc(
      'complete_role_profile',
      params: {
        'p_active_role': activeRole,
        'p_authorized_roles': authorizedRoles,
        'p_onboarding_completed': onboardingCompleted,
        'p_full_name': fullName,
        'p_phone': phone,
        'p_document_id': documentId,
        'p_club_name': roleProfile?.clubName,
        'p_license_level': roleProfile?.licenseLevel,
        'p_organization_name': roleProfile?.organizationName,
        'p_base_city': roleProfile?.baseCity,
        'p_city': roleProfile?.city,
        'p_preferences': roleProfile?.preferences,
        'p_certification_level': roleProfile?.certificationLevel,
        'p_first_name': roleProfile?.firstName,
        'p_second_name': roleProfile?.secondName,
        'p_first_surname': roleProfile?.firstSurname,
        'p_second_surname': roleProfile?.secondSurname,
        'p_sex': roleProfile?.sex,
        'p_birth_date': roleProfile?.birthDate != null
            ? '${roleProfile!.birthDate!.year.toString().padLeft(4, '0')}-${roleProfile.birthDate!.month.toString().padLeft(2, '0')}-${roleProfile.birthDate!.day.toString().padLeft(2, '0')}'
            : null,
        'p_blood_type': roleProfile?.bloodType,
        'p_department': roleProfile?.department,
        'p_municipality': roleProfile?.municipality,
        'p_primary_position': roleProfile?.primaryPosition?.name,
        'p_secondary_positions': roleProfile?.secondaryPositions,
        'p_document_front_url': roleProfile?.documentFrontUrl,
        'p_document_back_url': roleProfile?.documentBackUrl,
        'p_photo_url': roleProfile?.photoUrl,
        'p_certification_document_url': roleProfile?.certificationDocumentUrl,
      },
    );
    if (result is Map<String, dynamic>) {
      return result;
    }
    return Map<String, dynamic>.from(result as Map);
  }

  @override
  Future<void> deleteAccount() async {
    final authUid = client.auth.currentUser?.id;
    if (authUid != null && authUid.isNotEmpty) {
      for (final bucket in <String>[avatarsBucket, documentsBucket]) {
        try {
          final files = await client.storage.from(bucket).list(path: authUid);
          final paths = files
              .map((file) => '$authUid/${file.name}')
              .where((path) => path.isNotEmpty)
              .toList();
          if (paths.isNotEmpty) {
            await client.storage.from(bucket).remove(paths);
          }
        } catch (_) {
          // Best-effort Storage API cleanup prior to account cascade RPC.
        }
      }
    }
    await client.schema(schema).rpc('delete_my_account');
  }

  @override
  Future<Map<String, dynamic>?> fetchRoleProfileDetails(
    String userAccountId,
  ) async {
    try {
      final results = await Future.wait<Map<String, dynamic>?>([
        client
            .schema(schema)
            .from('coach_profiles')
            .select(
              'club_name, license_level, first_name, second_name, first_surname, second_surname, sex, birth_date, blood_type, department, municipality, document_front_url, document_back_url',
            )
            .eq('user_account_id', userAccountId)
            .maybeSingle(),
        client
            .schema(schema)
            .from('organizer_profiles')
            .select(
              'organization_name, base_city, first_name, second_name, first_surname, second_surname, sex, birth_date, blood_type, department, municipality, document_front_url, document_back_url, photo_url',
            )
            .eq('user_account_id', userAccountId)
            .maybeSingle(),
        client
            .schema(schema)
            .from('fan_profiles')
            .select('city, preferences, photo_url')
            .eq('user_account_id', userAccountId)
            .maybeSingle(),
        client
            .schema(schema)
            .from('players')
            .select(
              'id, first_name, second_name, first_surname, second_surname, sex, birth_date, blood_type, department, municipality, position, secondary_positions, document_front_url, document_back_url, photo_url',
            )
            .eq('user_account_id', userAccountId)
            .limit(1)
            .maybeSingle(),
        client
            .schema(schema)
            .from('match_referees')
            .select(
              'id, certification_level, first_name, second_name, first_surname, second_surname, sex, birth_date, blood_type, department, municipality, document_front_url, document_back_url, certification_document_url, photo_url',
            )
            .eq('user_account_id', userAccountId)
            .limit(1)
            .maybeSingle(),
      ]);

      final coach = results[0];
      final organizer = results[1];
      final fan = results[2];
      final player = results[3];
      final referee = results[4];

      final merged = <String, dynamic>{
        ...?coach,
        ...?organizer,
        ...?fan,
        if (player != null) ...{
          'linked_player_id': player['id'],
          'first_name': player['first_name'],
          'second_name': player['second_name'],
          'first_surname': player['first_surname'],
          'second_surname': player['second_surname'],
          'sex': player['sex'],
          'birth_date': player['birth_date'],
          'blood_type': player['blood_type'],
          'department': player['department'],
          'municipality': player['municipality'],
          'primary_position': player['position'],
          'secondary_positions': player['secondary_positions'],
          'document_front_url': player['document_front_url'],
          'document_back_url': player['document_back_url'],
          'photo_url':
              player['photo_url'] ??
              organizer?['photo_url'] ??
              fan?['photo_url'],
        },
        if (referee != null) ...{
          'linked_referee_id': referee['id'],
          'certification_level': referee['certification_level'],
          'certification_document_url': referee['certification_document_url'],
          'first_name':
              player?['first_name'] ??
              referee['first_name'] ??
              coach?['first_name'],
          'second_name':
              player?['second_name'] ??
              referee['second_name'] ??
              coach?['second_name'],
          'first_surname':
              player?['first_surname'] ??
              referee['first_surname'] ??
              coach?['first_surname'],
          'second_surname':
              player?['second_surname'] ??
              referee['second_surname'] ??
              coach?['second_surname'],
          'sex': player?['sex'] ?? referee['sex'] ?? coach?['sex'],
          'birth_date':
              player?['birth_date'] ??
              referee['birth_date'] ??
              coach?['birth_date'],
          'blood_type':
              player?['blood_type'] ??
              referee['blood_type'] ??
              coach?['blood_type'],
          'department':
              player?['department'] ??
              referee['department'] ??
              coach?['department'],
          'municipality':
              player?['municipality'] ??
              referee['municipality'] ??
              coach?['municipality'],
          'document_front_url':
              player?['document_front_url'] ??
              referee['document_front_url'] ??
              coach?['document_front_url'],
          'document_back_url':
              player?['document_back_url'] ??
              referee['document_back_url'] ??
              coach?['document_back_url'],
          'photo_url':
              player?['photo_url'] ??
              referee['photo_url'] ??
              organizer?['photo_url'] ??
              fan?['photo_url'],
        },
      };
      return merged.isEmpty ? null : merged;
    } catch (_) {
      return null;
    }
  }
}

/// Remote [AuthRepository] adapter backed by Supabase Auth (GoTrue) and
/// the `user_accounts` table in the configured schema (`vifutboldev` in DEV).
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required this.client,
    required this.storage,
    required this.connectivity,
    required this.config,
    SupabaseUserProfileDataSource? profileDataSource,
    this.googleAuthDataSource,
    String? schema,
  }) : schema = schema ?? config.supabase.schema,
       _profileDataSource =
           profileDataSource ??
           _PostgrestUserProfileDataSource(
             client: client,
             schema: schema ?? config.supabase.schema,
             avatarsBucket: config.avatarsBucket,
             documentsBucket: config.documentsBucket,
           );

  final SupabaseClient client;
  final LocalStorageRepository storage;
  final ConnectivityRepository connectivity;
  final EnvironmentConfig config;
  final String schema;
  final SupabaseUserProfileDataSource _profileDataSource;
  final GoogleFirebaseAuthDataSource? googleAuthDataSource;

  static const String _sessionKey = 'auth_session';
  static const String authRedirectUrl = 'vifutbol://auth-callback';
  static const String officialAuthorizationCode =
      LocalAuthRepository.officialAuthorizationCode;

  /// Maps a database row from `user_accounts` into a domain [UserAccount].
  static UserAccount mapRowToUserAccount(Map<String, dynamic> row) {
    final activeRole = _parseUserRole(row['active_role'] as String?);
    final rawRoles = row['authorized_roles'];
    final authorizedRoles = <UserRole>{activeRole, UserRole.fan};
    if (rawRoles is Iterable) {
      for (final item in rawRoles) {
        if (item is String) {
          authorizedRoles.add(_parseUserRole(item));
        }
      }
    }

    final rawName = (row['full_name'] as String?)?.trim() ?? '';
    final email = (row['email'] as String? ?? '').trim().toLowerCase();
    final id = (row['id'] ?? row['auth_user_id'] ?? '').toString();
    final phone = (row['phone'] as String?)?.trim();
    final documentId = (row['document_id'] as String?)?.trim();
    final rawRoleProfile = row['role_profile'];
    final roleProfile = rawRoleProfile is Map<String, dynamic>
        ? RoleProfileData.fromJson(rawRoleProfile)
        : (rawRoleProfile is Map
              ? RoleProfileData.fromJson(
                  Map<String, dynamic>.from(rawRoleProfile),
                )
              : null);
    final topLevelPhotoUrl = (row['photo_url'] as String?)?.trim();
    final resolvedRoleProfile = (roleProfile?.photoUrl == null &&
            topLevelPhotoUrl != null &&
            topLevelPhotoUrl.isNotEmpty)
        ? (roleProfile?.copyWith(photoUrl: topLevelPhotoUrl) ??
            RoleProfileData(photoUrl: topLevelPhotoUrl))
        : roleProfile;

    return UserAccount(
      id: id,
      fullName: rawName.isEmpty ? 'Usuario KickPulse' : rawName,
      email: email,
      activeRole: activeRole,
      authorizedRoles: authorizedRoles,
      isGuestFan: row['is_guest_fan'] as bool? ?? false,
      onboardingCompleted: row['onboarding_completed'] as bool? ?? false,
      phone: phone?.isEmpty == true ? null : phone,
      documentId: documentId?.isEmpty == true ? null : documentId,
      roleProfile: resolvedRoleProfile,
    );
  }

  /// Builds an idempotent `user_accounts` insert/upsert payload from GoTrue [user].
  static Map<String, dynamic> buildInitialProfilePayload(
    gotrue.User user, {
    String? fallbackFullName,
    String? fallbackPhotoUrl,
  }) {
    final normalizedEmail = (user.email ?? '').trim().toLowerCase();
    final metadataName =
        (user.userMetadata?['full_name'] as String?)?.trim() ?? '';
    final preferredName = fallbackFullName?.trim() ?? '';
    final emailPrefix = normalizedEmail.contains('@')
        ? normalizedEmail.split('@').first
        : '';

    final resolvedName = metadataName.length >= 2
        ? metadataName
        : preferredName.length >= 2
        ? preferredName
        : emailPrefix.length >= 2
        ? emailPrefix
        : 'Usuario KickPulse';

    final metadataPhoto =
        (user.userMetadata?['avatar_url'] as String? ??
                user.userMetadata?['picture'] as String?)
            ?.trim() ??
        '';
    final preferredPhoto = fallbackPhotoUrl?.trim() ?? '';
    final resolvedPhotoUrl = preferredPhoto.isNotEmpty
        ? preferredPhoto
        : metadataPhoto;

    return {
      'id': user.id,
      'auth_user_id': user.id,
      'full_name': resolvedName,
      'email': normalizedEmail,
      'active_role': UserRole.fan.name,
      'authorized_roles': <String>[UserRole.fan.name],
      'is_guest_fan': false,
      'onboarding_completed': false,
      if (resolvedPhotoUrl.isNotEmpty) 'photo_url': resolvedPhotoUrl,
    };
  }

  static UserRole _parseUserRole(String? rawRole) {
    if (rawRole == null) return UserRole.fan;
    for (final role in UserRole.values) {
      if (role.name == rawRole) {
        return role;
      }
    }
    return UserRole.fan;
  }

  Future<void> _saveSessionToCache(AuthSession session) async {
    await storage.writeString(_sessionKey, jsonEncode(session.toJson()));
  }

  Future<AuthSession?> _readSessionFromCache() async {
    final raw = await storage.readString(_sessionKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AuthSession.fromJson(map);
    } catch (_) {
      await _clearSessionCache();
      return null;
    }
  }

  Future<void> _clearSessionCache() async {
    await storage.writeString(_sessionKey, '');
  }

  bool _isNetworkError(Object error) {
    return error is SocketException ||
        error is TimeoutException ||
        error is ClientException;
  }

  Future<void> _ensureConnectivity(String offlineMessage) async {
    final conn = await connectivity.checkConnectivity();
    if (conn.isDisconnected) {
      throw OfflineAuthOperationFailure(offlineMessage);
    }
  }

  AuthSession _buildAuthSession(Session session, UserAccount user) {
    return AuthSession(
      sessionId: 'supa-${session.user.id}',
      user: user,
      sessionToken: session.accessToken,
      authenticatedAt: DateTime.now().toUtc(),
    );
  }

  Future<UserAccount> _ensureProfileForUser(
    gotrue.User user, {
    String? fallbackFullName,
    String? fallbackPhotoUrl,
  }) async {
    final existing = await _profileDataSource.fetchByAuthUserId(user.id);
    if (existing != null) {
      final accountId = (existing['id'] ?? existing['auth_user_id'] ?? user.id)
          .toString();
      final roleProfile =
          await _profileDataSource.fetchRoleProfileDetails(accountId);
      final enriched = <String, dynamic>{
        ...existing,
        'role_profile': ?roleProfile,
      };
      return mapRowToUserAccount(enriched);
    }

    final payload = buildInitialProfilePayload(
      user,
      fallbackFullName: fallbackFullName,
      fallbackPhotoUrl: fallbackPhotoUrl,
    );
    final created = await _profileDataSource.upsertProfile(payload);
    return mapRowToUserAccount(created);
  }

  AppFailure _translateError(
    Object error, {
    String fallbackMessage = 'Ocurrió un error al comunicarse con el servidor.',
  }) {
    if (error is AppFailure) {
      return error;
    }
    if (_isNetworkError(error)) {
      return const OfflineAuthOperationFailure(
        'No fue posible conectar con el servidor. Verifica tu conexión a internet.',
      );
    }
    if (error is AuthException) {
      return _mapAuthException(error);
    }
    if (error is PostgrestException) {
      if (error.message.contains('DOCUMENT_ALREADY_LINKED')) {
        return const DocumentAlreadyLinkedFailure();
      }
      if (error.code == '42501' || error.code == 'PGRST301') {
        return const UnauthorizedRoleFailure(
          'No cuentas con permisos para completar esta operación.',
        );
      }
      return OfflineAuthOperationFailure(fallbackMessage);
    }
    return OfflineAuthOperationFailure(fallbackMessage);
  }

  AppFailure _mapAuthException(AuthException error) {
    final code = (error.code ?? '').toLowerCase();
    final msg = error.message.toLowerCase();

    if (code == 'invalid_credentials' ||
        msg.contains('invalid login credentials')) {
      return const InvalidCredentialsFailure(
        'Correo o contraseña incorrectos.',
      );
    }
    if (code == 'user_already_exists' ||
        msg.contains('already registered') ||
        msg.contains('user already exists')) {
      return const InvalidCredentialsFailure(
        'Este correo ya se encuentra registrado.',
      );
    }
    if (code == 'email_not_confirmed' || msg.contains('email not confirmed')) {
      return const EmailNotConfirmedFailure();
    }
    if (code == 'otp_expired' ||
        msg.contains('token has expired') ||
        msg.contains('invalid otp') ||
        (code.contains('otp') && msg.contains('invalid'))) {
      return const InvalidCredentialsFailure(
        'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.',
      );
    }
    if (code == 'over_request_rate_limit' ||
        code == 'over_email_send_rate_limit' ||
        error.statusCode == '429' ||
        msg.contains('rate limit')) {
      return const AuthRateLimitFailure(
        message:
            'Has solicitado demasiados correos. Espera unos minutos e inténtalo de nuevo.',
      );
    }
    return const InvalidCredentialsFailure(
      'No se pudo completar la autenticación. Verifica tus datos.',
    );
  }

  @override
  Stream<AuthSession?> get onSessionStateChanged {
    return client.auth.onAuthStateChange.asyncExpand((authState) async* {
      switch (authState.event) {
        case AuthChangeEvent.signedOut:
          await _clearSessionCache();
          yield null;
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.tokenRefreshed:
        case AuthChangeEvent.userUpdated:
          final session = authState.session;
          if (session == null) {
            return;
          }
          UserAccount account;
          try {
            account = await _ensureProfileForUser(session.user);
          } catch (_) {
            final cached = await _readSessionFromCache();
            if (cached != null && cached.user.id == session.user.id) {
              account = cached.user;
            } else {
              account = mapRowToUserAccount(
                buildInitialProfilePayload(session.user),
              );
            }
          }
          final mappedSession = _buildAuthSession(session, account);
          await _saveSessionToCache(mappedSession);
          yield mappedSession;
        default:
          return;
      }
    });
  }

  @override
  Future<AuthSession?> restoreSession() async {
    final activeSession = client.auth.currentSession;
    final cached = await _readSessionFromCache();

    if (activeSession == null) {
      if (cached != null && cached.isGuestFan) {
        return cached;
      }
      return null;
    }

    final conn = await connectivity.checkConnectivity();
    if (conn.isDisconnected) {
      if (cached != null && !cached.isGuestFan) {
        return cached;
      }
      final fallbackUser = mapRowToUserAccount(
        buildInitialProfilePayload(activeSession.user),
      );
      return _buildAuthSession(activeSession, fallbackUser);
    }

    try {
      var effectiveSession = activeSession;
      if (activeSession.isExpired) {
        final refreshed = await client.auth.refreshSession();
        if (refreshed.session == null) {
          await _clearSessionCache();
          return null;
        }
        effectiveSession = refreshed.session!;
      }

      final account = await _ensureProfileForUser(effectiveSession.user);
      final authSession = _buildAuthSession(effectiveSession, account);
      await _saveSessionToCache(authSession);
      return authSession;
    } on AuthException {
      await _clearSessionCache();
      return null;
    } catch (error) {
      if (_isNetworkError(error) && cached != null && !cached.isGuestFan) {
        return cached;
      }
      return cached != null && !cached.isGuestFan ? cached : null;
    }
  }

  @override
  Future<AuthSession> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _ensureConnectivity(
      'No hay conexión a internet para iniciar sesión.',
    );

    final normalizedEmail = email.trim().toLowerCase();
    try {
      final response = await client.auth.signInWithPassword(
        email: normalizedEmail,
        password: password,
      );
      final session = response.session;
      if (session == null) {
        throw const InvalidCredentialsFailure(
          'No se pudo iniciar sesión en el servidor.',
        );
      }

      final account = await _ensureProfileForUser(session.user);
      final authSession = _buildAuthSession(session, account);
      await _saveSessionToCache(authSession);
      return authSession;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage: 'No se pudo iniciar sesión. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<AuthSession> registerAccount({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await _ensureConnectivity(
      'No hay conexión a internet para registrar tu cuenta.',
    );

    final trimmedName = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();

    try {
      final response = await client.auth.signUp(
        email: normalizedEmail,
        password: password,
        emailRedirectTo: authRedirectUrl,
        data: {'full_name': trimmedName, 'target_schema': schema},
      );

      final session = response.session;
      if (session == null) {
        throw const EmailVerificationRequiredFailure();
      }

      final account = await _ensureProfileForUser(
        session.user,
        fallbackFullName: trimmedName,
      );
      final authSession = _buildAuthSession(session, account);
      await _saveSessionToCache(authSession);
      return authSession;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage:
            'No se pudo completar el registro. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<void> resendVerificationEmail({required String email}) async {
    await _ensureConnectivity(
      'No hay conexión a internet para reenviar el correo de verificación.',
    );

    final normalizedEmail = email.trim().toLowerCase();
    try {
      await client.auth.resend(
        type: OtpType.signup,
        email: normalizedEmail,
        emailRedirectTo: authRedirectUrl,
      );
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage:
            'No se pudo reenviar el correo de verificación. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<AuthSession> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    await _ensureConnectivity(
      'No hay conexión a internet para verificar el código.',
    );

    final normalizedEmail = email.trim().toLowerCase();
    final cleanCode = code.trim();
    try {
      final response = await client.auth.verifyOTP(
        type: OtpType.signup,
        email: normalizedEmail,
        token: cleanCode,
      );

      final session = response.session;
      if (session == null) {
        throw const InvalidCredentialsFailure(
          'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.',
        );
      }

      final account = await _ensureProfileForUser(session.user);
      final authSession = _buildAuthSession(session, account);
      await _saveSessionToCache(authSession);
      return authSession;
    } on AuthException catch (error) {
      final codeStr = (error.code ?? '').toLowerCase();
      final msg = error.message.toLowerCase();
      if (codeStr == 'over_request_rate_limit' ||
          codeStr == 'over_email_send_rate_limit' ||
          error.statusCode == '429' ||
          msg.contains('rate limit')) {
        throw const AuthRateLimitFailure(
          message:
              'Has realizado demasiados intentos. Espera unos minutos e inténtalo de nuevo.',
        );
      }
      throw const InvalidCredentialsFailure(
        'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.',
      );
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage:
            'El código de verificación es inválido o ya expiró. Solicita un correo nuevo.',
      );
    }
  }

  @override
  Future<AuthSession?> signInWithGoogle() async {
    await _ensureConnectivity(
      'No hay conexión a internet para iniciar sesión con Google.',
    );

    final googleDataSource = googleAuthDataSource;
    if (googleDataSource == null) {
      throw const InvalidCredentialsFailure(
        'El inicio de sesión con Google no está disponible en este dispositivo en este momento.',
      );
    }

    try {
      final credentials = await googleDataSource.authenticate();
      if (credentials == null) {
        return null;
      }

      final response = await client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: credentials.idToken,
        accessToken: credentials.accessToken,
      );

      final session = response.session;
      if (session == null) {
        throw const InvalidCredentialsFailure(
          'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
        );
      }

      final account = await _ensureProfileForUser(
        session.user,
        fallbackFullName: credentials.displayName,
        fallbackPhotoUrl: credentials.photoUrl,
      );
      final authSession = _buildAuthSession(session, account);
      await _saveSessionToCache(authSession);
      return authSession;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage:
            'No se pudo completar el inicio de sesión con Google. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<AuthSession> continueAsGuestFan() async {
    final now = DateTime.now().toUtc();
    final guestId = 'guest-${now.millisecondsSinceEpoch}';

    final guestAccount = UserAccount(
      id: guestId,
      fullName: 'Aficionado Invitado',
      email: 'guest@vifutbol.local',
      activeRole: UserRole.fan,
      authorizedRoles: const {UserRole.fan},
      isGuestFan: true,
      onboardingCompleted: true,
    );

    final sessionId = 'session-${now.millisecondsSinceEpoch}';
    final session = AuthSession(
      sessionId: sessionId,
      user: guestAccount,
      sessionToken: 'guest-token-$sessionId',
      authenticatedAt: now,
    );

    await _saveSessionToCache(session);
    return session;
  }

  @override
  Future<UserAccount> completeRoleOnboarding({
    required String userId,
    required UserRole selectedRole,
    String? authorizationCode,
  }) async {
    final isProd = config.environment == AppEnvironment.production;
    if (isProd && selectedRole.requiresAuthorizationCodeInProd) {
      final code = authorizationCode?.trim().toUpperCase();
      if (code == null || code != officialAuthorizationCode) {
        throw const InvalidAuthorizationCodeFailure(
          'El código de autorización para este rol oficial es inválido.',
        );
      }
    }

    final session = client.auth.currentSession;
    if (session == null) {
      throw const InvalidCredentialsFailure('Sesión no encontrada.');
    }

    await _ensureConnectivity(
      'Se requiere conexión a internet para guardar tu rol.',
    );

    try {
      final currentAccount = await _ensureProfileForUser(session.user);
      if (currentAccount.id != userId && session.user.id != userId) {
        throw const InvalidCredentialsFailure('Sesión no encontrada.');
      }

      final updatedRoles = Set<UserRole>.from(currentAccount.authorizedRoles)
        ..add(selectedRole)
        ..add(UserRole.fan);

      final updatedRow = await _profileDataSource.completeRoleProfile(
        activeRole: selectedRole.name,
        authorizedRoles: updatedRoles.map((r) => r.name).toList(),
        onboardingCompleted: true,
        fullName: currentAccount.fullName,
        phone: currentAccount.phone,
        documentId: currentAccount.documentId,
        roleProfile: currentAccount.roleProfile,
      );

      final updatedAccount = mapRowToUserAccount(updatedRow);
      await _saveSessionToCache(_buildAuthSession(session, updatedAccount));
      return updatedAccount;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage: 'No se pudo completar la configuración de rol.',
      );
    }
  }

  @override
  Future<UserAccount> switchActiveRole({
    required String userId,
    required UserRole targetRole,
  }) async {
    final session = client.auth.currentSession;
    if (session == null) {
      throw const InvalidCredentialsFailure('Sesión no encontrada.');
    }

    final isDev = config.environment == AppEnvironment.development;

    try {
      final currentAccount = await _ensureProfileForUser(session.user);
      if (currentAccount.id != userId && session.user.id != userId) {
        throw const InvalidCredentialsFailure('Sesión no encontrada.');
      }

      if (!isDev && !currentAccount.authorizedRoles.contains(targetRole)) {
        throw const UnauthorizedRoleFailure(
          'No tienes autorización para activar este rol deportivo.',
        );
      }

      await _ensureConnectivity(
        'Se requiere conexión a internet para cambiar de rol.',
      );

      final updatedRoles = Set<UserRole>.from(currentAccount.authorizedRoles)
        ..add(targetRole)
        ..add(UserRole.fan);

      final updatedRow = await _profileDataSource.updateRoleState(
        authUserId: session.user.id,
        activeRole: targetRole.name,
        authorizedRoles: updatedRoles.map((r) => r.name).toList(),
        onboardingCompleted: currentAccount.onboardingCompleted,
      );

      final updatedAccount = mapRowToUserAccount(updatedRow).copyWith(
        roleProfile: currentAccount.roleProfile,
      );
      await _saveSessionToCache(_buildAuthSession(session, updatedAccount));
      return updatedAccount;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage: 'No se pudo cambiar el rol activo.',
      );
    }
  }

  @override
  Future<UserAccount> updateRoleProfile({
    required String userId,
    required UserRole role,
    String? fullName,
    String? phone,
    String? documentId,
    RoleProfileData? roleProfile,
  }) async {
    final session = client.auth.currentSession;
    if (session == null) {
      throw const InvalidCredentialsFailure('Sesión no encontrada.');
    }

    await _ensureConnectivity(
      'Se requiere conexión a internet para guardar tu perfil.',
    );

    try {
      final currentAccount = await _ensureProfileForUser(session.user);
      if (currentAccount.id != userId && session.user.id != userId) {
        throw const InvalidCredentialsFailure('Sesión no encontrada.');
      }

      final updatedRoles = Set<UserRole>.from(currentAccount.authorizedRoles)
        ..add(role)
        ..add(UserRole.fan);

      final updatedRow = await _profileDataSource.completeRoleProfile(
        activeRole: role.name,
        authorizedRoles: updatedRoles.map((r) => r.name).toList(),
        onboardingCompleted: true,
        fullName: fullName?.trim().isNotEmpty == true
            ? fullName!.trim()
            : currentAccount.fullName,
        phone: phone,
        documentId: documentId,
        roleProfile: roleProfile,
      );

      final updatedAccount = mapRowToUserAccount(updatedRow);
      await _saveSessionToCache(_buildAuthSession(session, updatedAccount));
      return updatedAccount;
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage: 'No se pudo guardar tu perfil. Intenta nuevamente.',
      );
    }
  }

  @override
  Future<void> deleteAccount({required String userId}) async {
    final session = client.auth.currentSession;
    if (session == null) {
      throw const InvalidCredentialsFailure('Sesión no encontrada.');
    }

    await _ensureConnectivity(
      'Se requiere conexión a internet para eliminar tu cuenta.',
    );

    final cachedSession = await _readSessionFromCache();
    final roleProfile = cachedSession?.user.roleProfile;

    try {
      await _profileDataSource.deleteAccount();
    } catch (error) {
      throw _translateError(
        error,
        fallbackMessage:
            'No se pudo eliminar tu cuenta en este momento. Tus datos locales se mantuvieron intactos; intenta nuevamente más tarde.',
      );
    }

    await _deleteLocalProfileFiles(roleProfile);
    await storage.clearNamespace();

    try {
      await googleAuthDataSource?.signOut();
    } catch (_) {
      // Account is already deleted remotely; ignore local plugin sign-out errors.
    }
    try {
      await client.auth.signOut();
    } catch (_) {
      // Account is already deleted remotely; ignore local client sign-out errors.
    }
  }

  Future<void> _deleteLocalProfileFiles(RoleProfileData? roleProfile) async {
    if (roleProfile == null) return;
    final candidates = <String?>[
      roleProfile.photoUrl,
      roleProfile.documentFrontUrl,
      roleProfile.documentBackUrl,
      roleProfile.certificationDocumentUrl,
    ];
    for (final path in candidates) {
      if (path == null || path.trim().isEmpty) continue;
      if (path.startsWith('http://') || path.startsWith('https://')) continue;
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await googleAuthDataSource?.signOut();
    } catch (_) {
      // Tolerates offline/unconfigured Google sign-out so local cleanup continues.
    }
    try {
      await client.auth.signOut();
    } catch (_) {
      // Tolerates offline sign-out so local session cleanup always succeeds.
    } finally {
      await _clearSessionCache();
    }
  }
}
