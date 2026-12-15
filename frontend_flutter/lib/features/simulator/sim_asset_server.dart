import 'sim_asset_server_io.dart' if (dart.library.js_interop) 'sim_asset_server_web.dart' as platform;

/// Resolves the simulator entry URL for the current platform.
class SimAssetServer {
  /// The address the simulator page should be loaded from.
  static Future<Uri> resolve() => platform.resolveSimulatorUrl();

  static String contentType(String path) {
    if (path.endsWith('.html')) return 'text/html; charset=utf-8';
    if (path.endsWith('.js')) return 'text/javascript; charset=utf-8';
    if (path.endsWith('.json')) return 'application/json; charset=utf-8';
    if (path.endsWith('.css')) return 'text/css; charset=utf-8';
    return 'application/octet-stream';
  }
}
