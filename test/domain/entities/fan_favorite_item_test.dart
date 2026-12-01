import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';

void main() {
  group('FanFavoriteTargetType', () {
    test('parses competition, team, and player codes safely with competition default', () {
      expect(
        FanFavoriteTargetType.fromCode('competition'),
        FanFavoriteTargetType.competition,
      );
      expect(
        FanFavoriteTargetType.fromCode('team'),
        FanFavoriteTargetType.team,
      );
      expect(
        FanFavoriteTargetType.fromCode('player'),
        FanFavoriteTargetType.player,
      );
      expect(
        FanFavoriteTargetType.fromCode(null),
        FanFavoriteTargetType.competition,
      );
      expect(FanFavoriteTargetType.competition.code, 'competition');
      expect(FanFavoriteTargetType.team.code, 'team');
      expect(FanFavoriteTargetType.player.code, 'player');
    });
  });

  group('FanFavoriteItem', () {
    final now = DateTime.utc(2026, 12, 1, 14, 30);

    test('computes compositeKey from targetType and targetId', () {
      final comp = FanFavoriteItem(
        id: 'fav-1',
        userId: 'fan-1',
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-100',
        targetName: 'Copa Valle',
        createdAt: now,
        updatedAt: now,
      );
      final team = FanFavoriteItem(
        userId: 'fan-1',
        targetType: FanFavoriteTargetType.team,
        targetId: 'team-55',
        targetName: 'Atlético Nacional',
        targetSubtitle: 'ATL',
        createdAt: now,
        updatedAt: now,
      );
      final player = FanFavoriteItem(
        userId: 'fan-1',
        targetType: FanFavoriteTargetType.player,
        targetId: 'p-200',
        targetName: 'Andrés Gómez',
        createdAt: now,
        updatedAt: now,
      );

      expect(comp.compositeKey, 'competition:t-100');
      expect(team.compositeKey, 'team:team-55');
      expect(player.compositeKey, 'player:p-200');

      final teamRoundTrip = FanFavoriteItem.fromJson(team.toJson());
      expect(teamRoundTrip, equals(team));
      expect(teamRoundTrip.targetType, FanFavoriteTargetType.team);
    });

    test('serializes to JSON and deserializes accurately', () {
      final original = FanFavoriteItem(
        id: 'fav-2',
        userId: 'fan-9',
        targetType: FanFavoriteTargetType.player,
        targetId: 'p-12',
        targetName: 'Juan Pérez',
        targetSubtitle: 'Club Norte (CN)',
        targetAvatarUrl: 'https://cdn.vifutbol.com/players/juan.png',
        createdAt: now,
        updatedAt: now,
      );

      final roundTrip = FanFavoriteItem.fromJson(original.toJson());
      expect(roundTrip, equals(original));
      expect(roundTrip.id, 'fav-2');
      expect(roundTrip.targetType, FanFavoriteTargetType.player);
      expect(roundTrip.targetSubtitle, 'Club Norte (CN)');
      expect(
        roundTrip.targetAvatarUrl,
        'https://cdn.vifutbol.com/players/juan.png',
      );
    });

    test('copyWith updates targeted properties while keeping others immutable', () {
      final original = FanFavoriteItem(
        userId: 'fan-1',
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-1',
        targetName: 'Liga Local',
        createdAt: now,
        updatedAt: now,
      );

      final updated = original.copyWith(
        targetName: 'Liga Premier',
        targetSubtitle: 'Libre · En curso',
      );

      expect(updated.targetId, original.targetId);
      expect(updated.userId, original.userId);
      expect(updated.targetName, 'Liga Premier');
      expect(updated.targetSubtitle, 'Libre · En curso');
      expect(original.targetName, 'Liga Local');
    });
  });
}
