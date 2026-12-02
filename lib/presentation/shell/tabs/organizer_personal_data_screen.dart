import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../application/providers/auth_providers.dart';
import '../../../application/providers/document_scanner_providers.dart';
import '../../../domain/entities/colombia_location_catalog.dart';
import '../../../domain/entities/colombian_id_scan_result.dart';
import '../../../domain/entities/player_personal_enums.dart';
import '../../../domain/entities/role_profile_data.dart';
import '../../../domain/entities/user_role.dart';
import '../../../domain/failures/app_failure.dart';
import '../../../domain/services/player_personal_data_utils.dart';
import '../../../l10n/app_localizations.dart';
import '../../design_system/kick_pulse_colors.dart';
import '../../design_system/kick_pulse_radii_spacing.dart';
import '../../design_system/kick_pulse_typography.dart';
import '../../design_system/widgets/kick_pulse_button.dart';
import '../../design_system/widgets/kick_pulse_card.dart';
import '../widgets/id_document_capture_card.dart';
import '../widgets/searchable_location_picker_sheet.dart';

/// Dedicated full-screen form for capturing and updating organizer personal data,
/// Colombian ID (dual-side scan & photo capture), Colombia location, and
/// organization details (organization name & base city).
class OrganizerPersonalDataScreen extends ConsumerStatefulWidget {
  const OrganizerPersonalDataScreen({
    super.key,
    this.avatarPickerOverride,
  });

  /// Optional test seam for simulating camera/gallery avatar selection or
  /// permission failures in widget tests.
  final Future<String?> Function(ImageSource source)? avatarPickerOverride;

  @override
  ConsumerState<OrganizerPersonalDataScreen> createState() =>
      OrganizerPersonalDataScreenState();
}

