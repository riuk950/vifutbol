import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/services/player_dossier_visibility_policy.dart';

/// Read-only consolidated player dossier for Organizer, Coach, and restricted viewer flows.
class PlayerDossier {
  final String playerId;
  final String fullName;
  final int? shirtNumber;
  final PlayerPosition primaryPosition;
  final List<String> secondaryPositions;
  final bool isEligible;
  final String? teamName;
  final String? teamShortCode;
  final String? photoUrl;
  final String? documentId;
  final String? phone;
  final String? email;
  final String? sex;
  final DateTime? birthDate;
  final String? bloodType;
  final String? department;
  final String? municipality;
  final String? documentFrontUrl;
  final String? documentBackUrl;

  const PlayerDossier({
    required this.playerId,
    required this.fullName,
    this.shirtNumber,
    required this.primaryPosition,
    this.secondaryPositions = const [],
    this.isEligible = false,
    this.teamName,
    this.teamShortCode,
    this.photoUrl,
    this.documentId,
    this.phone,
    this.email,
    this.sex,
    this.birthDate,
    this.bloodType,
    this.department,
    this.municipality,
    this.documentFrontUrl,
    this.documentBackUrl,
  });

  factory PlayerDossier.fromRegisteredPlayer(
    RegisteredPlayer player, {
    String? teamName,
    String? teamShortCode,
  }) {
    return PlayerDossier(
      playerId: player.id,
      fullName: player.fullName,
      shirtNumber: player.shirtNumber,
      primaryPosition: player.position,
      isEligible: player.isEligible,
      teamName: teamName,
      teamShortCode: teamShortCode,
      photoUrl: player.photoUrl,
      documentId: player.documentId.trim().isNotEmpty ? player.documentId.trim() : null,
    );
  }

  factory PlayerDossier.fromDirectoryItem(PlayerDirectoryItem item) {
    return PlayerDossier.fromRegisteredPlayer(
      item.player,
      teamName: item.teamName,
      teamShortCode: item.teamShortCode,
    );
  }

  factory PlayerDossier.fromRpcJson(
    Map<String, dynamic> json, {
    PlayerDossier? fallback,
  }) {
    final rawSecondary = json['secondary_positions'];
    final secondary = rawSecondary is List
        ? rawSecondary
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList(growable: false)
        : (fallback?.secondaryPositions ?? const <String>[]);

    final rawPos = json['primary_position'] as String?;
    final primaryPos = rawPos != null
        ? PlayerPosition.values.firstWhere(
            (p) => p.name == rawPos,
            orElse: () => fallback?.primaryPosition ?? PlayerPosition.midfielder,
          )
        : (fallback?.primaryPosition ?? PlayerPosition.midfielder);

    final rawBirth = json['birth_date'] as String?;
    final parsedBirth = rawBirth != null && rawBirth.trim().isNotEmpty
        ? DateTime.tryParse(rawBirth.trim())
        : fallback?.birthDate;

    String? pickText(String key, String? fb) {
      final v = json[key]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
      return fb;
    }

    return PlayerDossier(
      playerId: pickText('player_id', fallback?.playerId) ?? '',
      fullName: pickText('full_name', fallback?.fullName) ?? 'Jugador',
      shirtNumber: (json['shirt_number'] as num?)?.toInt() ?? fallback?.shirtNumber,
      primaryPosition: primaryPos,
      secondaryPositions: secondary,
      isEligible: json['is_eligible'] as bool? ?? fallback?.isEligible ?? false,
      teamName: fallback?.teamName,
      teamShortCode: fallback?.teamShortCode,
      photoUrl: pickText('photo_url', fallback?.photoUrl),
      documentId: pickText('document_id', fallback?.documentId),
      phone: pickText('phone', fallback?.phone),
      email: pickText('email', fallback?.email),
      sex: pickText('sex', fallback?.sex),
      birthDate: parsedBirth,
      bloodType: pickText('blood_type', fallback?.bloodType),
      department: pickText('department', fallback?.department),
      municipality: pickText('municipality', fallback?.municipality),
      documentFrontUrl: pickText('document_front_url', fallback?.documentFrontUrl),
      documentBackUrl: pickText('document_back_url', fallback?.documentBackUrl),
    );
  }

  /// Returns a copy of this dossier with sensitive identity and document fields
  /// stripped when [observerRole] is not authorized to view them.
  PlayerDossier sanitizedForRole(
    UserRole observerRole, {
    bool isSelf = false,
  }) {
    if (PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(
      observerRole,
      isSelf: isSelf,
    )) {
      return this;
    }
    return PlayerDossier(
      playerId: playerId,
      fullName: fullName,
      shirtNumber: shirtNumber,
      primaryPosition: primaryPosition,
      secondaryPositions: secondaryPositions,
      isEligible: isEligible,
      teamName: teamName,
      teamShortCode: teamShortCode,
      photoUrl: photoUrl,
      sex: sex,
      birthDate: birthDate,
      bloodType: bloodType,
      department: department,
      municipality: municipality,
    );
  }
}
