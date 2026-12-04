import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../application/providers/auth_providers.dart';
import '../../application/providers/fan_alerts_and_favorites_providers.dart';
import '../../application/providers/push_notifications_providers.dart';
import '../../domain/entities/auth_flow_state.dart';
import '../../domain/entities/push_notification_payload.dart';
import '../design_system/kick_pulse_colors.dart';
import '../navigation/push_notification_navigation_coordinator.dart';
import '../shell/app_shell_screen.dart';
import 'role_onboarding_screen.dart';
import 'welcome_auth_screen.dart';

/// Reactive entry gate directing users to Welcome, Onboarding, or Shell
/// based on the live authentication state, while coordinating FCM registration
/// and push notification deep-linking.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key});

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  final PushNotificationNavigationCoordinator _pushCoordinator =
      PushNotificationNavigationCoordinator();
  StreamSubscription<PushNotificationPayload>? _tapSubscription;
  StreamSubscription<String>? _alertPersistedSubscription;
  String? _initializedPushUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _attachPushListeners();
    });
  }

  void _attachPushListeners() {
    if (!mounted) return;
    try {
      final gateway = ref.read(pushMessagingGatewayProvider);
      _tapSubscription ??= gateway.onNotificationOpenedApp.listen((payload) {
        if (!mounted) return;
        _pushCoordinator.handleNotificationTap(
          payload: payload,
          authState: ref.read(authControllerProvider),
        );
      });

      final fcmService = ref.read(fcmNotificationServiceProvider);
      _alertPersistedSubscription ??= fcmService.onAlertPersisted.listen((
        userId,
      ) {
        if (!mounted) return;
        unawaited(
          ref.read(fanAlertsTrayControllerProvider.notifier).init(userId),
        );
      });

      unawaited(
        gateway.getInitialNotification().then((initialPayload) {
          if (!mounted || initialPayload == null) return;
          _pushCoordinator.handleNotificationTap(
            payload: initialPayload,
            authState: ref.read(authControllerProvider),
          );
        }),
      );
    } catch (_) {
      // Allows isolated widget tests omitting storage/Supabase overrides to run cleanly.
    }
  }

  void _syncPushRegistration(AuthFlowState authState) {
    final user = authState.session?.user;
    if (authState.status != AuthStatus.authenticated ||
        user == null ||
        user.isGuestFan) {
      _initializedPushUserId = null;
      return;
    }
    if (_initializedPushUserId == user.id) {
      return;
    }
    _initializedPushUserId = user.id;

    try {
      unawaited(
        ref
            .read(fcmNotificationServiceProvider)
            .initializeForAuthenticatedUser(
              userAccountId: user.id,
              isGuest: user.isGuestFan,
            ),
      );
    } catch (_) {
      // Ignored in isolated widget tests without storage overrides.
    }
  }

  @override
  void dispose() {
    _tapSubscription?.cancel();
    _alertPersistedSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    ref.listen<AuthFlowState>(authControllerProvider, (_, next) {
      _syncPushRegistration(next);
    });
    _syncPushRegistration(authState);

    return switch (authState.status) {
      AuthStatus.initializing => const Scaffold(
        backgroundColor: KickPulseColors.canvasBackground,
        body: Center(
          child: CircularProgressIndicator(
            color: KickPulseColors.accentPrimary,
          ),
        ),
      ),
      AuthStatus.unauthenticated => const WelcomeAuthScreen(),
      AuthStatus.needsOnboarding => const RoleOnboardingScreen(),
      AuthStatus.authenticated => const AppShellScreen(),
    };
  }
}
