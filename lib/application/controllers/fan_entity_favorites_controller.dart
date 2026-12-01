import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vifutbol/application/use_cases/manage_fan_favorites_use_case.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';

/// Reactive presentation state for authenticated fan favorites (competitions & players).
class FanEntityFavoritesState {
  const FanEntityFavoritesState({
    this.items = const [],
    this.isLoading = false,
    this.errorMessage,
    this.inFlightKeys = const {},
  });

  final List<FanFavoriteItem> items;
  final bool isLoading;
  final String? errorMessage;
  final Set<String> inFlightKeys;

  List<FanFavoriteItem> get competitions => items
      .where((item) => item.targetType == FanFavoriteTargetType.competition)
      .toList();

  List<FanFavoriteItem> get teams => items
      .where((item) => item.targetType == FanFavoriteTargetType.team)
      .toList();

  List<FanFavoriteItem> get players => items
      .where((item) => item.targetType == FanFavoriteTargetType.player)
      .toList();

  bool isFavorite(FanFavoriteTargetType targetType, String targetId) {
    final cleanId = targetId.trim();
    return items.any(
      (item) => item.targetType == targetType && item.targetId == cleanId,
    );
  }

  bool isTargetInFlight(FanFavoriteTargetType targetType, String targetId) {
    return inFlightKeys.contains('${targetType.code}:${targetId.trim()}');
  }

  FanEntityFavoritesState copyWith({
    List<FanFavoriteItem>? items,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    Set<String>? inFlightKeys,
  }) {
    return FanEntityFavoritesState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      inFlightKeys: inFlightKeys ?? this.inFlightKeys,
    );
  }
}

/// Controller coordinating authenticated-fan competition & player favorites with
/// single-flight per-item protection and reactive cross-view synchronization.
class FanEntityFavoritesController
    extends StateNotifier<FanEntityFavoritesState> {
  FanEntityFavoritesController({
    required this.useCase,
    UserAccount? initialUser,
  }) : _activeUser = initialUser,
       super(const FanEntityFavoritesState()) {
    bindUser(initialUser);
  }

  final ManageFanFavoritesUseCase useCase;
  UserAccount? _activeUser;
  StreamSubscription<List<FanFavoriteItem>>? _subscription;

  void bindUser(UserAccount? user) {
    final prevAuthorized = ManageFanFavoritesUseCase.isAuthorizedFan(_activeUser);
    final nextAuthorized = ManageFanFavoritesUseCase.isAuthorizedFan(user);
    final sameUser = _activeUser?.id == user?.id && prevAuthorized == nextAuthorized;
    _activeUser = user;

    if (!nextAuthorized) {
      _subscription?.cancel();
      _subscription = null;
      state = const FanEntityFavoritesState();
      return;
    }

    if (sameUser && _subscription != null) {
      return;
    }

    _subscription?.cancel();
    state = state.copyWith(isLoading: true, clearError: true);
    _subscription = useCase.watchFavorites(user).listen(
      (items) {
        if (!mounted) return;
        state = state.copyWith(items: items, isLoading: false, clearError: true);
      },
      onError: (_) {
        if (!mounted) return;
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'No se pudieron cargar tus favoritos. Intenta nuevamente.',
        );
      },
    );
  }

  Future<void> refresh() async {
    final user = _activeUser;
    if (!ManageFanFavoritesUseCase.isAuthorizedFan(user)) {
      state = const FanEntityFavoritesState();
      return;
    }
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final loaded = await useCase.loadFavorites(user);
      if (!mounted) return;
      state = state.copyWith(items: loaded, isLoading: false, clearError: true);
    } catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: error is AppFailure
            ? error.message
            : 'No se pudieron cargar tus favoritos. Intenta nuevamente.',
      );
    }
  }

  /// Toggles a favorite target with single-flight protection and optimistic UI update.
  /// Returns `true` if newly followed, `false` if unfollowed, or `null` if ignored/rejected.
  Future<bool?> toggleFavorite({
    required FanFavoriteTargetType targetType,
    required String targetId,
    required String targetName,
    String? targetSubtitle,
    String? targetAvatarUrl,
  }) async {
    final key = '${targetType.code}:${targetId.trim()}';
    if (state.inFlightKeys.contains(key)) {
      return null;
    }

    final previousItems = state.items;
    final wasFavorite = state.isFavorite(targetType, targetId);
    final now = DateTime.now();

    final optimisticItems = wasFavorite
        ? previousItems
              .where(
                (i) =>
                    !(i.targetType == targetType &&
                        i.targetId == targetId.trim()),
              )
              .toList()
        : [
            FanFavoriteItem(
              userId: _activeUser?.id ?? '',
              targetType: targetType,
              targetId: targetId.trim(),
              targetName: targetName.trim(),
              targetSubtitle: targetSubtitle?.trim(),
              targetAvatarUrl: targetAvatarUrl?.trim(),
              createdAt: now,
              updatedAt: now,
            ),
            ...previousItems,
          ];

    state = state.copyWith(
      items: ManageFanFavoritesUseCase.isAuthorizedFan(_activeUser)
          ? optimisticItems
          : previousItems,
      inFlightKeys: {...state.inFlightKeys, key},
      clearError: true,
    );

    try {
      final result = await useCase.toggleFavorite(
        user: _activeUser,
        targetType: targetType,
        targetId: targetId,
        targetName: targetName,
        targetSubtitle: targetSubtitle,
        targetAvatarUrl: targetAvatarUrl,
        now: now,
      );
      if (!mounted) return result;
      final refreshed = await useCase.loadFavorites(_activeUser);
      if (!mounted) return result;
      state = state.copyWith(
        items: refreshed,
        inFlightKeys: {...state.inFlightKeys}..remove(key),
        clearError: true,
      );
      return result;
    } catch (error) {
      if (!mounted) return null;
      state = state.copyWith(
        items: previousItems,
        inFlightKeys: {...state.inFlightKeys}..remove(key),
        errorMessage: error is AppFailure
            ? error.message
            : 'No se pudo actualizar tus favoritos. Intenta nuevamente.',
      );
      return null;
    }
  }

  Future<void> saveSuggestedFavorites(List<FanFavoriteItem> items) async {
    await useCase.addSuggestedFavorites(user: _activeUser, items: items);
    final refreshed = await useCase.loadFavorites(_activeUser);
    if (!mounted) return;
    state = state.copyWith(items: refreshed, clearError: true);
  }

  Future<bool> removeFavorite({
    required FanFavoriteTargetType targetType,
    required String targetId,
  }) async {
    final key = '${targetType.code}:${targetId.trim()}';
    if (state.inFlightKeys.contains(key)) return false;

    final previousItems = state.items;
    state = state.copyWith(
      items: previousItems
          .where(
            (i) =>
                !(i.targetType == targetType &&
                    i.targetId == targetId.trim()),
          )
          .toList(),
      inFlightKeys: {...state.inFlightKeys, key},
      clearError: true,
    );

    try {
      await useCase.removeFavorite(
        user: _activeUser,
        targetType: targetType,
        targetId: targetId,
      );
      if (!mounted) return true;
      final refreshed = await useCase.loadFavorites(_activeUser);
      if (!mounted) return true;
      state = state.copyWith(
        items: refreshed,
        inFlightKeys: {...state.inFlightKeys}..remove(key),
        clearError: true,
      );
      return true;
    } catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        items: previousItems,
        inFlightKeys: {...state.inFlightKeys}..remove(key),
        errorMessage: error is AppFailure
            ? error.message
            : 'No se pudo eliminar el favorito. Intenta nuevamente.',
      );
      return false;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
