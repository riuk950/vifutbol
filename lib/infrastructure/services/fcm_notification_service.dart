import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:vifutbol/domain/entities/device_push_token.dart';
import 'package:vifutbol/domain/entities/match_live_alert.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/repositories/device_push_token_repository.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/repositories/match_alerts_repository.dart';
import 'package:vifutbol/domain/services/notification_service.dart';
import 'package:vifutbol/domain/services/push_messaging_gateway.dart';

/// Production/DEV FCM implementation of [NotificationService] managing:
/// - single-prompt OS notification permission for authenticated non-guest users,
/// - remote token registration, refresh, and offline-resilient unregistration,
/// - foreground alert deduplication & internal tray synchronization.
class FcmNotificationService implements NotificationService {
  FcmNotificationService({
    required this.gateway,
    required this.tokenRepository,
    required this.alertsRepository,
    required this.storage,
    this.fallbackService,
    DevicePushPlatform? currentPlatform,
    this.onAlertsUpdated,
  }) : currentPlatform = currentPlatform ?? _detectPlatform();

  static const String permissionPromptedKey =
      'vifutbol.fcm_permission_prompted.v1';

  final PushMessagingGateway gateway;
  final DevicePushTokenRepository tokenRepository;
  final MatchAlertsRepository alertsRepository;
  final LocalStorageRepository storage;
  final NotificationService? fallbackService;
  final DevicePushPlatform currentPlatform;
  final Future<void> Function(String userId)? onAlertsUpdated;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<PushNotificationPayload>? _foregroundMessageSub;
  final StreamController<String> _alertsUpdatedController =
      StreamController<String>.broadcast();
  String? _activeUserId;
  bool _isDisposed = false;

  /// Emits the user ID whenever a foreground push alert is persisted cleanly.
  Stream<String> get onAlertPersisted => _alertsUpdatedController.stream;

