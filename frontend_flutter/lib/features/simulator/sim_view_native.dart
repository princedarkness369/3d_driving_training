import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_windows/webview_windows.dart' as windows;

import 'sim_types.dart';

/// webview_flutter on Android and iOS, WebView2 on Windows.
Widget buildSimView({
  Key? key,
  required Uri url,
  required void Function(ScriptRunner run) onReady,
  required void Function(String message) onMessage,
  required void Function(String error) onError,
}) =>
    _NativeSimView(
      key: key,
      url: url,
      onReady: onReady,
      onMessage: onMessage,
      onError: onError,
    );

class _NativeSimView extends StatefulWidget {
  const _NativeSimView({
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
  State<_NativeSimView> createState() => _NativeSimViewState();
}

class _NativeSimViewState extends State<_NativeSimView> {
  WebViewController? _mobile;
  windows.WebviewController? _desktop;
  final _subscriptions = <StreamSubscription<Object?>>[];
  bool _desktopReady = false;

  bool _sameOrigin(Uri other) =>
      other.scheme == widget.url.scheme &&
      other.host == widget.url.host &&
      other.port == widget.url.port;

  @override
  void initState() {
    super.initState();
    if (defaultTargetPlatform == TargetPlatform.windows) {
      _startDesktop();
    } else {
      _startMobile();
    }
  }

  void _startMobile() {
    late final WebViewController controller;
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0F172A))
      ..addJavaScriptChannel('FlutterBridge',
          onMessageReceived: (message) => widget.onMessage(message.message))
      ..setNavigationDelegate(NavigationDelegate(
        // The bridge must never be exposed to another site.
        onNavigationRequest: (request) => _sameOrigin(Uri.parse(request.url))
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onPageFinished: (_) => widget.onReady((script) {
          controller.runJavaScript(script).catchError((Object _) {});
        }),
        onWebResourceError: (error) {
          if (error.isForMainFrame ?? false) widget.onError(error.description);
        },
      ))
      ..loadRequest(widget.url);
    _mobile = controller;
  }

  Future<void> _startDesktop() async {
    final controller = windows.WebviewController();
    _desktop = controller;
    try {
      await controller.initialize();
      await controller.setPopupWindowPolicy(windows.WebviewPopupWindowPolicy.deny);
      _subscriptions
        ..add(controller.webMessage.listen((dynamic message) =>
            widget.onMessage(message is String ? message : jsonEncode(message))))
        ..add(controller.url.listen((url) {
          final uri = Uri.tryParse(url);
          if (uri != null && !_sameOrigin(uri)) controller.loadUrl(widget.url.toString());
        }))
        ..add(controller.onLoadError.listen((status) => widget.onError(status.name)))
        ..add(controller.loadingState.listen((state) {
          if (state == windows.LoadingState.navigationCompleted) {
            widget.onReady((script) {
              controller.executeScript(script).catchError((Object _) => null);
            });
          }
        }));
      await controller.loadUrl(widget.url.toString());
      if (mounted) setState(() => _desktopReady = true);
    } catch (error) {
      if (mounted) widget.onError('$error');
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _desktop?.dispose();
    // Stop the game loop of the page that is being discarded.
    _mobile?.loadRequest(Uri.parse('about:blank')).catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_mobile != null) return WebViewWidget(controller: _mobile!);
    if (_desktopReady) return windows.Webview(_desktop!);
    return const Center(child: CircularProgressIndicator());
  }
}
