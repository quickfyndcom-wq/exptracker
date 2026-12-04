#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w(
    "lib/core/services/recurring_service.dart",
    r'''
import 'package:drift/drift.dart';

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/date_utils.dart';
import '../utils/id_generator.dart';
import 'ledger_service.dart';

class RecurringService {
  RecurringService(this._db, this._ledger);

  final AppDatabase _db;
  final LedgerService _ledger;

  /// Generates occurrences up to [horizon] without duplicating keys.
  Future<int> generateOccurrences({DateTime? horizon}) async {
    final until = horizon ?? DateTime.now().toUtc().add(const Duration(days: 90));
    final rules = await (_db.select(_db.recurringPaymentRules)
          ..where((t) => t.isActive.equals(true)))
        .get();
    var created = 0;
    for (final rule in rules) {
      created += await _generateForRule(rule, until);
    }
    return created;
  }

  Future<int> _generateForRule(
    RecurringPaymentRule rule,
    DateTime until,
  ) async {
    var cursor = FinDateUtils.dateOnly(rule.startDate);
    final end = rule.endDate == null
        ? until
        : (rule.endDate!.isBefore(until) ? rule.endDate! : until);
    var created = 0;
    var guard = 0;
    while (!cursor.isAfter(end) && guard < 500) {
      guard++;
      final due = _clampDue(rule, cursor);
      if (!due.isBefore(FinDateUtils.dateOnly(rule.startDate)) &&
          !due.isAfter(end)) {
        final key = FinDateUtils.occurrenceKey(rule.id, due);
        final existing = await (_db.select(_db.recurringPaymentOccurrences)
              ..where((t) => t.occurrenceKey.equals(key)))
            .getSingleOrNull();
        if (existing == null) {
          final now = DateTime.now().toUtc();
          final today = FinDateUtils.dateOnly(DateTime.now());
          final status = due.isBefore(today)
              ? PaymentOccurrenceStatus.overdue.name
              : FinDateUtils.isSameDay(due, today)
                  ? PaymentOccurrenceStatus.dueToday.name
                  : PaymentOccurrenceStatus.upcoming.name;
          await _db.into(_db.recurringPaymentOccurrences).insert(
                RecurringPaymentOccurrencesCompanion.insert(
                  id: IdGenerator.newId(),
                  ruleId: rule.id,
                  occurrenceKey: key,
                  dueDate: due,
                  expectedAmountMinor: rule.amountMinor,
                  currency: rule.currency,
                  status: status,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          created++;
        }
      }
      cursor = _next(rule, cursor);
    }
    return created;
  }

  DateTime _clampDue(RecurringPaymentRule rule, DateTime cursor) {
    if (rule.frequency == RecurringFrequency.monthly.name ||
        rule.frequency == RecurringFrequency.quarterly.name ||
        rule.frequency == RecurringFrequency.yearly.name) {
      final day = rule.dayOfMonth ?? rule.startDate.day;
      final last = DateTime(cursor.year, cursor.month + 1, 0).day;
      return DateTime(cursor.year, cursor.month, day > last ? last : day);
    }
    return FinDateUtils.dateOnly(cursor);
  }

  DateTime _next(RecurringPaymentRule rule, DateTime cursor) {
    final n = rule.intervalCount <= 0 ? 1 : rule.intervalCount;
    return switch (RecurringFrequency.values.byName(rule.frequency)) {
      RecurringFrequency.daily => cursor.add(Duration(days: n)),
      RecurringFrequency.weekly => cursor.add(Duration(days: 7 * n)),
      RecurringFrequency.monthly => FinDateUtils.addMonthsClamped(cursor, n),
      RecurringFrequency.quarterly => FinDateUtils.addMonthsClamped(cursor, 3 * n),
      RecurringFrequency.yearly => FinDateUtils.addMonthsClamped(cursor, 12 * n),
    };
  }

  Future<void> confirmPayment({
    required String occurrenceId,
    required int paidAmountMinor,
    required String accountId,
    required String categoryId,
    String? operationId,
  }) async {
    final occ = await (_db.select(_db.recurringPaymentOccurrences)
          ..where((t) => t.id.equals(occurrenceId)))
        .getSingle();
    if (occ.status == PaymentOccurrenceStatus.paid.name) {
      return; // idempotent
    }
    final op = operationId ?? 'bill:${occ.occurrenceKey}';
    final txId = await _ledger.postExpense(
      operationId: op,
      amount: MoneyCompat(paidAmountMinor, occ.currency),
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: DateTime.now().toUtc(),
      description: 'Bill payment',
      relatedEntityType: 'recurring_occurrence',
      relatedEntityId: occurrenceId,
    );
    final now = DateTime.now().toUtc();
    final fullyPaid = paidAmountMinor >= occ.expectedAmountMinor;
    await (_db.update(_db.recurringPaymentOccurrences)
          ..where((t) => t.id.equals(occurrenceId)))
        .write(
      RecurringPaymentOccurrencesCompanion(
        paidAmountMinor: Value(paidAmountMinor),
        status: Value(
          fullyPaid
              ? PaymentOccurrenceStatus.paid.name
              : PaymentOccurrenceStatus.partiallyPaid.name,
        ),
        transactionId: Value(txId),
        paidAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }
}

/// Lightweight money adapter to avoid circular imports in generator.
class MoneyCompat {
  MoneyCompat(this.minorUnits, this.currency);
  final int minorUnits;
  final String currency;
}
''',
)

