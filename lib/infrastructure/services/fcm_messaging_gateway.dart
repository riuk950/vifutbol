import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/services/push_messaging_gateway.dart';

/// Concrete [PushMessagingGateway] backed by [FirebaseMessaging] and
/// [FlutterLocalNotificationsPlugin].
class FcmMessagingGateway implements PushMessagingGateway {
  FcmMessagingGateway({
    FirebaseMessaging? messaging,
    FlutterLocalNotificationsPlugin? localNotifications,
    this.channelName = 'Alertas de partidos y torneos',
    this.channelDescription =
        'Notificaciones en tiempo real de partidos asignados, goles, favoritos, solicitudes y noticias oficiales.',
  }) : _injectedMessaging = messaging,
       _localNotifications =
           localNotifications ?? FlutterLocalNotificationsPlugin();

  static const String highImportanceChannelId = 'vifutbol_high_importance';
  static const String androidNotificationIcon = '@drawable/ic_stat_vifutbol';

  final FirebaseMessaging? _injectedMessaging;
  final FlutterLocalNotificationsPlugin _localNotifications;
  final String channelName;
  final String channelDescription;

  final StreamController<PushNotificationPayload> _localTapController =
      StreamController<PushNotificationPayload>.broadcast();
  final StreamController<PushNotificationPayload> _mergedTapController =
      StreamController<PushNotificationPayload>.broadcast();

  StreamSubscription<RemoteMessage>? _fcmTapSub;
  StreamSubscription<PushNotificationPayload>? _localTapSub;
  bool _initialized = false;

  FirebaseMessaging? get _messaging {
    if (_injectedMessaging != null) return _injectedMessaging;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseMessaging.instance;
  }

  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;

    try {
      const androidSettings = AndroidInitializationSettings(
        androidNotificationIcon,
      );
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleLocalNotificationTap,
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            highImportanceChannelId,
            channelName,
            description: channelDescription,
            importance: Importance.high,
          ),
        );
      }
    } catch (e) {
      debugPrint('[FCM Gateway] Local notifications init omitida: $e');
    }

    final messaging = _messaging;
    if (messaging != null) {
      try {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      } catch (_) {}

      _fcmTapSub ??= FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _mergedTapController.add(_mapRemoteMessage(message));
      });
    }

    _localTapSub ??= _localTapController.stream.listen((payload) {
      _mergedTapController.add(payload);
    });
  }

  void _handleLocalNotificationTap(NotificationResponse response) {
    final rawPayload = response.payload?.trim() ?? '';
    if (rawPayload.isEmpty) return;
    try {
      final decoded = jsonDecode(rawPayload);
      if (decoded is Map<String, dynamic>) {
        _localTapController.add(PushNotificationPayload.fromDataMap(decoded));
      } else if (decoded is Map) {
        _localTapController.add(
          PushNotificationPayload.fromDataMap(Map<String, dynamic>.from(decoded)),
        );
      }
    } catch (e) {
      debugPrint('[FCM Gateway] Payload local inválido: $e');
    }
  }

  PushNotificationPayload _mapRemoteMessage(RemoteMessage message) {
    return PushNotificationPayload.fromDataMap(
      message.data,
      messageId: message.messageId,
      notificationTitle: message.notification?.title,
      notificationBody: message.notification?.body,
      now: message.sentTime?.toUtc(),
    );
  }

  @override
  Future<bool> isPermissionGranted() async {
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      final settings = await messaging.getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    await ensureInitialized();
    final messaging = _messaging;
    if (messaging == null) return false;
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> getToken() async {
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      final token = await messaging.getToken();
      final trimmed = token?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    final messaging = _messaging;
    if (messaging == null) return;
    try {
      await messaging.deleteToken();
    } catch (_) {}
  }

  @override
  Stream<String> get onTokenRefresh {
    final messaging = _messaging;
    if (messaging == null) return const Stream<String>.empty();
    return messaging.onTokenRefresh;
  }

  @override
  Stream<PushNotificationPayload> get onForegroundMessage {
    final messaging = _messaging;
    if (messaging == null) return const Stream<PushNotificationPayload>.empty();
    return FirebaseMessaging.onMessage.map(_mapRemoteMessage);
  }

  @override
  Stream<PushNotificationPayload> get onNotificationOpenedApp {
    unawaited(ensureInitialized());
    return _mergedTapController.stream;
  }

  @override
  Future<PushNotificationPayload?> getInitialNotification() async {
    await ensureInitialized();
    final messaging = _messaging;
    if (messaging == null) return null;
    try {
      final initial = await messaging.getInitialMessage();
      if (initial == null) return null;
      return _mapRemoteMessage(initial);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> showLocalNotification(PushNotificationPayload payload) async {
    await ensureInitialized();
    try {
      final encodedPayload = jsonEncode({
        'event_id': payload.eventId,
        'type': payload.rawType.isNotEmpty
            ? payload.rawType
            : payload.targetType.name,
        'title': payload.title,
        'body': payload.body,
        if (payload.matchId != null) 'match_id': payload.matchId,
        if (payload.tournamentId != null) 'tournament_id': payload.tournamentId,
        if (payload.newsId != null) 'news_id': payload.newsId,
        if (payload.teamId != null) 'team_id': payload.teamId,
        if (payload.recipientUserId != null)
          'recipient_user_id': payload.recipientUserId,
      });

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          highImportanceChannelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: androidNotificationIcon,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      await _localNotifications.show(
        payload.eventId.hashCode & 0x7fffffff,
        payload.title,
        payload.body,
        details,
        payload: encodedPayload,
      );
    } catch (e) {
      debugPrint('[FCM Gateway] Error mostrando notificación local: $e');
    }
  }

  void dispose() {
    _fcmTapSub?.cancel();
    _localTapSub?.cancel();
    _localTapController.close();
    _mergedTapController.close();
  }
}
