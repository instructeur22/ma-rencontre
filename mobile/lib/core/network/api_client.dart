import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../storage/secure_storage.dart';
import 'api_exception.dart';

class AkwabaApiClient {
  AkwabaApiClient({
    required AppConfig config,
    required this._tokenStorage,
    Dio? dio,
    HttpClientAdapter? httpClientAdapter,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: config.apiBaseUrl,
                connectTimeout: const Duration(seconds: 50),
                receiveTimeout: const Duration(seconds: 50),
                sendTimeout: const Duration(seconds: 50),
                headers: const <String, String>{
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
                validateStatus: (status) => status != null && status < 600,
              ),
            ) {
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
    }

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.readToken();
          if (token != null && token.trim().isNotEmpty) {
            options.headers['Authorization'] = 'Bearer ${token.trim()}';
          }
          handler.next(options);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final Dio _dio;
  final StreamController<String> _unauthorizedController =
      StreamController<String>.broadcast();
  final StreamController<ApiException> _insufficientCaurisController =
      StreamController<ApiException>.broadcast();

  Dio get dio => _dio;

  Stream<String> get onUnauthorized => _unauthorizedController.stream;
  Stream<ApiException> get onInsufficientCauris =>
      _insufficientCaurisController.stream;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _request('GET', path, query: query);

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) =>
      _request('POST', path, data: data, query: query);

  Future<Map<String, dynamic>> put(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) =>
      _request('PUT', path, data: data, query: query);

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) =>
      _request('DELETE', path, data: data, query: query);

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? data,
    Map<String, dynamic>? query,
  }) async {
    final Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: query,
        options: Options(method: method),
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }

    final statusCode = response.statusCode ?? 0;
    final body = _normalizeBody(response.data);

    if (statusCode >= 400 || body['success'] == false) {
      final ex = ApiException.fromResponsePayload(
        statusCode: statusCode,
        payload: body,
      );
      if (ex.isInsufficientCauris) {
        _insufficientCaurisController.add(ex);
      }
      if (statusCode == 401 &&
          ex.code != 'INVALID_CREDENTIALS' &&
          ex.code != 'INVALID_PASSWORD') {
        _unauthorizedController.add(ex.code);
      }
      throw ex;
    }

    // D10: /health returns root JSON without a 'data' wrapper; other endpoints
    // return {success: true, data: {...}}.
    final unwrapped = body['data'];
    if (unwrapped is Map<String, dynamic>) {
      return unwrapped;
    }
    if (unwrapped is Map) {
      return unwrapped.map((key, value) => MapEntry(key.toString(), value));
    }
    return body;
  }

  Map<String, dynamic> _normalizeBody(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        if (decoded is Map) {
          return decoded.map(
            (key, value) => MapEntry(key.toString(), value),
          );
        }
      } catch (_) {
        // Fallback below
      }
    }
    return <String, dynamic>{};
  }

  void dispose() {
    _unauthorizedController.close();
    _insufficientCaurisController.close();
  }
}

final apiClientProvider = Provider<AkwabaApiClient>((ref) {
  final client = AkwabaApiClient(
    config: ref.watch(appConfigProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(client.dispose);
  return client;
});
