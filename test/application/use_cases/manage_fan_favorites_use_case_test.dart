import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/use_cases/manage_fan_favorites_use_case.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';
import 'package:vifutbol/domain/repositories/fan_entity_favorites_repository.dart';

class _MockFanEntityFavoritesRepository extends Mock
    implements FanEntityFavoritesRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      FanFavoriteItem(
        userId: 'fallback',
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-1',
        targetName: 'Fallback',
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    registerFallbackValue(FanFavoriteTargetType.competition);
  });

  late _MockFanEntityFavoritesRepository repository;
  late ManageFanFavoritesUseCase useCase;

  final fanUser = UserAccount(
    id: 'fan-1',
    fullName: 'Carlos Fan',
    email: 'fan@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );

  final guestUser = UserAccount.guestFan(id: 'guest-1');

  setUp(() {
    repository = _MockFanEntityFavoritesRepository();
    useCase = ManageFanFavoritesUseCase(repository: repository);
  });

  group('ManageFanFavoritesUseCase authorization gate', () {
    test('isAuthorizedFan returns true only for authenticated non-guest fan', () {
      expect(ManageFanFavoritesUseCase.isAuthorizedFan(fanUser), isTrue);
      expect(ManageFanFavoritesUseCase.isAuthorizedFan(null), isFalse);
      expect(ManageFanFavoritesUseCase.isAuthorizedFan(guestUser), isFalse);
      for (final role in [
        UserRole.organizer,
        UserRole.coach,
        UserRole.referee,
        UserRole.player,
      ]) {
        final nonFan = UserAccount(
          id: 'u-${role.name}',
          fullName: 'User ${role.name}',
          email: '${role.name}@vifutbol.com',
          activeRole: role,
        );
        expect(ManageFanFavoritesUseCase.isAuthorizedFan(nonFan), isFalse);
      }
    });

    test('rejects null, guest fan, and all 4 non-fan roles with 0 repository writes', () async {
      final unauthorizedUsers = <UserAccount?>[
        null,
        guestUser,
        ...[
          UserRole.organizer,
          UserRole.coach,
          UserRole.referee,
          UserRole.player,
        ].map(
          (role) => UserAccount(
            id: 'u-${role.name}',
            fullName: 'User ${role.name}',
            email: '${role.name}@vifutbol.com',
            activeRole: role,
          ),
        ),
      ];

      for (final actor in unauthorizedUsers) {
        await expectLater(
          () => useCase.toggleFavorite(
            user: actor,
            targetType: FanFavoriteTargetType.competition,
            targetId: 't-1',
            targetName: 'Copa',
          ),
          throwsA(isA<FanFavoritesFailure>()),
        );
        await expectLater(
          () => useCase.addSuggestedFavorites(
            user: actor,
            items: [
              FanFavoriteItem(
                userId: 'any',
                targetType: FanFavoriteTargetType.player,
                targetId: 'p-1',
                targetName: 'Jugador',
                createdAt: DateTime(2026, 12, 1),
                updatedAt: DateTime(2026, 12, 1),
              ),
            ],
          ),
          throwsA(isA<FanFavoritesFailure>()),
        );
      }

      verifyNever(() => repository.addFavorite(any()));
      verifyNever(() => repository.addFavoritesBatch(any()));
      verifyNever(
        () => repository.removeFavorite(
          userId: any(named: 'userId'),
          targetType: any(named: 'targetType'),
          targetId: any(named: 'targetId'),
        ),
      );
    });
  });

  group('ManageFanFavoritesUseCase toggle and batch suggestions', () {
    test('toggleFavorite adds when absent and removes when already present', () async {
      final existing = FanFavoriteItem(
        userId: 'fan-1',
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-1',
        targetName: 'Copa Norte',
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );

      when(() => repository.loadFavorites('fan-1'))
          .thenAnswer((_) async => const []);
      when(() => repository.addFavorite(any())).thenAnswer((_) async {});
      when(
        () => repository.removeFavorite(
          userId: any(named: 'userId'),
          targetType: any(named: 'targetType'),
          targetId: any(named: 'targetId'),
        ),
      ).thenAnswer((_) async {});

      final followed = await useCase.toggleFavorite(
        user: fanUser,
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-1',
        targetName: 'Copa Norte',
      );
      expect(followed, isTrue);
      verify(() => repository.addFavorite(any())).called(1);

      when(() => repository.loadFavorites('fan-1'))
          .thenAnswer((_) async => [existing]);

      final unfollowed = await useCase.toggleFavorite(
        user: fanUser,
        targetType: FanFavoriteTargetType.competition,
        targetId: 't-1',
        targetName: 'Copa Norte',
      );
      expect(unfollowed, isFalse);
      verify(
        () => repository.removeFavorite(
          userId: 'fan-1',
          targetType: FanFavoriteTargetType.competition,
          targetId: 't-1',
        ),
      ).called(1);
    });

    test('addSuggestedFavorites deduplicates by compositeKey and enforces owner userId', () async {
      final now = DateTime(2026, 12, 1);
      when(() => repository.addFavoritesBatch(any())).thenAnswer((_) async {});

      await useCase.addSuggestedFavorites(
        user: fanUser,
        items: [
          FanFavoriteItem(
            userId: 'wrong-id',
            targetType: FanFavoriteTargetType.competition,
            targetId: ' t-1 ',
            targetName: ' Copa Sur ',
            createdAt: now,
            updatedAt: now,
          ),
          FanFavoriteItem(
            userId: 'fan-1',
            targetType: FanFavoriteTargetType.competition,
            targetId: 't-1',
            targetName: 'Copa Sur',
            createdAt: now,
            updatedAt: now,
          ),
          FanFavoriteItem(
            userId: 'fan-1',
            targetType: FanFavoriteTargetType.team,
            targetId: 'team-1',
            targetName: 'Club Deportivo Norte',
            targetSubtitle: 'CDN',
            createdAt: now,
            updatedAt: now,
          ),
          FanFavoriteItem(
            userId: 'fan-1',
            targetType: FanFavoriteTargetType.player,
            targetId: 'p-1',
            targetName: 'Luis Díaz',
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      final captured =
          verify(() => repository.addFavoritesBatch(captureAny())).captured.single
              as List<FanFavoriteItem>;
      expect(captured.length, 3);
      expect(captured.every((item) => item.userId == 'fan-1'), isTrue);
      expect(
        captured.any((item) => item.targetType == FanFavoriteTargetType.team),
        isTrue,
      );
    });
  });
}
