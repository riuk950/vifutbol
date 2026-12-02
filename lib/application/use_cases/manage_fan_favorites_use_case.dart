import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';

/// Application use case enforcing exclusive authenticated-fan authorization
/// (no guest, no other roles, no document/completeness gate) over favorites.
class ManageFanFavoritesUseCase {
  const ManageFanFavoritesUseCase({required this.repository});

  final FanEntityFavoritesRepository repository;

  /// Returns `true` strictly when [user] is an authenticated non-guest [UserRole.fan].
  static bool isAuthorizedFan(UserAccount? user) {
    return user != null && !user.isGuestFan && user.activeRole == UserRole.fan;
  }

  void _assertAuthorizedFan(UserAccount? user) {
    if (user == null || user.isGuestFan) {
      throw const FanFavoritesFailure(
        'Inicia sesión como Aficionado para guardar competencias y jugadores favoritos.',
      );
    }
    if (user.activeRole != UserRole.fan) {
      throw const FanFavoritesFailure(
        'Los favoritos están disponibles exclusivamente para el rol Aficionado.',
      );
    }
  }

  Future<List<FanFavoriteItem>> loadFavorites(UserAccount? user) {
    if (!isAuthorizedFan(user)) {
      return Future.value(const []);
    }
    return repository.loadFavorites(user!.id);
  }

  Stream<List<FanFavoriteItem>> watchFavorites(UserAccount? user) {
    if (!isAuthorizedFan(user)) {
      return Stream.value(const []);
    }
    return repository.watchFavorites(user!.id);
  }

  /// Toggles favorite status for ([targetType], [targetId]), returning `true`
  /// when newly followed or `false` when unfollowed.
  Future<bool> toggleFavorite({
    required UserAccount? user,
    required FanFavoriteTargetType targetType,
    required String targetId,
    required String targetName,
    String? targetSubtitle,
    String? targetAvatarUrl,
    DateTime? now,
  }) async {
    _assertAuthorizedFan(user);
    final actor = user!;
    final cleanTargetId = targetId.trim();
    final cleanTargetName = targetName.trim();
    if (cleanTargetId.isEmpty || cleanTargetName.isEmpty) {
      throw const FanFavoritesFailure(
        'No se pudo identificar el elemento seleccionado para favoritos.',
      );
    }

    final current = await repository.loadFavorites(actor.id);
    final isCurrentlyFavorite = current.any(
      (item) =>
          item.targetType == targetType && item.targetId == cleanTargetId,
    );

    if (isCurrentlyFavorite) {
      await repository.removeFavorite(
        userId: actor.id,
        targetType: targetType,
        targetId: cleanTargetId,
      );
      return false;
    }

    final timestamp = now ?? DateTime.now();
    await repository.addFavorite(
      FanFavoriteItem(
        userId: actor.id,
        targetType: targetType,
        targetId: cleanTargetId,
        targetName: cleanTargetName,
        targetSubtitle: targetSubtitle?.trim(),
        targetAvatarUrl: targetAvatarUrl?.trim(),
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
    return true;
  }

  /// Idempotently saves a batch of suggested [items] selected during Fan profile setup.
  Future<void> addSuggestedFavorites({
    required UserAccount? user,
    required List<FanFavoriteItem> items,
  }) async {
    _assertAuthorizedFan(user);
    if (items.isEmpty) return;

    final actorId = user!.id;
    final deduped = <String, FanFavoriteItem>{};
    for (final item in items) {
      if (item.targetId.trim().isEmpty || item.targetName.trim().isEmpty) {
        continue;
      }
      final normalized = item.copyWith(
        userId: actorId,
        targetId: item.targetId.trim(),
        targetName: item.targetName.trim(),
        targetSubtitle: item.targetSubtitle?.trim(),
        targetAvatarUrl: item.targetAvatarUrl?.trim(),
      );
      deduped[normalized.compositeKey] = normalized;
    }
    if (deduped.isEmpty) return;
    await repository.addFavoritesBatch(deduped.values.toList());
  }

  Future<void> removeFavorite({
    required UserAccount? user,
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) async {
    _assertAuthorizedFan(user);
    await repository.removeFavorite(
      userId: user!.id,
      targetType: targetType,
      targetId: targetId.trim(),
    );
  }
}