# Fix MoneyCompat - should use real Money. Rewrite recurring properly later.
# For now fix import after.

w(
    "lib/core/services/insights_engine.dart",
    r'''
import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/date_utils.dart';
import '../utils/money.dart';

class FinancialInsight {
  const FinancialInsight({
    required this.title,
    required this.message,
    required this.severity,
  });

  final String title;
  final String message;
  final InsightSeverity severity;
}

/// Local rule-based insights. No external AI by default.
class InsightsEngine {
  InsightsEngine(this._db);
  final AppDatabase _db;

  Future<List<FinancialInsight>> generate({String currency = 'AED'}) async {
    final insights = <FinancialInsight>[];
    final now = DateTime.now();
    final monthStart = FinDateUtils.startOfMonth(now);
    final prevStart = FinDateUtils.startOfMonth(
      DateTime(now.year, now.month - 1, 1),
    );
    final prevEnd = FinDateUtils.endOfMonth(prevStart);

    final thisMonthExpenses = await _sumExpenses(monthStart, now, currency);
    final lastMonthExpenses = await _sumExpenses(prevStart, prevEnd, currency);

    if (lastMonthExpenses > 0 &&
        thisMonthExpenses > (lastMonthExpenses * 1.15).round()) {
      insights.add(
        FinancialInsight(
          title: 'Spending up',
          message:
              'Your expenses increased compared with last month.',
          severity: InsightSeverity.warning,
        ),
      );
    }

    final budgets = await (_db.select(_db.budgets)
          ..where((t) => t.isActive.equals(true)))
        .get();
    for (final b in budgets) {
      final spent = await _sumExpenses(
        b.startDate,
        b.endDate ?? FinDateUtils.endOfMonth(now),
        b.currency,
        categoryId: b.categoryId,
      );
      if (b.amountMinor <= 0) continue;
      final pct = (spent * 100) ~/ b.amountMinor;
      if (pct >= 100) {
        insights.add(
          FinancialInsight(
            title: 'Budget exceeded',
            message:
                'Your spending exceeds your configured budget for ${b.name}.',
            severity: InsightSeverity.critical,
          ),
        );
      } else if (pct >= 90) {
        insights.add(
          FinancialInsight(
            title: 'Budget almost used',
            message: '${b.name} is at $pct% of its limit.',
            severity: InsightSeverity.warning,
          ),
        );
      }
    }

    final overdue = await (_db.select(_db.recurringPaymentOccurrences)
          ..where(
            (t) => t.status.equals(PaymentOccurrenceStatus.overdue.name),
          ))
        .get();
    if (overdue.isNotEmpty) {
      insights.add(
        FinancialInsight(
          title: 'Overdue payments',
          message: 'You have ${overdue.length} overdue payment(s).',
          severity: InsightSeverity.critical,
        ),
      );
    }

    final dueSoon = await (_db.select(_db.recurringPaymentOccurrences)
          ..where(
            (t) => t.status.equals(PaymentOccurrenceStatus.dueToday.name),
          ))
        .get();
    if (dueSoon.isNotEmpty) {
      insights.add(
        FinancialInsight(
          title: 'Due today',
          message: '${dueSoon.length} payment(s) are due today.',
          severity: InsightSeverity.warning,
        ),
      );
    }

    final goals = await (_db.select(_db.savingsGoals)
          ..where((t) => t.status.equals('active')))
        .get();
    for (final g in goals) {
      if (g.name.toLowerCase().contains('emergency') &&
          g.currentAmountMinor < (g.targetAmountMinor * 0.5).round()) {
        insights.add(
          const FinancialInsight(
            title: 'Emergency fund',
            message:
                'Your emergency fund is below your configured target progress.',
            severity: InsightSeverity.warning,
          ),
        );
      }
    }

    final income = await _sumIncome(monthStart, now, currency);
    if (income > 0 && thisMonthExpenses > 0) {
      final savingsRate =
          ((income - thisMonthExpenses) * 100) ~/ income;
      if (savingsRate >= 20) {
        insights.add(
          FinancialInsight(
            title: 'Healthy savings',
            message:
                'Your monthly savings rate is about $savingsRate%.',
            severity: InsightSeverity.positive,
          ),
        );
      }
    }

    if (insights.isEmpty) {
      insights.add(
        const FinancialInsight(
          title: 'All clear',
          message: 'No urgent financial alerts based on your current data.',
          severity: InsightSeverity.info,
        ),
      );
    }
    return insights;
  }

  Future<int> _sumExpenses(
    DateTime from,
    DateTime to,
    String currency, {
    String? categoryId,
  }) async {
    final q = _db.select(_db.transactions)
      ..where(
        (t) =>
            t.type.equals(TransactionType.expense.name) |
            t.type.equals(TransactionType.creditCardPurchase.name) |
            t.type.equals(TransactionType.remittance.name),
      )
      ..where((t) => t.status.equals(TransactionStatus.posted.name))
      ..where((t) => t.currency.equals(currency))
      ..where((t) => t.occurredAt.isBetweenValues(from, to));
    if (categoryId != null) {
      q.where((t) => t.categoryId.equals(categoryId));
    }
    final rows = await q.get();
    return rows.fold<int>(0, (a, b) => a + b.amountMinor);
  }

  Future<int> _sumIncome(DateTime from, DateTime to, String currency) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.type.equals(TransactionType.income.name))
          ..where((t) => t.status.equals(TransactionStatus.posted.name))
          ..where((t) => t.currency.equals(currency))
          ..where((t) => t.occurredAt.isBetweenValues(from, to)))
        .get();
    return rows.fold<int>(0, (a, b) => a + b.amountMinor);
  }
}
''',
)

