import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/connectivity_status.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/sync_outbox_item.dart';
import 'package:vifutbol/domain/entities/sync_status.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/sync_outbox_repository.dart';
import 'package:vifutbol/infrastructure/repositories/hybrid_fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/repositories/local_fan_entity_favorites_repository.dart';
import 'package:vifutbol/infrastructure/sync/hybrid_repository_support.dart';

class _InMemoryLocalStorage implements LocalStorageRepository {
  final Map<String, String> _data = {};

  @override
  Future<void> clearNamespace() async => _data.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async =>
      LocalStorageStatus(
        isPersistent: true,
        storageNamespace: storagePrefix,
      );

  @override
  bool get isUsingFallbackMemory => true;

  @override
  Future<String?> readString(String key) async => _data[key];

  @override
  Future<void> writeString(String key, String value) async => _data[key] = value;
}

class _MutableConnectivity implements ConnectivityRepository {
  NetworkConnectionStatus status = NetworkConnectionStatus.connected;
  final StreamController<NetworkConnectionStatus> _ctrl =
      StreamController<NetworkConnectionStatus>.broadcast();

  @override
  Future<NetworkConnectionStatus> checkConnectivity() async => status;

  @override
  Stream<NetworkConnectionStatus> get onConnectivityChanged => _ctrl.stream;
}

class _InMemoryOutboxRepository implements SyncOutboxRepository {
  final Map<String, SyncOutboxItem> items = {};

  @override
  Future<void> enqueue(SyncOutboxItem item) async {
    items[item.id] = item;
  }

  @override
  Future<List<SyncOutboxItem>> loadItemsForUser(String userId) async =>
      items.values.where((i) => i.ownerUserId == userId).toList();

  @override
  Future<DateTime?> loadLastSyncedAt(String userId) async => null;

  @override
  Future<void> removeItem(String itemId) async => items.remove(itemId);

  @override
  Future<void> saveLastSyncedAt(String userId, DateTime timestamp) async {}

  @override
  Future<void> updateItem(SyncOutboxItem item) async => items[item.id] = item;

  @override
  Stream<List<SyncOutboxItem>> watchItemsForUser(String userId) =>
      const Stream.empty();
}

class _FakeRemoteDataSource implements FanEntityFavoritesRemoteDataSource {
  final Map<String, FanFavoriteItem> rowsByCompositeKey = {};
  bool shouldFail = false;

  @override
  Future<List<FanFavoriteItem>> fetchFavorites(String userId) async {
    if (shouldFail) throw Exception('Network error');
    return rowsByCompositeKey.values
        .where((i) => i.userId == userId)
        .toList();
  }

  @override
  Future<void> removeFavorite(
    String userId,
    FanFavoriteTargetType targetType,
    String targetId,
  ) async {
    if (shouldFail) throw Exception('Network error');
    rowsByCompositeKey.remove('${targetType.code}:$targetId');
  }

  @override
  Future<void> upsertFavorite(FanFavoriteItem item) async {
    if (shouldFail) throw Exception('Network error');
    rowsByCompositeKey[item.compositeKey] = item;
  }

  @override
  Future<void> upsertFavoritesBatch(List<FanFavoriteItem> items) async {
    if (shouldFail) throw Exception('Network error');
    for (final item in items) {
      rowsByCompositeKey[item.compositeKey] = item;
    }
  }
}

