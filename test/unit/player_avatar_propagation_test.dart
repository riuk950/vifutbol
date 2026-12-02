import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';

void main() {
  group('HU 28.3 — photoUrl propagation in RegisteredPlayer and PlayerDossier', () {
    test('RegisteredPlayer preserves photoUrl in JSON roundtrip and supports photo_url key', () {
      const player = RegisteredPlayer(
        id: 'p-1',
        fullName: 'Luis Díaz',
        documentId: '10456789',
        shirtNumber: 7,
        position: PlayerPosition.forward,
        isEligible: true,
        photoUrl: 'https://cdn.example.com/avatars/lucho.jpg',
      );

      final json = player.toJson();
      expect(json['photoUrl'], 'https://cdn.example.com/avatars/lucho.jpg');

      final fromCamel = RegisteredPlayer.fromJson(json);
      expect(fromCamel, player);
      expect(fromCamel.photoUrl, 'https://cdn.example.com/avatars/lucho.jpg');

      final fromSnake = RegisteredPlayer.fromJson({
        'id': 'p-2',
        'fullName': 'James Rodríguez',
        'documentId': '10101010',
        'shirtNumber': 10,
        'position': 'midfielder',
        'photo_url': '  /tmp/james.png  ',
      });
      expect(fromSnake.photoUrl, '/tmp/james.png');

      final fromBlank = RegisteredPlayer.fromJson({
        'id': 'p-3',
        'fullName': 'Juan Cuadrado',
        'documentId': '98765432',
        'shirtNumber': 11,
        'position': 'midfielder',
        'photo_url': '   ',
      });
      expect(fromBlank.photoUrl, isNull);
    });

    test('RegisteredPlayer copyWith and equality track photoUrl', () {
      const base = RegisteredPlayer(
        id: 'p-1',
        fullName: 'Daniel Muñoz',
        documentId: '11223344',
        shirtNumber: 21,
        position: PlayerPosition.defender,
      );
      final updated = base.copyWith(photoUrl: '/local/munoz.png');

      expect(updated.photoUrl, '/local/munoz.png');
      expect(updated == base, isFalse);
      expect(updated.hashCode == base.hashCode, isFalse);
    });

    test('PlayerDossier.fromRegisteredPlayer propagates player.photoUrl', () {
      const player = RegisteredPlayer(
        id: 'p-4',
        fullName: 'Camilo Vargas',
        documentId: '44556677',
        shirtNumber: 12,
        position: PlayerPosition.goalkeeper,
        photoUrl: 'https://cdn.example.com/avatars/vargas.png',
      );

      final dossier = PlayerDossier.fromRegisteredPlayer(
        player,
        teamName: 'Atlas FC',
        teamShortCode: 'ATL',
      );

      expect(dossier.photoUrl, 'https://cdn.example.com/avatars/vargas.png');
      expect(dossier.shirtNumber, 12);
    });
  });
}
