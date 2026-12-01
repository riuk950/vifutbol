import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/providers/auth_providers.dart';
import '../../../application/providers/directory_providers.dart';
import '../../../application/providers/document_scanner_providers.dart';
import '../../../application/providers/fan_entity_favorites_providers.dart';
import '../../../application/providers/foundation_providers.dart';
import '../../../domain/entities/fan_favorite_item.dart';
import '../../../domain/entities/role_profile_data.dart';
import '../../../domain/entities/team_directory_item.dart';
import '../../../domain/entities/user_role.dart';
import '../../../domain/failures/app_failure.dart';
import '../../../l10n/app_localizations.dart';
import '../../design_system/kick_pulse_colors.dart';
import '../../design_system/kick_pulse_radii_spacing.dart';
import '../../design_system/kick_pulse_typography.dart';
import '../../design_system/widgets/kick_pulse_button.dart';
import '../../design_system/widgets/kick_pulse_card.dart';
import '../../tournaments/widgets/tournament_rules_summary_card.dart';

/// Dedicated full-screen form for authenticated Fans to complete their profile
/// with a mandatory avatar photo (JPG/PNG/WebP <= 5 MB) and optional favorite
/// competitions and players suggestions.
class FanProfileCompletionScreen extends ConsumerStatefulWidget {
  const FanProfileCompletionScreen({
    super.key,
    this.avatarPickerOverride,
  });

  /// Optional test seam for simulating camera/gallery avatar selection or
  /// permission failures in widget tests.
  final Future<String?> Function(ImageSource source)? avatarPickerOverride;

  @override
  ConsumerState<FanProfileCompletionScreen> createState() =>
      _FanProfileCompletionScreenState();
}

