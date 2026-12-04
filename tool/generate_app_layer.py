#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w(
    "lib/core/services/providers.dart",
    r'''
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import 'backup_service.dart';
import 'insights_engine.dart';
import 'ledger_service.dart';
import 'notification_service.dart';
import 'recurring_service.dart';
import 'report_service.dart';
import 'security_service.dart';
import 'settings_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final ledgerServiceProvider = Provider<LedgerService>((ref) {
  return LedgerService(ref.watch(appDatabaseProvider));
});

final settingsServiceProvider = Provider<SettingsService>((ref) {
  return SettingsService(ref.watch(appDatabaseProvider));
});

final securityServiceProvider = Provider<SecurityService>((ref) {
  return SecurityService();
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final recurringServiceProvider = Provider<RecurringService>((ref) {
  return RecurringService(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final insightsEngineProvider = Provider<InsightsEngine>((ref) {
  return InsightsEngine(ref.watch(appDatabaseProvider));
});

final reportServiceProvider = Provider<ReportService>((ref) {
  return ReportService(ref.watch(appDatabaseProvider));
});

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(appDatabaseProvider));
});

final privacyHideBalancesProvider =
    StateNotifierProvider<PrivacyHideController, bool>((ref) {
  return PrivacyHideController(ref.watch(settingsServiceProvider));
});

class PrivacyHideController extends StateNotifier<bool> {
  PrivacyHideController(this._settings) : super(false) {
    _load();
  }

  final SettingsService _settings;

  Future<void> _load() async {
    state = await _settings.getBool('privacy_hide_balances');
  }

  Future<void> toggle() async {
    state = !state;
    await _settings.setBool('privacy_hide_balances', state);
  }

  Future<void> setHidden(bool value) async {
    state = value;
    await _settings.setBool('privacy_hide_balances', value);
  }
}
''',
)

w(
    "lib/core/services/settings_service.dart",
    r'''
import 'package:drift/drift.dart';

import '../database/app_database.dart';

class SettingsService {
  SettingsService(this._db);
  final AppDatabase _db;

  Future<String?> get(String key) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> set(String key, String value) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  Future<bool> getBool(String key, {bool fallback = false}) async {
    final v = await get(key);
    if (v == null) return fallback;
    return v == 'true' || v == '1';
  }

  Future<void> setBool(String key, bool value) =>
      set(key, value ? 'true' : 'false');

  Future<int> getInt(String key, {int fallback = 0}) async {
    final v = await get(key);
    return int.tryParse(v ?? '') ?? fallback;
  }
}
''',
)

w(
    "lib/core/security/security_service.dart",
    r'''
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

class SecurityService {
  SecurityService({
    FlutterSecureStorage? storage,
    LocalAuthentication? localAuth,
  })  : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            ),
        _localAuth = localAuth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  static const _pinHashKey = '${AppConstants.secureStoragePrefix}pin_hash';
  static const _pinSaltKey = '${AppConstants.secureStoragePrefix}pin_salt';
  static const _biometricKey =
      '${AppConstants.secureStoragePrefix}biometric_enabled';
  static const _lockedKey = '${AppConstants.secureStoragePrefix}locked';

  Future<bool> hasPin() async {
    final hash = await _storage.read(key: _pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    if (pin.length != AppConstants.pinLength || int.tryParse(pin) == null) {
      throw const ValidationFailure('PIN must be 4 digits');
    }
    final salt = DateTime.now().microsecondsSinceEpoch.toString();
    final hash = _hash(pin, salt);
    await _storage.write(key: _pinSaltKey, value: salt);
    await _storage.write(key: _pinHashKey, value: hash);
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _storage.read(key: _pinSaltKey);
    final hash = await _storage.read(key: _pinHashKey);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  Future<void> clearPin() async {
    await _storage.delete(key: _pinHashKey);
    await _storage.delete(key: _pinSaltKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
  }

  Future<bool> isBiometricEnabled() async {
    return (await _storage.read(key: _biometricKey)) == 'true';
  }

  Future<bool> canCheckBiometrics() async {
    try {
      return await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  Future<bool> authenticateBiometric({
    String reason = 'Unlock FinTrack',
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }

  Future<void> setLocked(bool locked) async {
    await _storage.write(key: _lockedKey, value: locked ? 'true' : 'false');
  }

  Future<bool> isLocked() async {
    final has = await hasPin();
    if (!has) return false;
    return (await _storage.read(key: _lockedKey)) != 'false';
  }

  String _hash(String pin, String salt) {
    final bytes = utf8.encode('$salt::$pin::fintrack');
    return sha256.convert(bytes).toString();
  }
}
''',
)

# Fix import path - security_service is under core/security but providers import from services
w(
    "lib/core/services/security_service.dart",
    r'''
export '../security/security_service.dart';
''',
)

w(
    "lib/core/services/notification_service.dart",
    r'''
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool hideAmounts = true;

  Future<void> initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(AppConstants.defaultTimezone));
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );
    _initialized = true;
  }

  Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  Future<void> schedulePaymentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    String? payload,
  }) async {
    await initialize();
    final safeBody = hideAmounts ? _stripAmounts(body) : body;
    await _plugin.zonedSchedule(
      id,
      title,
      safeBody,
      tz.TZDateTime.from(when, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'fintrack_payments',
          'Payment reminders',
          channelDescription: 'Upcoming bills, loans and transfers',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id);

  Future<void> cancelAll() => _plugin.cancelAll();

  String _stripAmounts(String input) {
    return input.replaceAll(RegExp(r'[\d,.]+'), '•••');
  }
}
''',
)

print("services partial ok")
