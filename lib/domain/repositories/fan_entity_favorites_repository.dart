import 'package:vifutbol/domain/entities/fan_favorite_item.dart';

/// Repository contract managing offline-first fan favorites (competitions and players).
abstract class FanEntityFavoritesRepository {
  /// Loads all favorites owned by [userId], ordered most-recent first.
  Future<List<FanFavoriteItem>> loadFavorites(String userId);

  /// Emits reactive favorites updates scoped to [userId].
  Stream<List<FanFavoriteItem>> watchFavorites(String userId);

  /// Idempotently adds or refreshes [item] for its owner user.
  Future<void> addFavorite(FanFavoriteItem item);

  /// Idempotently persists a batch of suggested [items].
  Future<void> addFavoritesBatch(List<FanFavoriteItem> items);

  /// Removes the favorite identified by ([userId], [targetType], [targetId]).
  Future<void> removeFavorite({
    required String userId,
    required FanFavoriteTargetType targetType,
    required String targetId,
  });
}
