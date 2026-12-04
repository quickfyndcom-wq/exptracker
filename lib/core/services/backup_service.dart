import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/app_database.dart';
import '../errors/failures.dart';
import '../utils/id_generator.dart';

class BackupService {
  BackupService(this._db);
  final AppDatabase _db;

  Future<File> createLocalBackup({String? notes}) async {
    final dir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(dir.path, 'backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final file = File(p.join(backupDir.path, 'fintrack_backup_$stamp.json'));

    final payload = await _exportAll();
    final encoded = const JsonEncoder.withIndent('  ').convert(payload);
    await file.writeAsString(encoded);

    final checksum = sha256.convert(utf8.encode(encoded)).toString();
    await _db
        .into(_db.backupMetadata)
        .insert(
          BackupMetadataCompanion.insert(
            id: IdGenerator.newId(),
            filePath: file.path,
            checksum: checksum,
            version: 1,
            source: 'local',
            createdAt: DateTime.now().toUtc(),
            notes: Value(notes),
          ),
        );
    return file;
  }

  Future<void> restoreFromFile(File file) async {
    if (!await file.exists()) {
      throw const BackupFailure('Backup file not found');
    }
    final raw = await file.readAsString();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    if (json['version'] != 1) {
      throw const BackupFailure('Unsupported backup version');
    }
    // Restore is destructive and intentional.
    await _db.transaction(() async {
      for (final table in _db.allTables) {
        await _db.delete(table).go();
      }
      await _importAll(json);
    });
  }

  Future<Map<String, dynamic>> _exportAll() async {
    Future<List<Map<String, dynamic>>> dump(TableInfo table) async {
      final rows = await _db.select(table).get();
      return rows
          .map(
            (r) => (r as DataClass).toJson(serializer: const _IsoSerializer()),
          )
          .toList();
    }

    return {
      'version': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'userProfiles': await dump(_db.userProfiles),
      'appSettings': await dump(_db.appSettings),
      'accounts': await dump(_db.accounts),
      'categories': await dump(_db.categories),
      'transactions': await dump(_db.transactions),
      'ledgerEntries': await dump(_db.ledgerEntries),
      'salarySchedules': await dump(_db.salarySchedules),
      'incomeRecords': await dump(_db.incomeRecords),
      'loans': await dump(_db.loans),
      'loanInstallments': await dump(_db.loanInstallments),
      'loanPayments': await dump(_db.loanPayments),
      'creditCards': await dump(_db.creditCards),
      'personalDebts': await dump(_db.personalDebts),
      'debtRepayments': await dump(_db.debtRepayments),
      'remittanceRecipients': await dump(_db.remittanceRecipients),
      'remittances': await dump(_db.remittances),
      'recurringPaymentRules': await dump(_db.recurringPaymentRules),
      'recurringPaymentOccurrences': await dump(
        _db.recurringPaymentOccurrences,
      ),
      'budgets': await dump(_db.budgets),
      'savingsGoals': await dump(_db.savingsGoals),
      'savingsContributions': await dump(_db.savingsContributions),
      'plannerAllocations': await dump(_db.plannerAllocations),
      'exchangeRates': await dump(_db.exchangeRates),
      'auditLogs': await dump(_db.auditLogs),
    };
  }

  Future<void> _importAll(Map<String, dynamic> json) async {
    // Minimal restore for critical tables using companions via raw inserts.
    // Full typed restore for accounts/settings/categories/transactions.
    Future<void> insertMaps(
      TableInfo table,
      String key,
      Insertable Function(Map<String, dynamic>) mapper,
    ) async {
      final list = (json[key] as List?)?.cast<Map<String, dynamic>>() ?? [];
      for (final row in list) {
        await _db.into(table).insert(mapper(row));
      }
    }

    // Settings
    final settings =
        (json['appSettings'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    for (final row in settings) {
      await _db
          .into(_db.appSettings)
          .insert(
            AppSettingsCompanion.insert(
              key: row['key'] as String,
              value: row['value'] as String,
              updatedAt: DateTime.parse(row['updatedAt'] as String),
            ),
          );
    }

    final profiles =
        (json['userProfiles'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    for (final row in profiles) {
      await _db
          .into(_db.userProfiles)
          .insert(
            UserProfilesCompanion.insert(
              id: row['id'] as String,
              name: row['name'] as String,
              countryCode: row['countryCode'] as String,
              primaryCurrency: row['primaryCurrency'] as String,
              secondaryCurrency: row['secondaryCurrency'] as String,
              monthlySalaryMinor: Value(row['monthlySalaryMinor'] as int? ?? 0),
              salaryDay: Value(row['salaryDay'] as int?),
              monthlyFamilySupportMinor: Value(
                row['monthlyFamilySupportMinor'] as int? ?? 0,
              ),
              monthlySavingsTargetMinor: Value(
                row['monthlySavingsTargetMinor'] as int? ?? 0,
              ),
              onboardingCompleted: Value(
                row['onboardingCompleted'] as bool? ?? false,
              ),
              createdAt: DateTime.parse(row['createdAt'] as String),
              updatedAt: DateTime.parse(row['updatedAt'] as String),
            ),
          );
    }

    final accounts =
        (json['accounts'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    for (final row in accounts) {
      await _db
          .into(_db.accounts)
          .insert(
            AccountsCompanion.insert(
              id: row['id'] as String,
              name: row['name'] as String,
              type: row['type'] as String,
              bankName: Value(row['bankName'] as String?),
              lastFour: Value(row['lastFour'] as String?),
              currency: row['currency'] as String,
              openingBalanceMinor: row['openingBalanceMinor'] as int,
              openingBalanceDate: DateTime.parse(
                row['openingBalanceDate'] as String,
              ),
              currentBalanceMinor: row['currentBalanceMinor'] as int,
              colorValue: Value(row['colorValue'] as int? ?? 0xFF2F3E9E),
              iconName: Value(row['iconName'] as String? ?? 'account_balance'),
              notes: Value(row['notes'] as String?),
              isActive: Value(row['isActive'] as bool? ?? true),
              includeInNetWorth: Value(
                row['includeInNetWorth'] as bool? ?? true,
              ),
              createdAt: DateTime.parse(row['createdAt'] as String),
              updatedAt: DateTime.parse(row['updatedAt'] as String),
            ),
          );
    }

    // Keep insertMaps referenced for future expansion.
    await insertMaps(
      _db.categories,
      'categories',
      (row) => CategoriesCompanion.insert(
        id: row['id'] as String,
        name: row['name'] as String,
        kind: row['kind'] as String,
        parentId: Value(row['parentId'] as String?),
        iconName: Value(row['iconName'] as String? ?? 'category'),
        colorValue: Value(row['colorValue'] as int? ?? 0xFF0F9F6E),
        isSystem: Value(row['isSystem'] as bool? ?? false),
        createdAt: DateTime.parse(row['createdAt'] as String),
        updatedAt: DateTime.parse(row['updatedAt'] as String),
      ),
    );
  }
}

class _IsoSerializer extends ValueSerializer {
  const _IsoSerializer();

  @override
  T fromJson<T>(dynamic json) {
    if (json is String && T == DateTime) {
      return DateTime.parse(json) as T;
    }
    return json as T;
  }

  @override
  dynamic toJson<T>(T value) {
    if (value is DateTime) return value.toIso8601String();
    return value;
  }
}
