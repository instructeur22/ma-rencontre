import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';

sealed class WsEvent {
  const WsEvent();

  factory WsEvent.fromJson(Map<String, dynamic> json) {
    final type = json['type']?.toString() ?? '';
    switch (type) {
      case 'connected':
        return WsConnected(
          userId: json['userId']?.toString() ?? '',
          timestamp: json['timestamp']?.toString() ?? '',
        );
      case 'pong':
        return const WsPong();
      case 'typing':
        return WsTyping(
          matchId: json['matchId']?.toString() ?? '',
          senderId: json['senderId']?.toString() ?? '',
        );
      case 'message':
        return WsMessage(
          matchId: json['matchId']?.toString() ?? '',
          message: _asMap(json['message']),
        );
      case 'match':
        return WsMatch(
          matchId: json['matchId']?.toString() ?? '',
          partner: _asMap(json['partner']),
        );
      case 'payment_completed':
        return WsPaymentCompleted(
          reference: json['reference']?.toString() ?? '',
          grantedSummary: json['grantedSummary']?.toString() ?? '',
        );
      case 'verification_updated':
        return WsVerificationUpdated(
          verificationId: json['verificationId']?.toString() ?? '',
          status: json['status']?.toString() ?? '',
          verified225: json['verified225'] == true,
          trustScore: (json['trustScore'] as num?)?.toInt() ?? 0,
          note: json['note']?.toString(),
        );
      default:
        return WsUnknown(type: type, raw: json);
    }
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return const <String, dynamic>{};
  }
}

final class WsConnected extends WsEvent {
  const WsConnected({required this.userId, required this.timestamp});
  final String userId;
  final String timestamp;
}

final class WsPong extends WsEvent {
  const WsPong();
}

final class WsTyping extends WsEvent {
  const WsTyping({required this.matchId, required this.senderId});
  final String matchId;
  final String senderId;
}

final class WsMessage extends WsEvent {
  const WsMessage({required this.matchId, required this.message});
  final String matchId;
  final Map<String, dynamic> message;
}

final class WsMatch extends WsEvent {
  const WsMatch({required this.matchId, required this.partner});
  final String matchId;
  final Map<String, dynamic> partner;
}

final class WsPaymentCompleted extends WsEvent {
  const WsPaymentCompleted({
    required this.reference,
    required this.grantedSummary,
  });
  final String reference;
  final String grantedSummary;
}

final class WsVerificationUpdated extends WsEvent {
  const WsVerificationUpdated({
    required this.verificationId,
    required this.status,
    required this.verified225,
    required this.trustScore,
    this.note,
  });
  final String verificationId;
  final String status;
  final bool verified225;
  final int trustScore;
  final String? note;
}

final class WsAccountTerminated extends WsEvent {
  const WsAccountTerminated();
}

final class WsUnknown extends WsEvent {
  const WsUnknown({required this.type, required this.raw});
  final String type;
  final Map<String, dynamic> raw;
}

typedef WsTicketFetcher = Future<String> Function();
typedef WsChannelFactory = WebSocketChannel Function(Uri uri);

class RealtimeSocket {
  RealtimeSocket({
    required this._config,
    required this._fetchTicket,
    WsChannelFactory? channelFactory,
    this._pingInterval = const Duration(seconds: 25),
    this._reconnectDelays = const <Duration>[
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
      Duration(seconds: 8),
      Duration(seconds: 15),
    ],
    this._typingThrottle = const Duration(milliseconds: 1800),
    DateTime Function()? clock,
  }) : _channelFactory = channelFactory ?? WebSocketChannel.connect,
        _clock = clock ?? DateTime.now;

  static const int closeCodeAccountTerminated = 4004;

  final AppConfig _config;
  final WsTicketFetcher _fetchTicket;
  final WsChannelFactory _channelFactory;
  final Duration _pingInterval;
  final List<Duration> _reconnectDelays;
  final Duration _typingThrottle;
  final DateTime Function() _clock;

  final StreamController<WsEvent> _eventsController =
      StreamController<WsEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _isConnected = false;
  bool _isConnecting = false;
  bool _closedByUser = false;
  bool _permanentlyStopped = false;
  bool _disposed = false;
  int _reconnectAttempt = 0;
  DateTime? _lastTypingSentAt;

  Stream<WsEvent> get events => _eventsController.stream;
  bool get isConnected => _isConnected;
  bool get isPermanentlyStopped => _permanentlyStopped;

