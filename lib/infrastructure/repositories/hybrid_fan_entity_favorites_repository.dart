import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/sync_outbox_item.dart';
import 'package:vifutbol/domain/entities/sync_status.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/sync/hybrid_repository_support.dart';

/// Remote PostgREST contract targeting `vifutboldev.fan_favorites`.
abstract interface class FanEntityFavoritesRemoteDataSource {
  Future<List<FanFavoriteItem>> fetchFavorites(String userId);
  Future<void> upsertFavorite(FanFavoriteItem item);
  Future<void> upsertFavoritesBatch(List<FanFavoriteItem> items);
  Future<void> removeFavorite(
    String userId,
    FanFavoriteTargetType targetType,
    String targetId,
  );
}

/// PostgREST implementation targeting `vifutboldev.fan_favorites`.
class PostgrestFanEntityFavoritesRemoteDataSource
    implements FanEntityFavoritesRemoteDataSource {
  PostgrestFanEntityFavoritesRemoteDataSource({
    required this.client,
    required this.schema,
    required this.support,
  });

  final SupabaseClient client;
  final String schema;
  final HybridRepositorySupport support;

  Map<String, dynamic> _toRow(FanFavoriteItem item) {
    final safeUserId = HybridRepositorySupport.ensureUuid(item.userId, 'user');
    final deterministicId = support.deterministicUuid(
      'favEntity|$safeUserId|${item.targetType.code}|${item.targetId.trim()}',
    );
    return {
      'id': HybridRepositorySupport.uuidOrNull(item.id) ?? deterministicId,
      'user_account_id': safeUserId,
      'target_type': item.targetType.code,
      'target_id': item.targetId.trim(),
      'target_name': item.targetName.trim(),
      'target_subtitle': item.targetSubtitle?.trim(),
      'target_avatar_url': item.targetAvatarUrl?.trim(),
      'created_at': item.createdAt.toUtc().toIso8601String(),
      'updated_at': support.nowUtc().toIso8601String(),
    };
  }

  @override
  Future<List<FanFavoriteItem>> fetchFavorites(String userId) async {
    final safeUserId = HybridRepositorySupport.ensureUuid(userId, 'user');
    final rows = await client
        .schema(schema)
        .from('fan_favorites')
        .select()
        .eq('user_account_id', safeUserId)
        .order('created_at', ascending: false);

    return (rows as List<dynamic>)
        .map((r) => Map<String, dynamic>.from(r as Map))
        .map(
          (r) => FanFavoriteItem(
            id: r['id'] as String?,
            userId: (r['user_account_id'] as String? ?? userId).trim(),
            targetType: FanFavoriteTargetType.fromCode(
              r['target_type'] as String?,
            ),
            targetId: (r['target_id'] as String? ?? '').trim(),
            targetName: (r['target_name'] as String? ?? '').trim(),
            targetSubtitle: (r['target_subtitle'] as String?)?.trim(),
            targetAvatarUrl: (r['target_avatar_url'] as String?)?.trim(),
            createdAt: r['created_at'] != null
                ? DateTime.parse(r['created_at'] as String).toLocal()
                : DateTime.now(),
            updatedAt: r['updated_at'] != null
                ? DateTime.parse(r['updated_at'] as String).toLocal()
                : DateTime.now(),
          ),
        )
        .toList();
  }

  @override
  Future<void> upsertFavorite(FanFavoriteItem item) async {
    await client
        .schema(schema)
        .from('fan_favorites')
        .upsert(
          _toRow(item),
          onConflict: 'user_account_id,target_type,target_id',
        );
  }

  @override
  Future<void> upsertFavoritesBatch(List<FanFavoriteItem> items) async {
    if (items.isEmpty) return;
    await client
        .schema(schema)
        .from('fan_favorites')
        .upsert(
          items.map(_toRow).toList(),
          onConflict: 'user_account_id,target_type,target_id',
        );
  }

  @override
  Future<void> removeFavorite(
    String userId,
    FanFavoriteTargetType targetType,
    String targetId,
  ) async {
    final safeUserId = HybridRepositorySupport.ensureUuid(userId, 'user');
    await client
        .schema(schema)
        .from('fan_favorites')
        .delete()
        .eq('user_account_id', safeUserId)
        .eq('target_type', targetType.code)
        .eq('target_id', targetId.trim());
  }
}

