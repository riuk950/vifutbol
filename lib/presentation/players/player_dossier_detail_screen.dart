import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
import 'package:vifutbol/application/providers/player_dossier_providers.dart';
import 'package:vifutbol/domain/entities/detailed_football_position.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/services/player_dossier_visibility_policy.dart';
import 'package:vifutbol/domain/services/player_personal_data_utils.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_colors.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_radii_spacing.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_typography.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_card.dart';
import 'package:vifutbol/presentation/favorites/widgets/fan_favorite_toggle_button.dart';

/// Read-only Player Dossier screen enforcing RBAC visibility rules:
/// - Organizer & Coach: full identity, demographics, tactical profile, and signed dual-side ID.
/// - Other roles (Fan, Referee, other Players): restricted view hiding documentId, contact, and ID photos.
class PlayerDossierDetailScreen extends ConsumerWidget {
  const PlayerDossierDetailScreen({
    super.key,
    required this.initialDossier,
  });

  final PlayerDossier initialDossier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final observerRole = ref.watch(activeUserRoleProvider);
    final dossierAsync = ref.watch(playerDossierProvider(initialDossier));
    final dossier = (dossierAsync.valueOrNull ?? initialDossier)
        .sanitizedForRole(observerRole);

    final canSeeSensitive =
        PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(observerRole);
    final canSeeDocs =
        PlayerDossierVisibilityPolicy.canViewOfficialDocuments(observerRole);

