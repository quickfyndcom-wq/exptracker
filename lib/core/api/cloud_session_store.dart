import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

class CloudSessionStore {
  CloudSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = '${AppConstants.secureStoragePrefix}cloud_token';
  static const _licenseKey = '${AppConstants.secureStoragePrefix}license_key';
  static const _orgKey = '${AppConstants.secureStoragePrefix}org_name';
  static const _emailKey = '${AppConstants.secureStoragePrefix}cloud_email';

  Future<void> saveSession({
    required String token,
    String? email,
    String? organizationName,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    if (email != null) await _storage.write(key: _emailKey, value: email);
    if (organizationName != null) {
      await _storage.write(key: _orgKey, value: organizationName);
    }
  }

  Future<void> saveLicense(String licenseKey) async {
    await _storage.write(key: _licenseKey, value: licenseKey);
  }

  Future<void> saveOrganizationName(String name) async {
    await _storage.write(key: _orgKey, value: name);
  }

  Future<String?> get token => _storage.read(key: _tokenKey);
  Future<String?> get licenseKey => _storage.read(key: _licenseKey);
  Future<String?> get organizationName => _storage.read(key: _orgKey);
  Future<String?> get email => _storage.read(key: _emailKey);

  Future<bool> get isConnected async {
    final t = await token;
    final l = await licenseKey;
    return (t != null && t.isNotEmpty) || (l != null && l.isNotEmpty);
  }

  Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _licenseKey);
    await _storage.delete(key: _orgKey);
    await _storage.delete(key: _emailKey);
  }
}
