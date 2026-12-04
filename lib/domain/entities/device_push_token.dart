/// Supported mobile/client platforms for push device registration.
enum DevicePushPlatform {
  android,
  ios,
  web;

  String get storageKey => name;

  static DevicePushPlatform fromString(String value) {
    return DevicePushPlatform.values.firstWhere(
      (e) => e.name.toLowerCase() == value.trim().toLowerCase(),
      orElse: () => DevicePushPlatform.android,
    );
  }
}

/// Pure domain entity representing a registered device push token bound to an account.
class DevicePushToken {
  final String? id;
  final String userAccountId;
  final String token;
  final DevicePushPlatform platform;
  final DateTime updatedAt;

  const DevicePushToken({
    this.id,
    required this.userAccountId,
    required this.token,
    required this.platform,
    required this.updatedAt,
  });

  /// Returns a safe redacted representation that never exposes raw FCM tokens.
  static String redactToken(String? rawToken) {
    final trimmed = rawToken?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '[EMPTY]';
    }
    return '[REDACTED:len=${trimmed.length}]';
  }

  String get redactedToken => redactToken(token);

  @override
  String toString() {
    return 'DevicePushToken(id: $id, userAccountId: $userAccountId, '
        'token: $redactedToken, platform: ${platform.storageKey}, '
        'updatedAt: ${updatedAt.toIso8601String()})';
  }
}
