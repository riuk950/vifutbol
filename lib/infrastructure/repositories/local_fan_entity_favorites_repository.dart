import 'dart:async';
import 'dart:convert';

import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';

/// Offline Hive-backed repository for fan entity favorites (competitions & players).
class LocalFanEntityFavoritesRepository
    implements FanEntityFavoritesRepository {
  LocalFanEntityFavoritesRepository({required this.storage});

  final LocalStorageRepository storage;
  final StreamController<({String userId, List<FanFavoriteItem> items})>
  _streamController =
      StreamController<({String userId, List<FanFavoriteItem> items})>.broadcast();

  static String storageKeyForUser(String userId) =>
      'vifutbol.fan_entity_favorites.v1.$userId';

  static String legacyTeamsMigratedKeyForUser(String userId) =>
      'vifutbol.fan_entity_favorites.legacy_teams_migrated.v1.$userId';

  static const String legacyFavoriteTeamsStorageKey =
      'vifutbol.fan_favorites.v1';

  Future<List<FanFavoriteItem>> _readStoredItems(String cleanUserId) async {
    try {
      final raw = await storage.readString(storageKeyForUser(cleanUserId));
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = decoded
          .whereType<Map>()
          .map((e) => FanFavoriteItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return _sortAndDeduplicate(items);
    } catch (_) {
      return const [];
    }
  }

  Future<List<FanFavoriteItem>> _migrateLegacyFavoriteTeamsIfNeeded(
    String cleanUserId,
    List<FanFavoriteItem> currentItems,
  ) async {
    final markerKey = legacyTeamsMigratedKeyForUser(cleanUserId);
    final alreadyMigrated = await storage.readString(markerKey);
    if (alreadyMigrated == '1') {
      return currentItems;
    }

    final migrated = <FanFavoriteItem>[];
    try {
      final legacyRaw = await storage.readString(legacyFavoriteTeamsStorageKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(legacyRaw);
        if (decoded is List) {
          for (final entry in decoded.whereType<Map>()) {
            final map = Map<String, dynamic>.from(entry);
            final entryUserId = (map['userId'] as String? ?? '').trim();
            final teamId = (map['teamId'] as String? ?? '').trim();
            final teamName = (map['teamName'] as String? ?? '').trim();
            if (entryUserId != cleanUserId ||
                teamId.isEmpty ||
                teamName.isEmpty) {
              continue;
            }
            final createdRaw = map['createdAt'] as String?;
            final createdAt = createdRaw != null
                ? DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now()
                : DateTime.now();
            migrated.add(
              FanFavoriteItem(
                userId: cleanUserId,
                targetType: FanFavoriteTargetType.team,
                targetId: teamId,
                targetName: teamName,
                createdAt: createdAt,
                updatedAt: createdAt,
              ),
            );
          }
        }
      }
    } catch (_) {
      // Preserve current items safely if legacy payload is malformed.
    }

    var result = currentItems;
    if (migrated.isNotEmpty) {
      result = _sortAndDeduplicate([...currentItems, ...migrated]);
      await _persist(cleanUserId, result);
    }
    await storage.writeString(markerKey, '1');
    return result;
  }

  List<FanFavoriteItem> _sortAndDeduplicate(List<FanFavoriteItem> raw) {
    final map = <String, FanFavoriteItem>{};
    for (final item in raw) {
      if (item.targetId.trim().isEmpty || item.targetName.trim().isEmpty) {
        continue;
      }
      final existing = map[item.compositeKey];
      if (existing != null) {
        map[item.compositeKey] = item.copyWith(createdAt: existing.createdAt);
      } else {
        map[item.compositeKey] = item;
      }
    }
    final deduped = map.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return deduped;
  }

  @override
  Future<List<FanFavoriteItem>> loadFavorites(String userId) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return const [];
    final current = await _readStoredItems(cleanUserId);
    return _migrateLegacyFavoriteTeamsIfNeeded(cleanUserId, current);
  }

  @override
  Stream<List<FanFavoriteItem>> watchFavorites(String userId) async* {
    final cleanUserId = userId.trim();
    yield await loadFavorites(cleanUserId);
    yield* _streamController.stream
        .where((event) => event.userId == cleanUserId)
        .map((event) => event.items);
  }

  @override
  Future<void> addFavorite(FanFavoriteItem item) async {
    await addFavoritesBatch([item]);
  }

  @override
  Future<void> addFavoritesBatch(List<FanFavoriteItem> items) async {
    if (items.isEmpty) return;
    final cleanUserId = items.first.userId.trim();
    if (cleanUserId.isEmpty) return;
    final current = await loadFavorites(cleanUserId);
    final merged = _sortAndDeduplicate([
      ...current,
      ...items.where((i) => i.userId.trim() == cleanUserId),
    ]);
    await _persist(cleanUserId, merged);
  }

  @override
  Future<void> removeFavorite({
    required String userId,
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return;
    final current = await loadFavorites(cleanUserId);
    final updated = current
        .where(
          (item) =>
              !(item.targetType == targetType &&
                  item.targetId == targetId.trim()),
        )
        .toList();
    await _persist(cleanUserId, updated);
  }

  /// Replaces cached favorites for [userId] with freshly fetched remote records.
  Future<void> replaceFavoritesForUser(
    String userId,
    List<FanFavoriteItem> items,
  ) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return;
    final clean = _sortAndDeduplicate(items);
    await _persist(cleanUserId, clean);
  }

  Future<void> _persist(String userId, List<FanFavoriteItem> items) async {
    await storage.writeString(
      storageKeyForUser(userId),
      jsonEncode(items.map((i) => i.toJson()).toList()),
    );
    if (!_streamController.isClosed) {
      _streamController.add((userId: userId, items: items));
    }
  }
}