  static DevicePushPlatform _detectPlatform() {
    if (kIsWeb) return DevicePushPlatform.web;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return DevicePushPlatform.ios;
    }
    return DevicePushPlatform.android;
  }

  @override
  Future<bool> isPermissionGranted() async {
    final granted = await gateway.isPermissionGranted();
    if (granted) return true;
    if (fallbackService != null) {
      return fallbackService!.isPermissionGranted();
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    await _safeWriteString(permissionPromptedKey, 'true');
    final granted = await gateway.requestPermission();
    return granted;
  }

  Future<String?> _safeReadString(String key) async {
    try {
      final dynamic result = storage.readString(key);
      if (result is Future) {
        return await result as String?;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeWriteString(String key, String value) async {
    try {
      final dynamic result = storage.writeString(key, value);
      if (result is Future) {
        await result;
      }
    } catch (_) {}
  }

  @override
  Future<void> dispatchAlert(MatchLiveAlert alert) async {
    await alertsRepository.saveAlert(alert);
    final hasPermission = await isPermissionGranted();
    if (hasPermission) {
      await gateway.showLocalNotification(
        PushNotificationPayload(
          eventId: alert.id,
          targetType: PushNotificationTargetType.fromRaw(alert.type.name),
          title: alert.title,
          body: alert.message,
          matchId: alert.matchId.isEmpty ? null : alert.matchId,
          tournamentId: alert.tournamentId,
          recipientUserId: alert.recipientUserId,
          rawType: alert.type.name,
          receivedAt: alert.timestamp,
        ),
      );
    }
  }

  /// Initializes push token registration and foreground listeners for an
  /// authenticated non-guest account.
  Future<void> initializeForAuthenticatedUser({
    required String userAccountId,
    required bool isGuest,
  }) async {
    if (_isDisposed || isGuest || userAccountId.trim().isEmpty) {
      return;
    }

    _activeUserId = userAccountId.trim();

    // 1. Reconcile any token queued for removal during an offline sign-out.
    await _reconcilePendingRemoval();

    // 2. Ask OS permission automatically at most once per device (Clarification Q2).
    var granted = await gateway.isPermissionGranted();
    if (!granted) {
      final alreadyPrompted =
          (await _safeReadString(permissionPromptedKey)) == 'true';
      if (!alreadyPrompted) {
        granted = await requestPermission();
      }
    }

    // 3. Always attach foreground listener? Even if denied, keep app functional;
    //    if granted, register token & listen for rotations and foreground pushes.
    if (!granted) {
      return;
    }

    await _registerCurrentToken(userAccountId: _activeUserId!);

    _tokenRefreshSub ??= gateway.onTokenRefresh.listen((newToken) async {
      final activeId = _activeUserId;
      if (activeId == null || activeId.isEmpty || newToken.trim().isEmpty) {
        return;
      }
      try {
        await tokenRepository.upsertToken(
          userAccountId: activeId,
          token: newToken.trim(),
          platform: currentPlatform,
        );
      } catch (e) {
        debugPrint('[FCM Service] Error actualizando token renovado: $e');
      }
    });

    _foregroundMessageSub ??= gateway.onForegroundMessage.listen(
      _handleForegroundPayload,
    );
  }

  Future<void> _registerCurrentToken({required String userAccountId}) async {
    try {
      final token = await gateway.getToken();
      if (token == null || token.trim().isEmpty) return;
      await tokenRepository.upsertToken(
        userAccountId: userAccountId,
        token: token.trim(),
        platform: currentPlatform,
      );
    } catch (e) {
      debugPrint('[FCM Service] Registro remoto diferido/fallido: $e');
    }
  }

  Future<void> _reconcilePendingRemoval() async {
    final pending = await tokenRepository.getPendingRemovalToken();
    if (pending == null || pending.isEmpty) return;
    try {
      await tokenRepository.deleteToken(token: pending);
      await tokenRepository.clearPendingRemovalToken();
    } catch (_) {
      // Keeps pending token for next online startup.
    }
  }

  Future<void> _handleForegroundPayload(
    PushNotificationPayload payload,
  ) async {
    final userId = _activeUserId ?? payload.recipientUserId ?? 'guest';
    final alert = payload.toMatchLiveAlert();

    // Deduplicate by eventId against existing alerts for this user/tournament.
    var alreadyExists = false;
    try {
      final existing = await alertsRepository.loadAlerts(
        userId,
        tournamentId: alert.tournamentId,
      );
      alreadyExists = existing.any((item) => item.id == alert.id);
    } catch (_) {
      alreadyExists = false;
    }

    if (alreadyExists) {
      return;
    }

    try {
      await alertsRepository.saveAlert(alert);
    } catch (e) {
      debugPrint('[FCM Service] Error guardando alerta interna: $e');
    }

    if (!_alertsUpdatedController.isClosed) {
      _alertsUpdatedController.add(userId);
    }
    if (onAlertsUpdated != null) {
      try {
        await onAlertsUpdated!(userId);
      } catch (_) {}
    }

    final hasPermission = await gateway.isPermissionGranted();
    if (hasPermission) {
      await gateway.showLocalNotification(payload);
    }
  }

  /// Unregisters this device from remote push storage and invalidates the local
  /// FCM token during sign-out or cascade account deletion (never blocks logout).
  Future<void> unregisterCurrentDevice() async {
    _activeUserId = null;
    final tokenToDelete =
        (await tokenRepository.getCachedToken()) ?? (await gateway.getToken());

    if (tokenToDelete != null && tokenToDelete.trim().isNotEmpty) {
      final cleanToken = tokenToDelete.trim();
      try {
        await tokenRepository
            .deleteToken(token: cleanToken)
            .timeout(const Duration(seconds: 3));
        await tokenRepository.clearPendingRemovalToken();
      } catch (_) {
        await tokenRepository.savePendingRemovalToken(cleanToken);
      }
    }

    await tokenRepository.clearCachedToken();
    try {
      await gateway.deleteToken();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _isDisposed = true;
    await _tokenRefreshSub?.cancel();
    await _foregroundMessageSub?.cancel();
    _tokenRefreshSub = null;
    _foregroundMessageSub = null;
    await _alertsUpdatedController.close();
  }
}
