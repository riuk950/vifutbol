import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/failures/app_failure.dart';
import '../../../l10n/app_localizations.dart';
import '../../design_system/kick_pulse_colors.dart';
import '../../design_system/kick_pulse_radii_spacing.dart';
import '../../design_system/widgets/kick_pulse_button.dart';

/// Dedicated hybrid verification view supporting both confirmation link return
/// and manual 6-digit numeric OTP code entry, plus 60-second resend cooldown.
class PendingEmailVerificationView extends StatefulWidget {
  const PendingEmailVerificationView({
    super.key = const Key('pending_email_verification_view'),
    required this.email,
    required this.remainingSeconds,
    required this.canResend,
    required this.isResending,
    required this.isVerifying,
    required this.resendSuccessNotice,
    this.lastFailure,
    required this.onVerifyCode,
    required this.onResendEmail,
    required this.onBackToAuth,
  });

  final String email;
  final int remainingSeconds;
  final bool canResend;
  final bool isResending;
  final bool isVerifying;
  final bool resendSuccessNotice;
  final AppFailure? lastFailure;
  final Future<void> Function(String code) onVerifyCode;
  final Future<void> Function() onResendEmail;
  final VoidCallback onBackToAuth;

  @override
  State<PendingEmailVerificationView> createState() =>
      _PendingEmailVerificationViewState();
}

class _PendingEmailVerificationViewState
    extends State<PendingEmailVerificationView> {
  final _codeFormKey = GlobalKey<FormState>();
  late final TextEditingController _codeController;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submitCode() async {
    if (!(_codeFormKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await widget.onVerifyCode(_codeController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final resendLabel = widget.remainingSeconds > 0
        ? l10n.authPendingVerificationResendCooldown(widget.remainingSeconds)
        : l10n.authPendingVerificationResendAction;

    return Form(
      key: _codeFormKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: KickPulseColors.accentPrimary.withAlpha(32),
                shape: BoxShape.circle,
                border: Border.all(
                  color: KickPulseColors.accentPrimary.withAlpha(120),
                ),
              ),
              child: const Icon(
                Icons.mark_email_unread_rounded,
                size: 32,
                color: KickPulseColors.accentPrimary,
              ),
            ),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          Text(
            l10n.authPendingVerificationTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: KickPulseColors.textPrimary,
            ),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          Text(
            l10n.authPendingVerificationSubtitle(widget.email),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: KickPulseColors.textMuted,
            ),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: KickPulseRadiiSpacing.spaceMd,
              vertical: KickPulseRadiiSpacing.spaceSm,
            ),
            decoration: BoxDecoration(
              color: KickPulseColors.surfaceBase,
              borderRadius: KickPulseRadiiSpacing.chipBorderRadius,
              border: Border.all(color: KickPulseColors.borderSubtle),
            ),
            child: Text(
              widget.email,
              key: const Key('pending_verification_email_text'),
              textAlign: TextAlign.center,
              softWrap: true,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: KickPulseColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          Text(
            l10n.authPendingVerificationSpamHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: KickPulseColors.textMuted,
            ),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceLg),

          if (widget.resendSuccessNotice) ...[
            Container(
              padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
              decoration: BoxDecoration(
                color: KickPulseColors.accentPrimary.withAlpha(32),
                borderRadius: KickPulseRadiiSpacing.chipBorderRadius,
                border: Border.all(color: KickPulseColors.accentPrimary),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: KickPulseColors.accentPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: KickPulseRadiiSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      l10n.authPendingVerificationResendSuccess,
                      style: const TextStyle(
                        color: KickPulseColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          ],

          if (widget.lastFailure != null) ...[
            Container(
              padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
              decoration: BoxDecoration(
                color: KickPulseColors.accentLive.withAlpha(40),
                borderRadius: KickPulseRadiiSpacing.chipBorderRadius,
                border: Border.all(color: KickPulseColors.accentLive),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: KickPulseColors.accentLive,
                    size: 20,
                  ),
                  const SizedBox(width: KickPulseRadiiSpacing.spaceSm),
                  Expanded(
                    child: Text(
                      widget.lastFailure!.message,
                      style: const TextStyle(
                        color: KickPulseColors.accentLive,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          ],

          TextFormField(
            key: const Key('pending_verification_code_input'),
            controller: _codeController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: const TextStyle(
              color: KickPulseColors.textPrimary,
              letterSpacing: 4,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              labelText: l10n.authPendingVerificationCodeLabel,
              hintText: l10n.authPendingVerificationCodeHint,
              prefixIcon: const Icon(Icons.pin_rounded),
            ),
            validator: (value) {
              final clean = (value ?? '').trim();
              if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
                return l10n.authPendingVerificationCodeInvalidError;
              }
              return null;
            },
            onFieldSubmitted: (_) => _submitCode(),
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

          KickPulseButton(
            key: const Key('pending_verification_verify_button'),
            label: l10n.authPendingVerificationCodeAction,
            isFullWidth: true,
            isLoading: widget.isVerifying,
            onPressed: widget.isVerifying ? null : _submitCode,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),

          KickPulseButton(
            key: const Key('pending_verification_resend_button'),
            label: resendLabel,
            variant: KickPulseButtonVariant.outline,
            isFullWidth: true,
            isLoading: widget.isResending,
            onPressed: widget.canResend ? widget.onResendEmail : null,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

          TextButton(
            key: const Key('pending_verification_back_button'),
            style: TextButton.styleFrom(
              minimumSize: const Size(44, 44),
              foregroundColor: KickPulseColors.textMuted,
            ),
            onPressed: widget.onBackToAuth,
            child: Text(
              l10n.authPendingVerificationBackAction,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
