import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/repositories/player_dossier_repository.dart';
import 'package:vifutbol/infrastructure/sync/hybrid_repository_support.dart';

/// Supabase-backed [PlayerDossierRepository] invoking `vifutboldev.get_player_dossier`.
class SupabasePlayerDossierRepository implements PlayerDossierRepository {
  SupabasePlayerDossierRepository({
    required this.client,
    required this.schema,
  });

  final SupabaseClient client;
  final String schema;

  @override
  Future<PlayerDossier> fetchDossier(PlayerDossier initialDossier) async {
    try {
      final safePlayerId = HybridRepositorySupport.uuidOrNull(
        initialDossier.playerId,
      );
      final docId = initialDossier.documentId?.trim();
      if (safePlayerId == null && (docId == null || docId.isEmpty)) {
        return initialDossier;
      }

      final response = await client.schema(schema).rpc(
        'get_player_dossier',
        params: {
          'p_player_id': ?safePlayerId,
          if (docId != null && docId.isNotEmpty) 'p_document_id': docId,
        },
      );

      if (response is Map<String, dynamic>) {
        return PlayerDossier.fromRpcJson(response, fallback: initialDossier);
      }
      if (response is Map) {
        return PlayerDossier.fromRpcJson(
          Map<String, dynamic>.from(response),
          fallback: initialDossier,
        );
      }
      return initialDossier;
    } catch (_) {
      return initialDossier;
    }
  }
}

/// Local fallback repository when remote cloud sync is disabled.
class LocalPlayerDossierRepository implements PlayerDossierRepository {
  const LocalPlayerDossierRepository();

  @override
  Future<PlayerDossier> fetchDossier(PlayerDossier initialDossier) async {
    return initialDossier;
  }
}