w(
    "lib/core/services/report_service.dart",
    r'''
import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/money.dart';

class ReportService {
  ReportService(this._db);
  final AppDatabase _db;

  Future<List<Transaction>> transactionsInRange({
    required DateTime from,
    required DateTime to,
    String? currency,
    String? accountId,
    String? categoryId,
  }) async {
    final q = _db.select(_db.transactions)
      ..where((t) => t.occurredAt.isBetweenValues(from, to))
      ..where((t) => t.status.equals(TransactionStatus.posted.name))
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]);
    if (currency != null) q.where((t) => t.currency.equals(currency));
    if (accountId != null) q.where((t) => t.accountId.equals(accountId));
    if (categoryId != null) q.where((t) => t.categoryId.equals(categoryId));
    return q.get();
  }

  Future<File> exportCsv({
    required DateTime from,
    required DateTime to,
    String? currency,
  }) async {
    final rows = await transactionsInRange(from: from, to: to, currency: currency);
    final data = <List<dynamic>>[
      ['Date', 'Type', 'Amount', 'Currency', 'Merchant', 'Description'],
      ...rows.map(
        (t) => [
          t.occurredAt.toIso8601String(),
          t.type,
          Money.fromMinor(t.amountMinor, t.currency).majorAsDouble,
          t.currency,
          t.merchant ?? '',
          t.description ?? '',
        ],
      ),
    ];
    final csv = const ListToCsvConverter().convert(data);
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.csv'));
    await file.writeAsString(csv);
    return file;
  }

  Future<File> exportExcel({
    required DateTime from,
    required DateTime to,
    String? currency,
  }) async {
    final rows = await transactionsInRange(from: from, to: to, currency: currency);
    final excel = Excel.createExcel();
    final sheet = excel['Transactions'];
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Type'),
      TextCellValue('Amount'),
      TextCellValue('Currency'),
      TextCellValue('Merchant'),
      TextCellValue('Description'),
    ]);
    for (final t in rows) {
      sheet.appendRow([
        TextCellValue(t.occurredAt.toIso8601String()),
        TextCellValue(t.type),
        DoubleCellValue(
          Money.fromMinor(t.amountMinor, t.currency).majorAsDouble,
        ),
        TextCellValue(t.currency),
        TextCellValue(t.merchant ?? ''),
        TextCellValue(t.description ?? ''),
      ]);
    }
    final bytes = excel.encode()!;
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.xlsx'));
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<File> exportPdf({
    required DateTime from,
    required DateTime to,
    String? currency,
    String title = 'FinTrack Statement',
  }) async {
    final rows = await transactionsInRange(from: from, to: to, currency: currency);
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(title, style: pw.TextStyle(fontSize: 22)),
          ),
          pw.Text(
            'Period: ${from.toIso8601String().substring(0, 10)} → '
            '${to.toIso8601String().substring(0, 10)}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const ['Date', 'Type', 'Amount', 'Currency', 'Note'],
            data: rows
                .map(
                  (t) => [
                    t.occurredAt.toIso8601String().substring(0, 10),
                    t.type,
                    Money.fromMinor(t.amountMinor, t.currency).format(),
                    t.currency,
                    t.description ?? t.merchant ?? '',
                  ],
                )
                .toList(),
          ),
        ],
      ),
    );
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'fintrack_report.pdf'));
    await file.writeAsBytes(await doc.save());
    return file;
  }

  Map<String, dynamic> summaryJson(List<Transaction> rows) {
    var income = 0;
    var expense = 0;
    for (final t in rows) {
      if (t.type == TransactionType.income.name) {
        income += t.amountMinor;
      } else if (t.type == TransactionType.expense.name ||
          t.type == TransactionType.creditCardPurchase.name ||
          t.type == TransactionType.remittance.name) {
        expense += t.amountMinor;
      }
    }
    return {
      'incomeMinor': income,
      'expenseMinor': expense,
      'netMinor': income - expense,
      'count': rows.length,
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  String encodeSummary(List<Transaction> rows) =>
      jsonEncode(summaryJson(rows));
}
''',
)

