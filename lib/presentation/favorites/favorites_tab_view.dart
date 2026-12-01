import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/application/providers/auth_providers.dart';
import 'package:vifutbol/application/providers/directory_providers.dart';
import 'package:vifutbol/application/providers/fan_entity_favorites_providers.dart';
import 'package:vifutbol/application/providers/teams_providers.dart';
import 'package:vifutbol/application/providers/tournaments_providers.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/fan_favorite_item.dart';
import 'package:vifutbol/domain/entities/player_directory_item.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/l10n/app_localizations.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_colors.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_radii_spacing.dart';
import 'package:vifutbol/presentation/design_system/kick_pulse_typography.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_badge.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_button.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_card.dart';
import 'package:vifutbol/presentation/design_system/widgets/kick_pulse_player_avatar.dart';
import 'package:vifutbol/presentation/players/player_dossier_detail_screen.dart';
import 'package:vifutbol/presentation/teams/team_detail_screen.dart';
import 'package:vifutbol/presentation/teams/widgets/kick_pulse_team_crest.dart';
import 'package:vifutbol/presentation/tournaments/competition_detail_screen.dart';
import 'package:vifutbol/presentation/tournaments/widgets/tournament_rules_summary_card.dart';

/// Exclusive tab displaying the authenticated Fan's followed competitions and
/// players with quick unfollow, detail navigation, and Spanish empty state.
class FavoritesTabView extends ConsumerWidget {
  const FavoritesTabView({super.key});

  String _competitionSubtitle(
    AppLocalizations l10n,
    FanFavoriteItem item,
    ChampionshipTournament? liveTournament,
  ) {
    if (liveTournament != null) {
      final formatText = l10n.formatLabel(liveTournament.format);
      final statusText = l10n.statusLabel(liveTournament.status);
      return '$formatText · $statusText';
    }
    final cached = item.targetSubtitle?.trim();
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    return l10n.favoritesFollowingBadge;
  }

  PlayerDossier _resolvePlayerDossier(
    List<PlayerDirectoryItem> loadedPlayers,
    FanFavoriteItem item,
  ) {
    for (final dirItem in loadedPlayers) {
      if (dirItem.player.id == item.targetId) {
        return PlayerDossier.fromDirectoryItem(dirItem);
      }
    }

    return PlayerDossier(
      playerId: item.targetId,
      fullName: item.targetName,
      primaryPosition: PlayerPosition.midfielder,
      photoUrl: item.targetAvatarUrl,
      teamName: item.targetSubtitle,
    );
  }

  Future<void> _handleRemove(
    BuildContext context,
    WidgetRef ref,
    FanFavoriteItem item,
  ) async {
    final removed = await ref
        .read(fanEntityFavoritesControllerProvider.notifier)
        .removeFavorite(
          targetType: item.targetType,
          targetId: item.targetId,
        );
    if (!context.mounted || !removed) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.favoritesRemovedFeedback),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  String _deriveShortCode(FanFavoriteItem item, TeamDirectoryItem? liveTeam) {
    final liveCode = liveTeam?.shortCode.trim();
    if (liveCode != null && liveCode.isNotEmpty) return liveCode;
    final sub = item.targetSubtitle?.trim();
    if (sub != null && sub.isNotEmpty && sub.length <= 4) {
      return sub.toUpperCase();
    }
    final words = item.targetName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    if (words.isNotEmpty) {
      final w = words.first;
      return w.substring(0, w.length >= 3 ? 3 : w.length).toUpperCase();
    }
    return 'EQ';
  }

