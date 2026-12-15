import 'dart:convert';

import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../storage/session_store.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.statusCode]);

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Dio client with a JWT interceptor and an offline cache for GET requests.
class ApiClient {
  ApiClient(this.store, {required this.onSessionExpired, Dio? dio}) : _dio = dio ?? Dio() {
    if (!ApiConfig.isAllowed(Uri.parse(ApiConfig.baseUrl))) {
      throw StateError('Insecure API address: use HTTPS for ${ApiConfig.baseUrl}');
    }
    _dio.options
      ..baseUrl = ApiConfig.apiRoot
      ..connectTimeout = const Duration(seconds: 10)
      ..receiveTimeout = const Duration(seconds: 20)
      // A redirect could otherwise carry the token to another address.
      ..followRedirects = false;
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await store.readToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) async {
        final sentToken = error.requestOptions.headers.containsKey('Authorization');
        if (error.response?.statusCode == 401 && sentToken) {
          await store.clear();
          onSessionExpired();
        }
        handler.next(error);
      },
    ));
  }

  final SessionStore store;
  final void Function() onSessionExpired;
  final Dio _dio;

  /// Falls back to the last good response when the server is unreachable.
  Future<dynamic> get(String path) async {
    final key = 'cache:$path';
    try {
      final data = (await _dio.get<dynamic>(path)).data;
      await store.write(key, jsonEncode(data));
      return data;
    } on DioException catch (error) {
      if (error.response == null) {
        final cached = await store.read(key);
        if (cached != null) return jsonDecode(cached);
      }
      throw _wrap(error);
    }
  }

  Future<dynamic> post(String path, Object body) =>
      _send(() => _dio.post<dynamic>(path, data: body));

  Future<dynamic> patch(String path, Object body) =>
      _send(() => _dio.patch<dynamic>(path, data: body));

  Future<dynamic> _send(Future<Response<dynamic>> Function() request) async {
    try {
      return (await request()).data;
    } on DioException catch (error) {
      throw _wrap(error);
    }
  }

  static ApiException _wrap(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String) return ApiException(detail, status);
      if (detail is List) {
        final text = detail.map((i) => i is Map ? '${i['msg']}' : '$i').join('\n');
        return ApiException(text, status);
      }
    }
    return ApiException(
      error.response == null ? 'Cannot reach the server' : 'Request failed ($status)',
      status,
    );
  }
}