    return Scaffold(
      backgroundColor: KickPulseColors.canvasBackground,
      appBar: AppBar(
        backgroundColor: KickPulseColors.canvasBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: KickPulseColors.textPrimary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          l10n.playerDossierTitle,
          style: KickPulseTypography.screenTitle,
        ),
        actions: [
          FanFavoriteToggleButton(
            targetType: FanFavoriteTargetType.player,
            targetId: dossier.playerId,
            targetName: dossier.fullName,
            targetSubtitle: dossier.teamName,
            targetAvatarUrl: dossier.photoUrl,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          key: const Key('player_dossier_scroll_view'),
          padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderCard(context, dossier, canSeeSensitive, l10n),
              const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
              _buildDemographicsCard(context, dossier, l10n),
              const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
              _buildTacticalCard(context, dossier, l10n),
              if (canSeeDocs) ...[
                const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                _buildDocumentationCard(context, dossier, l10n),
              ],
              const SizedBox(height: KickPulseRadiiSpacing.spaceXl),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(
    BuildContext context,
    PlayerDossier dossier,
    bool canSeeSensitive,
    AppLocalizations l10n,
  ) {
    final photo = dossier.photoUrl;
    ImageProvider? imageProvider;
    if (photo != null && photo.trim().isNotEmpty) {
      if (photo.startsWith('http://') || photo.startsWith('https://')) {
        imageProvider = NetworkImage(photo);
      } else {
        final localFile = File(photo);
        if (localFile.existsSync()) {
          imageProvider = FileImage(localFile);
        }
      }
    }

    final ageText = dossier.birthDate != null
        ? l10n.playerSummaryAgeFormat(
            PlayerPersonalDataUtils.calculateAge(dossier.birthDate!),
          )
        : l10n.playerSummaryAgeUnknown;

    return KickPulseCard(
      key: const Key('player_dossier_header_card'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            key: const Key('player_dossier_avatar'),
            radius: 34,
            backgroundColor: KickPulseColors.surfaceSubtle,
            backgroundImage: imageProvider,
            onBackgroundImageError: imageProvider != null ? (_, _) {} : null,
            child: imageProvider == null
                ? const Icon(
                    Icons.person_outline,
                    color: KickPulseColors.accentPrimary,
                    size: 36,
                  )
                : null,
          ),
          const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dossier.fullName,
                  key: const Key('player_dossier_full_name'),
                  style: KickPulseTypography.cardTitle,
                ),
                if (dossier.teamName != null &&
                    dossier.teamName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    dossier.teamName!,
                    style: KickPulseTypography.captionMeta.copyWith(
                      color: KickPulseColors.accentElectric,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  ageText,
                  key: const Key('player_dossier_age'),
                  style: const TextStyle(
                    color: KickPulseColors.accentPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (canSeeSensitive) ...[
                  const SizedBox(height: 4),
                  Text(
                    dossier.documentId != null &&
                            dossier.documentId!.trim().isNotEmpty
                        ? 'CC: ${dossier.documentId}'
                        : 'CC: ${l10n.playerDossierNotRegistered}',
                    key: const Key('player_dossier_document_id'),
                    style: KickPulseTypography.captionMeta,
                  ),
                  if (dossier.phone != null &&
                      dossier.phone!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.playerDossierPhoneLabel}: ${dossier.phone}',
                      key: const Key('player_dossier_phone'),
                      style: KickPulseTypography.captionMeta,
                    ),
                  ],
                  if (dossier.email != null &&
                      dossier.email!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${l10n.playerDossierEmailLabel}: ${dossier.email}',
                      key: const Key('player_dossier_email'),
                      style: KickPulseTypography.captionMeta,
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDemographicsCard(
    BuildContext context,
    PlayerDossier dossier,
    AppLocalizations l10n,
  ) {
    final birthDate = dossier.birthDate;
    final formattedBirthDate = birthDate != null
        ? '${birthDate.day.toString().padLeft(2, '0')}/${birthDate.month.toString().padLeft(2, '0')}/${birthDate.year}'
        : l10n.playerDossierNotRegistered;

    return KickPulseCard(
      key: const Key('player_dossier_demographics_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.playerSummaryDemographicsTitle,
            style: KickPulseTypography.sectionHeader,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          const Divider(height: 1, color: KickPulseColors.borderSubtle),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          _buildDetailRow(
            l10n.playerSummarySexLabel,
            _formatSex(l10n, dossier.sex),
          ),
          _buildDetailRow(l10n.playerSummaryBirthDateLabel, formattedBirthDate),
          _buildDetailRow(
            l10n.playerSummaryBloodTypeLabel,
            dossier.bloodType ?? l10n.playerDossierNotRegistered,
          ),
          _buildDetailRow(
            l10n.playerSummaryDepartmentLabel,
            dossier.department ?? l10n.playerDossierNotRegistered,
          ),
          _buildDetailRow(
            l10n.playerSummaryMunicipalityLabel,
            dossier.municipality ?? l10n.playerDossierNotRegistered,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                color: KickPulseColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: KickPulseRadiiSpacing.spaceSm),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: KickPulseTypography.bodyPrimary.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTacticalCard(
    BuildContext context,
    PlayerDossier dossier,
    AppLocalizations l10n,
  ) {
    return KickPulseCard(
      key: const Key('player_dossier_tactical_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.playerSummaryTacticalTitle,
            style: KickPulseTypography.sectionHeader,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          const Divider(height: 1, color: KickPulseColors.borderSubtle),
          const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
          Text(
            l10n.playerSummaryPrimaryPositionLabel,
            style: KickPulseTypography.captionMeta,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceXs),
          Chip(
            label: Text(
              _primaryPositionLabel(l10n, dossier.primaryPosition),
              style: const TextStyle(
                color: KickPulseColors.accentPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            backgroundColor: KickPulseColors.accentPrimary.withAlpha(36),
            side: const BorderSide(color: KickPulseColors.accentPrimary),
          ),
          if (dossier.secondaryPositions.isNotEmpty) ...[
            const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
            Text(
              l10n.playerSummarySecondaryPositionsLabel,
              style: KickPulseTypography.captionMeta,
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceXs),
            Wrap(
              spacing: KickPulseRadiiSpacing.spaceXs,
              runSpacing: KickPulseRadiiSpacing.spaceXs,
              children: dossier.secondaryPositions
                  .map(
                    (code) => Chip(
                      label: Text(
                        _secondaryPositionLabel(code),
                        style: const TextStyle(
                          color: KickPulseColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                      backgroundColor: KickPulseColors.surfaceSubtle,
                      side: const BorderSide(
                        color: KickPulseColors.borderSubtle,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDocumentationCard(
    BuildContext context,
    PlayerDossier dossier,
    AppLocalizations l10n,
  ) {
    return KickPulseCard(
      key: const Key('player_dossier_documentation_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.playerSummaryDocumentationTitle,
            style: KickPulseTypography.sectionHeader,
          ),
          const SizedBox(height: 2),
          Text(
            l10n.playerSummaryDocumentationSubtitle,
            style: KickPulseTypography.captionMeta,
          ),
          const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          const Divider(height: 1, color: KickPulseColors.borderSubtle),
          const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          Row(
            children: [
              Expanded(
                child: _DossierDocumentTile(
                  title: l10n.playerSummaryFrontDocLabel,
                  storagePath: dossier.documentFrontUrl,
                  thumbnailKey: const Key('player_dossier_front_doc_thumbnail'),
                  emptyKey: const Key('player_dossier_front_doc_empty'),
                ),
              ),
              const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
              Expanded(
                child: _DossierDocumentTile(
                  title: l10n.playerSummaryBackDocLabel,
                  storagePath: dossier.documentBackUrl,
                  thumbnailKey: const Key('player_dossier_back_doc_thumbnail'),
                  emptyKey: const Key('player_dossier_back_doc_empty'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSex(AppLocalizations l10n, String? sex) {
    if (sex == null || sex.trim().isEmpty) {
      return l10n.playerDossierNotRegistered;
    }
    return switch (sex.trim().toLowerCase()) {
      'm' || 'masculino' => l10n.playerPersonalDataSexMale,
      'f' || 'femenino' => l10n.playerPersonalDataSexFemale,
      'o' || 'otro' => l10n.playerPersonalDataSexOther,
      _ => sex,
    };
  }

  String _primaryPositionLabel(AppLocalizations l10n, PlayerPosition pos) {
    return switch (pos) {
      PlayerPosition.goalkeeper => l10n.teamSquadPositionGoalkeeper,
      PlayerPosition.defender => l10n.teamSquadPositionDefender,
      PlayerPosition.midfielder => l10n.teamSquadPositionMidfielder,
      PlayerPosition.forward => l10n.teamSquadPositionForward,
    };
  }

  String _secondaryPositionLabel(String code) {
    final matched = DetailedFootballPosition.values.where(
      (p) => p.code == code || p.name == code,
    );
    if (matched.isNotEmpty) {
      return matched.first.code;
    }
    return code;
  }
}

class _DossierDocumentTile extends ConsumerStatefulWidget {
  const _DossierDocumentTile({
    required this.title,
    required this.storagePath,
    required this.thumbnailKey,
    required this.emptyKey,
  });

  final String title;
  final String? storagePath;
  final Key thumbnailKey;
  final Key emptyKey;

  @override
  ConsumerState<_DossierDocumentTile> createState() =>
      _DossierDocumentTileState();
}

class _DossierDocumentTileState extends ConsumerState<_DossierDocumentTile> {
  Future<String?>? _signedUrlFuture;

  @override
  void initState() {
    super.initState();
    _initSignedUrl();
  }

  @override
  void didUpdateWidget(covariant _DossierDocumentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storagePath != widget.storagePath) {
      _initSignedUrl();
    }
  }

  void _initSignedUrl() {
    final path = widget.storagePath?.trim();
    if (path == null || path.isEmpty) {
      _signedUrlFuture = null;
      return;
    }
    if (path.startsWith('http://') ||
        path.startsWith('https://') ||
        !path.contains('/')) {
      _signedUrlFuture = Future.value(path);
      return;
    }
    final localFile = File(path);
    if (localFile.existsSync()) {
      _signedUrlFuture = Future.value(path);
      return;
    }
    _signedUrlFuture = ref
        .read(documentStorageRepositoryProvider)
        .getSignedDocumentUrl(storagePath: path);
  }

  void _retry() {
    setState(_initSignedUrl);
  }

  void _openZoomDialog(BuildContext context, String resolvedPath) {
    final isNetwork =
        resolvedPath.startsWith('http://') ||
        resolvedPath.startsWith('https://');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: KickPulseColors.canvasBackground,
        insetPadding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: KickPulseRadiiSpacing.spaceMd,
                vertical: KickPulseRadiiSpacing.spaceSm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: KickPulseTypography.cardTitle,
                    ),
                  ),
                  IconButton(
                    key: const Key('player_dossier_zoom_close_button'),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(
                      Icons.close,
                      color: KickPulseColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                key: const Key('player_dossier_zoom_viewer'),
                minScale: 1.0,
                maxScale: 4.0,
                child: isNetwork
                    ? Image.network(resolvedPath, fit: BoxFit.contain)
                    : Image.file(File(resolvedPath), fit: BoxFit.contain),
              ),
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final path = widget.storagePath?.trim();
    if (path == null || path.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.title, style: KickPulseTypography.captionMeta),
          const SizedBox(height: KickPulseRadiiSpacing.spaceXs),
          Container(
            key: widget.emptyKey,
            height: 96,
            decoration: BoxDecoration(
              color: KickPulseColors.surfaceSubtle,
              borderRadius: KickPulseRadiiSpacing.cardBorderRadius,
              border: Border.all(color: KickPulseColors.borderSubtle),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.credit_card_outlined,
                    color: KickPulseColors.textMuted,
                    size: 26,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.playerSummaryDocNotCaptured,
                    textAlign: TextAlign.center,
                    style: KickPulseTypography.captionMeta,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.title, style: KickPulseTypography.captionMeta),
        const SizedBox(height: KickPulseRadiiSpacing.spaceXs),
        FutureBuilder<String?>(
          future: _signedUrlFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                height: 96,
                decoration: BoxDecoration(
                  color: KickPulseColors.surfaceSubtle,
                  borderRadius: KickPulseRadiiSpacing.cardBorderRadius,
                  border: Border.all(color: KickPulseColors.borderSubtle),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: KickPulseColors.accentPrimary,
                  ),
                ),
              );
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Container(
                height: 96,
                padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceXs),
                decoration: BoxDecoration(
                  color: KickPulseColors.surfaceSubtle,
                  borderRadius: KickPulseRadiiSpacing.cardBorderRadius,
                  border: Border.all(color: KickPulseColors.accentLive),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      l10n.playerDossierDocumentLoadError,
                      textAlign: TextAlign.center,
                      style: KickPulseTypography.captionMeta,
                    ),
                    TextButton(
                      onPressed: _retry,
                      child: Text(l10n.playerDossierRetryAction),
                    ),
                  ],
                ),
              );
            }

            final resolved = snapshot.data!;
            final isNetwork =
                resolved.startsWith('http://') ||
                resolved.startsWith('https://');
            return Semantics(
              label: l10n.playerDossierZoomTooltip,
              button: true,
              child: InkWell(
                key: widget.thumbnailKey,
                borderRadius: KickPulseRadiiSpacing.cardBorderRadius,
                onTap: () => _openZoomDialog(context, resolved),
                child: ClipRRect(
                  borderRadius: KickPulseRadiiSpacing.cardBorderRadius,
                  child: SizedBox(
                    height: 96,
                    width: double.infinity,
                    child: isNetwork
                        ? Image.network(
                            resolved,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: KickPulseColors.textMuted,
                              ),
                            ),
                          )
                        : Image.file(
                            File(resolved),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: KickPulseColors.textMuted,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
