import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/supabase_providers.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/repositories/player_dossier_repository.dart';
import 'package:vifutbol/infrastructure/repositories/supabase_player_dossier_repository.dart';

/// Provides [PlayerDossierRepository] backed by Supabase when enabled, or local fallback.
final playerDossierRepositoryProvider = Provider<PlayerDossierRepository>((
  ref,
) {
  final client = ref.watch(supabaseClientProvider);
  final config = ref.watch(environmentConfigProvider);

  if (client == null) {
    return const LocalPlayerDossierRepository();
  }

  return SupabasePlayerDossierRepository(
    client: client,
    schema: config.supabase.schema,
  );
});

/// Hydrates a [PlayerDossier] asynchronously while preserving immediate local fallback data.
final playerDossierProvider = FutureProvider.family<PlayerDossier, PlayerDossier>(
  (ref, initialDossier) {
    final repository = ref.watch(playerDossierRepositoryProvider);
    return repository.fetchDossier(initialDossier);
  },
);