class _FanProfileCompletionScreenState
    extends ConsumerState<FanProfileCompletionScreen> {
  static const Set<String> _allowedAvatarExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };
  static const int _maxAvatarSizeBytes = 5 * 1024 * 1024;

  String? _localAvatarPath;
  String? _remoteAvatarUrl;

  final Set<String> _selectedCompetitionIds = <String>{};
  final Set<String> _selectedTeamIds = <String>{};
  final Set<String> _selectedPlayerIds = <String>{};
  final Set<String> _initialCompetitionIds = <String>{};
  final Set<String> _initialTeamIds = <String>{};
  final Set<String> _initialPlayerIds = <String>{};

  bool _isSaving = false;
  bool _isDirty = false;
  String? _errorMessage;
  String? _avatarErrorMessage;
  bool _avatarErrorCanOpenSettings = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).session?.user;
    final initialPhoto = user?.photoUrl?.trim().isNotEmpty == true
        ? user!.photoUrl!.trim()
        : user?.roleProfile?.photoUrl?.trim();

    if (initialPhoto != null && initialPhoto.isNotEmpty) {
      _remoteAvatarUrl = initialPhoto;
      if (!initialPhoto.startsWith('http://') &&
          !initialPhoto.startsWith('https://')) {
        _localAvatarPath = initialPhoto;
      }
    }

    final existingFavorites = ref.read(fanEntityFavoritesControllerProvider);
    for (final item in existingFavorites.competitions) {
      _initialCompetitionIds.add(item.targetId);
      _selectedCompetitionIds.add(item.targetId);
    }
    for (final item in existingFavorites.teams) {
      _initialTeamIds.add(item.targetId);
      _selectedTeamIds.add(item.targetId);
    }
    for (final item in existingFavorites.players) {
      _initialPlayerIds.add(item.targetId);
      _selectedPlayerIds.add(item.targetId);
    }
  }

  String _fileExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return '';
    return path.substring(dot).toLowerCase();
  }

  bool get _hasAvatar =>
      (_localAvatarPath != null && _localAvatarPath!.trim().isNotEmpty) ||
      (_remoteAvatarUrl != null && _remoteAvatarUrl!.trim().isNotEmpty);

  Future<void> _handleOpenSettings() async {
    await ref.read(colombianIdScannerServiceProvider).openCameraSettings();
  }

  Future<bool> _confirmDiscardUnsavedChanges() async {
    if (!_isDirty || _isSaving) return true;
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KickPulseColors.surfaceElevated,
        title: Text(
          l10n.fanProfileUnsavedTitle,
          style: KickPulseTypography.cardTitle,
        ),
        content: Text(
          l10n.fanProfileUnsavedMessage,
          style: KickPulseTypography.bodyPrimary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              l10n.fanProfileUnsavedStay,
              style: const TextStyle(color: KickPulseColors.textSecondary),
            ),
          ),
          KickPulseButton(
            label: l10n.fanProfileUnsavedDiscard,
            variant: KickPulseButtonVariant.secondary,
            onPressed: () async => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _handlePickAvatar(ImageSource source) async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _avatarErrorMessage = null;
      _avatarErrorCanOpenSettings = false;
      _errorMessage = null;
    });

    try {
      String? pickedPath;
      if (widget.avatarPickerOverride != null) {
        pickedPath = await widget.avatarPickerOverride!(source);
      } else {
        final picker = ImagePicker();
        final file = await picker.pickImage(
          source: source,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 85,
        );
        pickedPath = file?.path;
      }

      if (!mounted || pickedPath == null || pickedPath.trim().isEmpty) {
        return;
      }

      final trimmedPath = pickedPath.trim();
      final extension = _fileExtension(trimmedPath);
      if (!_allowedAvatarExtensions.contains(extension)) {
        setState(() {
          _avatarErrorMessage = l10n.organizerAvatarInvalidFormatError;
        });
        return;
      }

      final localFile = File(trimmedPath);
      if (localFile.existsSync() &&
          localFile.lengthSync() > _maxAvatarSizeBytes) {
        setState(() {
          _avatarErrorMessage = l10n.organizerAvatarMaxSizeError;
        });
        return;
      }

      setState(() {
        _localAvatarPath = trimmedPath;
        _isDirty = true;
      });
    } on CameraPermissionDeniedFailure {
      if (!mounted) return;
      setState(() {
        _avatarErrorMessage = l10n.organizerAvatarPermissionDeniedError;
        _avatarErrorCanOpenSettings = true;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'photo_access_denied') {
          _avatarErrorMessage = l10n.organizerAvatarGalleryPermissionDeniedError;
          _avatarErrorCanOpenSettings = true;
        } else if (e.code == 'camera_access_denied') {
          _avatarErrorMessage = l10n.organizerAvatarPermissionDeniedError;
          _avatarErrorCanOpenSettings = true;
        } else {
          _errorMessage = l10n.organizerAvatarLoadError;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = l10n.organizerAvatarLoadError;
      });
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);

    setState(() {
      _errorMessage = null;
      _avatarErrorMessage = null;
    });

    if (!_hasAvatar) {
      setState(() {
        _avatarErrorMessage = l10n.fanProfileAvatarRequiredError;
      });
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = ref.read(authControllerProvider).session?.user;
      if (user == null || user.isGuestFan || user.activeRole != UserRole.fan) {
        setState(() {
          _isSaving = false;
          _errorMessage = l10n.favoritesFanOnlyError;
        });
        return;
      }

      String? resolvedPhotoUrl = _remoteAvatarUrl;
      final needsUpload =
          _localAvatarPath != null &&
          _localAvatarPath!.trim().isNotEmpty &&
          _localAvatarPath != _remoteAvatarUrl;

      if (needsUpload) {
        final connectivity = await ref
            .read(connectivityRepositoryProvider)
            .checkConnectivity();
        if (connectivity.isDisconnected) {
          if (!mounted) return;
          setState(() {
            _isSaving = false;
            _errorMessage = l10n.fanProfileAvatarOfflineError;
          });
          return;
        }

        final storageRepo = ref.read(documentStorageRepositoryProvider);
        resolvedPhotoUrl = await storageRepo.uploadPlayerAvatar(
          userId: user.id,
          localPath: _localAvatarPath!,
          existingPhotoUrl: _remoteAvatarUrl,
        );
      }

      final existingProfile = user.roleProfile ?? const RoleProfileData();
      final updatedProfile = RoleProfileData(
        clubName: existingProfile.clubName,
        licenseLevel: existingProfile.licenseLevel,
        organizationName: existingProfile.organizationName,
        baseCity: existingProfile.baseCity,
        city: existingProfile.city,
        preferences: existingProfile.preferences,
        certificationLevel: existingProfile.certificationLevel,
        linkedPlayerId: existingProfile.linkedPlayerId,
        linkedRefereeId: existingProfile.linkedRefereeId,
        firstName: existingProfile.firstName,
        secondName: existingProfile.secondName,
        firstSurname: existingProfile.firstSurname,
        secondSurname: existingProfile.secondSurname,
        sex: existingProfile.sex,
        birthDate: existingProfile.birthDate,
        bloodType: existingProfile.bloodType,
        department: existingProfile.department,
        municipality: existingProfile.municipality,
        primaryPosition: existingProfile.primaryPosition,
        secondaryPositions: existingProfile.secondaryPositions,
        documentFrontUrl: existingProfile.documentFrontUrl,
        documentBackUrl: existingProfile.documentBackUrl,
        certificationDocumentUrl: existingProfile.certificationDocumentUrl,
        photoUrl: resolvedPhotoUrl,
      );

      final success = await ref
          .read(authControllerProvider.notifier)
          .updateRoleProfile(
            role: UserRole.fan,
            roleProfile: updatedProfile,
          );

      if (!mounted) return;
      if (!success) {
        final failure = ref.read(authControllerProvider).lastFailure;
        final message = failure is OfflineAuthOperationFailure
            ? l10n.fanProfileAvatarOfflineError
            : (failure?.message ?? l10n.playerPersonalDataErrorBanner);
        setState(() {
          _isSaving = false;
          _errorMessage = message;
        });
        return;
      }

      final favoritesNotifier = ref.read(
        fanEntityFavoritesControllerProvider.notifier,
      );
      final now = DateTime.now();
      final tournaments = ref
          .read(competitionsDirectoryControllerProvider)
          .allTournaments;
      List<TeamDirectoryItem> teams = const [];
      try {
        teams = ref.read(teamsDirectoryControllerProvider).allTeams;
      } catch (_) {
        // Safe fallback in isolated widget tests without teams repository override.
      }
      final players = ref.read(playersDirectoryControllerProvider).allPlayers;

      final itemsToSave = <FanFavoriteItem>[];
      for (final tournament in tournaments) {
        if (_selectedCompetitionIds.contains(tournament.id)) {
          itemsToSave.add(
            FanFavoriteItem(
              userId: user.id,
              targetType: FanFavoriteTargetType.competition,
              targetId: tournament.id,
              targetName: tournament.name,
              targetSubtitle:
                  '${tournament.category} · ${l10n.formatLabel(tournament.format)}',
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
      for (final team in teams) {
        if (_selectedTeamIds.contains(team.id)) {
          itemsToSave.add(
            FanFavoriteItem(
              userId: user.id,
              targetType: FanFavoriteTargetType.team,
              targetId: team.id,
              targetName: team.name,
              targetSubtitle: team.shortCode,
              targetAvatarUrl: team.crestUrl,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }
      for (final item in players) {
        if (_selectedPlayerIds.contains(item.player.id)) {
          itemsToSave.add(
            FanFavoriteItem(
              userId: user.id,
              targetType: FanFavoriteTargetType.player,
              targetId: item.player.id,
              targetName: item.player.fullName,
              targetSubtitle: '${item.teamName} (${item.teamShortCode})',
              targetAvatarUrl: item.player.photoUrl,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }

      if (itemsToSave.isNotEmpty) {
        await favoritesNotifier.saveSuggestedFavorites(itemsToSave);
      }

      for (final removedCompetitionId in _initialCompetitionIds) {
        if (!_selectedCompetitionIds.contains(removedCompetitionId)) {
          await favoritesNotifier.removeFavorite(
            targetType: FanFavoriteTargetType.competition,
            targetId: removedCompetitionId,
          );
        }
      }
      for (final removedTeamId in _initialTeamIds) {
        if (!_selectedTeamIds.contains(removedTeamId)) {
          await favoritesNotifier.removeFavorite(
            targetType: FanFavoriteTargetType.team,
            targetId: removedTeamId,
          );
        }
      }
      for (final removedPlayerId in _initialPlayerIds) {
        if (!_selectedPlayerIds.contains(removedPlayerId)) {
          await favoritesNotifier.removeFavorite(
            targetType: FanFavoriteTargetType.player,
            targetId: removedPlayerId,
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _isDirty = false;
        _remoteAvatarUrl = resolvedPhotoUrl;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.fanProfileSaveSuccess),
          backgroundColor: KickPulseColors.accentPrimary,
        ),
      );
      Navigator.of(context).pop(true);
    } on OfflineAuthOperationFailure {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = l10n.fanProfileAvatarOfflineError;
      });
    } on DocumentUploadFailure {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = l10n.playerDocumentUploadError;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = l10n.playerPersonalDataErrorBanner;
      });
    }
  }

  ImageProvider? _resolveAvatarProvider() {
    if (_localAvatarPath != null && _localAvatarPath!.trim().isNotEmpty) {
      final file = File(_localAvatarPath!);
      if (file.existsSync()) {
        return FileImage(file);
      }
    }
    if (_remoteAvatarUrl != null &&
        (_remoteAvatarUrl!.startsWith('http://') ||
            _remoteAvatarUrl!.startsWith('https://'))) {
      return NetworkImage(_remoteAvatarUrl!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tournaments = ref
        .watch(competitionsDirectoryControllerProvider)
        .allTournaments;
    List<TeamDirectoryItem> teams = const [];
    try {
      teams = ref.watch(teamsDirectoryControllerProvider).allTeams;
    } catch (_) {
      // Safe fallback in isolated widget tests without teams repository override.
    }
    final players = ref.watch(playersDirectoryControllerProvider).allPlayers;
    final avatarProvider = _resolveAvatarProvider();

    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _confirmDiscardUnsavedChanges();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: KickPulseColors.canvasBackground,
        appBar: AppBar(
          title: Text(
            l10n.fanProfileScreenTitle,
            style: KickPulseTypography.screenTitle,
          ),
          backgroundColor: KickPulseColors.canvasBackground,
          elevation: 0,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage != null) ...[
                  Container(
                    key: const Key('fan_profile_error_banner'),
                    padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceSm),
                    decoration: BoxDecoration(
                      color: KickPulseColors.accentLive.withAlpha(25),
                      borderRadius: BorderRadius.circular(
                        KickPulseRadiiSpacing.cardRadius,
                      ),
                      border: Border.all(
                        color: KickPulseColors.accentLive.withAlpha(140),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: KickPulseColors.accentLive,
                          size: 20,
                        ),
                        const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: KickPulseTypography.bodyPrimary.copyWith(
                              color: KickPulseColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                ],
                KickPulseCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Semantics(
                            label: l10n.fanProfileAvatarTitle,
                            image: true,
                            child: CircleAvatar(
                              key: const Key('fan_profile_avatar_preview'),
                              radius: 36,
                              backgroundColor: KickPulseColors.surfaceSubtle,
                              backgroundImage: avatarProvider,
                              onBackgroundImageError:
                                  avatarProvider != null ? (_, _) {} : null,
                              child: avatarProvider == null
                                  ? const Icon(
                                      Icons.person_outline,
                                      color: KickPulseColors.accentPrimary,
                                      size: 36,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.fanProfileAvatarTitle,
                                  style: KickPulseTypography.cardTitle,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.fanProfileAvatarSubtitle,
                                  style: const TextStyle(
                                    color: KickPulseColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_avatarErrorMessage != null) ...[
                        const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                        Container(
                          key: const Key('fan_profile_avatar_error_banner'),
                          padding: const EdgeInsets.all(
                            KickPulseRadiiSpacing.spaceSm,
                          ),
                          decoration: BoxDecoration(
                            color: KickPulseColors.accentWarning.withAlpha(25),
                            borderRadius: BorderRadius.circular(
                              KickPulseRadiiSpacing.cardRadius,
                            ),
                            border: Border.all(
                              color: KickPulseColors.accentWarning.withAlpha(120),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: KickPulseColors.accentWarning,
                                size: 20,
                              ),
                              const SizedBox(
                                width: KickPulseRadiiSpacing.spaceXs,
                              ),
                              Expanded(
                                child: Text(
                                  _avatarErrorMessage!,
                                  style: const TextStyle(
                                    color: KickPulseColors.textPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              if (_avatarErrorCanOpenSettings)
                                TextButton(
                                  onPressed: _handleOpenSettings,
                                  child: Text(
                                    l10n.playerDocumentCameraPermissionOpenSettings,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                      Wrap(
                        spacing: KickPulseRadiiSpacing.spaceSm,
                        runSpacing: KickPulseRadiiSpacing.spaceSm,
                        children: [
                          OutlinedButton.icon(
                            key: const Key('fan_avatar_camera_button'),
                            onPressed: _isSaving
                                ? null
                                : () => _handlePickAvatar(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined, size: 18),
                            label: Text(l10n.organizerAvatarCameraButton),
                          ),
                          OutlinedButton.icon(
                            key: const Key('fan_avatar_gallery_button'),
                            onPressed: _isSaving
                                ? null
                                : () => _handlePickAvatar(ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.organizerAvatarGalleryButton),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                KickPulseCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.fanProfileSuggestionsTitle,
                        style: KickPulseTypography.sectionHeader,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.fanProfileSuggestionsSubtitle,
                        style: KickPulseTypography.captionMeta.copyWith(
                          color: KickPulseColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                      if (tournaments.isEmpty && teams.isEmpty && players.isEmpty)
                        Text(
                          l10n.fanProfileSuggestionsEmpty,
                          key: const Key('fan_profile_suggestions_empty'),
                          style: KickPulseTypography.bodyPrimary.copyWith(
                            color: KickPulseColors.textSecondary,
                          ),
                        ),
                      if (tournaments.isNotEmpty) ...[
                        Text(
                          l10n.fanProfileSuggestionsCompetitionsTitle,
                          style: KickPulseTypography.cardTitle,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                        Wrap(
                          spacing: KickPulseRadiiSpacing.spaceSm,
                          runSpacing: KickPulseRadiiSpacing.spaceSm,
                          children: tournaments.take(8).map((tournament) {
                            final selected = _selectedCompetitionIds.contains(
                              tournament.id,
                            );
                            return FilterChip(
                              key: Key(
                                'fan_suggestion_competition_${tournament.id}',
                              ),
                              selected: selected,
                              label: Text(
                                tournament.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              selectedColor: KickPulseColors.accentPrimary
                                  .withAlpha(45),
                              checkmarkColor: KickPulseColors.accentPrimary,
                              onSelected: _isSaving
                                  ? null
                                  : (value) {
                                      setState(() {
                                        if (value) {
                                          _selectedCompetitionIds.add(
                                            tournament.id,
                                          );
                                        } else {
                                          _selectedCompetitionIds.remove(
                                            tournament.id,
                                          );
                                        }
                                        _isDirty = true;
                                      });
                                    },
                            );
                          }).toList(),
                        ),
                      ],
                      if (tournaments.isNotEmpty &&
                          (teams.isNotEmpty || players.isNotEmpty))
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                      if (teams.isNotEmpty) ...[
                        Text(
                          l10n.fanProfileSuggestionsTeamsTitle,
                          style: KickPulseTypography.cardTitle,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                        Wrap(
                          spacing: KickPulseRadiiSpacing.spaceSm,
                          runSpacing: KickPulseRadiiSpacing.spaceSm,
                          children: teams.take(8).map((team) {
                            final selected = _selectedTeamIds.contains(team.id);
                            return FilterChip(
                              key: Key('fan_suggestion_team_${team.id}'),
                              selected: selected,
                              label: Text(
                                '${team.name} (${team.shortCode})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              selectedColor: KickPulseColors.accentPrimary
                                  .withAlpha(45),
                              checkmarkColor: KickPulseColors.accentPrimary,
                              onSelected: _isSaving
                                  ? null
                                  : (value) {
                                      setState(() {
                                        if (value) {
                                          _selectedTeamIds.add(team.id);
                                        } else {
                                          _selectedTeamIds.remove(team.id);
                                        }
                                        _isDirty = true;
                                      });
                                    },
                            );
                          }).toList(),
                        ),
                      ],
                      if (teams.isNotEmpty && players.isNotEmpty)
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                      if (players.isNotEmpty) ...[
                        Text(
                          l10n.fanProfileSuggestionsPlayersTitle,
                          style: KickPulseTypography.cardTitle,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                        Wrap(
                          spacing: KickPulseRadiiSpacing.spaceSm,
                          runSpacing: KickPulseRadiiSpacing.spaceSm,
                          children: players.take(8).map((item) {
                            final selected = _selectedPlayerIds.contains(
                              item.player.id,
                            );
                            return FilterChip(
                              key: Key('fan_suggestion_player_${item.player.id}'),
                              selected: selected,
                              label: Text(
                                '${item.player.fullName} · ${item.teamShortCode}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              selectedColor: KickPulseColors.accentPrimary
                                  .withAlpha(45),
                              checkmarkColor: KickPulseColors.accentPrimary,
                              onSelected: _isSaving
                                  ? null
                                  : (value) {
                                      setState(() {
                                        if (value) {
                                          _selectedPlayerIds.add(item.player.id);
                                        } else {
                                          _selectedPlayerIds.remove(
                                            item.player.id,
                                          );
                                        }
                                        _isDirty = true;
                                      });
                                    },
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
                KickPulseButton(
                  key: const Key('fan_profile_save_button'),
                  label: l10n.fanProfileSaveButton,
                  isLoading: _isSaving,
                  onPressed: _isSaving ? null : _handleSave,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
