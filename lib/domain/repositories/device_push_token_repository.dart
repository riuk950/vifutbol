import 'package:vifutbol/domain/entities/device_push_token.dart';

/// Repository contract for remote device push token registration and offline
/// pending-removal reconciliation.
abstract class DevicePushTokenRepository {
  /// Registers or updates [token] for the authenticated [userAccountId].
  Future<void> upsertToken({
    required String userAccountId,
    required String token,
    required DevicePushPlatform platform,
  });

  /// Deletes [token] from remote storage.
  Future<void> deleteToken({required String token});

  /// Reads the last registered token cached locally for this device.
  Future<String?> getCachedToken();

  /// Stores [token] locally so sign-out can unregister the exact device.
  Future<void> saveCachedToken(String token);

  /// Clears the locally cached token.
  Future<void> clearCachedToken();

  /// Reads a token awaiting remote deletion after an offline sign-out.
  Future<String?> getPendingRemovalToken();

  /// Queues [token] locally for remote deletion on next online startup.
  Future<void> savePendingRemovalToken(String token);

  /// Clears any pending offline removal token once reconciled remotely.
  Future<void> clearPendingRemovalToken();
}
