import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/auth_flow_state.dart';
import 'package:vifutbol/domain/entities/auth_session.dart';
import 'package:vifutbol/domain/entities/push_notification_payload.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/services/push_navigation_policy.dart';

AuthFlowState _authenticatedState({
  required String userId,
  required UserRole role,
  bool isGuest = false,
}) {
  final now = DateTime.utc(2026, 12, 4);
  return AuthFlowState(
    status: AuthStatus.authenticated,
    session: AuthSession(
      sessionId: 'sess-1',
      sessionToken: 'jwt',
      authenticatedAt: now,
      user: UserAccount(
        id: userId,
        email: 'user@vifutbol.com',
        fullName: 'Test User',
        activeRole: role,
        authorizedRoles: {role},
        isGuestFan: isGuest,
      ),
    ),
  );
}

void main() {
  group('HU 32.1 PushNotificationPayload & PushNavigationPolicy', () {
    test('discards private targets and redirects to /auth when unauthenticated or guest', () {
      final refereePayload = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-1',
        'type': 'referee_match_assigned',
        'match_id': 'm-1',
      });

      final decision = PushNavigationPolicy.resolve(
        payload: refereePayload,
        authState: const AuthFlowState(status: AuthStatus.unauthenticated),
      );
      expect(decision, isA<RedirectToAuthDiscardingPrivate>());

      final guestDecision = PushNavigationPolicy.resolve(
        payload: refereePayload,
        authState: _authenticatedState(
          userId: 'guest',
          role: UserRole.fan,
          isGuest: true,
        ),
      );
      expect(guestDecision, isA<RedirectToAuthDiscardingPrivate>());
    });

    test('allows public news/match notifications when unauthenticated', () {
      final newsPayload = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-news-1',
        'type': 'news_published',
        'news_id': 'n-1',
      });

      final decision = PushNavigationPolicy.resolve(
        payload: newsPayload,
        authState: const AuthFlowState(status: AuthStatus.unauthenticated),
      );
      expect(decision, isA<OpenPushRoute>());
      expect((decision as OpenPushRoute).routePath, '/news');
    });

    test('routes referee assignment to /panel only for matching referee role', () {
      final payload = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-ref-1',
        'type': 'referee_match_assigned',
        'recipient_user_id': 'ref-1',
      });

      final allowed = PushNavigationPolicy.resolve(
        payload: payload,
        authState: _authenticatedState(userId: 'ref-1', role: UserRole.referee),
      );
      expect(allowed, isA<OpenPushRoute>());
      expect((allowed as OpenPushRoute).routePath, '/panel');

      final wrongRole = PushNavigationPolicy.resolve(
        payload: payload,
        authState: _authenticatedState(userId: 'ref-1', role: UserRole.fan),
      );
      expect(wrongRole, isA<FallbackToHomeWithNotice>());
      expect(
        (wrongRole as FallbackToHomeWithNotice).reason,
        PushFallbackNoticeReason.roleUnauthorized,
      );

      final wrongUser = PushNavigationPolicy.resolve(
        payload: payload,
        authState: _authenticatedState(
          userId: 'other-ref',
          role: UserRole.referee,
        ),
      );
      expect(wrongUser, isA<FallbackToHomeWithNotice>());
      expect(
        (wrongUser as FallbackToHomeWithNotice).reason,
        PushFallbackNoticeReason.roleUnauthorized,
      );
    });

    test('routes team_request to /profile/team-requests for player and falls back when resource missing', () {
      final validRequest = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-team-1',
        'type': 'team_request',
      });

      final playerRoute = PushNavigationPolicy.resolve(
        payload: validRequest,
        authState: _authenticatedState(userId: 'p-1', role: UserRole.player),
      );
      expect((playerRoute as OpenPushRoute).routePath, '/profile/team-requests');

      final deletedResource = PushNotificationPayload.fromDataMap({
        'event_id': 'evt-deleted-1',
        'type': 'match_started',
        'resource_exists': 'false',
      });
      final missingDecision = PushNavigationPolicy.resolve(
        payload: deletedResource,
        authState: _authenticatedState(userId: 'f-1', role: UserRole.fan),
      );
      expect(
        (missingDecision as FallbackToHomeWithNotice).reason,
        PushFallbackNoticeReason.resourceNotFound,
      );
    });
  });
}