void main() {
  late _InMemoryLocalStorage storage;
  late LocalFanEntityFavoritesRepository local;
  late _MutableConnectivity connectivity;
  late _InMemoryOutboxRepository outbox;
  late _FakeRemoteDataSource remote;
  late HybridFanEntityFavoritesRepository hybrid;

  final now = DateTime.utc(2026, 12, 1, 10, 0);

  setUp(() {
    storage = _InMemoryLocalStorage();
    local = LocalFanEntityFavoritesRepository(storage: storage);
    connectivity = _MutableConnectivity();
    outbox = _InMemoryOutboxRepository();
    remote = _FakeRemoteDataSource();
    final support = HybridRepositorySupport(
      connectivity: connectivity,
      outbox: outbox,
      userContextReader: () => (userId: 'fan-1', isGuest: false),
    );
    hybrid = HybridFanEntityFavoritesRepository(
      local: local,
      remote: remote,
      support: support,
    );
  });

  test('LocalFanEntityFavoritesRepository deduplicates by compositeKey and emits updates', () async {
    final comp = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.competition,
      targetId: 't-1',
      targetName: 'Copa A',
      createdAt: now,
      updatedAt: now,
    );
    final updatedComp = comp.copyWith(targetName: 'Copa A Actualizada');

    await local.addFavorite(comp);
    await local.addFavorite(updatedComp);

    final loaded = await local.loadFavorites('fan-1');
    expect(loaded, hasLength(1));
    expect(loaded.single.targetName, 'Copa A Actualizada');

    await local.removeFavorite(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.competition,
      targetId: 't-1',
    );
    expect(await local.loadFavorites('fan-1'), isEmpty);
  });

  test('HybridFanEntityFavoritesRepository queues offline mutation in outbox and replays without duplicates', () async {
    final playerFav = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.player,
      targetId: 'p-10',
      targetName: 'Camilo Torres',
      createdAt: now,
      updatedAt: now,
    );

    // Offline mutation queues to outbox & saves locally
    connectivity.status = NetworkConnectionStatus.disconnected;
    await hybrid.addFavorite(playerFav);

    final cached = await local.loadFavorites('fan-1');
    expect(cached, hasLength(1));
    final queued = outbox.items.values.toList();
    expect(queued, hasLength(1));
    expect(queued.single.entityType, SyncOutboxEntityType.fanEntityFavorite);
    expect(remote.rowsByCompositeKey, isEmpty);

    // Reconnect and replay twice -> idempotent with zero duplicates
    connectivity.status = NetworkConnectionStatus.connected;
    await hybrid.replayOutboxItem(queued.single);
    await hybrid.replayOutboxItem(queued.single);

    expect(remote.rowsByCompositeKey.length, 1);
    final syncedRemote = await hybrid.loadFavorites('fan-1');
    expect(syncedRemote, hasLength(1));
    expect(syncedRemote.single.targetName, 'Camilo Torres');
  });

  test('HybridFanEntityFavoritesRepository falls back to local Hive cache when remote fails', () async {
    final localOnly = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.competition,
      targetId: 't-cached',
      targetName: 'Copa Local',
      createdAt: now,
      updatedAt: now,
    );
    await local.addFavorite(localOnly);

    remote.shouldFail = true;
    final loaded = await hybrid.loadFavorites('fan-1');
    expect(loaded, hasLength(1));
    expect(loaded.single.targetId, 't-cached');
  });

  test('LocalFanEntityFavoritesRepository migrates legacy fan_favorites once per user without re-importing after unfollow', () async {
    await storage.writeString(
      LocalFanEntityFavoritesRepository.legacyFavoriteTeamsStorageKey,
      '[{"userId":"fan-1","tournamentId":"t-9","teamId":"team-legacy","teamName":"Real Sur","notificationsEnabled":true,"createdAt":"2026-12-01T10:00:00.000Z"},{"userId":"other-user","tournamentId":"t-9","teamId":"team-other","teamName":"Otro Club","notificationsEnabled":true,"createdAt":"2026-12-01T10:00:00.000Z"}]',
    );

    // First load migrates only fan-1's legacy team into unified favorites
    final migrated = await local.loadFavorites('fan-1');
    expect(migrated, hasLength(1));
    expect(migrated.single.targetType, FanFavoriteTargetType.team);
    expect(migrated.single.targetId, 'team-legacy');
    expect(migrated.single.targetName, 'Real Sur');
    // Legacy alert store stays untouched
    expect(
      await storage.readString(
        LocalFanEntityFavoritesRepository.legacyFavoriteTeamsStorageKey,
      ),
      isNotNull,
    );

    // Unfollow migrated team and verify subsequent load does NOT re-import it
    await local.removeFavorite(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.team,
      targetId: 'team-legacy',
    );
    expect(await local.loadFavorites('fan-1'), isEmpty);
  });

  test('HybridFanEntityFavoritesRepository syncs autonomous team favorites offline via outbox', () async {
    final autonomousTeam = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.team,
      targetId: 'club-autonomo-1',
      targetName: 'Estrellas FC',
      targetSubtitle: 'EST',
      createdAt: now,
      updatedAt: now,
    );

    connectivity.status = NetworkConnectionStatus.disconnected;
    await hybrid.addFavorite(autonomousTeam);

    final queued = outbox.items.values.toList();
    expect(queued, hasLength(1));

    connectivity.status = NetworkConnectionStatus.connected;
    await hybrid.replayOutboxItem(queued.single);

    final remoteSynced = await hybrid.loadFavorites('fan-1');
    expect(remoteSynced, hasLength(1));
    expect(remoteSynced.single.targetType, FanFavoriteTargetType.team);
    expect(remoteSynced.single.targetId, 'club-autonomo-1');
  });
}
