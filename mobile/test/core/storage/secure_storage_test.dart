import 'package:akwaba_mobile/core/storage/secure_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InMemoryTokenStorage', () {
    late InMemoryTokenStorage storage;

    setUp(() {
      storage = InMemoryTokenStorage();
    });

    test('writes, reads, and deletes JWT token', () async {
      expect(await storage.readToken(), isNull);

      await storage.writeToken('jwt_test_123');
      expect(await storage.readToken(), 'jwt_test_123');

      await storage.deleteToken();
      expect(await storage.readToken(), isNull);
    });

    test('deletes token when writing empty or whitespace string', () async {
      await storage.writeToken('jwt_test_123');
      expect(await storage.readToken(), 'jwt_test_123');

      await storage.writeToken('   ');
      expect(await storage.readToken(), isNull);
    });

    test('supports generic key read/write/delete', () async {
      await storage.write('custom_key', 'value_1');
      expect(await storage.read('custom_key'), 'value_1');

      await storage.delete('custom_key');
      expect(await storage.read('custom_key'), isNull);
    });
  });

  group('FlutterSecureStorageTokenStorage', () {
    late Map<String, String> backingStore;
    late FlutterSecureStorageTokenStorage storage;

    setUp(() {
      backingStore = <String, String>{};
      FlutterSecureStorage.setMockInitialValues(backingStore);
      storage = const FlutterSecureStorageTokenStorage();
    });

    test('uses akwaba_jwt_token key for writeToken, readToken, deleteToken', () async {
      expect(await storage.readToken(), isNull);

      await storage.writeToken('jwt_secure_456');
      expect(backingStore[FlutterSecureStorageTokenStorage.tokenKey], 'jwt_secure_456');
      expect(await storage.readToken(), 'jwt_secure_456');

      await storage.deleteToken();
      expect(backingStore.containsKey(FlutterSecureStorageTokenStorage.tokenKey), isFalse);
      expect(await storage.readToken(), isNull);
    });

    test('deletes token when writeToken receives empty string', () async {
      await storage.writeToken('jwt_secure_456');
      await storage.writeToken('');
      expect(backingStore.containsKey(FlutterSecureStorageTokenStorage.tokenKey), isFalse);
    });
  });
}
