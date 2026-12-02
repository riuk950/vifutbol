import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late String prodWorkflow;
  late String devWorkflow;
  late String gitignore;
  late String envProdExample;
  late String envMainProd;

  setUpAll(() {
    prodWorkflow = File('.github/workflows/ci-cd-prod.yml').readAsStringSync();
    devWorkflow = File('.github/workflows/ci-cd-dev.yml').readAsStringSync();
    gitignore = File('.gitignore').readAsStringSync();
    envProdExample = File('.env.prod.example').readAsStringSync();
    envMainProd = File('lib/env/main.prod.dart').readAsStringSync();
  });

  String extractJobSection(String workflow, String jobName, String? nextJob) {
    final start = workflow.indexOf('  $jobName:');
    if (start == -1) return '';
    if (nextJob == null) return workflow.substring(start);
    final end = workflow.indexOf('  $nextJob:', start);
    return end == -1 ? workflow.substring(start) : workflow.substring(start, end);
  }

  group('HU 31.4 PROD CI/CD Workflow Contract - Triggers & Isolation', () {
    test('PROD workflow triggers only on push to main and workflow_dispatch', () {
      final pushSectionMatch = RegExp(
        r'on:\s*\n\s*push:\s*\n\s*branches:\s*\n((?:\s*-\s*[^\n]+\n)+)',
      ).firstMatch(prodWorkflow);
      expect(pushSectionMatch, isNotNull);
      final branchesBlock = pushSectionMatch!.group(1)!;
      expect(branchesBlock, contains('- main'));
      expect(branchesBlock, isNot(contains('- develop')));

      expect(devWorkflow, contains('- develop'));
      expect(devWorkflow, isNot(contains('- main')));
    });

    test('workflow_dispatch defines distribution_channel and play_track inputs', () {
      expect(prodWorkflow, contains('workflow_dispatch:'));
      expect(prodWorkflow, contains('distribution_channel:'));
      for (final channel in ['firebase', 'play_console', 'both', 'none']) {
        expect(prodWorkflow, contains('- $channel'));
      }

      expect(prodWorkflow, contains('play_track:'));
      for (final track in ['internal', 'alpha', 'beta', 'production']) {
        expect(prodWorkflow, contains('- $track'));
      }

      expect(prodWorkflow, contains('firebase_groups:'));
    });

    test('concurrency cancels in-progress runs per ref', () {
      expect(prodWorkflow, contains('concurrency:'));
      expect(
        prodWorkflow,
        contains(r'group: ci-cd-prod-${{ github.ref }}'),
      );
      expect(prodWorkflow, contains('cancel-in-progress: true'));
    });
  });

  group('HU 31.4 Repository Hygiene & Entrypoint Invariants', () {
    test('.gitignore excludes all sensitive env, keystore, and flavor firebase files', () {
      for (final pattern in [
        '.env.*',
        'android/key.properties',
        '*.jks',
        'android/app/src/prod/google-services.json',
        'android/app/src/dev/google-services.json',
      ]) {
        expect(gitignore, contains(pattern));
      }
    });

    test('.env.prod.example documents all required PROD keys without real secrets', () {
      for (final key in [
        'SUPABASE_URL=',
        'SUPABASE_ANON_KEY=',
        'SUPABASE_SCHEMA=vifutbolprod',
        'GOOGLE_WEB_CLIENT_ID=',
      ]) {
        expect(envProdExample, contains(key));
      }
    });

    test('lib/env/main.prod.dart delegates to canonical lib/main_prod.dart', () {
      expect(envMainProd, contains('package:vifutbol/main_prod.dart'));
    });
  });

  group('HU 31.4 US1 - Quality Gate, Dual Signed Builds & Artifact Archival', () {
    test('defines preflight-secrets and quality-build-distribute with needs dependency', () {
      expect(prodWorkflow, contains('  preflight-secrets:'));
      expect(prodWorkflow, contains('  quality-build-distribute:'));
      final buildJob = extractJobSection(
        prodWorkflow,
        'quality-build-distribute',
        null,
      );
      expect(buildJob, contains('needs: preflight-secrets'));
    });

    test('quality gate runs before any secrets reference in quality-build-distribute', () {
      final buildJob = extractJobSection(
        prodWorkflow,
        'quality-build-distribute',
        null,
      );
      final firstSecretIndex = buildJob.indexOf('secrets.');
      expect(firstSecretIndex, greaterThan(0));

      for (final cmd in [
        'flutter pub get',
        'flutter gen-l10n',
        'flutter analyze',
        'flutter test',
      ]) {
        final cmdIndex = buildJob.indexOf(cmd);
        expect(cmdIndex, greaterThan(0), reason: 'Missing $cmd in build job');
        expect(
          cmdIndex,
          lessThan(firstSecretIndex),
          reason: '$cmd must execute before any secrets.* usage',
        );
      }
    });

    test('pins deterministic Java 17 and Flutter 3.44.0 with cache enabled', () {
      expect(prodWorkflow, contains("java-version: '17'"));
      expect(prodWorkflow, contains("flutter-version: '3.44.0'"));
      expect(prodWorkflow, contains('cache: true'));
    });

    test('builds both signed APK and AAB with monotonic build number and signature verification', () {
      expect(
        prodWorkflow,
        contains('flutter build apk --release --flavor prod -t lib/main_prod.dart'),
      );
      expect(
        prodWorkflow,
        contains('flutter build appbundle --release --flavor prod -t lib/main_prod.dart'),
      );
      expect(prodWorkflow, contains('--build-name'));
      expect(prodWorkflow, contains('--build-number'));
      expect(prodWorkflow, contains('1000'));
      expect(prodWorkflow, contains('GITHUB_RUN_NUMBER'));
      expect(prodWorkflow, contains('Android Debug'));
    });

    test('archives both APK and AAB with 30-day retention and error on missing files', () {
      expect(prodWorkflow, contains('actions/upload-artifact@v4'));
      expect(prodWorkflow, contains(r'vifutbol-prod-apk-${{ github.run_number }}'));
      expect(prodWorkflow, contains(r'vifutbol-prod-aab-${{ github.run_number }}'));
      expect(prodWorkflow, contains('retention-days: 30'));
      expect(prodWorkflow, contains('if-no-files-found: error'));
    });
  });

  group('HU 31.4 US2 - Controlled Distribution & Spanish Release Notes', () {
    test('guards Firebase App Distribution and distributes signed APK with release notes', () {
      expect(
        prodWorkflow,
        contains("if: needs.preflight-secrets.outputs.distribute_firebase == 'true'"),
      );
      expect(prodWorkflow, contains('firebase-tools appdistribution:distribute'));
      expect(
        prodWorkflow,
        contains('build/app/outputs/flutter-apk/app-prod-release.apk'),
      );
      expect(prodWorkflow, contains('--release-notes-file release-notes.txt'));
    });

    test('guards Google Play Console upload and targets com.vifutbol.vifutbol AAB', () {
      expect(
        prodWorkflow,
        contains("if: needs.preflight-secrets.outputs.distribute_play == 'true'"),
      );
      expect(prodWorkflow, contains('r0adkll/upload-google-play@v1'));
      expect(prodWorkflow, contains('packageName: com.vifutbol.vifutbol'));
      expect(
        prodWorkflow,
        contains('build/app/outputs/bundle/prodRelease/app-prod-release.aab'),
      );
      expect(
        prodWorkflow,
        contains(r'track: ${{ needs.preflight-secrets.outputs.play_track }}'),
      );
      expect(prodWorkflow, contains('whatsNewDirectory: distribution/whatsnew'));
    });

    test('generates Spanish whatsnew files for es-419 and es-ES', () {
      expect(prodWorkflow, contains('distribution/whatsnew/whatsnew-es-419'));
      expect(prodWorkflow, contains('distribution/whatsnew/whatsnew-es-ES'));
    });
  });

  group('HU 31.4 US3 - Fail-Fast Secret Preflight & Ephemeral Cleanup', () {
    test('preflight-secrets runs without checkout or flutter and checks scoped secrets', () {
      final preflightJob = extractJobSection(
        prodWorkflow,
        'preflight-secrets',
        'quality-build-distribute',
      );
      expect(preflightJob, isNotEmpty);
      expect(preflightJob, isNot(contains('actions/checkout')));
      expect(preflightJob, isNot(contains('flutter')));

      for (final secret in [
        'ENV_PROD_FILE',
        'GOOGLE_SERVICES_JSON_PROD',
        'ANDROID_KEYSTORE_BASE64',
        'ANDROID_KEYSTORE_PASSWORD',
        'ANDROID_KEY_PASSWORD',
        'ANDROID_KEY_ALIAS',
        'FIREBASE_SERVICE_ACCOUNT_JSON',
        'FIREBASE_APP_ID_PROD',
        'PLAY_CONSOLE_SERVICE_ACCOUNT_JSON',
      ]) {
        expect(preflightJob, contains(secret));
      }

      expect(preflightJob, contains('::error::Missing required GitHub Secret:'));
      for (final outputName in [
        'distribution_channel',
        'play_track',
        'firebase_groups',
        'distribute_firebase',
        'distribute_play',
      ]) {
        expect(preflightJob, contains(outputName));
      }
      expect(
        RegExp(r'\bGROUPS=').hasMatch(preflightJob),
        isFalse,
        reason: 'GROUPS is a reserved Bash array variable (e.g. GID 1001)',
      );
    });

    test('never echoes any secret value and enforces if: always() cleanup', () {
      const secrets = [
        'ENV_PROD_FILE',
        'GOOGLE_SERVICES_JSON_PROD',
        'ANDROID_KEYSTORE_BASE64',
        'ANDROID_KEYSTORE_PASSWORD',
        'ANDROID_KEY_PASSWORD',
        'ANDROID_KEY_ALIAS',
        'FIREBASE_SERVICE_ACCOUNT_JSON',
        'FIREBASE_APP_ID_PROD',
        'PLAY_CONSOLE_SERVICE_ACCOUNT_JSON',
      ];
      for (final secret in secrets) {
        expect(
          prodWorkflow,
          isNot(contains('echo "\$$secret"')),
          reason: 'Workflow must never echo secret $secret',
        );
        expect(
          prodWorkflow,
          isNot(contains('echo "\${$secret}"')),
          reason: 'Workflow must never echo secret $secret',
        );
      }

      expect(prodWorkflow, contains('if: always()'));
      expect(prodWorkflow, contains('/tmp/firebase-sa.json'));
      expect(prodWorkflow, contains('android/key.properties'));
      expect(prodWorkflow, contains('android/app/upload-keystore.jks'));
      expect(prodWorkflow, contains('.env.prod'));
      expect(prodWorkflow, contains('git checkout -- android/app/google-services.json'));
    });
  });
}
