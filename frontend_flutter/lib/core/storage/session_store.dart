import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted persistence for the JWT, the user role and offline read copies.
abstract class SessionStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);

  /// Removes the token and every cached response.
  Future<void> clear();

  Future<String?> readToken() => read('access_token');
  Future<void> writeToken(String token) => write('access_token', token);
}

class SecureSessionStore extends SessionStore {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> clear() => _storage.deleteAll();
}