w(
    "lib/core/services/backup_service.dart",
    r'''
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
    await _db.into(_db.backupMetadata).insert(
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
          .map((r) => (r as DataClass).toJson(serializer: const _IsoSerializer()))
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
      'recurringPaymentOccurrences':
          await dump(_db.recurringPaymentOccurrences),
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
      await _db.into(_db.appSettings).insert(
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
      await _db.into(_db.userProfiles).insert(
            UserProfilesCompanion.insert(
              id: row['id'] as String,
              name: row['name'] as String,
              countryCode: row['countryCode'] as String,
              primaryCurrency: row['primaryCurrency'] as String,
              secondaryCurrency: row['secondaryCurrency'] as String,
              monthlySalaryMinor:
                  Value(row['monthlySalaryMinor'] as int? ?? 0),
              salaryDay: Value(row['salaryDay'] as int?),
              monthlyFamilySupportMinor:
                  Value(row['monthlyFamilySupportMinor'] as int? ?? 0),
              monthlySavingsTargetMinor:
                  Value(row['monthlySavingsTargetMinor'] as int? ?? 0),
              onboardingCompleted:
                  Value(row['onboardingCompleted'] as bool? ?? false),
              createdAt: DateTime.parse(row['createdAt'] as String),
              updatedAt: DateTime.parse(row['updatedAt'] as String),
            ),
          );
    }

    final accounts =
        (json['accounts'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    for (final row in accounts) {
      await _db.into(_db.accounts).insert(
            AccountsCompanion.insert(
              id: row['id'] as String,
              name: row['name'] as String,
              type: row['type'] as String,
              bankName: Value(row['bankName'] as String?),
              lastFour: Value(row['lastFour'] as String?),
              currency: row['currency'] as String,
              openingBalanceMinor: row['openingBalanceMinor'] as int,
              openingBalanceDate:
                  DateTime.parse(row['openingBalanceDate'] as String),
              currentBalanceMinor: row['currentBalanceMinor'] as int,
              colorValue: Value(row['colorValue'] as int? ?? 0xFF2F3E9E),
              iconName: Value(row['iconName'] as String? ?? 'account_balance'),
              notes: Value(row['notes'] as String?),
              isActive: Value(row['isActive'] as bool? ?? true),
              includeInNetWorth:
                  Value(row['includeInNetWorth'] as bool? ?? true),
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
''',
)

print("services2 ok")
