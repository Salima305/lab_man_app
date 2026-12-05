import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/token_storage.dart';
import 'auth_user.dart';

class AuthService {
  AuthService({TokenStorage? tokenStorage})
    : _tokenStorage = tokenStorage ?? TokenStorage();

  final TokenStorage _tokenStorage;

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );

      final responseData = response.data as Map<String, dynamic>;

      final data = responseData['data'] as Map<String, dynamic>;

      final accessToken = data['accessToken'] as String;
      final refreshToken = data['refreshToken'] as String;

      final userJson = data['user'] as Map<String, dynamic>;

      final user = AuthUser.fromJson(userJson);

      try {
        await _tokenStorage.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );
        await _tokenStorage.saveUserData(jsonEncode(userJson));
      } catch (_) {
        await _tokenStorage.clearSession();
        rethrow;
      }

      return user;
    } on DioException {
      rethrow;
    }
  }

  Future<AuthUser> loginWithGoogle({required String idToken}) async {
    final response = await ApiClient.dio.post(
      '/auth/google',
      data: {'idToken': idToken},
    );
    final responseData = response.data as Map<String, dynamic>;
    final data = responseData['data'] as Map<String, dynamic>;
    final accessToken = data['accessToken'] as String;
    final refreshToken = data['refreshToken'] as String;
    final userJson = data['user'] as Map<String, dynamic>;
    final user = AuthUser.fromJson(userJson);

    try {
      await _tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
      await _tokenStorage.saveUserData(jsonEncode(userJson));
    } catch (_) {
      await _tokenStorage.clearSession();
      rethrow;
    }
    return user;
  }

  Future<AuthUser?> restoreSession() async {
    final token = await _tokenStorage.getToken();
    final userData = await _tokenStorage.getUserData();

    final refreshToken = await _tokenStorage.getRefreshToken();
    if (token == null ||
        token.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty ||
        userData == null ||
        userData.isEmpty) {
      await _tokenStorage.clearSession();
      return null;
    }

    try {
      final decodedUser = jsonDecode(userData) as Map<String, dynamic>;

      return AuthUser.fromJson(decodedUser);
    } catch (_) {
      await _tokenStorage.clearSession();
      return null;
    }
  }

  Future<void> logout() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await ApiClient.dio.post(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
        );
      }
    } catch (_) {
      // Local logout must complete even if the server cannot be reached.
    } finally {
      await _tokenStorage.clearSession();
    }
  }

  Future<void> saveProfileUser(AuthUser user) async {
    await _tokenStorage.saveUserData(jsonEncode(user.toJson()));
  }
}
