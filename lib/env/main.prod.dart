import 'package:vifutbol/main_prod.dart' as prod_entrypoint;

/// Thin forwarder delegating to the canonical production entrypoint.
Future<void> main() => prod_entrypoint.main();
