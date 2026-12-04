import '../database/app_database.dart';

class SettingsService {
  SettingsService(this._db);
  final AppDatabase _db;

  Future<String?> get(String key) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> set(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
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
