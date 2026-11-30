import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_colors.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_radii_spacing.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_typography.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_button.dart';

/// Organizer actions gated by mandatory personal data and ID photo completion.
enum OrganizerRestrictedAction { createCompetition, publishNews }

/// Guided Spanish modal dialog shown when an Organizer attempts to create a
/// competition or publish news without completing their profile and ID photos.
class OrganizerProfileRequiredDialog extends StatelessWidget {
  const OrganizerProfileRequiredDialog({super.key, required this.action});

  final OrganizerRestrictedAction action;

  /// Displays the guided incomplete-profile modal and returns `true` when the
  /// user selects `"Completar perfil"`.
  static Future<bool?> show(
    BuildContext context, {
    required OrganizerRestrictedAction action,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => OrganizerProfileRequiredDialog(action: action),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = switch (action) {
      OrganizerRestrictedAction.createCompetition =>
        l10n.organizerProfileGateCompetitionMessage,
      OrganizerRestrictedAction.publishNews =>
        l10n.organizerProfileGateNewsMessage,
    };

    return AlertDialog(
      key: const Key('organizer_profile_required_dialog'),
      backgroundColor: KickPulseColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KickPulseRadiiSpacing.cardRadius),
      ),
      title: Row(
        children: [
          const Icon(
            Icons.badge_outlined,
            color: KickPulseColors.accentWarning,
            size: 24,
          ),
          const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
          Expanded(
            child: Text(
              l10n.organizerProfileGateDialogTitle,
              style: KickPulseTypography.cardTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Text(message, style: KickPulseTypography.bodyPrimary),
      ),
      actions: [
        TextButton(
          key: const Key('organizer_profile_gate_cancel_button'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            l10n.actionCancel,
            style: const TextStyle(color: KickPulseColors.textSecondary),
          ),
        ),
        KickPulseButton(
          key: const Key('organizer_profile_gate_complete_button'),
          label: l10n.organizerProfileGateCompleteAction,
          onPressed: () async {
            Navigator.of(context).pop(true);
          },
        ),
      ],
    );
  }
}

/// Returns `true` immediately when [isProfileComplete] is `true`.
///
/// Otherwise displays [OrganizerProfileRequiredDialog], navigates to
/// `/profile/organizer-personal-data` if confirmed, and returns `false` to
/// block the restricted creation flow.
Future<bool> ensureOrganizerProfileComplete(
  BuildContext context, {
  required bool isProfileComplete,
  required OrganizerRestrictedAction action,
}) async {
  if (isProfileComplete) return true;

  final shouldComplete = await OrganizerProfileRequiredDialog.show(
    context,
    action: action,
  );
  if (shouldComplete == true && context.mounted) {
    Navigator.of(context).pushNamed('/profile/organizer-personal-data');
  }
  return false;
}
