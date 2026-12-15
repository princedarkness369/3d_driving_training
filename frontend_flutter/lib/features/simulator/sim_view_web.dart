import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';

import 'sim_types.dart';

/// Embedded iframe simulator view for Flutter Web (Chrome).
Widget buildSimView({
  Key? key,
  required Uri url,
  required void Function(ScriptRunner run) onReady,
  required void Function(String message) onMessage,
  required void Function(String error) onError,
}) =>
    _WebSimView(
      key: key,
      url: url,
      onReady: onReady,
      onMessage: onMessage,
      onError: onError,
    );

class _WebSimView extends StatefulWidget {
  const _WebSimView({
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
  State<_WebSimView> createState() => _WebSimViewState();
}

class _WebSimViewState extends State<_WebSimView> {
  static int _nextId = 0;
  static const _scriptPrefix = 'window.dtBridge && window.dtBridge.receive(';
  static const _scriptSuffix = ');';

  late final String _viewType;
  late final JSObject _iframe;
  late final JSFunction _onMessageJs;
  late final JSFunction _onLoadJs;
  late final JSFunction _onErrorJs;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _viewType = 'driving-track-sim-${_nextId++}';
    final document = globalContext['document'] as JSObject;
    _iframe = document.callMethod('createElement'.toJS, 'iframe'.toJS) as JSObject;
    _iframe['src'] = widget.url.toString().toJS;
    _iframe['allow'] = 'gamepad'.toJS;
    final style = _iframe['style'] as JSObject;
    style['border'] = 'none'.toJS;
    style['width'] = '100%'.toJS;
    style['height'] = '100%'.toJS;
    // Keep pointer and keyboard focus with the Flutter HUD and Focus handler.
    style['pointerEvents'] = 'none'.toJS;

    _onMessageJs = ((JSObject event) {
      if (_disposed || !mounted) return;
      final origin = (event['origin'] as JSString?)?.toDart;
      if (origin != widget.url.origin) return;
      final payload = event['data'];
      if (payload == null || !payload.isA<JSObject>()) return;
      final dataObj = payload as JSObject;
      final source = (dataObj['source'] as JSString?)?.toDart;
      final data = (dataObj['data'] as JSString?)?.toDart;
      if (source == 'driving_track_sim' && data != null) {
        widget.onMessage(data);
      }
    }).toJS;

    _onLoadJs = ((JSObject _) {
      if (_disposed || !mounted) return;
      widget.onReady(_sendScript);
    }).toJS;

    _onErrorJs = ((JSObject _) {
      if (_disposed || !mounted) return;
      widget.onError('Failed to load simulator');
    }).toJS;

    globalContext.callMethod('addEventListener'.toJS, 'message'.toJS, _onMessageJs);
    _iframe.callMethod('addEventListener'.toJS, 'load'.toJS, _onLoadJs);
    _iframe.callMethod('addEventListener'.toJS, 'error'.toJS, _onErrorJs);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _iframe);
  }

  void _sendScript(String script) {
    if (_disposed) return;
    if (!script.startsWith(_scriptPrefix) || !script.endsWith(_scriptSuffix)) return;
    final literal = script.substring(_scriptPrefix.length, script.length - _scriptSuffix.length);
    final rawJson = jsonDecode(literal);
    if (rawJson is! String) return;
    final targetWindow = _iframe['contentWindow'];
    if (targetWindow == null || !targetWindow.isA<JSObject>()) return;
    final msg = JSObject()
      ..['source'] = 'driving_track_flutter'.toJS
      ..['data'] = rawJson.toJS;
    (targetWindow as JSObject).callMethod('postMessage'.toJS, msg, widget.url.origin.toJS);
  }

  @override
  void dispose() {
    _disposed = true;
    globalContext.callMethod('removeEventListener'.toJS, 'message'.toJS, _onMessageJs);
    _iframe.callMethod('removeEventListener'.toJS, 'load'.toJS, _onLoadJs);
    _iframe.callMethod('removeEventListener'.toJS, 'error'.toJS, _onErrorJs);
    // Stop the game loop of the discarded iframe.
    _iframe['src'] = 'about:blank'.toJS;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
