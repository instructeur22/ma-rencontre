import 'dart:async';
import 'dart:convert';

import 'package:akwaba_mobile/core/config/app_config.dart';
import 'package:akwaba_mobile/core/ws/realtime_socket.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeWebSocketSink extends Fake implements WebSocketSink {
  _FakeWebSocketSink(this._sentPayloads, this._onClose);

  final List<dynamic> _sentPayloads;
  final Future<void> Function(int? code, String? reason) _onClose;
  final Completer<void> _doneCompleter = Completer<void>();

  @override
  void add(dynamic data) {
    _sentPayloads.add(data);
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    await _onClose(closeCode, closeReason);
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete();
    }
  }

  @override
  Future<void> get done => _doneCompleter.future;
}

class _FakeWebSocketChannel extends Fake implements WebSocketChannel {
  _FakeWebSocketChannel({this.readyError}) {
    _sink = _FakeWebSocketSink(sentPayloads, (code, reason) async {
      await simulateRemoteClose(code ?? 1000, reason);
    });
  }

  final Object? readyError;
  final StreamController<dynamic> _incoming =
      StreamController<dynamic>.broadcast();
  final List<dynamic> sentPayloads = <dynamic>[];
  late final _FakeWebSocketSink _sink;
  int? _closeCode;
  String? _closeReason;
  bool _closed = false;

  @override
  int? get closeCode => _closeCode;

  @override
  String? get closeReason => _closeReason;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready {
    if (readyError != null) {
      return Future<void>.error(readyError!);
    }
    return Future<void>.value();
  }

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  WebSocketSink get sink => _sink;

  void emitIncomingJson(Map<String, dynamic> payload) {
    if (!_closed) {
      _incoming.add(jsonEncode(payload));
    }
  }

  Future<void> simulateRemoteClose(int code, [String? reason]) async {
    if (_closed) {
      return;
    }
    _closed = true;
    _closeCode = code;
    _closeReason = reason;
    await _incoming.close();
  }
}

