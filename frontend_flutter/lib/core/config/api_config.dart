import 'package:flutter/foundation.dart';

/// Every URL and external key used by the app is defined here.
///
/// Override without editing code, for example:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
///               --dart-define=SIM_WEB_URL=http://192.168.1.20:5173
class ApiConfig {
  static const String _baseUrl = String.fromEnvironment('API_BASE_URL');

  /// Leave empty to use the simulator bundled in assets/simulator_3d, falling
  /// back to the Vite development server when the bundle has not been built.
  static const String simWebUrlOverride = String.fromEnvironment('SIM_WEB_URL');

  /// Optional external service. Not needed for the app to work.
  /// Anything compiled into an app can be extracted, so never put a secret
  /// server key here; call such services from the backend instead.
  static const String externalApiUrl = String.fromEnvironment('EXTERNAL_API_URL');
  static const String externalApiKey = String.fromEnvironment('EXTERNAL_API_KEY');

  /// Speed above which a live lesson records an overspeed alert.
  static const double urbanSpeedLimitKmh = 50;

  /// The Android emulator reaches the host computer through 10.0.2.2.
  static String get _devHost =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? '10.0.2.2' : '127.0.0.1';

  static String get baseUrl => _baseUrl.isNotEmpty ? _baseUrl : 'http://$_devHost:8000';

  static String get simWebUrl =>
      simWebUrlOverride.isNotEmpty ? simWebUrlOverride : 'http://$_devHost:5173';

  static String get apiRoot => '$baseUrl/api/v1';

  /// HTTPS is always accepted. Plain HTTP is accepted only for this computer
  /// itself, or in non-release builds for a private network address.
  static bool isAllowed(Uri uri, {bool release = kReleaseMode}) {
    if (uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    if (uri.scheme != 'http') return false;
    if (uri.host == '127.0.0.1' || uri.host == 'localhost') return true;
    return !release && _isPrivate(uri.host);
  }

  static bool _isPrivate(String host) {
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null || p < 0 || p > 255)) return false;
    final a = parts[0]!, b = parts[1]!;
    return a == 10 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b <= 31);
  }
}
