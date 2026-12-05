import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/auth/data/auth_user.dart';
import 'package:frontend/features/profile/data/profile_service.dart';

final profileServiceProvider = Provider<ProfileService>((ref) {
  return ProfileService();
});

final profileProvider = FutureProvider<AuthUser>((ref) {
  return ref.watch(profileServiceProvider).getProfile();
});
