import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vifutbol/application/providers/document_scanner_providers.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/supabase_providers.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';
import 'package:vifutbol/domain/repositories/connectivity_repository.dart';
import 'package:vifutbol/infrastructure/storage/supabase_document_storage_repository.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockConnectivityRepository extends Mock
    implements ConnectivityRepository {}

void main() {
  group('documentStorageRepositoryProvider environment isolation (HU 31.1)', () {
    test('injects *-prod storage buckets when PROD environment is configured', () {
      final prodConfig = EnvironmentConfig.production(
        supabase: const SupabaseConfig(
          url: 'https://supabase.artbusinesstechnology.com',
          anonKey: 'prod-anon-key',
          schema: 'vifutbolprod',
        ),
      );
      final container = ProviderContainer(
        overrides: [
          environmentConfigProvider.overrideWithValue(prodConfig),
          supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
          connectivityRepositoryProvider.overrideWithValue(
            _MockConnectivityRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(documentStorageRepositoryProvider);
      expect(repo, isA<SupabaseDocumentStorageRepository>());
      final supaRepo = repo as SupabaseDocumentStorageRepository;
      expect(supaRepo.bucketName, 'player-documents-prod');
      expect(supaRepo.avatarBucketName, 'player-avatars-prod');
      expect(supaRepo.teamCrestBucketName, 'team-crests-prod');
    });

    test('preserves DEV storage buckets in configured DEV environment', () {
      final devConfig = EnvironmentConfig.development(
        supabase: const SupabaseConfig(
          url: 'https://supabase.artbusinesstechnology.com',
          anonKey: 'dev-anon-key',
          schema: 'vifutboldev',
        ),
      );
      final container = ProviderContainer(
        overrides: [
          environmentConfigProvider.overrideWithValue(devConfig),
          supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
          connectivityRepositoryProvider.overrideWithValue(
            _MockConnectivityRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(documentStorageRepositoryProvider);
      expect(repo, isA<SupabaseDocumentStorageRepository>());
      final supaRepo = repo as SupabaseDocumentStorageRepository;
      expect(supaRepo.bucketName, 'player-documents');
      expect(supaRepo.avatarBucketName, 'player-avatars');
      expect(supaRepo.teamCrestBucketName, 'team-crests');
    });

    test('falls back to LocalDocumentStorageRepository when PROD is unconfigured', () {
      final container = ProviderContainer(
        overrides: [
          environmentConfigProvider.overrideWithValue(
            EnvironmentConfig.production(),
          ),
          supabaseClientProvider.overrideWithValue(null),
          connectivityRepositoryProvider.overrideWithValue(
            _MockConnectivityRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);

      final repo = container.read(documentStorageRepositoryProvider);
      expect(repo, isA<LocalDocumentStorageRepository>());
    });
  });
}
