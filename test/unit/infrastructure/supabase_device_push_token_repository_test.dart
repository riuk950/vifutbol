import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/device_push_token.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/infrastructure/repositories/supabase_device_push_token_repository.dart';

class _InMemoryLocalStorageRepository implements LocalStorageRepository {
  final Map<String, String> _data = {};

  @override
  bool get isUsingFallbackMemory => true;

  @override
  Future<void> clearNamespace() async => _data.clear();

  @override
  Future<LocalStorageStatus> initialize(String storagePrefix) async =>
      LocalStorageStatus(
        isPersistent: false,
        storageNamespace: storagePrefix,
      );

  @override
  Future<String?> readString(String key) async => _data[key];

  @override
  Future<void> writeString(String key, String value) async {
    _data[key] = value;
  }
}

void main() {
  late _InMemoryLocalStorageRepository storage;

  setUp(() async {
    storage = _InMemoryLocalStorageRepository();
    await storage.initialize('test_push_repo');
  });

  group('HU 32.1 SupabaseDevicePushTokenRepository', () {
    test('upserts token remotely and caches token locally without exposing raw token', () async {
      String? recordedToken;
      DevicePushPlatform? recordedPlatform;

      final repo = SupabaseDevicePushTokenRepository(
        storage: storage,
        schema: 'vifutbolprod',
        remoteUpsertFn: ({required token, required platform}) async {
          recordedToken = token;
          recordedPlatform = platform;
        },
      );

      const rawToken = 'fcm_secret_device_token_1234567890';
      await repo.upsertToken(
        userAccountId: 'user-1',
        token: rawToken,
        platform: DevicePushPlatform.android,
      );

      expect(recordedToken, rawToken);
      expect(recordedPlatform, DevicePushPlatform.android);
      expect(await repo.getCachedToken(), rawToken);

      final entity = DevicePushToken(
        userAccountId: 'user-1',
        token: rawToken,
        platform: DevicePushPlatform.android,
        updatedAt: DateTime.utc(2026, 12, 4),
      );
      expect(entity.toString(), isNot(contains(rawToken)));
      expect(entity.redactedToken, '[REDACTED:len=${rawToken.length}]');
    });

    test('deletes token remotely and supports offline pending-removal queue', () async {
      final deletedTokens = <String>[];
      final repo = SupabaseDevicePushTokenRepository(
        storage: storage,
        remoteDeleteFn: ({required token}) async {
          deletedTokens.add(token);
        },
      );

      await repo.savePendingRemovalToken('pending-token-abc');
      expect(await repo.getPendingRemovalToken(), 'pending-token-abc');

      await repo.deleteToken(token: 'pending-token-abc');
      await repo.clearPendingRemovalToken();

      expect(deletedTokens, ['pending-token-abc']);
      expect(await repo.getPendingRemovalToken(), isNull);
    });
  });
}
