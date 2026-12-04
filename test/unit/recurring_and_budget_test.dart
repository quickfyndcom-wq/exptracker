import 'package:drift/drift.dart';
import 'package:fintrack/core/constants/enums.dart';
import 'package:fintrack/core/database/app_database.dart';
import 'package:fintrack/core/services/ledger_service.dart';
import 'package:fintrack/core/services/recurring_service.dart';
import 'package:fintrack/core/utils/date_utils.dart';
import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/features/accounts/data/repositories/account_repository.dart';
import 'package:fintrack/features/bills/data/repositories/bills_repository.dart';
import 'package:fintrack/features/budgets/data/repositories/budget_repository.dart';
import 'package:fintrack/features/dashboard/data/repositories/dashboard_repository.dart';
import 'package:fintrack/features/remittances/data/repositories/remittance_repository.dart';
import 'package:fintrack/features/savings/data/repositories/savings_repository.dart';
import 'package:fintrack/features/transactions/data/repositories/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LedgerService ledger;
  late AccountRepository accounts;
  late TransactionRepository txs;

  setUp(() {
    db = AppDatabase.memory();
    ledger = LedgerService(db);
    accounts = AccountRepository(db, ledger);
    txs = TransactionRepository(db, ledger);
  });

  tearDown(() async => db.close());

  test('recurring generation is idempotent via occurrence keys', () async {
    final recurring = RecurringService(db, ledger);
    final bills = BillsRepository(db, recurring);
    await bills.createRule(
      name: 'Rent',
      amount: Money.fromMajorString('3000', 'AED'),
      frequency: RecurringFrequency.monthly,
      startDate: DateTime(2024, 1, 31),
      dayOfMonth: 31,
    );
    final horizon = DateTime.now().toUtc().add(const Duration(days: 90));
    await recurring.generateOccurrences(horizon: horizon);
    final again = await recurring.generateOccurrences(horizon: horizon);
    expect(again, 0);
    final occ = await db.select(db.recurringPaymentOccurrences).get();
    expect(occ, isNotEmpty);
    final feb2024 = occ.where(
      (o) => o.dueDate.year == 2024 && o.dueDate.month == 2,
    );
    expect(feb2024, isNotEmpty);
    expect(feb2024.first.dueDate.day, 29); // leap year clamp from day 31
  });

  test(
    'family remittance records FX snapshot and expenses send amount',
    () async {
      final remit = RemittanceRepository(db, ledger);
      final accountId = await accounts.createAccount(
        name: 'Bank',
        type: AccountType.salary,
        currency: 'AED',
        openingBalance: Money.fromMajorString('5000', 'AED'),
        openingBalanceDate: DateTime.now(),
      );
      final recipient = await remit.addRecipient(
        name: 'Family',
        destinationCountry: 'IN',
        sendingCurrency: 'AED',
        receivingCurrency: 'INR',
      );
      await remit.recordTransfer(
        recipientId: recipient,
        sendAmount: Money.fromMajorString('1000', 'AED'),
        receiveAmount: Money.fromMajorString('22500', 'INR'),
        exchangeRate: '22.5',
        sendingAccountId: accountId,
        fee: Money.fromMajorString('10', 'AED'),
      );
      expect((await accounts.getById(accountId))!.currentBalanceMinor, 399000);
      final rates = await (db.select(db.exchangeRates)
            ..where((t) => t.baseCurrency.equals('AED'))
            ..where((t) => t.quoteCurrency.equals('INR')))
          .get();
      expect(rates.isNotEmpty, isTrue);
      expect(rates.any((r) => r.rate == '22.5'), isTrue);
    },
  );

  test('budget utilization and savings contribution transfer', () async {
    final from = await accounts.createAccount(
      name: 'Checking',
      type: AccountType.current,
      currency: 'AED',
      openingBalance: Money.fromMajorString('2000', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    final savingsAcc = await accounts.createAccount(
      name: 'Emergency',
      type: AccountType.savings,
      currency: 'AED',
      openingBalance: Money.zero('AED'),
      openingBalanceDate: DateTime.now(),
    );
    final cats = await txs.expenseCategories();
    await txs.addExpense(
      amount: Money.fromMajorString('400', 'AED'),
      accountId: from,
      categoryId: cats.first.id,
    );
    final budgets = BudgetRepository(db);
    final budgetId = await budgets.create(
      name: 'Monthly',
      period: BudgetPeriod.monthly,
      amount: Money.fromMajorString('1000', 'AED'),
    );
    final budget = (await (db.select(
      db.budgets,
    )..where((t) => t.id.equals(budgetId))).getSingle());
    final status = await budgets.statusFor(budget);
    expect(status.utilization, closeTo(0.4, 0.001));
    expect(status.crossedThresholds, isEmpty);

    final savings = SavingsRepository(db, ledger);
    final goalId = await savings.createGoal(
      name: 'Emergency fund',
      target: Money.fromMajorString('5000', 'AED'),
      linkedAccountId: savingsAcc,
    );
    await savings.contribute(
      goalId: goalId,
      amount: Money.fromMajorString('200', 'AED'),
      fromAccountId: from,
    );
    final goal = await (db.select(
      db.savingsGoals,
    )..where((t) => t.id.equals(goalId))).getSingle();
    expect(goal.currentAmountMinor, 20000);
    // Asset moved, not expensed twice
    expect((await accounts.getById(savingsAcc))!.currentBalanceMinor, 20000);
  });

  test('net worth calculation separates liabilities', () async {
    await accounts.createAccount(
      name: 'Bank',
      type: AccountType.salary,
      currency: 'AED',
      openingBalance: Money.fromMajorString('1000', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    await accounts.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currency: 'AED',
      openingBalance: Money.fromMajorString('200', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    final dash = await DashboardRepository(db).load(currency: 'AED');
    expect(dash.liquidBalance.minorUnits, 120000);
    expect(dash.netWorth.minorUnits, 120000);
  });

  test('month-end occurrence key uniqueness', () {
    final a = FinDateUtils.occurrenceKey('rule', DateTime(2024, 2, 29));
    final b = FinDateUtils.occurrenceKey('rule', DateTime(2024, 2, 29));
    final c = FinDateUtils.occurrenceKey('rule', DateTime(2025, 2, 28));
    expect(a, b);
    expect(a, isNot(c));
  });
}
