import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class TokenStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureStorageTokenStorage implements TokenStorage {
  const FlutterSecureStorageTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String tokenKey = 'akwaba_jwt_token';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => read(tokenKey);

  @override
  Future<void> writeToken(String token) async {
    if (token.trim().isEmpty) {
      await deleteToken();
      return;
    }
    await write(tokenKey, token);
  }

  @override
  Future<void> deleteToken() => delete(tokenKey);

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class InMemoryTokenStorage implements TokenStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> readToken() => read(FlutterSecureStorageTokenStorage.tokenKey);

  @override
  Future<void> writeToken(String token) async {
    if (token.trim().isEmpty) {
      await deleteToken();
      return;
    }
    await write(FlutterSecureStorageTokenStorage.tokenKey, token);
  }

  @override
  Future<void> deleteToken() =>
      delete(FlutterSecureStorageTokenStorage.tokenKey);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return const FlutterSecureStorageTokenStorage();
});
