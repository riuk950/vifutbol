import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/services/player_dossier_visibility_policy.dart';

void main() {
  group('PlayerDossierVisibilityPolicy', () {
    test('allows organizer and coach to view full dossier and documents', () {
      for (final role in [UserRole.organizer, UserRole.coach]) {
        expect(
          PlayerDossierVisibilityPolicy.canViewFullDossier(role),
          isTrue,
          reason: '$role should view full dossier',
        );
        expect(
          PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(role),
          isTrue,
        );
        expect(
          PlayerDossierVisibilityPolicy.canViewOfficialDocuments(role),
          isTrue,
        );
        expect(
          PlayerDossierVisibilityPolicy.canEditProfile(),
          isFalse,
        );
      }
    });

    test('restricts fan, referee, and non-self player from sensitive fields', () {
      for (final role in [UserRole.fan, UserRole.referee, UserRole.player]) {
        expect(
          PlayerDossierVisibilityPolicy.canViewFullDossier(role),
          isFalse,
          reason: '$role should be restricted when isSelf is false',
        );
        expect(
          PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(role),
          isFalse,
        );
        expect(
          PlayerDossierVisibilityPolicy.canViewOfficialDocuments(role),
          isFalse,
        );
      }
    });

    test('allows self access and self edit when isSelf is true', () {
      expect(
        PlayerDossierVisibilityPolicy.canViewFullDossier(
          UserRole.player,
          isSelf: true,
        ),
        isTrue,
      );
      expect(
        PlayerDossierVisibilityPolicy.canViewSensitiveIdentity(
          UserRole.player,
          isSelf: true,
        ),
        isTrue,
      );
      expect(
        PlayerDossierVisibilityPolicy.canViewOfficialDocuments(
          UserRole.player,
          isSelf: true,
        ),
        isTrue,
      );
      expect(
        PlayerDossierVisibilityPolicy.canEditProfile(isSelf: true),
        isTrue,
      );
    });
  });

  group('PlayerDossier mapping', () {
    test('fromRegisteredPlayer maps core fields and team metadata', () {
      const player = RegisteredPlayer(
        id: 'p-1',
        fullName: 'Carlos Valderrama',
        documentId: '1098765432',
        position: PlayerPosition.midfielder,
        shirtNumber: 10,
      );

      final dossier = PlayerDossier.fromRegisteredPlayer(
        player,
        teamName: 'Atlético Norte',
        teamShortCode: 'ATN',
      );

      expect(dossier.playerId, 'p-1');
      expect(dossier.fullName, 'Carlos Valderrama');
      expect(dossier.documentId, '1098765432');
      expect(dossier.primaryPosition, PlayerPosition.midfielder);
      expect(dossier.shirtNumber, 10);
      expect(dossier.teamName, 'Atlético Norte');
      expect(dossier.teamShortCode, 'ATN');
    });

    test('fromDirectoryItem maps directory item fields', () {
      const item = PlayerDirectoryItem(
        player: RegisteredPlayer(
          id: 'p-2',
          fullName: 'René Higuita',
          documentId: '71234567',
          position: PlayerPosition.goalkeeper,
          shirtNumber: 1,
        ),
        teamId: 'team-nal',
        teamName: 'Atlético Nacional',
        teamShortCode: 'NAL',
        tournamentId: 't-1',
        tournamentName: 'Copa 2026',
      );

      final dossier = PlayerDossier.fromDirectoryItem(item);

      expect(dossier.playerId, 'p-2');
      expect(dossier.fullName, 'René Higuita');
      expect(dossier.teamName, 'Atlético Nacional');
      expect(dossier.primaryPosition, PlayerPosition.goalkeeper);
      expect(dossier.shirtNumber, 1);
      expect(dossier.documentId, '71234567');
    });

    test('fromRpcJson merges extended profile fields with fallback', () {
      const base = PlayerDossier(
        playerId: 'p-3',
        fullName: 'James Rodríguez',
        primaryPosition: PlayerPosition.midfielder,
        shirtNumber: 10,
      );

      final hydrated = PlayerDossier.fromRpcJson(
        {
          'player_id': 'p-3',
          'full_name': 'James David Rodríguez',
          'document_id': '1010101010',
          'phone': '+57 3001112233',
          'email': 'james@example.com',
          'sex': 'M',
          'birth_date': '1991-07-12',
          'blood_type': 'O+',
          'department': 'Norte de Santander',
          'municipality': 'Cúcuta',
          'secondary_positions': ['MCO', 'ED'],
          'document_front_url': 'u1/front.jpg',
          'document_back_url': 'u1/back.jpg',
        },
        fallback: base,
      );

      expect(hydrated.fullName, 'James David Rodríguez');
      expect(hydrated.documentId, '1010101010');
      expect(hydrated.phone, '+57 3001112233');
      expect(hydrated.email, 'james@example.com');
      expect(hydrated.bloodType, 'O+');
      expect(hydrated.department, 'Norte de Santander');
      expect(hydrated.municipality, 'Cúcuta');
      expect(hydrated.secondaryPositions, ['MCO', 'ED']);
      expect(hydrated.documentFrontUrl, 'u1/front.jpg');
      expect(hydrated.documentBackUrl, 'u1/back.jpg');
      expect(hydrated.shirtNumber, 10);
    });
  });
}
