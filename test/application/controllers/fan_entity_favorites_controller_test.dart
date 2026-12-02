import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:vifutbol/application/controllers/fan_entity_favorites_controller.dart';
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
  late StreamController<List<FanFavoriteItem>> streamController;

  final fanUser = UserAccount(
    id: 'fan-1',
    fullName: 'Sofía Fan',
    email: 'sofia@vifutbol.com',
    activeRole: UserRole.fan,
    isGuestFan: false,
  );

  setUp(() {
    repository = _MockFanEntityFavoritesRepository();
    streamController = StreamController<List<FanFavoriteItem>>.broadcast();
    when(() => repository.watchFavorites('fan-1'))
        .thenAnswer((_) => streamController.stream);
  });

  tearDown(() async {
    await streamController.close();
  });

  test('binds reactive stream for authenticated fan and resets on logout/non-fan switch', () async {
    final controller = FanEntityFavoritesController(
      useCase: ManageFanFavoritesUseCase(repository: repository),
      initialUser: fanUser,
    );

    final item = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.competition,
      targetId: 't-1',
      targetName: 'Copa Apertura',
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    final teamItem = FanFavoriteItem(
      userId: 'fan-1',
      targetType: FanFavoriteTargetType.team,
      targetId: 'team-1',
      targetName: 'Leones FC',
      targetSubtitle: 'LFC',
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 1),
    );
    streamController.add([item, teamItem]);
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.competitions, hasLength(1));
    expect(controller.state.teams, hasLength(1));
    expect(
      controller.state.isFavorite(FanFavoriteTargetType.competition, 't-1'),
      isTrue,
    );
    expect(
      controller.state.isFavorite(FanFavoriteTargetType.team, 'team-1'),
      isTrue,
    );

    controller.bindUser(fanUser.copyWith(activeRole: UserRole.organizer));
    expect(controller.state.items, isEmpty);

    controller.bindUser(null);
    expect(controller.state.items, isEmpty);

    controller.dispose();
  });

  test('single-flight protection ignores rapid concurrent taps on the same target', () async {
    final completer = Completer<List<FanFavoriteItem>>();
    when(() => repository.loadFavorites('fan-1')).thenAnswer((_) => completer.future);
    when(() => repository.addFavorite(any())).thenAnswer((_) async {});

    final controller = FanEntityFavoritesController(
      useCase: ManageFanFavoritesUseCase(repository: repository),
      initialUser: fanUser,
    );
    streamController.add(const []);
    await Future<void>.delayed(Duration.zero);

    final firstCall = controller.toggleFavorite(
      targetType: FanFavoriteTargetType.player,
      targetId: 'p-1',
      targetName: 'Mateo Díaz',
    );
    final secondCall = controller.toggleFavorite(
      targetType: FanFavoriteTargetType.player,
      targetId: 'p-1',
      targetName: 'Mateo Díaz',
    );

    expect(await secondCall, isNull);
    completer.complete(const []);
    expect(await firstCall, isTrue);
    verify(() => repository.addFavorite(any())).called(1);

    controller.dispose();
  });

  test('rolls back optimistic update and exposes failure message when toggle fails', () async {
    when(() => repository.loadFavorites('fan-1'))
        .thenThrow(const FanFavoritesFailure('Error de red al guardar'));

    final controller = FanEntityFavoritesController(
      useCase: ManageFanFavoritesUseCase(repository: repository),
      initialUser: fanUser,
    );
    streamController.add(const []);
    await Future<void>.delayed(Duration.zero);

    final result = await controller.toggleFavorite(
      targetType: FanFavoriteTargetType.competition,
      targetId: 't-99',
      targetName: 'Torneo Fallido',
    );

    expect(result, isNull);
    expect(controller.state.items, isEmpty);
    expect(controller.state.errorMessage, contains('Error de red'));

    controller.dispose();
  });
}