/// Offline-first hybrid repository for competition and player fan favorites.
class HybridFanEntityFavoritesRepository
    implements FanEntityFavoritesRepository {
  HybridFanEntityFavoritesRepository({
    required this.local,
    required this.remote,
    required this.support,
  });

  final LocalFanEntityFavoritesRepository local;
  final FanEntityFavoritesRemoteDataSource remote;
  final HybridRepositorySupport support;

  @override
  Future<List<FanFavoriteItem>> loadFavorites(String userId) {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) return Future.value(const []);
    return support.executeRead(
      allowRemoteForGuest: false,
      remoteFetch: () => remote.fetchFavorites(cleanUserId),
      cacheUpdate: (items) => local.replaceFavoritesForUser(cleanUserId, items),
      localFallback: () => local.loadFavorites(cleanUserId),
    );
  }

  @override
  Stream<List<FanFavoriteItem>> watchFavorites(String userId) {
    final cleanUserId = userId.trim();
    loadFavorites(cleanUserId).ignore();
    return local.watchFavorites(cleanUserId);
  }

  @override
  Future<void> addFavorite(FanFavoriteItem item) {
    return support.executeMutation(
      localWrite: () => local.addFavorite(item),
      remoteWrite: () => remote.upsertFavorite(item),
      entityType: SyncOutboxEntityType.fanEntityFavorite,
      entityId: '${item.userId}|${item.targetType.code}|${item.targetId}',
      operation: SyncOutboxOperation.upsert,
      buildPayload: () => {'favorite': item.toJson()},
      displayTitle: item.targetName,
    );
  }

  @override
  Future<void> addFavoritesBatch(List<FanFavoriteItem> items) {
    if (items.isEmpty) return Future.value();
    if (items.length == 1) return addFavorite(items.first);
    final userId = items.first.userId.trim();
    return support.executeMutation(
      localWrite: () => local.addFavoritesBatch(items),
      remoteWrite: () => remote.upsertFavoritesBatch(items),
      entityType: SyncOutboxEntityType.fanEntityFavorite,
      entityId: '$userId|batch|${items.length}',
      operation: SyncOutboxOperation.replaceBatch,
      buildPayload: () => {
        'favorites': items.map((e) => e.toJson()).toList(),
      },
      displayTitle: '${items.length} favoritos',
    );
  }

  @override
  Future<void> removeFavorite({
    required String userId,
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) {
    final cleanUserId = userId.trim();
    final cleanTargetId = targetId.trim();
    return support.executeMutation(
      localWrite: () => local.removeFavorite(
        userId: cleanUserId,
        targetType: targetType,
        targetId: cleanTargetId,
      ),
      remoteWrite: () =>
          remote.removeFavorite(cleanUserId, targetType, cleanTargetId),
      entityType: SyncOutboxEntityType.fanEntityFavorite,
      entityId: '$cleanUserId|${targetType.code}|$cleanTargetId',
      operation: SyncOutboxOperation.delete,
      buildPayload: () => {
        'userId': cleanUserId,
        'targetType': targetType.code,
        'targetId': cleanTargetId,
      },
      displayTitle: cleanTargetId,
    );
  }

  /// Replays a queued [SyncOutboxItem] against Supabase during FIFO flush.
  Future<void> replayOutboxItem(SyncOutboxItem item) async {
    if (item.operation == SyncOutboxOperation.delete) {
      await remote.removeFavorite(
        item.payloadJson['userId'] as String,
        FanFavoriteTargetType.fromCode(
          item.payloadJson['targetType'] as String?,
        ),
        item.payloadJson['targetId'] as String,
      );
      return;
    }
    if (item.operation == SyncOutboxOperation.replaceBatch) {
      final rawList = item.payloadJson['favorites'];
      if (rawList is List) {
        final parsed = rawList
            .whereType<Map>()
            .map((e) => FanFavoriteItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await remote.upsertFavoritesBatch(parsed);
      }
      return;
    }
    final raw = item.payloadJson['favorite'];
    if (raw is Map) {
      await remote.upsertFavorite(
        FanFavoriteItem.fromJson(Map<String, dynamic>.from(raw)),
      );
    }
  }
}