  void _openTeamDetail(
    BuildContext context,
    WidgetRef ref,
    FanFavoriteItem item,
  ) {
    var targetTeamId = item.targetId;
    try {
      final enrolledTeams = ref.read(teamsControllerProvider).teams;
      final normalizedName = item.targetName.trim().toLowerCase();
      final idx = enrolledTeams.indexWhere(
        (t) => t.id == item.targetId || t.normalizedName == normalizedName,
      );
      if (idx >= 0) {
        targetTeamId = enrolledTeams[idx].id;
      }
      ref.read(teamsControllerProvider.notifier).selectTeam(targetTeamId);
    } catch (_) {
      // Safe fallback in isolated widget tests.
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TeamDetailScreen(teamId: targetTeamId),
        settings: RouteSettings(name: '/teams/$targetTeamId'),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    UserAccount? currentUser;
    try {
      currentUser = ref.watch(authControllerProvider).session?.user;
    } catch (_) {
      currentUser = null;
    }

    if (currentUser == null || currentUser.isGuestFan) {
      return Center(
        child: SingleChildScrollView(
          key: const Key('favorites_guest_cta_view'),
          padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceLg),
          child: KickPulseCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: KickPulseColors.accentPrimary.withAlpha(28),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: KickPulseColors.accentPrimary,
                    size: 34,
                  ),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                Text(
                  l10n.favoritesGuestTitle,
                  textAlign: TextAlign.center,
                  style: KickPulseTypography.sectionHeader,
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                Text(
                  l10n.favoritesGuestSubtitle,
                  textAlign: TextAlign.center,
                  style: KickPulseTypography.bodyPrimary.copyWith(
                    color: KickPulseColors.textSecondary,
                  ),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
                KickPulseButton(
                  key: const Key('favorites_guest_auth_cta_button'),
                  label: l10n.favoritesGuestAuthAction,
                  icon: const Icon(Icons.login_rounded, size: 18),
                  isFullWidth: true,
                  onPressed: () async {
                    Navigator.of(context).pushNamed('/auth');
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    final favState = ref.watch(fanEntityFavoritesControllerProvider);

    List<ChampionshipTournament> loadedTournaments = const [];
    try {
      loadedTournaments = ref.watch(tournamentsControllerProvider).tournaments;
    } catch (_) {
      // Safe fallback in isolated widget tests.
    }

    List<TeamDirectoryItem> loadedTeams = const [];
    if (favState.teams.isNotEmpty) {
      try {
        loadedTeams = ref.watch(teamsDirectoryControllerProvider).allTeams;
      } catch (_) {
        // Safe fallback in isolated widget tests.
      }
    }

    List<PlayerDirectoryItem> loadedPlayers = const [];
    if (favState.players.isNotEmpty) {
      try {
        loadedPlayers = ref.watch(playersDirectoryControllerProvider).allPlayers;
      } catch (_) {
        // Safe fallback in isolated widget tests.
      }
    }

    if (favState.isLoading && favState.items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: KickPulseColors.accentPrimary),
      );
    }

    if (favState.errorMessage != null && favState.items.isEmpty) {
      return Center(
        key: const Key('favorites_error_state'),
        child: Padding(
          padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: KickPulseColors.accentWarning,
                size: 44,
              ),
              const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
              Text(
                favState.errorMessage ?? l10n.favoritesLoadError,
                textAlign: TextAlign.center,
                style: KickPulseTypography.bodyPrimary,
              ),
              const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
              KickPulseButton(
                key: const Key('favorites_retry_button'),
                label: l10n.favoritesRetryAction,
                onPressed: () => ref
                    .read(fanEntityFavoritesControllerProvider.notifier)
                    .refresh(),
              ),
            ],
          ),
        ),
      );
    }

    final competitions = favState.competitions;
    final teams = favState.teams;
    final players = favState.players;

    if (competitions.isEmpty && teams.isEmpty && players.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          key: const Key('favorites_empty_state'),
          padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceLg),
          child: KickPulseCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.favorite_border_rounded,
                  color: KickPulseColors.accentPrimary,
                  size: 48,
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceMd),
                Text(
                  l10n.favoritesEmptyTitle,
                  textAlign: TextAlign.center,
                  style: KickPulseTypography.sectionHeader,
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                Text(
                  l10n.favoritesEmptySubtitle,
                  textAlign: TextAlign.center,
                  style: KickPulseTypography.bodyPrimary.copyWith(
                    color: KickPulseColors.textSecondary,
                  ),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
                KickPulseButton(
                  key: const Key('favorites_explore_competitions_button'),
                  label: l10n.favoritesExploreCompetitionsAction,
                  icon: const Icon(Icons.emoji_events_outlined, size: 18),
                  isFullWidth: true,
                  onPressed: () =>
                      Navigator.of(context).pushNamed('/competitions'),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                KickPulseButton(
                  key: const Key('favorites_explore_teams_button'),
                  label: l10n.favoritesExploreTeamsAction,
                  variant: KickPulseButtonVariant.outline,
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  isFullWidth: true,
                  onPressed: () => Navigator.of(context).pushNamed('/teams'),
                ),
                const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
                KickPulseButton(
                  key: const Key('favorites_explore_players_button'),
                  label: l10n.favoritesExplorePlayersAction,
                  variant: KickPulseButtonVariant.outline,
                  icon: const Icon(Icons.groups_outlined, size: 18),
                  isFullWidth: true,
                  onPressed: () => Navigator.of(context).pushNamed('/players'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: KickPulseColors.accentPrimary,
      onRefresh: () =>
          ref.read(fanEntityFavoritesControllerProvider.notifier).refresh(),
      child: ListView(
        key: const Key('favorites_populated_list'),
        padding: const EdgeInsets.all(KickPulseRadiiSpacing.spaceMd),
        children: [
          Row(
            children: [
              const Icon(
                Icons.favorite,
                color: KickPulseColors.accentLive,
                size: 22,
              ),
              const SizedBox(width: KickPulseRadiiSpacing.spaceSm),
              Expanded(
                child: Text(
                  l10n.favoritesTitle,
                  style: KickPulseTypography.screenTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (competitions.isNotEmpty) ...[
            const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
            Text(
              l10n.favoritesCompetitionsSection,
              key: const Key('favorites_competitions_header'),
              style: KickPulseTypography.sectionHeader,
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
            ...competitions.map((item) {
              final liveTournament = loadedTournaments
                  .where((t) => t.id == item.targetId)
                  .firstOrNull;
              final title = liveTournament?.name ?? item.targetName;
              final subtitle = _competitionSubtitle(
                l10n,
                item,
                liveTournament,
              );
              final isBusy = favState.isTargetInFlight(
                FanFavoriteTargetType.competition,
                item.targetId,
              );
              return Padding(
                padding: const EdgeInsets.only(
                  bottom: KickPulseRadiiSpacing.spaceSm,
                ),
                child: KickPulseCard(
                  key: Key('favorite_competition_card_${item.targetId}'),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            CompetitionDetailScreen(tournamentId: item.targetId),
                        settings: RouteSettings(
                          name: '/competitions/${item.targetId}',
                        ),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: KickPulseColors.surfaceElevated,
                        child: Icon(
                          Icons.emoji_events_outlined,
                          color: KickPulseColors.accentPrimary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: KickPulseTypography.cardTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: KickPulseTypography.captionMeta.copyWith(
                                color: KickPulseColors.textSecondary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
                      Flexible(
                        flex: 0,
                        child: KickPulseBadge(
                          label: l10n.favoritesFollowingBadge,
                          variant: KickPulseBadgeVariant.info,
                        ),
                      ),
                      IconButton(
                        key: Key('favorite_remove_competition_${item.targetId}'),
                        icon: const Icon(
                          Icons.favorite,
                          color: KickPulseColors.accentLive,
                        ),
                        tooltip: l10n.favoritesUnfollowAction,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        onPressed: isBusy
                            ? null
                            : () => _handleRemove(context, ref, item),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (teams.isNotEmpty) ...[
            const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
            Text(
              l10n.favoritesTeamsSection,
              key: const Key('favorites_teams_header'),
              style: KickPulseTypography.sectionHeader,
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
            ...teams.map((item) {
              final liveTeam = loadedTeams
                  .where(
                    (t) =>
                        t.id == item.targetId ||
                        t.name.trim().toLowerCase() ==
                            item.targetName.trim().toLowerCase(),
                  )
                  .firstOrNull;
              final shortCode = _deriveShortCode(item, liveTeam);
              final subtitle =
                  liveTeam?.categoryLabel?.trim().isNotEmpty == true
                  ? '${liveTeam!.shortCode} · ${liveTeam.categoryLabel!.trim()}'
                  : (item.targetSubtitle?.trim().isNotEmpty == true
                        ? item.targetSubtitle!.trim()
                        : shortCode);
              final isBusy = favState.isTargetInFlight(
                FanFavoriteTargetType.team,
                item.targetId,
              );
              return Padding(
                padding: const EdgeInsets.only(
                  bottom: KickPulseRadiiSpacing.spaceSm,
                ),
                child: KickPulseCard(
                  key: Key('favorite_team_card_${item.targetId}'),
                  onTap: () => _openTeamDetail(context, ref, item),
                  child: Row(
                    children: [
                      KickPulseTeamCrest(
                        key: Key('favorite_team_crest_${item.targetId}'),
                        shortCode: shortCode,
                        crestShape:
                            liveTeam?.crestShape ?? TeamCrestShape.circle,
                        primaryColorHex:
                            liveTeam?.primaryColorHex ?? 0xFF00E676,
                        secondaryColorHex:
                            liveTeam?.secondaryColorHex ?? 0xFF0A0E17,
                        crestUrl: liveTeam?.crestUrl ?? item.targetAvatarUrl,
                        size: 40.0,
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              liveTeam?.name ?? item.targetName,
                              style: KickPulseTypography.cardTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: KickPulseTypography.captionMeta.copyWith(
                                  color: KickPulseColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
                      Flexible(
                        flex: 0,
                        child: KickPulseBadge(
                          label: l10n.favoritesFollowingBadge,
                          variant: KickPulseBadgeVariant.info,
                        ),
                      ),
                      IconButton(
                        key: Key('favorite_remove_team_${item.targetId}'),
                        icon: const Icon(
                          Icons.favorite,
                          color: KickPulseColors.accentLive,
                        ),
                        tooltip: l10n.favoritesUnfollowAction,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        onPressed: isBusy
                            ? null
                            : () => _handleRemove(context, ref, item),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (players.isNotEmpty) ...[
            const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
            Text(
              l10n.favoritesPlayersSection,
              key: const Key('favorites_players_header'),
              style: KickPulseTypography.sectionHeader,
            ),
            const SizedBox(height: KickPulseRadiiSpacing.spaceSm),
            ...players.map((item) {
              final isBusy = favState.isTargetInFlight(
                FanFavoriteTargetType.player,
                item.targetId,
              );
              final subtitle = item.targetSubtitle?.trim();
              return Padding(
                padding: const EdgeInsets.only(
                  bottom: KickPulseRadiiSpacing.spaceSm,
                ),
                child: KickPulseCard(
                  key: Key('favorite_player_card_${item.targetId}'),
                  onTap: () {
                    final dossier = _resolvePlayerDossier(loadedPlayers, item);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PlayerDossierDetailScreen(initialDossier: dossier),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      KickPulsePlayerAvatar(
                        key: Key('favorite_player_avatar_${item.targetId}'),
                        fullName: item.targetName,
                        photoUrl: item.targetAvatarUrl,
                        radius: 20,
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.targetName,
                              style: KickPulseTypography.cardTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subtitle != null && subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: KickPulseTypography.captionMeta.copyWith(
                                  color: KickPulseColors.textSecondary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: KickPulseRadiiSpacing.spaceXs),
                      IconButton(
                        key: Key('favorite_remove_player_${item.targetId}'),
                        icon: const Icon(
                          Icons.favorite,
                          color: KickPulseColors.accentLive,
                        ),
                        tooltip: l10n.favoritesUnfollowAction,
                        constraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: 40,
                        ),
                        onPressed: isBusy
                            ? null
                            : () => _handleRemove(context, ref, item),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: KickPulseRadiiSpacing.spaceLg),
        ],
      ),
    );
  }
}