  Future<void> connect() async {
    if (_disposed || _permanentlyStopped || _isConnected || _isConnecting) {
      return;
    }

    _closedByUser = false;
    _isConnecting = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    try {
      final ticket = (await _fetchTicket()).trim();
      if (_closedByUser || _disposed || _permanentlyStopped) {
        return;
      }
      if (ticket.isEmpty) {
        _scheduleReconnect();
        return;
      }

      final uri = Uri.parse(
        '${_config.wsBaseUrl}?ticket=${Uri.encodeQueryComponent(ticket)}',
      );
      final channel = _channelFactory(uri);
      _channel = channel;

      await channel.ready;
      if (_closedByUser || _disposed || _permanentlyStopped) {
        await channel.sink.close();
        return;
      }

      _isConnected = true;
      _reconnectAttempt = 0;

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(_pingInterval, (_) {
        if (_isConnected && _channel != null) {
          _channel!.sink.add(jsonEncode(const <String, String>{'type': 'ping'}));
        }
      });

      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (_) {
          // Handled cleanly in onDone when channel terminates.
        },
        onDone: () {
          _handleSocketDone(channel);
        },
        cancelOnError: false,
      );
    } catch (_) {
      _cleanupChannel();
      _isConnected = false;
      if (!_closedByUser && !_permanentlyStopped && !_disposed) {
        _scheduleReconnect();
      }
    } finally {
      _isConnecting = false;
    }
  }

  void _handleMessage(dynamic raw) {
    if (_disposed) {
      return;
    }
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is Map<String, dynamic>) {
        _eventsController.add(WsEvent.fromJson(decoded));
      } else if (decoded is Map) {
        _eventsController.add(
          WsEvent.fromJson(
            decoded.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    } catch (_) {
      // Ignore malformed payloads
    }
  }

  void _handleSocketDone(WebSocketChannel channel) {
    final closeCode = channel.closeCode;
    _cleanupChannel();
    _isConnected = false;

    if (_disposed) {
      return;
    }

    if (closeCode == closeCodeAccountTerminated) {
      _permanentlyStopped = true;
      _reconnectTimer?.cancel();
      _eventsController.add(const WsAccountTerminated());
      return;
    }

    if (!_closedByUser && !_permanentlyStopped) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed || _closedByUser || _permanentlyStopped) {
      return;
    }
    if (_reconnectTimer?.isActive ?? false) {
      return;
    }
    final index = _reconnectAttempt < _reconnectDelays.length
        ? _reconnectAttempt
        : _reconnectDelays.length - 1;
    final delay = _reconnectDelays[index];
    _reconnectAttempt++;

    _reconnectTimer = Timer(delay, () {
      _reconnectTimer = null;
      connect();
    });
  }

  bool sendTyping(String matchId, String recipientId) {
    if (!_isConnected || _channel == null || _disposed) {
      return false;
    }
    final now = _clock();
    if (_lastTypingSentAt != null &&
        now.difference(_lastTypingSentAt!) < _typingThrottle) {
      return false;
    }
    _lastTypingSentAt = now;
    _channel!.sink.add(
      jsonEncode(<String, String>{
        'type': 'typing',
        'matchId': matchId,
        'recipientId': recipientId,
      }),
    );
    return true;
  }

  Future<void> disconnect() async {
    _closedByUser = true;
    _permanentlyStopped = false;
    _reconnectAttempt = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _cleanupChannel(closeSink: true);
    _isConnected = false;
  }

  Future<void> _cleanupChannel({bool closeSink = false}) async {
    _pingTimer?.cancel();
    _pingTimer = null;
    await _subscription?.cancel();
    _subscription = null;
    final channel = _channel;
    _channel = null;
    if (closeSink && channel != null) {
      try {
        await channel.sink.close();
      } catch (_) {
        // Ignore close errors
      }
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _closedByUser = true;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _eventsController.close();
  }
}

final realtimeSocketProvider = Provider<RealtimeSocket>((ref) {
  final socket = RealtimeSocket(
    config: ref.watch(appConfigProvider),
    fetchTicket: () async {
      final data = await ref.read(apiClientProvider).post('/auth/ws-ticket');
      return data['ticket']?.toString() ?? '';
    },
  );
  ref.onDispose(socket.dispose);
  return socket;
});
