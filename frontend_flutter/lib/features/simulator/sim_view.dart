import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'sim_types.dart';
import 'sim_view_native.dart' if (dart.library.js_interop) 'sim_view_web.dart' as platform;

export 'sim_types.dart' show ScriptRunner;

bool get simulatorSupported =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.windows;

/// Embedded 3D simulator view across Web (Chrome), Windows, Android, and iOS.
class SimView extends StatelessWidget {
  const SimView({
    super.key,
    required this.url,
    required this.onReady,
    required this.onMessage,
    required this.onError,
  });

  final Uri url;
  final void Function(ScriptRunner run) onReady;
  final void Function(String message) onMessage;
  final void Function(String error) onError;

  @override
  Widget build(BuildContext context) => platform.buildSimView(
        url: url,
        onReady: onReady,
        onMessage: onMessage,
        onError: onError,
      );
}
