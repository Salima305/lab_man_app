import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/auth/data/auth_user.dart';

class ProfileService {
  Future<AuthUser> getProfile() async {
    final response = await ApiClient.dio.get('/profile');
    final body = response.data as Map<String, dynamic>;
    return AuthUser.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<AuthUser> updateName(String name) async {
    final response = await ApiClient.dio.patch(
      '/profile',
      data: {'name': name.trim()},
    );
    final body = response.data as Map<String, dynamic>;
    return AuthUser.fromJson(body['data'] as Map<String, dynamic>);
  }
}
