import 'package:akwaba_mobile/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    const config = AppConfig.sandbox();

    test('exposes Render sandbox defaults', () {
      expect(config.apiBaseUrl, 'https://akwaba-api-oc6l.onrender.com/api/v1');
      expect(config.wsBaseUrl, 'wss://akwaba-api-oc6l.onrender.com/ws');
      expect(config.mediaOrigin, 'https://akwaba-api-oc6l.onrender.com');
    });

    test('resolveMediaUrl handles null, empty, relative and absolute paths', () {
      expect(config.resolveMediaUrl(null), isNull);
      expect(config.resolveMediaUrl(''), isNull);
      expect(config.resolveMediaUrl('   '), isNull);
      expect(
        config.resolveMediaUrl('/assets/profiles/aya.jpg'),
        'https://akwaba-api-oc6l.onrender.com/assets/profiles/aya.jpg',
      );
      expect(
        config.resolveMediaUrl('/uploads/voices/v.m4a'),
        'https://akwaba-api-oc6l.onrender.com/uploads/voices/v.m4a',
      );
      expect(
        config.resolveMediaUrl('uploads/avatars/a.jpg'),
        'https://akwaba-api-oc6l.onrender.com/uploads/avatars/a.jpg',
      );
      expect(
        config.resolveMediaUrl('https://cdn.example.com/a.jpg'),
        'https://cdn.example.com/a.jpg',
      );
      expect(
        config.resolveMediaUrl('data:image/png;base64,AAA'),
        'data:image/png;base64,AAA',
      );
    });
  });
}
