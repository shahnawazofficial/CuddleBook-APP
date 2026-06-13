import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/token_store.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokenStore = ref.watch(tokenStoreProvider);
  return ApiClient(tokenStore);
});

class ApiClient {
  ApiClient(this._tokenStore) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStore.accessToken;
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode != 401 || error.requestOptions.extra['retried'] == true) {
            handler.next(error);
            return;
          }
          final refreshToken = await _tokenStore.refreshToken;
          if (refreshToken == null) {
            handler.next(error);
            return;
          }
          try {
            final response = await dio.post('/auth/refresh', data: {'refresh_token': refreshToken});
            await _tokenStore.save(response.data['access_token'], response.data['refresh_token']);
            final retryOptions = error.requestOptions..extra['retried'] = true;
            retryOptions.headers['Authorization'] = 'Bearer ${response.data['access_token']}';
            handler.resolve(await dio.fetch(retryOptions));
          } catch (_) {
            await _tokenStore.clear();
            handler.next(error);
          }
        },
      ),
    );
  }

  final TokenStore _tokenStore;

  final Dio dio = Dio(
    BaseOptions(
      baseUrl: const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8000/api/v1'),
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
}
