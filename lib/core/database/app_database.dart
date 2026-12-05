import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/id_generator.dart';
import 'tables/tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    UserProfiles,
    AppSettings,
    Accounts,
    Categories,
    IncomeSources,
    DebtPayoffPlans,
    Transactions,
    LedgerEntries,
    TransactionAttachments,
    TransactionTemplates,
    SalarySchedules,
    IncomeRecords,
    Loans,
    LoanInstallments,
    LoanPayments,
    CreditCards,
    CreditCardStatements,
    PersonalDebts,
    DebtRepayments,
    RemittanceRecipients,
    Remittances,
    RecurringPaymentRules,
    RecurringPaymentOccurrences,
    Budgets,
    SavingsGoals,
    SavingsContributions,
    PlannerAllocations,
    ExchangeRates,
    NotificationRecords,
    AuditLogs,
    BackupMetadata,
    BalanceAdjustments,
    ExpenseSplits,
    SplitMembers,
    SplitSettlements,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// In-memory database for tests.
  AppDatabase.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _seedDefaultCategories();
      await _seedDefaultSettings();
      await _seedDefaultExchangeRates();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(accounts, accounts.countryCode);
        await m.addColumn(categories, categories.isMandatory);
        await m.addColumn(transactions, transactions.baseAmountMinor);
        await m.addColumn(transactions, transactions.baseCurrency);
        await m.addColumn(transactions, transactions.fxAsOf);
        await m.addColumn(transactions, transactions.isMandatory);
        await m.addColumn(
          transactionAttachments,
          transactionAttachments.ocrRawJson,
        );
        await m.addColumn(
          transactionAttachments,
          transactionAttachments.ocrAmountMinor,
        );
        await m.addColumn(
          transactionAttachments,
          transactionAttachments.ocrDate,
        );
        await m.addColumn(
          transactionAttachments,
          transactionAttachments.ocrMerchant,
        );
        await m.addColumn(
          transactionAttachments,
          transactionAttachments.ocrConfirmed,
        );
        await m.createTable(incomeSources);
        await m.createTable(debtPayoffPlans);
        await _backfillCountryFromProfile();
        await _backfillMandatoryFlags();
        await _ensureUpgradeCategories();
        await _seedDefaultExchangeRates();
      }
      if (from < 3) {
        await m.addColumn(accounts, accounts.nickname);
      }
      if (from < 4) {
        await m.addColumn(
          personalDebts,
          personalDebts.accruedInterestMinor,
        );
        await m.addColumn(
          personalDebts,
          personalDebts.lastInterestAccruedAt,
        );
        await m.addColumn(
          debtRepayments,
          debtRepayments.principalAppliedMinor,
        );
        await m.addColumn(
          debtRepayments,
          debtRepayments.interestAppliedMinor,
        );
      }
      if (from < 5) {
        await m.createTable(expenseSplits);
        await m.createTable(splitMembers);
        await m.createTable(splitSettlements);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _backfillCountryFromProfile() async {
    final profile = await (select(userProfiles)..limit(1)).getSingleOrNull();
    final code = profile?.countryCode ?? 'AE';
    await customStatement(
      "UPDATE accounts SET country_code = ? WHERE country_code IS NULL OR country_code = '' OR country_code = 'AE'",
      [code],
    );
  }

  Future<void> _backfillMandatoryFlags() async {
    const mandatory = {
      'Food and groceries',
      'Rent',
      'Electricity and water',
      'Transportation',
      'Healthcare',
      'Medical expenses',
      'Education',
      'Loan interest',
      'Loan repayments',
      'Family support',
      'Essential family support',
      'Insurance',
      'Fuel',
      'Internet and mobile',
    };
    const nonMandatory = {
      'Restaurants',
      'Entertainment',
      'Shopping',
      'Subscriptions',
      'Travel',
      'Personal expenses',
      'Luxury purchases',
      'Unnecessary personal spending',
    };
    final rows = await select(categories).get();
    final now = DateTime.now().toUtc();
    for (final row in rows) {
      if (row.kind != 'expense') continue;
      bool? flag;
      if (mandatory.contains(row.name)) flag = true;
      if (nonMandatory.contains(row.name)) flag = false;
      if (flag == null) continue;
      await (update(categories)..where((t) => t.id.equals(row.id))).write(
        CategoriesCompanion(
          isMandatory: Value(flag),
          updatedAt: Value(now),
        ),
      );
    }
  }

  Future<void> _ensureUpgradeCategories() async {
    final existing = await select(categories).get();
    final names = existing.map((e) => e.name).toSet();
    final now = DateTime.now().toUtc();
    const extras = <(String, String, String, bool?)>[
      ('Medical expenses', 'expense', 'medical_services', true),
      ('Education', 'expense', 'school', true),
      ('Loan repayments', 'expense', 'account_balance', true),
      ('Essential family support', 'expense', 'family_restroom', true),
      ('Luxury purchases', 'expense', 'diamond', false),
      ('Unnecessary personal spending', 'expense', 'money_off', false),
      ('Investment income', 'income', 'trending_up', null),
    ];
    for (final (name, kind, icon, mandatory) in extras) {
      if (names.contains(name)) continue;
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: IdGenerator.newId(),
          name: name,
          kind: kind,
          iconName: Value(icon),
          isSystem: const Value(true),
          isMandatory: Value(mandatory),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }

  Future<void> _seedDefaultSettings() async {
    final now = DateTime.now().toUtc();
    final defaults = <String, String>{
      'primary_currency': 'AED',
      'secondary_currency': 'INR',
      'timezone': 'Asia/Dubai',
      'privacy_hide_balances': 'false',
      'biometric_enabled': 'false',
      'auto_lock_minutes': '5',
      'notifications_enabled': 'true',
      'hide_amounts_in_notifications': 'true',
      'ai_insights_enabled': 'false',
      'cloud_sync_enabled': 'false',
      'non_mandatory_budget_minor': '0',
    };
    for (final entry in defaults.entries) {
      await into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: entry.key,
          value: entry.value,
          updatedAt: now,
        ),
      );
    }
  }

  Future<void> _seedDefaultExchangeRates() async {
    final now = DateTime.now().toUtc();
    // Approximate static fallback rates vs AED for offline reporting.
    // Users can update rates; remittance flow already snapshots rates.
    const pairs = <(String, String, String)>[
      ('AED', 'INR', '22.70'),
      ('AED', 'USD', '0.2723'),
      ('AED', 'EUR', '0.2500'),
      ('AED', 'GBP', '0.2150'),
      ('AED', 'SAR', '1.0210'),
      ('AED', 'QAR', '0.9910'),
      ('INR', 'AED', '0.0441'),
      ('USD', 'AED', '3.6725'),
      ('EUR', 'AED', '4.0000'),
      ('GBP', 'AED', '4.6500'),
      ('SAR', 'AED', '0.9794'),
      ('QAR', 'AED', '1.0091'),
      ('USD', 'INR', '83.50'),
      ('INR', 'USD', '0.0120'),
    ];
    for (final (base, quote, rate) in pairs) {
      final existing =
          await (select(exchangeRates)
                ..where((t) => t.baseCurrency.equals(base))
                ..where((t) => t.quoteCurrency.equals(quote))
                ..limit(1))
              .getSingleOrNull();
      if (existing != null) continue;
      await into(exchangeRates).insert(
        ExchangeRatesCompanion.insert(
          id: IdGenerator.newId(),
          baseCurrency: base,
          quoteCurrency: quote,
          rate: rate,
          source: const Value('seed'),
          asOf: now,
          createdAt: now,
        ),
      );
    }
  }

  Future<void> _seedDefaultCategories() async {
    final now = DateTime.now().toUtc();
    const expenseCategories = <(String, String, bool)>[
      ('Food and groceries', 'shopping_basket', true),
      ('Restaurants', 'restaurant', false),
      ('Transportation', 'directions_car', true),
      ('Fuel', 'local_gas_station', true),
      ('Rent', 'home', true),
      ('Electricity and water', 'bolt', true),
      ('Internet and mobile', 'wifi', true),
      ('Shopping', 'shopping_bag', false),
      ('Entertainment', 'movie', false),
      ('Healthcare', 'medical_services', true),
      ('Medical expenses', 'medical_services', true),
      ('Education', 'school', true),
      ('Insurance', 'health_and_safety', true),
      ('Loan interest', 'percent', true),
      ('Loan repayments', 'account_balance', true),
      ('Family support', 'family_restroom', true),
      ('Essential family support', 'family_restroom', true),
      ('Travel', 'flight', false),
      ('Subscriptions', 'subscriptions', false),
      ('Personal expenses', 'person', false),
      ('Luxury purchases', 'diamond', false),
      ('Unnecessary personal spending', 'money_off', false),
      ('Fees', 'receipt_long', true),
      ('Other', 'more_horiz', false),
    ];
    const incomeCategories = <(String, String)>[
      ('Monthly salary', 'payments'),
      ('Bonus', 'celebration'),
      ('Overtime', 'schedule'),
      ('Freelance income', 'work'),
      ('Business income', 'store'),
      ('Commission', 'handshake'),
      ('Rental income', 'apartment'),
      ('Investment income', 'trending_up'),
      ('Refunds', 'replay'),
      ('Other income', 'add_circle'),
    ];

    for (final (name, icon, mandatory) in expenseCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: IdGenerator.newId(),
          name: name,
          kind: 'expense',
          iconName: Value(icon),
          isSystem: const Value(true),
          isMandatory: Value(mandatory),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    for (final (name, icon) in incomeCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: IdGenerator.newId(),
          name: name,
          kind: 'income',
          iconName: Value(icon),
          isSystem: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'fintrack.db'));
    return NativeDatabase.createInBackground(file);
  });
}
