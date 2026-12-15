import 'dart:io';

import 'package:flutter/services.dart';

import '../../core/config/api_config.dart';
import 'sim_asset_server.dart';

const _root = 'assets/simulator_3d/';
HttpServer? _server;

/// Serves the bundled simulator on the loopback interface on native platforms.
Future<Uri> resolveSimulatorUrl() async {
  if (ApiConfig.simWebUrlOverride.isEmpty && await _bundled()) {
    final server = _server ??= await _start();
    return Uri.parse('http://127.0.0.1:${server.port}/index.html');
  }
  return Uri.parse(ApiConfig.simWebUrl);
}

Future<bool> _bundled() async {
  try {
    await rootBundle.load('${_root}index.html');
    return true;
  } catch (_) {
    return false;
  }
}

Future<HttpServer> _start() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen(_handle);
  return server;
}

Future<void> _handle(HttpRequest request) async {
  final response = request.response;
  final path = request.uri.path.substring(1);
  try {
    if (request.method != 'GET' || path.contains('..')) {
      response.statusCode = HttpStatus.forbidden;
    } else {
      final data = await rootBundle.load('$_root$path');
      response.headers.set(HttpHeaders.contentTypeHeader, SimAssetServer.contentType(path));
      response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    }
  } catch (_) {
    response.statusCode = HttpStatus.notFound;
  }
  await response.close();
}
