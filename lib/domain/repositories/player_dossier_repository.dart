import 'package:vifutbol/domain/entities/player_dossier.dart';

/// Repository contract for hydrating a consolidated [PlayerDossier].
abstract interface class PlayerDossierRepository {
  /// Fetches consolidated dossier data for [initialDossier], returning
  /// [initialDossier] when offline or when no extended remote profile exists.
  Future<PlayerDossier> fetchDossier(PlayerDossier initialDossier);
}
