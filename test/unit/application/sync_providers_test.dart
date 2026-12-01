import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vifutbol/application/providers/foundation_providers.dart';
import 'package:vifutbol/application/providers/supabase_providers.dart';
import 'package:vifutbol/application/providers/sync_providers.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

void main() {
  group('isRemoteCloudSyncEnabledProvider environment activation (HU 31.1)', () {
    test('enables remote cloud sync in configured PROD (vifutbolprod) and DEV', () {
      final prodConfig = EnvironmentConfig.production(
        supabase: const SupabaseConfig(
          url: 'https://supabase.artbusinesstechnology.com',
          anonKey: 'prod-anon-key',
          schema: 'vifutbolprod',
        ),
      );
      final devConfig = EnvironmentConfig.development(
        supabase: const SupabaseConfig(
          url: 'https://supabase.artbusinesstechnology.com',
          anonKey: 'dev-anon-key',
          schema: 'vifutboldev',
        ),
      );

      for (final config in [prodConfig, devConfig]) {
        final container = ProviderContainer(
          overrides: [
            environmentConfigProvider.overrideWithValue(config),
            supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
          ],
        );
        addTearDown(container.dispose);
        expect(container.read(isRemoteCloudSyncEnabledProvider), isTrue);
      }
    });

    test('disables remote cloud sync when PROD config is empty or client is null', () {
      final unconfiguredProd = EnvironmentConfig.production();
      final containerNoCreds = ProviderContainer(
        overrides: [
          environmentConfigProvider.overrideWithValue(unconfiguredProd),
          supabaseClientProvider.overrideWithValue(_MockSupabaseClient()),
        ],
      );
      addTearDown(containerNoCreds.dispose);
      expect(containerNoCreds.read(isRemoteCloudSyncEnabledProvider), isFalse);

      final configuredProd = EnvironmentConfig.production(
        supabase: const SupabaseConfig(
          url: 'https://supabase.artbusinesstechnology.com',
          anonKey: 'prod-anon-key',
          schema: 'vifutbolprod',
        ),
      );
      final containerNullClient = ProviderContainer(
        overrides: [
          environmentConfigProvider.overrideWithValue(configuredProd),
          supabaseClientProvider.overrideWithValue(null),
        ],
      );
      addTearDown(containerNullClient.dispose);
      expect(containerNullClient.read(isRemoteCloudSyncEnabledProvider), isFalse);
    });
  });
}
