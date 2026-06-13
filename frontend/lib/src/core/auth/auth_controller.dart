import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'token_store.dart';

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthState {
  const AuthState({required this.isAuthenticated, this.user});

  final bool isAuthenticated;
  final Map<String, dynamic>? user;
}

class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final token = await ref.watch(tokenStoreProvider).accessToken;
    if (token == null) return const AuthState(isAuthenticated: false);
    try {
      final user = await ref.watch(apiClientProvider).dio.get('/auth/me');
      return AuthState(isAuthenticated: true, user: Map<String, dynamic>.from(user.data));
    } catch (_) {
      await ref.watch(tokenStoreProvider).clear();
      return const AuthState(isAuthenticated: false);
    }
  }

  Future<void> login(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final response = await ref.read(apiClientProvider).dio.post('/auth/login', data: {'email': email, 'password': password});
      await ref.read(tokenStoreProvider).save(response.data['access_token'], response.data['refresh_token']);
      return AuthState(isAuthenticated: true, user: Map<String, dynamic>.from(response.data['user']));
    });
  }

  Future<void> register(String name, String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final response = await ref.read(apiClientProvider).dio.post(
        '/auth/register',
        data: {'name': name, 'email': email, 'password': password},
      );
      await ref.read(tokenStoreProvider).save(response.data['access_token'], response.data['refresh_token']);
      return AuthState(isAuthenticated: true, user: Map<String, dynamic>.from(response.data['user']));
    });
  }

  Future<void> loginWithGoogle(String idToken) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final response = await ref.read(apiClientProvider).dio.post(
        '/auth/google',
        data: {'id_token': idToken},
      );
      await ref.read(tokenStoreProvider).save(response.data['access_token'], response.data['refresh_token']);
      return AuthState(isAuthenticated: true, user: Map<String, dynamic>.from(response.data['user']));
    });
  }

  Future<void> logout() async {
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(AuthState(isAuthenticated: false));
  }
}