class OrganizerPersonalDataScreenState
    extends ConsumerState<OrganizerPersonalDataScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _documentController;
  late final TextEditingController _phoneController;
  late final TextEditingController _firstNameController;
  late final TextEditingController _secondNameController;
  late final TextEditingController _firstSurnameController;
  late final TextEditingController _secondSurnameController;
  late final TextEditingController _organizationNameController;
  late final TextEditingController _baseCityController;

  PlayerSex? _selectedSex;
  DateTime? _selectedBirthDate;
  int? _calculatedAge;
  String? _selectedBloodType;
  String? _selectedDepartment;
  String? _selectedMunicipality;

  late PlayerDocumentCapture _documentCapture;
  String? _localAvatarPath;
  String? _remoteAvatarUrl;

  bool _isSaving = false;
  bool _isCapturing = false;
  bool _isScanning = false;
  bool _cameraPermissionDenied = false;
  bool _isDirty = false;
  bool _submittedOnce = false;
  String? _errorMessage;
  String? _avatarPermissionError;
  bool _avatarErrorCanOpenSettings = false;
  String? _documentImagesError;
  String? _scanFeedback;

  static const Set<String> _allowedAvatarExtensions = <String>{
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };
  static const int _maxAvatarSizeBytes = 5 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authControllerProvider).session?.user;
    final profile = user?.roleProfile;

    _documentController = TextEditingController(text: user?.documentId ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _firstNameController = TextEditingController(text: profile?.firstName ?? '');
    _secondNameController =
        TextEditingController(text: profile?.secondName ?? '');
    _firstSurnameController =
        TextEditingController(text: profile?.firstSurname ?? '');
    _secondSurnameController =
        TextEditingController(text: profile?.secondSurname ?? '');
    _organizationNameController =
        TextEditingController(text: profile?.organizationName ?? '');
    _baseCityController = TextEditingController(text: profile?.baseCity ?? '');

    _selectedSex = PlayerSex.fromRaw(profile?.sex);
    _selectedBirthDate = profile?.birthDate;
    if (_selectedBirthDate != null) {
      _calculatedAge = PlayerPersonalDataUtils.calculateAge(_selectedBirthDate!);
    }
    _selectedBloodType = profile?.bloodType;
    _selectedDepartment = profile?.department;
    _selectedMunicipality = profile?.municipality;

    _documentCapture = PlayerDocumentCapture(
      frontRemoteUrl: profile?.documentFrontUrl,
      backRemoteUrl: profile?.documentBackUrl,
    );

    _remoteAvatarUrl = user?.photoUrl;
    if (_remoteAvatarUrl != null &&
        _remoteAvatarUrl!.trim().isNotEmpty &&
        !_remoteAvatarUrl!.startsWith('http://') &&
        !_remoteAvatarUrl!.startsWith('https://')) {
      _localAvatarPath = _remoteAvatarUrl;
    }
  }

  @override
  void dispose() {
    _documentController.dispose();
    _phoneController.dispose();
    _firstNameController.dispose();
    _secondNameController.dispose();
    _firstSurnameController.dispose();
    _secondSurnameController.dispose();
    _organizationNameController.dispose();
    _baseCityController.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_isDirty) {
      setState(() => _isDirty = true);
    }
  }

  bool get _isAdult =>
      _selectedBirthDate != null &&
      PlayerPersonalDataUtils.calculateAge(_selectedBirthDate!) >= 18;

  String? _birthDateErrorText(AppLocalizations l10n) {
    if (_selectedBirthDate == null) {
      return (_submittedOnce || _isDirty)
          ? l10n.playerPersonalDataBirthDateRequired
          : null;
    }
    if (!_isAdult) {
      return l10n.organizerPersonalDataBirthDateMinAge;
    }
    return null;
  }

  Future<bool> _onWillPop() async {
    if (!_isDirty || _isSaving) return true;
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KickPulseColors.surfaceElevated,
        title: Text(
          l10n.playerPersonalDataUnsavedChangesTitle,
          style: KickPulseTypography.cardTitle,
        ),
        content: Text(
          l10n.playerPersonalDataUnsavedChangesMessage,
          style: KickPulseTypography.bodyPrimary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              l10n.playerPersonalDataUnsavedChangesKeepEditing,
              style: const TextStyle(color: KickPulseColors.textSecondary),
            ),
          ),
          KickPulseButton(
            label: l10n.playerPersonalDataUnsavedChangesDiscard,
            variant: KickPulseButtonVariant.secondary,
            onPressed: () async => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _handleScanAll() async {
    if (_isCapturing || _isScanning || _isSaving) return;
    setState(() {
      _isCapturing = true;
      _cameraPermissionDenied = false;
      _scanFeedback = null;
      _documentImagesError = null;
    });

    final scanner = ref.read(colombianIdScannerServiceProvider);
    try {
      final frontPath = await scanner.captureDocumentPhoto(isFront: true);
      if (frontPath != null && mounted) {
        setState(() {
          _documentCapture =
              _documentCapture.copyWith(frontImagePath: frontPath);
          _isDirty = true;
        });
      }

      if (mounted) {
        final backPath = await scanner.captureDocumentPhoto(isFront: false);
        if (backPath != null && mounted) {
          setState(() {
            _documentCapture =
                _documentCapture.copyWith(backImagePath: backPath);
            _isDirty = true;
          });
        }
      }

      if (mounted) {
        await _runScan();
      }
    } on CameraPermissionDeniedFailure {
      if (mounted) {
        setState(() => _cameraPermissionDenied = true);
      }
    } catch (_) {
      // Keep existing form values intact on capture failure.
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _handleCaptureSide({required bool isFront}) async {
    if (_isCapturing || _isScanning || _isSaving) return;
    setState(() {
      _isCapturing = true;
      _cameraPermissionDenied = false;
      _scanFeedback = null;
      _documentImagesError = null;
    });

    final scanner = ref.read(colombianIdScannerServiceProvider);
    try {
      final path = await scanner.captureDocumentPhoto(isFront: isFront);
      if (path != null && mounted) {
        setState(() {
          _documentCapture = isFront
              ? _documentCapture.copyWith(frontImagePath: path)
              : _documentCapture.copyWith(backImagePath: path);
          _isDirty = true;
        });
        await _runScan();
      }
    } on CameraPermissionDeniedFailure {
      if (mounted) {
        setState(() => _cameraPermissionDenied = true);
      }
    } catch (_) {
      // Keep existing form values intact on capture failure.
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _runScan() async {
    final front = _documentCapture.frontImagePath;
    final back = _documentCapture.backImagePath;
    if ((front == null || front.isEmpty) && (back == null || back.isEmpty)) {
      return;
    }

    setState(() => _isScanning = true);
    final scanner = ref.read(colombianIdScannerServiceProvider);
    final l10n = AppLocalizations.of(context);

    try {
      final scanResult = await scanner.scanDocumentImages(
        frontImagePath: front,
        backImagePath: back,
      );

      if (!mounted) return;

      if (scanResult.hasAnyField) {
        setState(() {
          if (scanResult.documentId != null) {
            _documentController.text = scanResult.documentId!;
          }
          if (scanResult.firstName != null) {
            _firstNameController.text = scanResult.firstName!;
          }
          if (scanResult.secondName != null) {
            _secondNameController.text = scanResult.secondName!;
          }
          if (scanResult.firstSurname != null) {
            _firstSurnameController.text = scanResult.firstSurname!;
          }
          if (scanResult.secondSurname != null) {
            _secondSurnameController.text = scanResult.secondSurname!;
          }
          if (scanResult.sex != null) _selectedSex = scanResult.sex;
          if (scanResult.birthDate != null) {
            _selectedBirthDate = scanResult.birthDate;
            _calculatedAge =
                PlayerPersonalDataUtils.calculateAge(scanResult.birthDate!);
          }
          if (scanResult.bloodType != null) {
            _selectedBloodType = scanResult.bloodType!.value;
          }
          _isDirty = true;

          final isFullRead = scanResult.documentId != null &&
              scanResult.firstName != null &&
              scanResult.firstSurname != null &&
              scanResult.birthDate != null &&
              scanResult.sex != null &&
              scanResult.bloodType != null;
          _scanFeedback = isFullRead
              ? l10n.playerDocumentScanSuccessFeedback
              : l10n.playerDocumentScanPartialFeedback;
        });
      } else {
        setState(() {
          _scanFeedback = l10n.playerDocumentScanEmptyFeedback;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _scanFeedback = l10n.playerDocumentScanEmptyFeedback;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _handleOpenSettings() async {
    final scanner = ref.read(colombianIdScannerServiceProvider);
    await scanner.openCameraSettings();
  }

  String _fileExtension(String path) {
    final cleanPath = path.split('?').first.trim().toLowerCase();
    final dotIndex = cleanPath.lastIndexOf('.');
    if (dotIndex < 0) return '';
    return cleanPath.substring(dotIndex);
  }

  Future<void> _handlePickAvatar(ImageSource source) async {
    if (_isCapturing || _isSaving) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _avatarPermissionError = null;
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
          _avatarPermissionError = l10n.organizerAvatarInvalidFormatError;
        });
        return;
      }

      final localFile = File(trimmedPath);
      if (localFile.existsSync() &&
          localFile.lengthSync() > _maxAvatarSizeBytes) {
        setState(() {
          _avatarPermissionError = l10n.organizerAvatarMaxSizeError;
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
        _avatarPermissionError = l10n.organizerAvatarPermissionDeniedError;
        _avatarErrorCanOpenSettings = true;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'photo_access_denied') {
          _avatarPermissionError =
              l10n.organizerAvatarGalleryPermissionDeniedError;
          _avatarErrorCanOpenSettings = true;
        } else if (e.code == 'camera_access_denied') {
          _avatarPermissionError = l10n.organizerAvatarPermissionDeniedError;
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

  Widget _buildAvatarCard(BuildContext context, AppLocalizations l10n) {
    ImageProvider? avatarProvider;
    if (_localAvatarPath != null && _localAvatarPath!.trim().isNotEmpty) {
      final localFile = File(_localAvatarPath!);
      if (localFile.existsSync()) {
        avatarProvider = FileImage(localFile);
      }
    } else if (_remoteAvatarUrl != null &&
        (_remoteAvatarUrl!.startsWith('http://') ||
            _remoteAvatarUrl!.startsWith('https://'))) {
      avatarProvider = NetworkImage(_remoteAvatarUrl!);
    }

    return KickPulseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Semantics(
                label: l10n.organizerAvatarSectionTitle,
                image: true,
                child: CircleAvatar(
                  key: const ValueKey('organizer_form_profile_avatar'),
                  radius: 36,
                  backgroundColor: KickPulseColors.surfaceSubtle,
                  backgroundImage: avatarProvider,
                  onBackgroundImageError:
                      avatarProvider != null ? (_, _) {} : null,
                  child: avatarProvider == null
                      ? const Icon(
                          Icons.admin_panel_settings_outlined,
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
                      l10n.organizerAvatarSectionTitle,
                      style: KickPulseTypography.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.organizerAvatarSectionSubtitle,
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
          if (_avatarPermissionError != null) ...[
            const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
            Container(
              key: const ValueKey('organizer_avatar_permission_banner'),
              padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceSm),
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
                  const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
                  Expanded(
                    child: Text(
                      _avatarPermissionError!,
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
              Semantics(
                button: true,
                label: l10n.organizerAvatarCameraButton,
                child: OutlinedButton.icon(
                  key: const ValueKey('organizer_avatar_camera_button'),
                  onPressed: _isSaving
                      ? null
                      : () => _handlePickAvatar(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: Text(l10n.organizerAvatarCameraButton),
                ),
              ),
              Semantics(
                button: true,
                label: l10n.organizerAvatarGalleryButton,
                child: OutlinedButton.icon(
                  key: const ValueKey('organizer_avatar_gallery_button'),
                  onPressed: _isSaving
                      ? null
                      : () => _handlePickAvatar(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(l10n.organizerAvatarGalleryButton),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickBirthDate(BuildContext context) async {
    final now = DateTime.now();
    final initialDate = _selectedBirthDate ?? DateTime(now.year - 25, 1, 1);
    final firstDate = DateTime(1920, 1, 1);
    final lastDate = now;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(lastDate)
          ? lastDate
          : (initialDate.isBefore(firstDate) ? firstDate : initialDate),
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('es'),
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedBirthDate = picked;
        _calculatedAge = PlayerPersonalDataUtils.calculateAge(picked);
        _isDirty = true;
      });
    }
  }

  Future<void> _pickDepartment(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final selected = await SearchableLocationPickerSheet.show(
      context,
      title: l10n.locationPickerSelectDepartmentTitle,
      items: ColombiaLocationCatalog.departments,
      selectedItem: _selectedDepartment,
      searchPlaceholder: l10n.locationPickerSearchPlaceholder,
      emptyMessage: l10n.locationPickerEmptyState,
    );

    if (selected != null && selected != _selectedDepartment && mounted) {
      setState(() {
        _selectedDepartment = selected;
        _selectedMunicipality = null;
        _isDirty = true;
      });
    }
  }

  Future<void> _pickMunicipality(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    if (_selectedDepartment == null || _selectedDepartment!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.playerPersonalDataSelectDepartmentFirst),
          backgroundColor: KickPulseColors.accentLive,
        ),
      );
      return;
    }

    final municipalities =
        ColombiaLocationCatalog.municipalitiesFor(_selectedDepartment!);
    final selected = await SearchableLocationPickerSheet.show(
      context,
      title: l10n.locationPickerSelectMunicipalityTitle,
      items: municipalities,
      selectedItem: _selectedMunicipality,
      searchPlaceholder: l10n.locationPickerSearchPlaceholder,
      emptyMessage: l10n.locationPickerEmptyState,
    );

    if (selected != null && mounted) {
      setState(() {
        _selectedMunicipality = selected;
        _isDirty = true;
      });
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;
    final l10n = AppLocalizations.of(context);
    final hasIdImages = _documentCapture.isComplete;

    setState(() {
      _submittedOnce = true;
      _errorMessage = null;
      _documentImagesError =
          hasIdImages ? null : l10n.playerDocumentImagesRequiredError;
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    final validCustomFields = _selectedSex != null &&
        _isAdult &&
        _selectedBloodType != null &&
        _selectedDepartment != null &&
        _selectedMunicipality != null;

    if (!formValid || !validCustomFields || !hasIdImages) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = ref.read(authControllerProvider).session?.user;
      final userId = user?.id ?? '';

      final storageRepo = ref.read(documentStorageRepositoryProvider);
      final uploadResult = await storageRepo.uploadPlayerIdDocuments(
        userId: userId,
        frontLocalPath: _documentCapture.frontImagePath,
        backLocalPath: _documentCapture.backImagePath,
        existingFrontUrl: _documentCapture.frontRemoteUrl,
        existingBackUrl: _documentCapture.backRemoteUrl,
      );

      String? resolvedPhotoUrl = _remoteAvatarUrl;
      if (_localAvatarPath != null &&
          _localAvatarPath!.trim().isNotEmpty &&
          _localAvatarPath != _remoteAvatarUrl) {
        try {
          resolvedPhotoUrl = await storageRepo.uploadPlayerAvatar(
            userId: userId,
            localPath: _localAvatarPath!,
            existingPhotoUrl: _remoteAvatarUrl,
          );
        } on OfflineAuthOperationFailure {
          // Offline-first continuity: preserve local path for immediate display
          resolvedPhotoUrl = _localAvatarPath;
        }
      }

      final harmonizedFullName = PlayerPersonalDataUtils.composeFullName(
        firstName: _firstNameController.text,
        secondName: _secondNameController.text,
        firstSurname: _firstSurnameController.text,
        secondSurname: _secondSurnameController.text,
      );

      final existingProfile = user?.roleProfile ?? const RoleProfileData();
      final roleProfilePayload = RoleProfileData(
        clubName: existingProfile.clubName,
        licenseLevel: existingProfile.licenseLevel,
        organizationName: _organizationNameController.text.trim(),
        baseCity: _baseCityController.text.trim(),
        city: existingProfile.city,
        preferences: existingProfile.preferences,
        certificationLevel: existingProfile.certificationLevel,
        linkedPlayerId: existingProfile.linkedPlayerId,
        linkedRefereeId: existingProfile.linkedRefereeId,
        firstName: _firstNameController.text.trim(),
        secondName: _secondNameController.text.trim(),
        firstSurname: _firstSurnameController.text.trim(),
        secondSurname: _secondSurnameController.text.trim(),
        sex: _selectedSex?.value,
        birthDate: _selectedBirthDate,
        bloodType: _selectedBloodType,
        department: _selectedDepartment,
        municipality: _selectedMunicipality,
        primaryPosition: existingProfile.primaryPosition,
        secondaryPositions: existingProfile.secondaryPositions,
        documentFrontUrl: uploadResult.frontUrl,
        documentBackUrl: uploadResult.backUrl,
        certificationDocumentUrl: existingProfile.certificationDocumentUrl,
        photoUrl: resolvedPhotoUrl,
      );

      final success = await ref
          .read(authControllerProvider.notifier)
          .updateRoleProfile(
            role: UserRole.organizer,
            fullName: harmonizedFullName,
            phone: _phoneController.text.trim(),
            documentId: _documentController.text.trim(),
            roleProfile: roleProfilePayload,
          );

      if (!mounted) return;
      if (success) {
        _isDirty = false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.playerPersonalDataSaveSuccess),
            backgroundColor: KickPulseColors.accentPrimary,
          ),
        );
        Navigator.of(context).pop(true);
      } else {
        final failure = ref.read(authControllerProvider).lastFailure;
        String message = l10n.playerPersonalDataErrorBanner;
        if (failure is DocumentAlreadyLinkedFailure) {
          message = l10n.playerPersonalDataDocumentAlreadyLinked;
        } else if (failure is OfflineAuthOperationFailure) {
          message = l10n.playerPersonalDataOfflineError;
        }
        setState(() {
          _isSaving = false;
          _errorMessage = message;
        });
      }
    } catch (error) {
      if (!mounted) return;
      String message = l10n.playerPersonalDataErrorBanner;
      if (error is OfflineAuthOperationFailure) {
        message = l10n.playerPersonalDataOfflineError;
      } else if (error is DocumentUploadFailure) {
        message = l10n.playerDocumentUploadError;
      }
      setState(() {
        _isSaving = false;
        _errorMessage = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: KickPulseColors.canvasBackground,
        appBar: AppBar(
          title: Text(
            l10n.organizerPersonalDataTitle,
            style: KickPulseTypography.screenTitle,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              key: const Key('organizer_personal_data_screen'),
              padding: const EdgeInsets.symmetric(
                horizontal: KickPulseRadiiSpacing.spaceMd,
                vertical: KickPulseRadiiSpacing.spaceSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.organizerPersonalDataSubtitle,
                    style: const TextStyle(
                      color: KickPulseColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                  if (_errorMessage != null) ...[
                    Container(
                      key: const Key('organizer_personal_data_error_banner'),
                      padding: const EdgeInsets.all(
                        KickPulseRadiiSpacing.spaceMd,
                      ),
                      decoration: BoxDecoration(
                        color: KickPulseColors.accentLive.withAlpha(25),
                        border: Border.all(
                          color: KickPulseColors.accentLive.withAlpha(120),
                        ),
                        borderRadius: BorderRadius.circular(
                          KickPulseRadiiSpacing.cardRadius,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: KickPulseColors.accentLive,
                          ),
                          const SizedBox(width: KickPulseRadiiSpacing.spaceSm),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: KickPulseTypography.bodyPrimary.copyWith(
                                color: KickPulseColors.accentLive,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                  ],

                  // 0. Organizer Avatar Photo
                  _buildAvatarCard(context, l10n),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 1. Colombian ID Dual Scan & Both Sides Capture
                  IdDocumentCaptureCard(
                    capture: _documentCapture,
                    isScanning: _isScanning,
                    isCapturing: _isCapturing,
                    permissionDenied: _cameraPermissionDenied,
                    validationError: _documentImagesError,
                    scanFeedback: _scanFeedback,
                    onScanAll: _handleScanAll,
                    onCaptureFront: () => _handleCaptureSide(isFront: true),
                    onCaptureBack: () => _handleCaptureSide(isFront: false),
                    onOpenSettings: _handleOpenSettings,
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 2. Identification & Contact
                  KickPulseCard(
                    child: Column(
                      children: [
                        TextFormField(
                          key: const Key('organizer_document_field'),
                          controller: _documentController,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataDocumentLabel,
                            hintText: l10n.playerPersonalDataDocumentHint,
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return l10n.playerPersonalDataDocumentRequired;
                            }
                            if (v.trim().length < 5) {
                              return l10n.playerPersonalDataDocumentInvalid;
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_phone_field'),
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataPhoneLabel,
                            hintText: l10n.playerPersonalDataPhoneHint,
                            prefixIcon: const Icon(Icons.phone_outlined),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return l10n.playerPersonalDataPhoneRequired;
                            }
                            final digitsOnly =
                                v.replaceAll(RegExp(r'\D'), '');
                            if (digitsOnly.length < 7) {
                              return l10n.playerPersonalDataPhoneInvalid;
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 3. Names & Surnames
                  KickPulseCard(
                    child: Column(
                      children: [
                        TextFormField(
                          key: const Key('organizer_first_name_field'),
                          controller: _firstNameController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataFirstNameLabel,
                            hintText: l10n.playerPersonalDataFirstNameHint,
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? l10n.playerPersonalDataFirstNameRequired
                              : null,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_second_name_field'),
                          controller: _secondNameController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataSecondNameLabel,
                            hintText: l10n.playerPersonalDataSecondNameHint,
                            prefixIcon: const Icon(Icons.person_outline),
                          ),
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_first_surname_field'),
                          controller: _firstSurnameController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataFirstSurnameLabel,
                            hintText: l10n.playerPersonalDataFirstSurnameHint,
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? l10n.playerPersonalDataFirstSurnameRequired
                              : null,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_second_surname_field'),
                          controller: _secondSurnameController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText:
                                l10n.playerPersonalDataSecondSurnameLabel,
                            hintText: l10n.playerPersonalDataSecondSurnameHint,
                            prefixIcon: const Icon(Icons.badge_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 4. Demographic & Medical Info
                  KickPulseCard(
                    child: Column(
                      children: [
                        DropdownButtonFormField<PlayerSex>(
                          key: const Key('organizer_sex_field'),
                          initialValue: _selectedSex,
                          isExpanded: true,
                          style: KickPulseTypography.bodyPrimary,
                          dropdownColor: KickPulseColors.surfaceElevated,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataSexLabel,
                            prefixIcon: const Icon(Icons.wc_outlined),
                          ),
                          items: [
                            DropdownMenuItem(
                              value: PlayerSex.male,
                              child: Text(l10n.playerPersonalDataSexMale),
                            ),
                            DropdownMenuItem(
                              value: PlayerSex.female,
                              child: Text(l10n.playerPersonalDataSexFemale),
                            ),
                            DropdownMenuItem(
                              value: PlayerSex.other,
                              child: Text(l10n.playerPersonalDataSexOther),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() {
                              _selectedSex = val;
                              _isDirty = true;
                            });
                          },
                          validator: (val) => val == null
                              ? l10n.playerPersonalDataSexRequired
                              : null,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final isCompact = constraints.maxWidth < 300;
                            final birthField = InkWell(
                              key: const Key('organizer_birth_date_field'),
                              onTap: () => _pickBirthDate(context),
                              borderRadius: BorderRadius.circular(
                                KickPulseRadiiSpacing.chipRadius,
                              ),
                              child: InputDecorator(
                                decoration: InputDecoration(
                                  labelText:
                                      l10n.playerPersonalDataBirthDateLabel,
                                  prefixIcon: const Icon(
                                    Icons.calendar_today_outlined,
                                  ),
                                  errorText: _birthDateErrorText(l10n),
                                ),
                                child: Text(
                                  _selectedBirthDate != null
                                      ? '${_selectedBirthDate!.year}-${_selectedBirthDate!.month.toString().padLeft(2, '0')}-${_selectedBirthDate!.day.toString().padLeft(2, '0')}'
                                      : l10n.playerPersonalDataBirthDateHint,
                                  style: KickPulseTypography.bodyPrimary
                                      .copyWith(
                                    color: _selectedBirthDate != null
                                        ? KickPulseColors.textPrimary
                                        : KickPulseColors.textSecondary,
                                  ),
                                ),
                              ),
                            );
                            final ageField = InputDecorator(
                              key: const Key('organizer_age_field'),
                              decoration: InputDecoration(
                                labelText: l10n.playerPersonalDataAgeLabel,
                                filled: true,
                              ),
                              child: Text(
                                _calculatedAge != null
                                    ? l10n.playerPersonalDataAgeYears(
                                        _calculatedAge!,
                                      )
                                    : '--',
                                style: KickPulseTypography.bodyPrimary.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: KickPulseColors.accentWarning,
                                ),
                              ),
                            );
                            if (isCompact) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  birthField,
                                  const SizedBox(
                                    height: KickPulseRadiiSpacing.spaceMd,
                                  ),
                                  ageField,
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 3, child: birthField),
                                const SizedBox(
                                  width: KickPulseRadiiSpacing.spaceSm,
                                ),
                                Expanded(flex: 2, child: ageField),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        DropdownButtonFormField<String>(
                          key: const Key('organizer_blood_type_field'),
                          initialValue: _selectedBloodType,
                          isExpanded: true,
                          style: KickPulseTypography.bodyPrimary,
                          dropdownColor: KickPulseColors.surfaceElevated,
                          decoration: InputDecoration(
                            labelText: l10n.playerPersonalDataBloodTypeLabel,
                            hintText: l10n.playerPersonalDataBloodTypeHint,
                            prefixIcon: const Icon(Icons.bloodtype_outlined),
                          ),
                          items: BloodType.allValues
                              .map(
                                (bt) => DropdownMenuItem(
                                  value: bt,
                                  child: Text(bt),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (val) {
                            setState(() {
                              _selectedBloodType = val;
                              _isDirty = true;
                            });
                          },
                          validator: (val) => val == null || val.isEmpty
                              ? l10n.playerPersonalDataBloodTypeRequired
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 5. Colombia Location
                  KickPulseCard(
                    child: Column(
                      children: [
                        InkWell(
                          key: const Key('organizer_department_field'),
                          onTap: () => _pickDepartment(context),
                          borderRadius: BorderRadius.circular(
                            KickPulseRadiiSpacing.chipRadius,
                          ),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: l10n.playerPersonalDataDepartmentLabel,
                              prefixIcon: const Icon(Icons.map_outlined),
                              suffixIcon: const Icon(
                                Icons.arrow_drop_down_outlined,
                              ),
                              errorText: _selectedDepartment == null &&
                                      (_submittedOnce || _isDirty)
                                  ? l10n.playerPersonalDataDepartmentRequired
                                  : null,
                            ),
                            child: Text(
                              _selectedDepartment ??
                                  l10n.playerPersonalDataDepartmentHint,
                              style: KickPulseTypography.bodyPrimary.copyWith(
                                color: _selectedDepartment != null
                                    ? KickPulseColors.textPrimary
                                    : KickPulseColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        InkWell(
                          key: const Key('organizer_municipality_field'),
                          onTap: () => _pickMunicipality(context),
                          borderRadius: BorderRadius.circular(
                            KickPulseRadiiSpacing.chipRadius,
                          ),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText:
                                  l10n.playerPersonalDataMunicipalityLabel,
                              prefixIcon:
                                  const Icon(Icons.location_city_outlined),
                              suffixIcon: const Icon(
                                Icons.arrow_drop_down_outlined,
                              ),
                              errorText: _selectedMunicipality == null &&
                                      (_submittedOnce || _isDirty)
                                  ? l10n.playerPersonalDataMunicipalityRequired
                                  : null,
                            ),
                            child: Text(
                              _selectedMunicipality ??
                                  l10n.playerPersonalDataMunicipalityHint,
                              style: KickPulseTypography.bodyPrimary.copyWith(
                                color: _selectedMunicipality != null
                                    ? KickPulseColors.textPrimary
                                    : KickPulseColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceMd),

                  // 6. Organizer Organization Details
                  KickPulseCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.organizerPersonalDataOrgSectionTitle,
                          style: KickPulseTypography.sectionHeader,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.organizerSummaryOrgSubtitle,
                          style: const TextStyle(
                            color: KickPulseColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_org_name_field'),
                          controller: _organizationNameController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.organizerPersonalDataOrgNameLabel,
                            hintText: l10n.organizerPersonalDataOrgNameHint,
                            prefixIcon: const Icon(Icons.apartment_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? l10n.organizerPersonalDataOrgNameRequired
                              : null,
                        ),
                        const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                        TextFormField(
                          key: const Key('organizer_base_city_field'),
                          controller: _baseCityController,
                          textCapitalization: TextCapitalization.words,
                          onChanged: (_) => _markDirty(),
                          style: KickPulseTypography.bodyPrimary,
                          decoration: InputDecoration(
                            labelText: l10n.organizerPersonalDataBaseCityLabel,
                            hintText: l10n.organizerPersonalDataBaseCityHint,
                            prefixIcon:
                                const Icon(Icons.location_on_outlined),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? l10n.organizerPersonalDataBaseCityRequired
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceLg),

                  KickPulseButton(
                    key: const Key('organizer_save_profile_button'),
                    label: l10n.playerPersonalDataSaveButton,
                    isLoading: _isSaving,
                    isFullWidth: true,
                    onPressed: _isSaving ? null : _handleSave,
                  ),
                  const SizedBox(height: KickPulseRadiiSpacing.spaceXl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
