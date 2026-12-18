import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'storage.dart';

/// Same-origin API: nginx serves the app and proxies /api/ (ADR-0017), so the
/// browser never makes cross-origin requests and there is no CORS preflight.
String apiBaseUrl() => Uri.base.resolve('/api/').toString();

/// Called when the session can't be recovered (refresh token expired/revoked).
typedef SessionExpired = void Function();

final sessionExpiredProvider = Provider<SessionExpired>((ref) => () {});

final dioProvider = Provider<Dio>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl(),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      contentType: Headers.jsonContentType,
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      storage: storage,
      onSessionExpired: ref.watch(sessionExpiredProvider),
    ),
  );
  return dio;
});

/// Adds the access token and transparently refreshes it once on a 401.
///
/// QueuedInterceptor serialises errors: if ten requests fail with 401 at the
/// same time, only the first refreshes; the rest reuse the new token. Without
/// this, refresh-token rotation (ADR-0005) would blacklist the token used by
/// the parallel refreshes and log the user out.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({required this.dio, required this.storage, required this.onSessionExpired});

  final Dio dio;
  final TokenStorage storage;
  final SessionExpired onSessionExpired;

  static const _retried = 'auth.retried';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = storage.access;
    if (token != null && !options.path.startsWith('auth/')) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    final isUnauthorized = err.response?.statusCode == 401;
    if (!isUnauthorized || request.extra[_retried] == true || request.path.startsWith('auth/')) {
      return handler.next(err);
    }

    // Another queued request may already have refreshed the token.
    final sentToken = request.headers['Authorization'];
    final currentToken = storage.access == null ? null : 'Bearer ${storage.access}';
    if (currentToken != null && sentToken != currentToken) {
      return _retry(request, handler, err);
    }

    final refresh = storage.refresh;
    if (refresh == null) {
      onSessionExpired();
      return handler.next(err);
    }
    try {
      final response = await Dio(
        BaseOptions(baseUrl: dio.options.baseUrl),
      ).post<Map<String, dynamic>>('auth/token/refresh/', data: {'refresh': refresh});
      final data = response.data!;
      await storage.save(access: data['access'] as String, refresh: data['refresh'] as String);
    } on DioException {
      await storage.clear();
      onSessionExpired();
      return handler.next(err);
    }
    return _retry(request, handler, err);
  }

  Future<void> _retry(
    RequestOptions request,
    ErrorInterceptorHandler handler,
    DioException err,
  ) async {
    request.extra[_retried] = true;
    request.headers['Authorization'] = 'Bearer ${storage.access}';
    try {
      handler.resolve(await dio.fetch(request));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}

/// Human-readable message from a DRF error response.
String describeError(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    if (status == 429) {
      final retry = error.response?.headers.value('retry-after');
      return 'Demasiadas peticiones. Reintenta en ${retry ?? 'unos'} s.';
    }
    if (data is Map && data.isNotEmpty) {
      final first = data.values.first;
      return first is List ? first.join(' ') : first.toString();
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout) {
      return 'No se puede conectar con la API.';
    }
    return 'Error ${status ?? ''}'.trim();
  }
  return error.toString();
}
