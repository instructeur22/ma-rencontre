import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:akwaba_mobile/core/config/app_config.dart';
import 'package:akwaba_mobile/core/network/api_client.dart';
import 'package:akwaba_mobile/core/network/api_exception.dart';
import 'package:akwaba_mobile/core/storage/secure_storage.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _AdapterHandler = Future<ResponseBody> Function(RequestOptions options);

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._handler);

  final _AdapterHandler _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _handler(options);
  }
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('AkwabaApiClient', () {
    late InMemoryTokenStorage tokenStorage;
    const config = AppConfig.sandbox();

    setUp(() {
      tokenStorage = InMemoryTokenStorage();
    });

    test('configures >= 45s timeouts for Render cold start', () {
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
      );
      expect(client.dio.options.connectTimeout!.inSeconds, greaterThanOrEqualTo(45));
      expect(client.dio.options.receiveTimeout!.inSeconds, greaterThanOrEqualTo(45));
      client.dispose();
    });

    test('attaches Bearer token when stored and omits when empty', () async {
      String? capturedAuth;
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
        httpClientAdapter: _StubHttpClientAdapter((options) async {
          capturedAuth = options.headers['Authorization']?.toString();
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'ok': true},
          });
        }),
      );

      await client.get('/public-config');
      expect(capturedAuth, isNull);

      await tokenStorage.writeToken('jwt_abc_123');
      await client.get('/auth/me');
      expect(capturedAuth, 'Bearer jwt_abc_123');
      client.dispose();
    });

    test('unwraps standard data envelope and D10 root health JSON', () async {
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
        httpClientAdapter: _StubHttpClientAdapter((options) async {
          if (options.path == '/health') {
            return _jsonResponse(200, <String, dynamic>{
              'success': true,
              'service': 'akwaba-api',
              'environment': 'production',
            });
          }
          return _jsonResponse(200, <String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'id': 'usr_1'},
          });
        }),
      );

      final me = await client.get('/auth/me');
      expect(me['id'], 'usr_1');

      final health = await client.get('/health');
      expect(health['service'], 'akwaba-api');
      expect(health['success'], isTrue);
      client.dispose();
    });

    test('parses E8 HTTP 400 data.message without error wrapper', () async {
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
        httpClientAdapter: _StubHttpClientAdapter((options) async {
          return _jsonResponse(400, <String, dynamic>{
            'success': false,
            'data': <String, dynamic>{
              'ok': false,
              'alreadyClaimed': true,
              'streak': 3,
              'balance': 380,
              'message': "Bonus quotidien déjà réclamé aujourd'hui.",
            },
          });
        }),
      );

      await expectLater(
        () => client.post('/wallet/daily-checkin'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.code, 'code', 'ALREADY_CLAIMED')
              .having(
                (e) => e.message,
                'message',
                "Bonus quotidien déjà réclamé aujourd'hui.",
              )
              .having((e) => e.rawData?['streak'], 'streak', 3),
        ),
      );
      client.dispose();
    });

    test('emits onInsufficientCauris on 402 INSUFFICIENT_CAURIS', () async {
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
        httpClientAdapter: _StubHttpClientAdapter((options) async {
          return _jsonResponse(402, <String, dynamic>{
            'success': false,
            'error': <String, dynamic>{
              'code': 'INSUFFICIENT_CAURIS',
              'message': 'Solde de Cauris insuffisant.',
            },
          });
        }),
      );

      final emitted = <ApiException>[];
      final sub = client.onInsufficientCauris.listen(emitted.add);

      await expectLater(
        () => client.post('/profiles/me/boost'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isInsufficientCauris, 'isInsufficientCauris', true),
        ),
      );

      await Future<void>.delayed(Duration.zero);
      expect(emitted, hasLength(1));
      expect(emitted.first.code, 'INSUFFICIENT_CAURIS');
      await sub.cancel();
      client.dispose();
    });

    test(
      'emits onUnauthorized only for session errors, never INVALID_CREDENTIALS or INVALID_PASSWORD',
      () async {
        var nextCode = 'UNAUTHORIZED';
        final client = AkwabaApiClient(
          config: config,
          tokenStorage: tokenStorage,
          httpClientAdapter: _StubHttpClientAdapter((options) async {
            return _jsonResponse(401, <String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': nextCode,
                'message': 'Auth error $nextCode',
              },
            });
          }),
        );

        final unauthorizedEvents = <String>[];
        final sub = client.onUnauthorized.listen(unauthorizedEvents.add);

        nextCode = 'INVALID_CREDENTIALS';
        await expectLater(
          () => client.post('/auth/login'),
          throwsA(isA<ApiException>()),
        );

        nextCode = 'INVALID_PASSWORD';
        await expectLater(
          () => client.post('/auth/change-password'),
          throwsA(isA<ApiException>()),
        );

        await Future<void>.delayed(Duration.zero);
        expect(unauthorizedEvents, isEmpty);

        nextCode = 'INVALID_TOKEN';
        await expectLater(
          () => client.get('/auth/me'),
          throwsA(isA<ApiException>()),
        );

        await Future<void>.delayed(Duration.zero);
        expect(unauthorizedEvents, <String>['INVALID_TOKEN']);

        await sub.cancel();
        client.dispose();
      },
    );

    test('maps Dio timeout to TIMEOUT ApiException', () async {
      final client = AkwabaApiClient(
        config: config,
        tokenStorage: tokenStorage,
        httpClientAdapter: _StubHttpClientAdapter((options) async {
          throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 50),
            requestOptions: options,
          );
        }),
      );

      await expectLater(
        () => client.get('/health'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'TIMEOUT')
              .having((e) => e.message, 'message', contains('réessayer')),
        ),
      );
      client.dispose();
    });
  });
}
