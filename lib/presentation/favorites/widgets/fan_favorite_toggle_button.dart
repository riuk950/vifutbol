import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/application/controllers/fan_entity_favorites_controller.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/fan_entity_favorites_providers.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_colors.dart';

/// Reusable follow/unfollow action exclusive to the Fan role:
/// - Authenticated non-guest [UserRole.fan]: interactive heart button with
///   optimistic update and single-flight protection.
/// - Guest [UserRole.fan]: displays a Spanish sign-in prompt SnackBar with 0 writes.
/// - Non-Fan roles (or unauthenticated default): hidden (`SizedBox.shrink()`).
class FanFavoriteToggleButton extends ConsumerWidget {
  const FanFavoriteToggleButton({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.targetName,
    this.targetSubtitle,
    this.targetAvatarUrl,
    this.compact = false,
  });

  final FanFavoriteTargetType targetType;
  final String targetId;
  final String targetName;
  final String? targetSubtitle;
  final String? targetAvatarUrl;
  final bool compact;

  bool _isMissingOverride(Object error) {
    return error is UnimplementedError ||
        error.toString().contains('ProviderScope override');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final UserAccount? user;
    final UserRole activeRole;
    try {
      user = ref.watch(authControllerProvider).session?.user;
      activeRole = ref.watch(activeUserRoleProvider);
    } catch (error) {
      if (_isMissingOverride(error)) return const SizedBox.shrink();
      rethrow;
    }

    final isVisitor =
        (user != null && user.isGuestFan) ||
        (user == null && activeRole == UserRole.fan);
    final isAuthenticatedFan =
        user != null && !user.isGuestFan && user.activeRole == UserRole.fan;

    if (!isVisitor && !isAuthenticatedFan) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final key = Key('fan_favorite_toggle_${targetType.code}_$targetId');

    if (isVisitor) {
      return IconButton(
        key: key,
        icon: const Icon(
          Icons.favorite_border,
          color: KickPulseColors.textSecondary,
        ),
        iconSize: compact ? 20 : 24,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        tooltip: l10n.favoritesFollowAction,
        onPressed: () {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(l10n.favoritesGuestLoginPrompt),
                backgroundColor: KickPulseColors.accentWarning,
                action: SnackBarAction(
                  key: const Key('favorites_guest_login_snack_action'),
                  label: l10n.favoritesGuestLoginAction,
                  textColor: KickPulseColors.surfaceBase,
                  onPressed: () => Navigator.of(context).pushNamed('/auth'),
                ),
              ),
            );
        },
      );
    }

    final FanEntityFavoritesState favState;
    try {
      favState = ref.watch(fanEntityFavoritesControllerProvider);
    } catch (error) {
      if (_isMissingOverride(error)) return const SizedBox.shrink();
      rethrow;
    }
    final isFavorite = favState.isFavorite(targetType, targetId);
    final isBusy = favState.isTargetInFlight(targetType, targetId);

    return IconButton(
      key: key,
      icon: Icon(
        isFavorite ? Icons.favorite : Icons.favorite_border,
        color: isFavorite
            ? KickPulseColors.accentLive
            : KickPulseColors.textSecondary,
      ),
      iconSize: compact ? 20 : 24,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      tooltip: isFavorite
          ? l10n.favoritesUnfollowAction
          : l10n.favoritesFollowAction,
      onPressed: isBusy
          ? null
          : () async {
              final nowFavorite = await ref
                  .read(fanEntityFavoritesControllerProvider.notifier)
                  .toggleFavorite(
                    targetType: targetType,
                    targetId: targetId,
                    targetName: targetName,
                    targetSubtitle: targetSubtitle,
                    targetAvatarUrl: targetAvatarUrl,
                  );
              if (!context.mounted || nowFavorite == null) return;
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      nowFavorite
                          ? l10n.favoritesAddedFeedback
                          : l10n.favoritesRemovedFeedback,
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
            },
    );
  }
}