void main() {
  group('WsEvent.fromJson', () {
    test('parses all 7 server event types plus WsUnknown fallback', () {
      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'connected',
          'userId': 'usr_1',
          'timestamp': '2026-11-28T12:00:00Z',
        }),
        isA<WsConnected>()
            .having((e) => e.userId, 'userId', 'usr_1')
            .having((e) => e.timestamp, 'timestamp', '2026-11-28T12:00:00Z'),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{'type': 'pong'}),
        isA<WsPong>(),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'typing',
          'matchId': 'm_1',
          'senderId': 'usr_2',
        }),
        isA<WsTyping>()
            .having((e) => e.matchId, 'matchId', 'm_1')
            .having((e) => e.senderId, 'senderId', 'usr_2'),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'message',
          'matchId': 'm_1',
          'message': <String, dynamic>{'id': 'msg_1', 'body': 'Akwaba'},
        }),
        isA<WsMessage>()
            .having((e) => e.matchId, 'matchId', 'm_1')
            .having((e) => e.message['body'], 'body', 'Akwaba'),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'match',
          'matchId': 'm_2',
          'partner': <String, dynamic>{'id': 'usr_aya', 'name': 'Aya'},
        }),
        isA<WsMatch>()
            .having((e) => e.matchId, 'matchId', 'm_2')
            .having((e) => e.partner['name'], 'partner.name', 'Aya'),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'payment_completed',
          'reference': 'PAY_123',
          'grantedSummary': '+250 Cauris',
        }),
        isA<WsPaymentCompleted>()
            .having((e) => e.reference, 'reference', 'PAY_123')
            .having((e) => e.grantedSummary, 'grantedSummary', '+250 Cauris'),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'verification_updated',
          'verificationId': 'ver_1',
          'status': 'approved',
          'verified225': true,
          'trustScore': 95,
          'note': 'OK',
        }),
        isA<WsVerificationUpdated>()
            .having((e) => e.verificationId, 'verificationId', 'ver_1')
            .having((e) => e.verified225, 'verified225', isTrue)
            .having((e) => e.trustScore, 'trustScore', 95),
      );

      expect(
        WsEvent.fromJson(<String, dynamic>{
          'type': 'future_event',
          'foo': 'bar',
        }),
        isA<WsUnknown>()
            .having((e) => e.type, 'type', 'future_event')
            .having((e) => e.raw['foo'], 'raw.foo', 'bar'),
      );
    });
  });

  group('RealtimeSocket', () {
    const config = AppConfig.sandbox();

    test('connect fetches ticket, encodes URI, and sends JSON ping periodically', () async {
      final openedUris = <Uri>[];
      late _FakeWebSocketChannel channel;
      var ticketCalls = 0;

      final socket = RealtimeSocket(
        config: config,
        fetchTicket: () async {
          ticketCalls++;
          return 'wst_abc+1';
        },
        channelFactory: (uri) {
          openedUris.add(uri);
          channel = _FakeWebSocketChannel();
          return channel;
        },
        pingInterval: const Duration(milliseconds: 25),
      );

      final events = <WsEvent>[];
      final sub = socket.events.listen(events.add);

      await socket.connect();
      expect(ticketCalls, 1);
      expect(
        openedUris.single.toString(),
        'wss://akwaba-api-oc6l.onrender.com/ws?ticket=wst_abc%2B1',
      );
      expect(socket.isConnected, isTrue);

      channel.emitIncomingJson(<String, dynamic>{
        'type': 'connected',
        'userId': 'usr_kouame',
        'timestamp': '2026-11-28T12:00:00Z',
      });

      await Future<void>.delayed(const Duration(milliseconds: 65));
      expect(events.whereType<WsConnected>(), hasLength(1));
      expect(
        channel.sentPayloads.map((e) => jsonDecode(e as String)['type']),
        contains('ping'),
      );

      await sub.cancel();
      await socket.disconnect();
      socket.dispose();
    });

    test('sendTyping throttles consecutive sends within 1800ms', () async {
      var now = DateTime(2026, 11, 28, 12, 0, 0);
      late _FakeWebSocketChannel channel;

      final socket = RealtimeSocket(
        config: config,
        fetchTicket: () async => 'wst_1',
        channelFactory: (_) {
          channel = _FakeWebSocketChannel();
          return channel;
        },
        pingInterval: const Duration(minutes: 5),
        clock: () => now,
      );

      expect(socket.sendTyping('m_1', 'usr_2'), isFalse);

      await socket.connect();
      expect(socket.sendTyping('m_1', 'usr_2'), isTrue);

      now = now.add(const Duration(milliseconds: 900));
      expect(socket.sendTyping('m_1', 'usr_2'), isFalse);

      now = now.add(const Duration(milliseconds: 900));
      expect(socket.sendTyping('m_1', 'usr_2'), isTrue);

      expect(channel.sentPayloads, hasLength(2));
      final first =
          jsonDecode(channel.sentPayloads.first as String) as Map<String, dynamic>;
      expect(first['type'], 'typing');
      expect(first['matchId'], 'm_1');
      expect(first['recipientId'], 'usr_2');

      await socket.disconnect();
      socket.dispose();
    });

    test('schedules reconnect when handshake fails (ready throws) and after close 1006', () async {
      final tickets = <String>['wst_1', 'wst_2', 'wst_3'];
      var ticketIndex = 0;
      final channels = <_FakeWebSocketChannel>[];

      final socket = RealtimeSocket(
        config: config,
        fetchTicket: () async => tickets[ticketIndex++],
        channelFactory: (_) {
          final ch = ticketIndex == 1
              ? _FakeWebSocketChannel(
                  readyError: WebSocketChannelException('Expired ticket'),
                )
              : _FakeWebSocketChannel();
          channels.add(ch);
          return ch;
        },
        pingInterval: const Duration(minutes: 5),
        reconnectDelays: const <Duration>[Duration(milliseconds: 20)],
      );

      await socket.connect();
      expect(channels, hasLength(1));
      expect(socket.isConnected, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(channels, hasLength(2));
      expect(socket.isConnected, isTrue);

      await channels[1].simulateRemoteClose(1006, 'Abnormal closure');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(channels, hasLength(3));
      expect(ticketIndex, 3);
      expect(socket.isConnected, isTrue);

      await socket.disconnect();
      socket.dispose();
    });

    test('close code 4004 emits WsAccountTerminated and permanently stops reconnects', () async {
      var ticketCount = 0;
      late _FakeWebSocketChannel channel;

      final socket = RealtimeSocket(
        config: config,
        fetchTicket: () async {
          ticketCount++;
          return 'wst_$ticketCount';
        },
        channelFactory: (_) {
          channel = _FakeWebSocketChannel();
          return channel;
        },
        pingInterval: const Duration(minutes: 5),
        reconnectDelays: const <Duration>[Duration(milliseconds: 10)],
      );

      final events = <WsEvent>[];
      final sub = socket.events.listen(events.add);

      await socket.connect();
      await channel.simulateRemoteClose(4004, 'Account terminated');
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(events.whereType<WsAccountTerminated>(), hasLength(1));
      expect(socket.isPermanentlyStopped, isTrue);
      expect(socket.isConnected, isFalse);
      expect(ticketCount, 1);

      await socket.connect();
      expect(ticketCount, 1);

      await sub.cancel();
      socket.dispose();
    });
  });
}
