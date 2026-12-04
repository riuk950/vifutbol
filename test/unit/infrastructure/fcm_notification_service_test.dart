import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/local_storage_status.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/repositories/local_storage_repository.dart';
import 'package:vifutbol/domain/services/push_messaging_gateway.dart';
import 'package:vifutbol/infrastructure/repositories/local_match_alerts_repository.dart';
import 'package:vifutbol/infrastructure/repositories/supabase_device_push_token_repository.dart';
import 'package:vifutbol/infrastructure/services/fcm_notification_service.dart';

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

class _FakePushMessagingGateway implements PushMessagingGateway {
  bool permissionGranted = false;
  bool requestPermissionResult = true;
  int requestPermissionCalls = 0;
  int deleteTokenCalls = 0;
  String? currentToken = 'fake-fcm-token-xyz';
  final List<PushNotificationPayload> shownLocal = [];

  final StreamController<String> refreshController =
      StreamController<String>.broadcast();
  final StreamController<PushNotificationPayload> foregroundController =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> openedController =
      StreamController<PushNotificationPayload>.broadcast();

  @override
  Future<bool> isPermissionGranted() async => permissionGranted;

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    permissionGranted = requestPermissionResult;
    return permissionGranted;
  }

  @override
  Future<String?> getToken() async => currentToken;

  @override
  Future<void> deleteToken() async {
    deleteTokenCalls++;
    currentToken = null;
  }

  @override
  Stream<String> get onTokenRefresh => refreshController.stream;

  @override
  Stream<PushNotificationPayload> get onForegroundMessage =>
      foregroundController.stream;

  @override
  Stream<PushNotificationPayload> get onNotificationOpenedApp =>
      openedController.stream;

  @override
  Future<PushNotificationPayload?> getInitialNotification() async => null;

  @override
  Future<void> showLocalNotification(PushNotificationPayload payload) async {
    shownLocal.add(payload);
  }

  Future<void> dispose() async {
    await refreshController.close();
    await foregroundController.close();
    await openedController.close();
  }
}

void main() {
  late _InMemoryLocalStorageRepository storage;
  late _FakePushMessagingGateway gateway;
  late LocalMatchAlertsRepository alertsRepo;

  setUp(() async {
    storage = _InMemoryLocalStorageRepository();
    await storage.initialize('test_fcm_service');
    gateway = _FakePushMessagingGateway();
    alertsRepo = LocalMatchAlertsRepository(storage: storage);
  });

  tearDown(() async {
    await gateway.dispose();
  });

  group('HU 32.1 FcmNotificationService', () {
    test('requests permission once for authenticated non-guest user, registers token, and skips guests', () async {
      final upserted = <String>[];
      final tokenRepo = SupabaseDevicePushTokenRepository(
        storage: storage,
        remoteUpsertFn: ({required token, required platform}) async {
          upserted.add(token);
        },
      );
      final service = FcmNotificationService(
        gateway: gateway,
        tokenRepository: tokenRepo,
        alertsRepository: alertsRepo,
        storage: storage,
      );

      // Guest users must never trigger permission prompt or register device token.
      await service.initializeForAuthenticatedUser(
        userAccountId: 'guest',
        isGuest: true,
      );
      expect(gateway.requestPermissionCalls, 0);
      expect(upserted, isEmpty);

      // Authenticated non-guest user gets prompted once and registers token.
      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-123',
        isGuest: false,
      );
      expect(gateway.requestPermissionCalls, 1);
      expect(upserted, ['fake-fcm-token-xyz']);

      // Rotating token updates remote storage automatically.
      gateway.refreshController.add('refreshed-fcm-token-999');
      await Future<void>.delayed(Duration.zero);
      expect(upserted, ['fake-fcm-token-xyz', 'refreshed-fcm-token-999']);

      await service.dispose();
    });

    test('does not re-prompt after user denial and keeps app functional', () async {
      gateway.requestPermissionResult = false;
      final tokenRepo = SupabaseDevicePushTokenRepository(storage: storage);
      final service = FcmNotificationService(
        gateway: gateway,
        tokenRepository: tokenRepo,
        alertsRepository: alertsRepo,
        storage: storage,
      );

      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-123',
        isGuest: false,
      );
      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-123',
        isGuest: false,
      );

      expect(gateway.requestPermissionCalls, 1);
      expect(await service.isPermissionGranted(), isFalse);
      await service.dispose();
    });

    test('deduplicates foreground pushes by eventId and refreshes internal tray', () async {
      gateway.permissionGranted = true;
      var trayRefreshCalls = 0;
      final tokenRepo = SupabaseDevicePushTokenRepository(storage: storage);
      final service = FcmNotificationService(
        gateway: gateway,
        tokenRepository: tokenRepo,
        alertsRepository: alertsRepo,
        storage: storage,
        onAlertsUpdated: (_) async {
          trayRefreshCalls++;
        },
      );

      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-123',
        isGuest: false,
      );

      final payload = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-goal-1',
        'type': 'goal_scored',
        'title': '¡Gol del equipo favorito!',
        'body': 'Atlético Norte 2 - 1 Real Sur',
        'match_id': 'match-9',
        'tournament_id': 'tourn-1',
      });

      gateway.foregroundController.add(payload);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Duplicate event must be suppressed.
      gateway.foregroundController.add(payload);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final stored = await alertsRepo.loadAlerts('user-123', tournamentId: 'tourn-1');
      expect(stored.length, 1);
      expect(stored.first.id, 'evt-goal-1');
      expect(gateway.shownLocal.length, 1);
      expect(trayRefreshCalls, 1);

      await service.dispose();
    });

    test('queues pending removal offline on sign-out and reconciles on next online startup', () async {
      gateway.permissionGranted = true;
      var failDelete = true;
      final deleted = <String>[];
      final tokenRepo = SupabaseDevicePushTokenRepository(
        storage: storage,
        remoteDeleteFn: ({required token}) async {
          if (failDelete) throw Exception('offline');
          deleted.add(token);
        },
      );
      final service = FcmNotificationService(
        gateway: gateway,
        tokenRepository: tokenRepo,
        alertsRepository: alertsRepo,
        storage: storage,
      );

      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-123',
        isGuest: false,
      );
      await service.unregisterCurrentDevice();

      expect(gateway.deleteTokenCalls, 1);
      expect(await tokenRepo.getPendingRemovalToken(), 'fake-fcm-token-xyz');
      expect(deleted, isEmpty);

      // Next online startup reconciles pending removal.
      failDelete = false;
      gateway.currentToken = 'new-fcm-token-abc';
      await service.initializeForAuthenticatedUser(
        userAccountId: 'user-456',
        isGuest: false,
      );

      expect(deleted, ['fake-fcm-token-xyz']);
      expect(await tokenRepo.getPendingRemovalToken(), isNull);
      await service.dispose();
    });
  });
}
