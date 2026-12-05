import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

class RecentAccount {
  const RecentAccount({
    required this.email,
    this.name,
    this.organizationName,
    this.lastLoginAt,
    this.hasCachedSession = false,
  });

  final String email;
  final String? name;
  final String? organizationName;
  final DateTime? lastLoginAt;
  final bool hasCachedSession;

  String get displayName =>
      (name != null && name!.trim().isNotEmpty) ? name!.trim() : email;

  Map<String, dynamic> toJson() => {
        'email': email,
        if (name != null) 'name': name,
        if (organizationName != null) 'organizationName': organizationName,
        if (lastLoginAt != null) 'lastLoginAt': lastLoginAt!.toIso8601String(),
        'hasCachedSession': hasCachedSession,
      };

  factory RecentAccount.fromJson(Map<String, dynamic> json) {
    return RecentAccount(
      email: (json['email'] as String? ?? '').toLowerCase().trim(),
      name: json['name'] as String?,
      organizationName: json['organizationName'] as String?,
      lastLoginAt: DateTime.tryParse(json['lastLoginAt'] as String? ?? ''),
      hasCachedSession: json['hasCachedSession'] == true,
    );
  }
}

class CloudSessionStore {
  CloudSessionStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _tokenKey = '${AppConstants.secureStoragePrefix}cloud_token';
  static const _licenseKey = '${AppConstants.secureStoragePrefix}license_key';
  static const _orgKey = '${AppConstants.secureStoragePrefix}org_name';
  static const _emailKey = '${AppConstants.secureStoragePrefix}cloud_email';
  static const _nameKey = '${AppConstants.secureStoragePrefix}cloud_name';
  static const _recentsKey = '${AppConstants.secureStoragePrefix}recent_accounts';
  static const _cachedTokenPrefix =
      '${AppConstants.secureStoragePrefix}cached_token_';

  Future<void> saveSession({
    required String token,
    String? email,
    String? name,
    String? organizationName,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    final normalized = email?.toLowerCase().trim();
    if (normalized != null && normalized.isNotEmpty) {
      await _storage.write(key: _emailKey, value: normalized);
    }
    if (name != null) await _storage.write(key: _nameKey, value: name);
    if (organizationName != null) {
      await _storage.write(key: _orgKey, value: organizationName);
    }
    if (normalized != null && normalized.isNotEmpty) {
      await rememberAccount(
        email: normalized,
        name: name,
        organizationName: organizationName,
        cacheToken: token,
      );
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
  Future<String?> get name => _storage.read(key: _nameKey);

  Future<bool> get isConnected async {
    final t = await token;
    return t != null && t.isNotEmpty;
  }

  Future<bool> get hasAnyCloudCredential async {
    final t = await token;
    final l = await licenseKey;
    return (t != null && t.isNotEmpty) || (l != null && l.isNotEmpty);
  }

  Future<List<RecentAccount>> recentAccounts() async {
    final raw = await _storage.read(key: _recentsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final accounts = list
          .whereType<Map>()
          .map((e) => RecentAccount.fromJson(Map<String, dynamic>.from(e)))
          .where((a) => a.email.isNotEmpty)
          .toList();
      // Refresh hasCachedSession from storage.
      final out = <RecentAccount>[];
      for (final a in accounts) {
        final cached = await _storage.read(key: _cachedTokenKey(a.email));
        out.add(
          RecentAccount(
            email: a.email,
            name: a.name,
            organizationName: a.organizationName,
            lastLoginAt: a.lastLoginAt,
            hasCachedSession: cached != null && cached.isNotEmpty,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> rememberAccount({
    required String email,
    String? name,
    String? organizationName,
    String? cacheToken,
  }) async {
    final normalized = email.toLowerCase().trim();
    if (normalized.isEmpty) return;

    if (cacheToken != null && cacheToken.isNotEmpty) {
      await _storage.write(
        key: _cachedTokenKey(normalized),
        value: cacheToken,
      );
    }

    final existing = await recentAccounts();
    final next = <RecentAccount>[
      RecentAccount(
        email: normalized,
        name: name,
        organizationName: organizationName,
        lastLoginAt: DateTime.now(),
        hasCachedSession: true,
      ),
      ...existing.where((a) => a.email != normalized),
    ];
    // Keep last 8 accounts.
    final trimmed = next.take(8).toList();
    await _storage.write(
      key: _recentsKey,
      value: jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  /// Restore a previously cached session after PIN unlock (same device).
  Future<bool> restoreCachedSession(String email) async {
    final normalized = email.toLowerCase().trim();
    final cached = await _storage.read(key: _cachedTokenKey(normalized));
    if (cached == null || cached.isEmpty) return false;

    final recents = await recentAccounts();
    RecentAccount? match;
    for (final a in recents) {
      if (a.email == normalized) {
        match = a;
        break;
      }
    }

    await _storage.write(key: _tokenKey, value: cached);
    await _storage.write(key: _emailKey, value: normalized);
    if (match?.name != null) {
      await _storage.write(key: _nameKey, value: match!.name);
    }
    if (match?.organizationName != null) {
      await _storage.write(key: _orgKey, value: match!.organizationName);
    }
    await rememberAccount(
      email: normalized,
      name: match?.name,
      organizationName: match?.organizationName,
      cacheToken: cached,
    );
    return true;
  }

  Future<void> removeRecentAccount(String email) async {
    final normalized = email.toLowerCase().trim();
    await _storage.delete(key: _cachedTokenKey(normalized));
    final existing = await recentAccounts();
    final next = existing.where((a) => a.email != normalized).toList();
    await _storage.write(
      key: _recentsKey,
      value: jsonEncode(next.map((e) => e.toJson()).toList()),
    );
  }

  /// Sign out active session but keep recent accounts (+ cached tokens for PIN).
  Future<void> clearActiveSession() async {
    await _storage.delete(key: _tokenKey);
    // Keep license/email/org on recents path; clear active identity fields.
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _nameKey);
    await _storage.delete(key: _orgKey);
    await _storage.delete(key: _licenseKey);
  }

  /// Full wipe of cloud credentials including cached tokens / recents.
  Future<void> clear() async {
    final recents = await recentAccounts();
    for (final a in recents) {
      await _storage.delete(key: _cachedTokenKey(a.email));
    }
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _licenseKey);
    await _storage.delete(key: _orgKey);
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _nameKey);
    await _storage.delete(key: _recentsKey);
  }

  String _cachedTokenKey(String email) =>
      '$_cachedTokenPrefix${email.toLowerCase().trim()}';
}
