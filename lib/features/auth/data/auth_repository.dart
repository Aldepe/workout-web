import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_client.dart';
import '../../../core/storage.dart';

class AuthRepository {
  AuthRepository(this._dio, this._storage);

  final Dio _dio;
  final TokenStorage _storage;

  Future<void> login(String email, String password) async {
    final response = await _dio.post<Map<String, dynamic>>(
      'auth/token/',
      data: {'email': email, 'password': password},
    );
    final data = response.data!;
    await _storage.save(
      access: data['access'] as String,
      refresh: data['refresh'] as String,
      email: email.toLowerCase(),
    );
  }

  Future<void> register(String email, String password) async {
    await _dio.post<void>('auth/register/', data: {'email': email, 'password': password});
    await login(email, password);
  }

  Future<void> logout() async {
    final refresh = _storage.refresh;
    try {
      if (refresh != null) {
        await _dio.post<void>('auth/logout/', data: {'refresh': refresh});
      }
    } on DioException {
      // Best effort: the local session is cleared regardless.
    } finally {
      await _storage.clear();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider), ref.watch(tokenStorageProvider)),
);
