import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_colors.dart';

/// Reusable circular player avatar supporting remote URLs, offline local files,
/// and deterministic fallback initials/icon on missing or failed image loads.
class KickPulsePlayerAvatar extends StatelessWidget {
  const KickPulsePlayerAvatar({
    super.key,
    required this.fullName,
    this.photoUrl,
    this.radius = 20,
  });

  final String fullName;
  final String? photoUrl;
  final double radius;

  /// Extracts up to two uppercase initials from [fullName], or empty string if blank.
  static String initialsFor(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) return '';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }

  ImageProvider? _resolveImageProvider() {
    final trimmed = photoUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return NetworkImage(trimmed);
    }

    final localFile = File(trimmed);
    if (localFile.existsSync()) {
      return FileImage(localFile);
    }
    return null;
  }

  Widget _buildFallback() {
    final initials = initialsFor(fullName);
    if (initials.isEmpty) {
      return Icon(
        Icons.person_outline,
        size: radius,
        color: KickPulseColors.accentPrimary,
      );
    }
    return Text(
      initials,
      style: TextStyle(
        color: KickPulseColors.accentPrimary,
        fontWeight: FontWeight.w800,
        fontSize: radius * 0.72,
        letterSpacing: 0.4,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    final imageProvider = _resolveImageProvider();

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: KickPulseColors.surfaceElevated,
        border: Border.all(
          color: KickPulseColors.borderSubtle,
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: imageProvider != null
          ? ClipOval(
              child: Image(
                image: imageProvider,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(child: _buildFallback()),
              ),
            )
          : _buildFallback(),
    );
  }
}
