import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HU 32.1 Migration, AndroidManifest & iOS Info.plist Contracts', () {
    test('SQL migration provisions user_device_tokens in both vifutboldev and vifutbolprod with RLS and cascade delete', () {
      final sql = File(
        'supabase/migrations/202612040001_user_device_tokens_fcm.sql',
      ).readAsStringSync();

      expect(sql, contains("'vifutboldev'"));
      expect(sql, contains("'vifutbolprod'"));
      expect(sql, contains('user_device_tokens'));
      expect(sql, contains('ON DELETE CASCADE'));
      expect(sql, contains('ENABLE ROW LEVEL SECURITY'));
      expect(sql, contains('current_user_account_id()'));
      expect(sql, contains('upsert_user_device_token'));
    });

    test('AndroidManifest declares POST_NOTIFICATIONS, high-importance channel, and monochrome icon', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(manifest, contains('android.permission.POST_NOTIFICATIONS'));
      expect(
        manifest,
        contains('com.google.firebase.messaging.default_notification_channel_id'),
      );
      expect(manifest, contains('vifutbol_high_importance'));
      expect(
        manifest,
        contains('com.google.firebase.messaging.default_notification_icon'),
      );
      expect(
        File('android/app/src/main/res/drawable/ic_stat_vifutbol.xml').existsSync(),
        isTrue,
      );
    });

    test('iOS Info.plist enables remote-notification background mode', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, contains('UIBackgroundModes'));
      expect(plist, contains('<string>remote-notification</string>'));
    });
  });
}
