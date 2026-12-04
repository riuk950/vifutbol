import 'package:vifutbol/domain/entities/push_notification_payload.dart';

/// Injectable port abstracting native push messaging (FCM) and foreground
/// local notification rendering so application/service logic stays testable
/// without platform channels.
abstract class PushMessagingGateway {
  /// Returns true when OS notification permissions are currently granted.
  Future<bool> isPermissionGranted();

  /// Requests native OS notification permissions; returns true if granted.
  Future<bool> requestPermission();

  /// Returns the current device push token or null when unavailable.
  Future<String?> getToken();

  /// Invalidates the local device push token so the device stops receiving pushes.
  Future<void> deleteToken();

  /// Emits refreshed push tokens whenever the OS or messaging SDK rotates them.
  Stream<String> get onTokenRefresh;

  /// Emits payloads arriving while the app is open in the foreground.
  Stream<PushNotificationPayload> get onForegroundMessage;

  /// Emits payloads when the user taps a notification (both OS background taps
  /// and foreground local notification taps).
  Stream<PushNotificationPayload> get onNotificationOpenedApp;

  /// Returns the initial payload if the app was launched from terminated state
  /// by tapping a notification.
  Future<PushNotificationPayload?> getInitialNotification();

  /// Displays a non-intrusive high-importance local banner in foreground.
  Future<void> showLocalNotification(PushNotificationPayload payload);
}
