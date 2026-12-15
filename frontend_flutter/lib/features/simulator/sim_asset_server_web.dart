import '../../core/config/api_config.dart';

/// Resolves the simulator URL when running in a web browser.
Future<Uri> resolveSimulatorUrl() async {
  if (ApiConfig.simWebUrlOverride.isNotEmpty) {
    return Uri.parse(ApiConfig.simWebUrlOverride);
  }
  // Flutter web serves declared assets under /assets/<asset-path>.
  return Uri.base.resolve('assets/assets/simulator_3d/index.html');
}
