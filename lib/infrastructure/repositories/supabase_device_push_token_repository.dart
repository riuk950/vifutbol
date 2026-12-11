import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vifutbol/domain/entities/device_push_token.dart';
import 'package:vifutbol/domain/repositories/device_push_token_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';

typedef RemoteUpsertPushTokenFn =
    Future<void> Function({
      required String token,
      required DevicePushPlatform platform,
    });

typedef RemoteDeletePushTokenFn = Future<void> Function({required String token});

/// Supabase PostgREST + LocalStorage implementation of [DevicePushTokenRepository].
class SupabaseDevicePushTokenRepository implements DevicePushTokenRepository {
  SupabaseDevicePushTokenRepository({
    required this.storage,
    this._client,
    this.schema = 'vifutboldev',
    this._remoteUpsertFn,
    this._remoteDeleteFn,
  });

  static const String cachedTokenStorageKey = 'vifutbol.fcm_cached_token.v1';
  static const String pendingRemovalTokenStorageKey =
      'vifutbol.fcm_pending_removal_token.v1';

  final LocalStorageRepository storage;
  final SupabaseClient? _client;
  final String schema;
  final RemoteUpsertPushTokenFn? _remoteUpsertFn;
  final RemoteDeletePushTokenFn? _remoteDeleteFn;

  @override
  Future<void> upsertToken({
    required String userAccountId,
    required String token,
    required DevicePushPlatform platform,
  }) async {
    final cleanToken = token.trim();
    if (userAccountId.trim().isEmpty || cleanToken.isEmpty) {
      return;
    }

    if (_remoteUpsertFn != null) {
      await _remoteUpsertFn(token: cleanToken, platform: platform);
    } else if (_client != null) {
      await _client
          .schema(schema)
          .rpc(
            'upsert_user_device_token',
            params: {
              'p_token': cleanToken,
              'p_platform': platform.storageKey,
            },
          );
    }

    await saveCachedToken(cleanToken);
    debugPrint(
      '[PushToken] Dispositivo registrado (${DevicePushToken.redactToken(cleanToken)}, '
      'platform=${platform.storageKey}, schema=$schema)',
    );
  }

  @override
  Future<void> deleteToken({required String token}) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      return;
    }

    if (_remoteDeleteFn != null) {
      await _remoteDeleteFn(token: cleanToken);
    } else if (_client != null) {
      await _client
          .schema(schema)
          .from('user_device_tokens')
          .delete()
          .eq('token', cleanToken);
    }

    debugPrint(
      '[PushToken] Dispositivo eliminado remotamente (${DevicePushToken.redactToken(cleanToken)}, '
      'schema=$schema)',
    );
  }

  @override
  Future<String?> getCachedToken() async {
    try {
      final value = await storage.readString(cachedTokenStorageKey);
      final trimmed = value?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) return;
    await storage.writeString(cachedTokenStorageKey, trimmed);
  }

  @override
  Future<void> clearCachedToken() async {
    await storage.writeString(cachedTokenStorageKey, '');
  }

  @override
  Future<String?> getPendingRemovalToken() async {
    try {
      final value = await storage.readString(pendingRemovalTokenStorageKey);
      final trimmed = value?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> savePendingRemovalToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) return;
    await storage.writeString(pendingRemovalTokenStorageKey, trimmed);
  }

  @override
  Future<void> clearPendingRemovalToken() async {
    await storage.writeString(pendingRemovalTokenStorageKey, '');
  }
}
