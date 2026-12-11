import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/entities/user_role.dart';

/// Reason codes for localized fallback notices when a push destination cannot
/// be opened directly.
enum PushFallbackNoticeReason {
  resourceNotFound,
  roleUnauthorized,
  invalidPayload,
}

/// Sealed navigation outcome produced by [PushNavigationPolicy.resolve].
sealed class PushNavigationDecision {
  const PushNavigationDecision();
}

/// Navigates directly to [routePath].
class OpenPushRoute extends PushNavigationDecision {
  final String routePath;

  const OpenPushRoute({required this.routePath});
}

/// Unauthenticated tap on a private notification: opens `/auth` and discards
/// the private destination.
class RedirectToAuthDiscardingPrivate extends PushNavigationDecision {
  const RedirectToAuthDiscardingPrivate();
}

/// Navigates safely to `/shell` and shows a brief localized Spanish SnackBar.
class FallbackToHomeWithNotice extends PushNavigationDecision {
  final PushFallbackNoticeReason reason;

  const FallbackToHomeWithNotice({required this.reason});
}

/// Pure domain policy resolving deep-link targets from [PushNotificationPayload]
/// against current [AuthFlowState], active role, and resource availability.
class PushNavigationPolicy {
  const PushNavigationPolicy._();

  static PushNavigationDecision resolve({
    required PushNotificationPayload payload,
    required AuthFlowState authState,
  }) {
    final isAuthenticated =
        authState.status == AuthStatus.authenticated &&
        authState.session != null &&
        !authState.session!.user.isGuestFan;

    if (!isAuthenticated) {
      if (payload.isPrivateResource) {
        return const RedirectToAuthDiscardingPrivate();
      }
      return switch (payload.targetType) {
        PushNotificationTargetType.matchDetail => const OpenPushRoute(
          routePath: '/matches',
        ),
        PushNotificationTargetType.competitionDetail => const OpenPushRoute(
          routePath: '/competitions',
        ),
        PushNotificationTargetType.newsFeed => const OpenPushRoute(
          routePath: '/news',
        ),
        PushNotificationTargetType.alertsTray ||
        PushNotificationTargetType.unknown => const OpenPushRoute(
          routePath: '/shell',
        ),
        PushNotificationTargetType.refereeMatchAssigned ||
        PushNotificationTargetType.teamRequests =>
          const RedirectToAuthDiscardingPrivate(),
      };
    }

    final user = authState.session!.user;
    if (payload.recipientUserId != null &&
        payload.recipientUserId!.trim().isNotEmpty &&
        payload.recipientUserId!.trim() != user.id) {
      return const FallbackToHomeWithNotice(
        reason: PushFallbackNoticeReason.roleUnauthorized,
      );
    }

    if (!payload.resourceExists) {
      return const FallbackToHomeWithNotice(
        reason: PushFallbackNoticeReason.resourceNotFound,
      );
    }

    switch (payload.targetType) {
      case PushNotificationTargetType.refereeMatchAssigned:
        if (user.activeRole != UserRole.referee) {
          return const FallbackToHomeWithNotice(
            reason: PushFallbackNoticeReason.roleUnauthorized,
          );
        }
        return const OpenPushRoute(routePath: '/panel');

      case PushNotificationTargetType.teamRequests:
        if (user.activeRole == UserRole.player) {
          return const OpenPushRoute(routePath: '/profile/team-requests');
        }
        if (user.activeRole == UserRole.coach) {
          return const OpenPushRoute(routePath: '/panel');
        }
        return const FallbackToHomeWithNotice(
          reason: PushFallbackNoticeReason.roleUnauthorized,
        );

      case PushNotificationTargetType.matchDetail:
        return const OpenPushRoute(routePath: '/matches');

      case PushNotificationTargetType.competitionDetail:
        return const OpenPushRoute(routePath: '/competitions');

      case PushNotificationTargetType.newsFeed:
        return const OpenPushRoute(routePath: '/news');

      case PushNotificationTargetType.alertsTray:
        return const OpenPushRoute(routePath: '/shell');

      case PushNotificationTargetType.unknown:
        return const FallbackToHomeWithNotice(
          reason: PushFallbackNoticeReason.invalidPayload,
        );
    }
  }
}
