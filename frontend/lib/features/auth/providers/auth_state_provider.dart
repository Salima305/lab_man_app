import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_user.dart';
import '../../../core/network/api_client.dart';
import 'auth_provider.dart';

class AuthStateController extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() async {
    ApiClient.onSessionExpired = () async {
      state = const AsyncData(null);
    };
    final authService = ref.read(authServiceProvider);
    return authService.restoreSession();
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncLoading();

    try {
      final authService = ref.read(authServiceProvider);

      final user = await authService.login(email: email, password: password);

      state = AsyncData(user);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> loginWithGoogle({required String idToken}) async {
    state = const AsyncLoading();
    try {
      final user = await ref
          .read(authServiceProvider)
          .loginWithGoogle(idToken: idToken);
      state = AsyncData(user);
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> logout() async {
    final authService = ref.read(authServiceProvider);

    await authService.logout();

    state = const AsyncData(null);
  }

  Future<void> updateProfile(AuthUser user) async {
    await ref.read(authServiceProvider).saveProfileUser(user);
    state = AsyncData(user);
  }
}

final authStateProvider = AsyncNotifierProvider<AuthStateController, AuthUser?>(
  AuthStateController.new,
);
