// Vérification NON destructive de la sandbox AKWABA Render.
//
// Usage :
//   dart run tool/verify_sandbox_live.dart
//
// Endpoints vérifiés (lecture seule, sauf /auth/demo qui crée une session
// de démonstration jetable) :
//   GET  /health
//   GET  /public-config
//   POST /auth/demo
//   POST /auth/ws-ticket  ( jwt obtenu via /auth/demo )
//
// Aucune donnée de production n'est modifiée.

import 'dart:convert';
import 'dart:io';

const String kBaseUrl =
    'https://akwaba-api-oc6l.onrender.com/api/v1';
const Duration kTimeout = Duration(seconds: 60);

final HttpClient _client = HttpClient()
  ..connectionTimeout = kTimeout
  ..idleTimeout = kTimeout;

Future<Map<String, dynamic>> _request(
  String method,
  String path, {
  String? token,
  Map<String, dynamic>? body,
}) async {
  final uri = Uri.parse('$kBaseUrl$path');
  final request = await _client.openUrl(method, uri);
  request.headers.set('accept', 'application/json');
  request.headers.set('content-type', 'application/json');
  request.headers.set('user-agent', 'akwaba-mobile-sandbox-check/1.0');
  if (token != null) {
    request.headers.set('authorization', 'Bearer $token');
  }
  if (body != null) {
    request.write(jsonEncode(body));
  }

  final response = await request.close().timeout(kTimeout);
  final raw = await utf8.decoder.bind(response).join();
  final decoded = raw.isEmpty ? <String, dynamic>{} : jsonDecode(raw);
  final payload = decoded is Map<String, dynamic>
      ? decoded
      : <String, dynamic>{'data': decoded};
  return <String, dynamic>{
    'status': response.statusCode,
    'body': payload,
  };
}

String _unwrapMessage(Map<String, dynamic> payload) {
  final data = payload['data'];
  if (data is Map<String, dynamic>) {
    final message = data['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }
  }
  final message = payload['message'];
  return message is String ? message : '';
}

void _report(String label, bool ok, String detail) {
  stdout.writeln('${ok ? 'OK  ' : 'FAIL'} $label — $detail');
  if (!ok) {
    _failures++;
  }
}

int _failures = 0;

Future<void> main() async {
  stdout.writeln('AKWABA — vérification sandbox live');
  stdout.writeln('Base URL : $kBaseUrl');
  stdout.writeln('');

  try {
    final health = await _request('GET', '/health');
    final healthBody = health['body'] as Map<String, dynamic>;
    final healthDetail = healthBody['databaseEngine'] != null
        ? 'db=${healthBody['databaseEngine']}, geniusPay=${healthBody['geniusPayMode'] ?? '?'}'
        : _unwrapMessage(healthBody);
    _report(
      'GET /health',
      health['status'] == 200 && healthBody['success'] == true,
      'HTTP ${health['status']} — $healthDetail',
    );

    final config = await _request('GET', '/public-config');
    final configBody = config['body'] as Map<String, dynamic>;
    final configData = configBody['data'];
    final configMap = configData is Map<String, dynamic>
        ? configData
        : configBody;
    _report(
      'GET /public-config',
      config['status'] == 200 && configMap.isNotEmpty,
      'HTTP ${config['status']} — environnement=${configMap['environment'] ?? '?'}',
    );

    final demo = await _request(
      'POST',
      '/auth/demo',
      body: <String, dynamic>{'persona': 'kouame'},
    );
    final demoBody = demo['body'] as Map<String, dynamic>;
    final demoData = demoBody['data'];
    final demoMap = demoData is Map<String, dynamic> ? demoData : demoBody;
    final token = demoMap['token']?.toString() ?? '';
    _report(
      'POST /auth/demo',
      demo['status'] == 200 && token.isNotEmpty,
      'HTTP ${demo['status']} — token=${token.isEmpty ? 'absent' : 'présent'}',
    );

    if (token.isNotEmpty) {
      final ticket = await _request(
        'POST',
        '/auth/ws-ticket',
        token: token,
      );
      final ticketBody = ticket['body'] as Map<String, dynamic>;
      final ticketData = ticketBody['data'];
      final ticketMap = ticketData is Map<String, dynamic>
          ? ticketData
          : ticketBody;
      final wsTicket = ticketMap['ticket']?.toString() ?? '';
      _report(
        'POST /auth/ws-ticket',
        ticket['status'] == 200 && wsTicket.isNotEmpty,
        'HTTP ${ticket['status']} — ticket=${wsTicket.isEmpty ? 'absent' : 'présent'}',
      );
    } else {
      _report('POST /auth/ws-ticket', false, 'ignoré : aucun token de démo');
    }
  } catch (error) {
    _report('Connexion sandbox', false, '$error');
  } finally {
    _client.close();
  }

  stdout.writeln('');
  if (_failures == 0) {
    stdout.writeln('Vérification sandbox : SUCCÈS (4/4).');
  } else {
    stdout.writeln('Vérification sandbox : $_failures échec(s).');
    exitCode = 1;
  }
}
