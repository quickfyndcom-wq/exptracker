import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import 'backup_service.dart';
import 'fx_service.dart';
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

final fxServiceProvider = Provider<FxService>((ref) {
  return FxService(ref.watch(appDatabaseProvider));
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
