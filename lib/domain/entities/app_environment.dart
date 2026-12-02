import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:vifutbol/domain/failures/app_failure.dart';

/// Runtime execution environment.
enum AppEnvironment { development, production }

/// Immutable configuration value object for Supabase backend connection.
class SupabaseConfig {
  final String url;
  final String anonKey;
  final String schema;

  const SupabaseConfig({
    required this.url,
    required this.anonKey,
    this.schema = 'public',
  });

  /// Unconfigured / local-only empty configuration.
  const SupabaseConfig.empty() : url = '', anonKey = '', schema = 'public';

  /// Whether both the URL and anonKey are provided.
  bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;

  /// Safe diagnostic representation with credentials redacted.
  Map<String, dynamic> toSafeDiagnosticMap() {
    return {
      'url': url,
      'anonKey': anonKey.isEmpty ? '[EMPTY]' : '[REDACTED]',
      'schema': schema,
      'isConfigured': isConfigured,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SupabaseConfig &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          anonKey == other.anonKey &&
          schema == other.schema;

  @override
  int get hashCode => Object.hash(url, anonKey, schema);

  @override
  String toString() {
    return 'SupabaseConfig(url: $url, anonKey: ${anonKey.isEmpty ? "[EMPTY]" : "[REDACTED]"}, schema: $schema, isConfigured: $isConfigured)';
  }
}

/// Public non-secret OAuth client configuration for federated Google Sign-In.
class GoogleAuthConfig {
  final String webClientId;
  final String iosClientId;

  const GoogleAuthConfig({
    this.webClientId = '',
    this.iosClientId = '',
  });

  const GoogleAuthConfig.empty() : webClientId = '', iosClientId = '';

  bool get hasWebClientId => webClientId.trim().isNotEmpty;
  bool get hasIosClientId => iosClientId.trim().isNotEmpty;

  Map<String, dynamic> toSafeDiagnosticMap() {
    return {
      'hasWebClientId': hasWebClientId,
      'hasIosClientId': hasIosClientId,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GoogleAuthConfig &&
          runtimeType == other.runtimeType &&
          webClientId == other.webClientId &&
          iosClientId == other.iosClientId;

  @override
  int get hashCode => Object.hash(webClientId, iosClientId);

  @override
  String toString() =>
      'GoogleAuthConfig(hasWebClientId: $hasWebClientId, hasIosClientId: $hasIosClientId)';
}

/// Immutable configuration and isolation contract for application environments.
class EnvironmentConfig {
  final AppEnvironment environment;
  final String appName;
  final String localStoragePrefix;
  final String apiBaseUrl;
  final String apiAnonKey;
  final bool showEnvironmentBanner;
  final SupabaseConfig supabase;
  final GoogleAuthConfig googleAuth;

  const EnvironmentConfig._({
    required this.environment,
    required this.appName,
    required this.localStoragePrefix,
    required this.apiBaseUrl,
    required this.apiAnonKey,
    required this.showEnvironmentBanner,
    required this.supabase,
    this.googleAuth = const GoogleAuthConfig.empty(),
  });

  /// Resolves an environment variable checking [dotenv] first, then [--dart-define],
  /// and finally falling back to [defaultValue].
  static String _resolveEnvVar(String key, {String defaultValue = ''}) {
    if (dotenv.isInitialized) {
      final value = dotenv.maybeGet(key);
      if (value != null && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return String.fromEnvironment(key, defaultValue: defaultValue);
  }

  /// Factory for development environment.
  factory EnvironmentConfig.development({
    String appName = 'vifutbol DEV',
    String localStoragePrefix = 'vifutbol_dev',
    String apiBaseUrl = 'https://dev-api.vifutbol.com',
    String apiAnonKey = 'dev-anon-key-vifutbol',
    SupabaseConfig? supabase,
    GoogleAuthConfig? googleAuth,
  }) {
    _validatePrefix(AppEnvironment.development, localStoragePrefix);
    final resolvedSupabase =
        supabase ??
        SupabaseConfig(
          url: _resolveEnvVar(
            'SUPABASE_URL',
            defaultValue: 'https://supabase.artbusinesstechnology.com',
          ),
          anonKey: _resolveEnvVar('SUPABASE_ANON_KEY', defaultValue: ''),
          schema: _resolveEnvVar(
            'SUPABASE_SCHEMA',
            defaultValue: 'vifutboldev',
          ),
        );
    _validateSupabase(AppEnvironment.development, resolvedSupabase);
    final resolvedGoogleAuth =
        googleAuth ??
        GoogleAuthConfig(
          webClientId: _resolveEnvVar('GOOGLE_WEB_CLIENT_ID', defaultValue: ''),
          iosClientId: _resolveEnvVar('GOOGLE_IOS_CLIENT_ID', defaultValue: ''),
        );

    return EnvironmentConfig._(
      environment: AppEnvironment.development,
      appName: appName,
      localStoragePrefix: localStoragePrefix,
      apiBaseUrl: apiBaseUrl,
      apiAnonKey: apiAnonKey,
      showEnvironmentBanner: true,
      supabase: resolvedSupabase,
      googleAuth: resolvedGoogleAuth,
    );
  }

  /// Factory for production environment.
  factory EnvironmentConfig.production({
    String appName = 'vifutbol',
    String localStoragePrefix = 'vifutbol_prod',
    String apiBaseUrl = 'https://api.vifutbol.com',
    String apiAnonKey = 'prod-anon-key-vifutbol',
    SupabaseConfig? supabase,
    GoogleAuthConfig? googleAuth,
  }) {
    _validatePrefix(AppEnvironment.production, localStoragePrefix);
    final resolvedSupabase =
        supabase ??
        SupabaseConfig(
          url: _resolveEnvVar('SUPABASE_URL', defaultValue: ''),
          anonKey: _resolveEnvVar('SUPABASE_ANON_KEY', defaultValue: ''),
          schema: _resolveEnvVar('SUPABASE_SCHEMA', defaultValue: 'vifutbolprod'),
        );
    _validateSupabase(AppEnvironment.production, resolvedSupabase);
    final resolvedGoogleAuth =
        googleAuth ??
        GoogleAuthConfig(
          webClientId: _resolveEnvVar('GOOGLE_WEB_CLIENT_ID', defaultValue: ''),
          iosClientId: _resolveEnvVar('GOOGLE_IOS_CLIENT_ID', defaultValue: ''),
        );

    return EnvironmentConfig._(
      environment: AppEnvironment.production,
      appName: appName,
      localStoragePrefix: localStoragePrefix,
      apiBaseUrl: apiBaseUrl,
      apiAnonKey: apiAnonKey,
      showEnvironmentBanner: false,
      supabase: resolvedSupabase,
      googleAuth: resolvedGoogleAuth,
    );
  }

  /// Storage bucket for user avatars in the active environment.
  String get avatarsBucket => environment == AppEnvironment.production
      ? 'player-avatars-prod'
      : 'player-avatars';

  /// Private storage bucket for identity and referee certification documents.
  String get documentsBucket => environment == AppEnvironment.production
      ? 'player-documents-prod'
      : 'player-documents';

  /// Storage bucket for team crests in the active environment.
  String get teamCrestsBucket => environment == AppEnvironment.production
      ? 'team-crests-prod'
      : 'team-crests';

  static void _validatePrefix(AppEnvironment env, String prefix) {
    if (prefix.trim().isEmpty) {
      throw const EnvironmentValidationFailure(
        'localStoragePrefix cannot be empty.',
      );
    }
    if (env == AppEnvironment.development && prefix.contains('prod')) {
      throw const EnvironmentValidationFailure(
        'Development configuration cannot use a production storage namespace.',
      );
    }
    if (env == AppEnvironment.production && prefix.contains('dev')) {
      throw const EnvironmentValidationFailure(
        'Production configuration cannot use a development storage namespace.',
      );
    }
  }

  static void _validateSupabase(AppEnvironment env, SupabaseConfig config) {
    if (config.schema.trim().isEmpty) {
      throw const EnvironmentValidationFailure(
        'Supabase schema cannot be empty.',
      );
    }

    if (config.url.isNotEmpty) {
      final uri = Uri.tryParse(config.url);
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
        throw EnvironmentValidationFailure(
          'Invalid Supabase URL: ${config.url}. Must be a valid absolute URI.',
        );
      }
    }

    if (env == AppEnvironment.development &&
        config.schema.toLowerCase().contains('prod')) {
      throw EnvironmentValidationFailure(
        'Development configuration cannot use a production Supabase schema: ${config.schema}.',
      );
    }

    if (env == AppEnvironment.production &&
        config.schema.toLowerCase().contains('dev')) {
      throw EnvironmentValidationFailure(
        'Production configuration cannot use a development Supabase schema: ${config.schema}.',
      );
    }

    if (env == AppEnvironment.production && config.isConfigured) {
      final normalizedUrl = config.url.toLowerCase();
      final normalizedSchema = config.schema.toLowerCase();
      final isSharedOracleHost = normalizedUrl.contains(
        'supabase.artbusinesstechnology.com',
      );
      if (normalizedUrl.contains('dev') ||
          (isSharedOracleHost && normalizedSchema != 'vifutbolprod')) {
        throw EnvironmentValidationFailure(
          'Production configuration cannot use a development Supabase URL: ${config.url}.',
        );
      }
    }
  }

  /// Safe diagnostic representation with credentials redacted (FR-010).
  Map<String, dynamic> toSafeDiagnosticMap() {
    return {
      'environment': environment.name,
      'appName': appName,
      'localStoragePrefix': localStoragePrefix,
      'apiBaseUrl': apiBaseUrl,
      'apiAnonKey': '[REDACTED]',
      'showEnvironmentBanner': showEnvironmentBanner,
      'storageBuckets': {
        'avatars': avatarsBucket,
        'documents': documentsBucket,
        'teamCrests': teamCrestsBucket,
      },
      'supabase': supabase.toSafeDiagnosticMap(),
      'googleAuth': googleAuth.toSafeDiagnosticMap(),
    };
  }

  @override
  String toString() {
    return 'EnvironmentConfig(environment: ${environment.name}, appName: $appName, '
        'localStoragePrefix: $localStoragePrefix, apiBaseUrl: $apiBaseUrl, '
        'apiAnonKey: [REDACTED], showEnvironmentBanner: $showEnvironmentBanner, '
        'supabase: $supabase)';
  }
}
