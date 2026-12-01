import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vifutbol/application/controllers/fan_entity_favorites_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/supabase_providers.dart';
import 'package:vifutbol/application/providers/sync_providers.dart';
import 'package:vifutbol/application/use_cases/manage_fan_favorites_use_case.dart';
import 'package:vifutbol/domain/entities/sync_status.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/repositories/hybrid_fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_fan_entity_favorites_repository.dart';

/// Exposes whether the current session belongs to an authenticated non-guest fan.
final isAuthenticatedFanProvider = Provider<bool>((ref) {
  final user = ref.watch(authControllerProvider).session?.user;
  return user != null && !user.isGuestFan && user.activeRole == UserRole.fan;
});

/// Offline-first repository for competition and player fan favorites.
final fanEntityFavoritesRepositoryProvider =
    Provider<FanEntityFavoritesRepository>((ref) {
      final storage = ref.watch(localStorageRepositoryProvider);
      final local = LocalFanEntityFavoritesRepository(storage: storage);

      final config = ref.watch(environmentConfigProvider);
      final useRemote = ref.watch(isRemoteCloudSyncEnabledProvider);
      final client = ref.watch(supabaseClientProvider);
      if (!useRemote || client == null) {
        return local;
      }

      final support = ref.watch(hybridRepositorySupportProvider);
      final remote = PostgrestFanEntityFavoritesRemoteDataSource(
        client: client,
        schema: config.supabase.schema,
        support: support,
      );
      final hybrid = HybridFanEntityFavoritesRepository(
        local: local,
        remote: remote,
        support: support,
      );
      ref
          .read(supabaseCloudSyncServiceProvider)
          .registerHandler(
            SyncOutboxEntityType.fanEntityFavorite,
            hybrid.replayOutboxItem,
          );
      return hybrid;
    });

/// Application use case enforcing fan exclusivity over entity favorites.
final manageFanFavoritesUseCaseProvider = Provider<ManageFanFavoritesUseCase>((
  ref,
) {
  return ManageFanFavoritesUseCase(
    repository: ref.watch(fanEntityFavoritesRepositoryProvider),
  );
});

/// Global reactive state notifier holding the authenticated fan's favorites.
final fanEntityFavoritesControllerProvider =
    StateNotifierProvider<
      FanEntityFavoritesController,
      FanEntityFavoritesState
    >((ref) {
      final useCase = ref.watch(manageFanFavoritesUseCaseProvider);
      final initialUser = ref.read(authControllerProvider).session?.user;
      final controller = FanEntityFavoritesController(
        useCase: useCase,
        initialUser: initialUser,
      );
      ref.listen(authControllerProvider, (previous, next) {
        controller.bindUser(next.session?.user);
      });
      return controller;
    });
