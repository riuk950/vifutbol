import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vifutbol/application/providers/fan_alerts_and_favorites_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/supabase_providers.dart';
import 'package:vifutbol/application/providers/sync_providers.dart';
import 'package:vifutbol/domain/repositories/device_push_token_repository.dart';
import 'package:vifutbol/domain/services/push_messaging_gateway.dart';
import 'package:vifutbol/infrastructure/repositories/supabase_device_push_token_repository.dart';
import 'package:vifutbol/infrastructure/services/fcm_messaging_gateway.dart';
import 'package:vifutbol/infrastructure/services/fcm_notification_service.dart';
import 'package:vifutbol/infrastructure/services/local_notification_service.dart';

/// Repository provider persisting FCM device tokens in `<schema>.user_device_tokens`
/// alongside offline pending-removal state.
final devicePushTokenRepositoryProvider = Provider<DevicePushTokenRepository>((
  ref,
) {
  final storage = ref.watch(localStorageRepositoryProvider);
  final config = ref.watch(environmentConfigProvider);
  final useRemote = ref.watch(isRemoteCloudSyncEnabledProvider);
  final client = ref.watch(supabaseClientProvider);

  return SupabaseDevicePushTokenRepository(
    storage: storage,
    client: useRemote ? client : null,
    schema: config.supabase.schema,
  );
});

/// Injectable native push messaging gateway provider.
final pushMessagingGatewayProvider = Provider<PushMessagingGateway>((ref) {
  final gateway = FcmMessagingGateway();
  ref.onDispose(gateway.dispose);
  return gateway;
});

/// Primary [FcmNotificationService] provider coordinating OS permissions,
/// remote token registration/refresh/cleanup, and foreground tray sync.
final fcmNotificationServiceProvider = Provider<FcmNotificationService>((ref) {
  final gateway = ref.watch(pushMessagingGatewayProvider);
  final tokenRepo = ref.watch(devicePushTokenRepositoryProvider);
  final alertsRepo = ref.watch(matchAlertsRepositoryProvider);
  final storage = ref.watch(localStorageRepositoryProvider);

  final service = FcmNotificationService(
    gateway: gateway,
    tokenRepository: tokenRepo,
    alertsRepository: alertsRepo,
    storage: storage,
    fallbackService: LocalNotificationService(
      storage: storage,
      alertsRepository: alertsRepo,
    ),
  );
  ref.onDispose(service.dispose);
  return service;
});
