import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/services/push_navigation_policy.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/navigation/app_router.dart';

/// Executes [PushNavigationDecision] via [AppRouter.navigatorKey] with
/// duplicate-tap suppression and localized Spanish SnackBar notices.
class PushNotificationNavigationCoordinator {
  String? _lastHandledEventId;

  void handleNotificationTap({
    required PushNotificationPayload payload,
    required AuthFlowState authState,
  }) {
    if (_lastHandledEventId == payload.eventId) {
      return;
    }
    _lastHandledEventId = payload.eventId;

    final decision = PushNavigationPolicy.resolve(
      payload: payload,
      authState: authState,
    );

    final navigator = AppRouter.navigatorKey.currentState;
    if (navigator == null) return;

    switch (decision) {
      case RedirectToAuthDiscardingPrivate():
        navigator.pushNamedAndRemoveUntil('/auth', (route) => false);
      case OpenPushRoute(:final routePath):
        if (routePath == '/shell' ||
            routePath == '/matches' ||
            routePath == '/news') {
          navigator.pushNamedAndRemoveUntil(routePath, (route) => false);
        } else {
          navigator.pushNamed(routePath);
        }
      case FallbackToHomeWithNotice(:final reason):
        navigator.pushNamedAndRemoveUntil('/shell', (route) => false);
        final messenger = AppRouter.scaffoldMessengerKey.currentState;
        final context = AppRouter.navigatorKey.currentContext;
        if (messenger != null && context != null) {
          final l10n = AppLocalizations.of(context);
          final text = switch (reason) {
            PushFallbackNoticeReason.resourceNotFound =>
              l10n.pushFallbackResourceUnavailable,
            PushFallbackNoticeReason.roleUnauthorized =>
              l10n.pushFallbackRoleUnauthorized,
            PushFallbackNoticeReason.invalidPayload =>
              l10n.pushFallbackInvalidTarget,
          };
          messenger.showSnackBar(SnackBar(content: Text(text)));
        }
    }
  }
}
