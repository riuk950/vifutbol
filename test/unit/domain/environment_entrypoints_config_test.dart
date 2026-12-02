import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/app_environment.dart';

void main() {
  group('DEV and PROD EnvironmentConfig isolation (HU 23.1)', () {
    test(
      'development entrypoint config shows DEV banner and uses isolated dev prefix',
      () {
        final config = EnvironmentConfig.development();
        expect(config.environment, AppEnvironment.development);
        expect(config.showEnvironmentBanner, isTrue);
        expect(config.localStoragePrefix, 'vifutbol_dev');
        expect(config.appName, 'vifutbol DEV');
        expect(config.supabase.schema, 'vifutboldev');
        expect(config.avatarsBucket, 'player-avatars');
        expect(config.documentsBucket, 'player-documents');
        expect(config.teamCrestsBucket, 'team-crests');
      },
    );

    test(
      'production entrypoint config hides DEV banner and uses isolated prod prefix',
      () {
        final config = EnvironmentConfig.production();
        expect(config.environment, AppEnvironment.production);
        expect(config.showEnvironmentBanner, isFalse);
        expect(config.localStoragePrefix, 'vifutbol_prod');
        expect(config.appName, 'vifutbol');
        expect(config.supabase.schema, 'vifutbolprod');
        expect(config.avatarsBucket, 'player-avatars-prod');
        expect(config.documentsBucket, 'player-documents-prod');
        expect(config.teamCrestsBucket, 'team-crests-prod');
      },
    );
  });
}
