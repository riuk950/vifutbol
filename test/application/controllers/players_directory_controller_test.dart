import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/application/controllers/players_directory_controller.dart';
import 'package:vifutbol/application/controllers/teams_directory_controller.dart';
import 'package:vifutbol/domain/entities/registered_player.dart';
import 'package:vifutbol/domain/entities/team_directory_item.dart';
import 'package:vifutbol/domain/entities/team_enums.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/domain/repositories/teams_repository.dart';

class _DelayedTeamsRepository implements TeamsRepository {
  Completer<List<PlayerDirectoryItem>>? playersCompleter;
  Completer<List<TeamDirectoryItem>>? teamsCompleter;

  @override
  Future<void> deleteTeam(String teamId) async {}

  @override
  Future<List<PlayerDirectoryItem>> loadAllPlayers() {
    return playersCompleter?.future ?? Future.value(const []);
  }

  @override
  Future<List<TeamDirectoryItem>> loadAllTeams() {
    return teamsCompleter?.future ?? Future.value(const []);
  }

  @override
  Future<List<TournamentTeam>> loadTeams() async => const [];

  @override
  Future<List<TournamentTeam>> loadTeamsForTournament(
    String tournamentId,
  ) async =>
      const [];

  @override
  Future<void> replaceTeamsForTournament(
    String tournamentId,
    List<TournamentTeam> teams,
  ) async {}

  @override
  Future<TournamentTeam> saveTeam(TournamentTeam team) async => team;
}

void main() {
  test('PlayersDirectoryController ignores async completion/errors after dispose', () async {
    final repo = _DelayedTeamsRepository()
      ..playersCompleter = Completer<List<PlayerDirectoryItem>>();
    final controller = PlayersDirectoryController(teamsRepository: repo);

    final loadFuture = controller.loadPlayers();
    controller.dispose();

    repo.playersCompleter!.complete(const [
      PlayerDirectoryItem(
        player: RegisteredPlayer(
          id: 'p-1',
          fullName: 'Juan Pérez',
          documentId: '123',
          shirtNumber: 10,
          position: PlayerPosition.midfielder,
        ),
        teamId: 'team-1',
        teamName: 'Atlético',
        teamShortCode: 'ATL',
        tournamentId: 't-1',
        tournamentName: 'Copa',
      ),
    ]);
    await expectLater(loadFuture, completes);

    final refreshRepo = _DelayedTeamsRepository()
      ..playersCompleter = Completer<List<PlayerDirectoryItem>>();
    final refreshController = PlayersDirectoryController(
      teamsRepository: refreshRepo,
    );
    final refreshFuture = refreshController.refreshPlayers();
    refreshController.dispose();
    refreshRepo.playersCompleter!.complete(const []);
    expect(await refreshFuture, isFalse);

    final errorRepo = _DelayedTeamsRepository()
      ..playersCompleter = Completer<List<PlayerDirectoryItem>>();
    final errorController = PlayersDirectoryController(
      teamsRepository: errorRepo,
    );
    final errorFuture = errorController.loadPlayers();
    errorController.dispose();
    errorRepo.playersCompleter!.completeError(Exception('Network timeout'));
    await expectLater(errorFuture, completes);
  });

  test('TeamsDirectoryController ignores async completion/errors after dispose', () async {
    final repo = _DelayedTeamsRepository()
      ..teamsCompleter = Completer<List<TeamDirectoryItem>>();
    final controller = TeamsDirectoryController(teamsRepository: repo);

    final loadFuture = controller.loadTeams();
    controller.dispose();
    repo.teamsCompleter!.complete(const []);
    await expectLater(loadFuture, completes);

    final refreshRepo = _DelayedTeamsRepository()
      ..teamsCompleter = Completer<List<TeamDirectoryItem>>();
    final refreshController = TeamsDirectoryController(
      teamsRepository: refreshRepo,
    );
    final refreshFuture = refreshController.refreshTeams();
    refreshController.dispose();
    refreshRepo.teamsCompleter!.complete(const []);
    expect(await refreshFuture, isFalse);
  });
}
