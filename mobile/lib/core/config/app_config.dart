import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppConfig {
  const AppConfig({
    required this.apiBaseUrl,
    required this.wsBaseUrl,
    required this.mediaOrigin,
  });

  const AppConfig.sandbox()
      : apiBaseUrl = 'https://akwaba-api-oc6l.onrender.com/api/v1',
        wsBaseUrl = 'wss://akwaba-api-oc6l.onrender.com/ws',
        mediaOrigin = 'https://akwaba-api-oc6l.onrender.com';

  final String apiBaseUrl;
  final String wsBaseUrl;
  final String mediaOrigin;

  String? resolveMediaUrl(String? path) {
    if (path == null) {
      return null;
    }
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '$mediaOrigin$trimmed';
    }
    return '$mediaOrigin/$trimmed';
  }
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return const AppConfig.sandbox();
});
