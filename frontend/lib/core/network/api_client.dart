import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'api_platform_stub.dart'
    if (dart.library.io) 'api_platform_io.dart'
    as api_platform;
import 'token_storage.dart';

class ApiClient {
  ApiClient._();
  static String get baseUrl {
    const configuredUrl = String.fromEnvironment('API_BASE_URL');
    if (configuredUrl.isNotEmpty) return configuredUrl;
    const isReleaseBuild = bool.fromEnvironment('dart.vm.product');
    if (isReleaseBuild) return 'https://lab-man-app.onrender.com/api';
    if (!kIsWeb && api_platform.isAndroid) return 'http://10.0.2.2:8080/api';
    return 'http://localhost:8080/api';
  }

  static final TokenStorage _tokenStorage = TokenStorage();
  static Future<void> Function()? onSessionExpired;
  static Completer<String?>? _refreshing;
  static final Dio dio =
      Dio(
          BaseOptions(
            baseUrl: baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              try {
                final token = await _tokenStorage.getToken();
                if (token != null && token.isNotEmpty) {
                  options.headers['Authorization'] = 'Bearer $token';
                }
                handler.next(options);
              } catch (error) {
                handler.reject(
                  DioException(requestOptions: options, error: error),
                );
              }
            },
            onError: (error, handler) async {
              final request = error.requestOptions;
              final path = request.path;
              final excluded =
                  path.endsWith('/auth/login') ||
                  path.endsWith('/auth/google') ||
                  path.endsWith('/auth/refresh') ||
                  path.endsWith('/auth/logout') ||
                  path.endsWith('/auth/reset-password') ||
                  path.endsWith('/auth/forgot-password');
              if (error.response?.statusCode != 401 ||
                  excluded ||
                  request.extra['retriedAfterRefresh'] == true) {
                handler.next(error);
                return;
              }
              try {
                final access = await _refreshAccessToken();
                if (access == null) {
                  handler.next(error);
                  return;
                }
                request.extra['retriedAfterRefresh'] = true;
                request.headers['Authorization'] = 'Bearer $access';
                handler.resolve(await dio.fetch(request));
              } catch (_) {
                handler.next(error);
              }
            },
          ),
        );
  static Future<String?> _refreshAccessToken() async {
    final active = _refreshing;
    if (active != null) return active.future;
    final completer = Completer<String?>();
    _refreshing = completer;
    try {
      final refresh = await _tokenStorage.getRefreshToken();
      if (refresh == null || refresh.isEmpty) {
        await _expireSession();
        completer.complete(null);
        return null;
      }
      final client = Dio(
        BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );
      final response = await client.post(
        '/auth/refresh',
        data: {'refreshToken': refresh},
      );
      final data =
          (response.data as Map<String, dynamic>)['data']
              as Map<String, dynamic>;
      final access = data['accessToken'] as String;
      final nextRefresh = data['refreshToken'] as String;
      await _tokenStorage.saveTokens(
        accessToken: access,
        refreshToken: nextRefresh,
      );
      completer.complete(access);
      return access;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 400) {
        await _expireSession();
      }
      completer.complete(null);
      return null;
    } catch (_) {
      completer.complete(null);
      return null;
    } finally {
      _refreshing = null;
    }
  }

  static Future<void> _expireSession() async {
    await _tokenStorage.clearSession();
    await onSessionExpired?.call();
  }
}
