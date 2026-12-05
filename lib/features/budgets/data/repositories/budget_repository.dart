import 'package:drift/drift.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class BudgetStatus {
  BudgetStatus({
    required this.budget,
    required this.spentMinor,
    required this.remainingMinor,
    required this.utilization,
    required this.crossedThresholds,
  });

  final Budget budget;
  final int spentMinor;
  final int remainingMinor;
  final double utilization;
  final List<int> crossedThresholds;
}

class BudgetRepository {
  BudgetRepository(this._db);
  final AppDatabase _db;

  Stream<List<Budget>> watchActive() {
    return (_db.select(
      _db.budgets,
    )..where((t) => t.isActive.equals(true))).watch();
  }

  Future<String> create({
    required String name,
    required BudgetPeriod period,
    required Money amount,
    DateTime? startDate,
    DateTime? endDate,
    String? categoryId,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final start = startDate ?? FinDateUtils.startOfMonth(now);
    await _db
        .into(_db.budgets)
        .insert(
          BudgetsCompanion.insert(
            id: id,
            name: name,
            period: period.name,
            categoryId: Value(categoryId),
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            startDate: start.toUtc(),
            endDate: Value(endDate?.toUtc()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// Window for spend vs limit — monthly budgets always use the current month.
  (DateTime start, DateTime end) periodWindow(Budget budget, {DateTime? now}) {
    final n = now ?? DateTime.now();
    if (budget.period == BudgetPeriod.monthly.name) {
      return (
        FinDateUtils.startOfMonth(n),
        FinDateUtils.endOfMonth(n),
      );
    }
    final end = budget.endDate ?? FinDateUtils.endOfMonth(n);
    return (budget.startDate, end);
  }

  Future<BudgetStatus> statusFor(Budget budget) async {
    final window = periodWindow(budget);
    final expenseTypes = {
      TransactionType.expense.name,
      TransactionType.creditCardPurchase.name,
      TransactionType.remittance.name,
    };
    final rows =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(budget.currency)))
            .get();
    final filtered = rows
        .where((t) => expenseTypes.contains(t.type))
        .where(
          (t) =>
              !t.occurredAt.isBefore(window.$1) &&
              !t.occurredAt.isAfter(window.$2),
        )
        .where(
          (t) => budget.categoryId == null || t.categoryId == budget.categoryId,
        )
        .toList();
    final spent = filtered.fold<int>(0, (a, b) => a + b.amountMinor);
    final remaining = budget.amountMinor - spent;
    final util = budget.amountMinor == 0 ? 0.0 : spent / budget.amountMinor;
    final crossed = AppConstants.budgetAlertThresholds
        .where((t) => util * 100 >= t)
        .toList();
    return BudgetStatus(
      budget: budget,
      spentMinor: spent,
      remainingMinor: remaining,
      utilization: util,
      crossedThresholds: crossed,
    );
  }

  /// Overall monthly spending limit (no category) for the home dashboard.
  Future<BudgetStatus?> overallMonthlyLimit(String currency) async {
    final budgets = await (_db.select(_db.budgets)
          ..where((t) => t.isActive.equals(true))
          ..where((t) => t.currency.equals(currency))
          ..where((t) => t.period.equals(BudgetPeriod.monthly.name))
          ..where((t) => t.categoryId.isNull()))
        .get();
    if (budgets.isEmpty) return null;
    // Prefer explicitly named monthly limit, else largest.
    budgets.sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
    final named = budgets.where((b) {
      final n = b.name.toLowerCase();
      return n.contains('month') || n.contains('limit') || n.contains('total');
    });
    return statusFor(named.isNotEmpty ? named.first : budgets.first);
  }

  Future<void> deleteBudget(String id) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.budgets)..where((t) => t.id.equals(id))).write(
      BudgetsCompanion(
        isActive: const Value(false),
        updatedAt: Value(now),
      ),
    );
  }

  Future<Money> dailyAllowance({
    required String currency,
    required int flexibleBudgetMinor,
  }) {
    final days = FinDateUtils.daysLeftInMonth(DateTime.now());
    final daily = days == 0 ? flexibleBudgetMinor : flexibleBudgetMinor ~/ days;
    return Future.value(Money.fromMinor(daily, currency));
  }
}
