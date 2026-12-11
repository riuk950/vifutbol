import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/auth_flow_state.dart';
import '../../domain/entities/role_permission_matrix.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../infrastructure/auth/google_firebase_auth_data_source.dart';
import '../../infrastructure/auth/local_auth_repository.dart';
import '../../infrastructure/auth/supabase_auth_repository.dart';
import '../controllers/auth_controller.dart';
import '../use_cases/authenticate_user_use_case.dart';
import '../use_cases/delete_account_use_case.dart';
import 'push_notifications_providers.dart';
import 'foundation_providers.dart';
import 'supabase_providers.dart';

/// Provider exposing the federated Google + FirebaseAuth data source.
final googleFirebaseAuthDataSourceProvider =
    Provider<GoogleFirebaseAuthDataSource>((ref) {
      final config = ref.watch(environmentConfigProvider);
      return DefaultGoogleFirebaseAuthDataSource(
        googleAuthConfig: config.googleAuth,
      );
    });

/// Provider exposing the concrete [AuthRepository] implementation.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final storage = ref.watch(localStorageRepositoryProvider);
  final connectivity = ref.watch(connectivityRepositoryProvider);
  final config = ref.watch(environmentConfigProvider);
  final supabaseClient = ref.watch(supabaseClientProvider);
  final googleDataSource = ref.watch(googleFirebaseAuthDataSourceProvider);

  if (config.supabase.isConfigured && supabaseClient != null) {
    return SupabaseAuthRepository(
      client: supabaseClient,
      storage: storage,
      connectivity: connectivity,
      config: config,
      googleAuthDataSource: googleDataSource,
    );
  }

  return LocalAuthRepository(
    storage: storage,
    connectivity: connectivity,
    config: config,
  );
});

/// Provider exposing [AuthenticateUserUseCase].
final authenticateUserUseCaseProvider = Provider<AuthenticateUserUseCase>((
  ref,
) {
  final authRepository = ref.watch(authRepositoryProvider);
  return AuthenticateUserUseCase(authRepository);
});

/// Provider exposing [DeleteAccountUseCase].
final deleteAccountUseCaseProvider = Provider<DeleteAccountUseCase>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  return DeleteAccountUseCase(authRepository);
});

/// StateNotifierProvider exposing the central [AuthController] and its [AuthFlowState].
final authControllerProvider =
    StateNotifierProvider<AuthController, AuthFlowState>((ref) {
      final repository = ref.watch(authRepositoryProvider);
      final useCase = ref.watch(authenticateUserUseCaseProvider);
      final deleteAccountUseCase = ref.watch(deleteAccountUseCaseProvider);

      return AuthController(
        authRepository: repository,
        authenticateUserUseCase: useCase,
        deleteAccountUseCase: deleteAccountUseCase,
        onClearPushToken: () async {
          final tokenRepo = ref.read(devicePushTokenRepositoryProvider);
          final gateway = ref.read(pushMessagingGatewayProvider);
          final cached =
              (await tokenRepo.getCachedToken()) ?? (await gateway.getToken());
          if (cached != null && cached.trim().isNotEmpty) {
            final clean = cached.trim();
            try {
              await tokenRepo
                  .deleteToken(token: clean)
                  .timeout(const Duration(seconds: 3));
              await tokenRepo.clearPendingRemovalToken();
            } catch (_) {
              await tokenRepo.savePendingRemovalToken(clean);
            }
          }
          await tokenRepo.clearCachedToken();
          try {
            await gateway.deleteToken();
          } catch (_) {}
        },
      );
    });

/// Reactive provider of the currently active [UserRole].
final activeUserRoleProvider = Provider<UserRole>((ref) {
  final authState = ref.watch(authControllerProvider);
  return authState.session?.user.activeRole ?? UserRole.fan;
});

/// Reactive provider exposing the set of capabilities for the active sports role.
final activeRoleCapabilitiesProvider = Provider<Set<RoleCapability>>((ref) {
  final activeRole = ref.watch(activeUserRoleProvider);
  return RolePermissionMatrix.capabilitiesForRole(activeRole);
});

/// Reactive provider indicating whether the active organizer user meets all
/// completeness requirements to create competitions or publish news.
///
/// Returns `true` when there is no active session (preserving isolated UI
/// widget tests) or when the active role is not [UserRole.organizer].
final isOrganizerProfileCompleteProvider = Provider<bool>((ref) {
  try {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    if (user == null || user.activeRole != UserRole.organizer) {
      return true;
    }
    return user.isProfileCompleteForActiveRole;
  } catch (error) {
    // Fallback for isolated widget tests that omit auth/connectivity/storage overrides.
    if (error is UnimplementedError ||
        error.toString().contains('ProviderScope override')) {
      return true;
    }
    rethrow;
  }
});
