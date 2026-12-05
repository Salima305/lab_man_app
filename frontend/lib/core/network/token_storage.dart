import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  TokenStorage();
  // Keep web authentication isolated per tab. Multiple LabFlow tabs can use
  // different roles during assessment without overwriting each other's token.
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    webOptions: WebOptions(useSessionStorage: true),
  );
  static const String _accessTokenKey = 'auth_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _userKey = 'auth_user';

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> getToken() => _storage.read(key: _accessTokenKey);
  Future<String?> getRefreshToken() => _storage.read(key: _refreshTokenKey);
  Future<void> saveUserData(String userJson) =>
      _storage.write(key: _userKey, value: userJson);
  Future<String?> getUserData() => _storage.read(key: _userKey);
  Future<void> clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _userKey);
  }
}
