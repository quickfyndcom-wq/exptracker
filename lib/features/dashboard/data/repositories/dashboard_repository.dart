import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';

class MonthlyCashFlowPoint {
  const MonthlyCashFlowPoint({
    required this.year,
    required this.month,
    required this.incomeMinor,
    required this.expenseMinor,
  });

  final int year;
  final int month;
  final int incomeMinor;
  final int expenseMinor;

  DateTime get date => DateTime(year, month, 1);
}

class CategorySpendRing {
  const CategorySpendRing({
    required this.id,
    required this.name,
    required this.spentMinor,
    required this.budgetMinor,
    required this.colorValue,
    required this.iconName,
  });

  final String id;
  final String name;
  final int spentMinor;
  final int budgetMinor;
  final int colorValue;
  final String iconName;

  double get progress {
    if (budgetMinor <= 0) return 0;
    return (spentMinor / budgetMinor).clamp(0.0, 1.0);
  }
}

class DashboardSnapshot {
  DashboardSnapshot({
    required this.currency,
    required this.liquidBalance,
    required this.bankBalance,
    required this.cashBalance,
    required this.monthlyIncome,
    required this.monthlyExpenses,
    required this.monthlySavings,
    required this.loanOutstanding,
    required this.creditCardOutstanding,
    required this.totalLiabilities,
    required this.totalAssets,
    required this.netWorth,
    required this.remainingSalary,
    required this.availableBudget,
    required this.dailyAllowance,
    required this.upcomingCommitments,
    required this.recentTransactions,
    required this.chartTransactions,
    required this.healthScore,
    required this.cashFlowHistory,
    required this.categoryRings,
    required this.todayTransactions,
    required this.todaySpend,
    required this.scheduledCount,
    required this.scheduledTotal,
    this.monthlyLimitMinor,
    this.monthlyLimitSpentMinor,
    this.monthlyLimitRemainingMinor,
  });

  final String currency;
  final Money liquidBalance;
  final Money bankBalance;
  final Money cashBalance;
  final Money monthlyIncome;
  final Money monthlyExpenses;
  final Money monthlySavings;
  final Money loanOutstanding;
  final Money creditCardOutstanding;
  final Money totalLiabilities;
  final Money totalAssets;
  final Money netWorth;
  final Money remainingSalary;
  final Money availableBudget;
  final Money dailyAllowance;
  final Money upcomingCommitments;
  final List<Transaction> recentTransactions;
  final List<Transaction> chartTransactions;
  final double healthScore;
  final List<MonthlyCashFlowPoint> cashFlowHistory;
  final List<CategorySpendRing> categoryRings;
  final List<Transaction> todayTransactions;
  final Money todaySpend;
  final int scheduledCount;
  final Money scheduledTotal;
  /// Overall monthly spending limit (null = not set).
  final int? monthlyLimitMinor;
  final int? monthlyLimitSpentMinor;
  final int? monthlyLimitRemainingMinor;

  bool get hasMonthlyLimit =>
      monthlyLimitMinor != null && monthlyLimitMinor! > 0;

  double get monthlyLimitUtilization {
    final lim = monthlyLimitMinor ?? 0;
    if (lim <= 0) return 0;
    return ((monthlyLimitSpentMinor ?? 0) / lim).clamp(0.0, 1.5);
  }
}

class DashboardRepository {
  DashboardRepository(this._db);
  final AppDatabase _db;

  Future<DashboardSnapshot> load({
    required String currency,
    DateTime? from,
    DateTime? to,
  }) async {
    final now = DateTime.now();
    final start = from ?? FinDateUtils.startOfMonth(now);
    final end = to ?? now;
    final accounts =
        await (_db.select(_db.accounts)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.isActive.equals(true)))
            .get();

    var bank = 0;
    var cash = 0;
    var assets = 0;
    var liabilities = 0;
    for (final a in accounts.where((a) => a.currency == currency)) {
      // Spendee-style: wallets excluded from overview stay out of combined totals.
      if (!a.includeInNetWorth &&
          a.type != AccountType.creditCard.name &&
          !(a.type == AccountType.other.name && a.name.contains('(liability)'))) {
        continue;
      }
      if (a.type == AccountType.creditCard.name) {
        liabilities += a.currentBalanceMinor;
      } else if (a.type == AccountType.other.name &&
          a.name.contains('(liability)')) {
        liabilities += a.currentBalanceMinor;
      } else if (a.type == AccountType.cash.name) {
        cash += a.currentBalanceMinor;
        assets += a.currentBalanceMinor;
      } else if (a.type == AccountType.fixedDeposit.name) {
        bank += a.currentBalanceMinor;
        assets += a.currentBalanceMinor;
      } else if (_isLiquidLike(a.type)) {
        bank += a.currentBalanceMinor;
        assets += a.currentBalanceMinor;
      } else {
        assets += a.currentBalanceMinor;
      }
    }

    final loans =
        await (_db.select(_db.loans)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.currency.equals(currency)))
            .get();
    final loanOutstanding = loans.fold<int>(
      0,
      (s, l) => s + l.outstandingPrincipalMinor,
    );

    final cards =
        await (_db.select(_db.creditCards)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.currency.equals(currency)))
            .get();
    final ccOutstanding = cards.fold<int>(0, (s, c) => s + c.outstandingMinor);

    final income = await _sumType(
      [TransactionType.income.name],
      start,
      end,
      currency,
    );
    final expenses = await _sumType(
      [
        TransactionType.expense.name,
        TransactionType.creditCardPurchase.name,
        TransactionType.remittance.name,
      ],
      start,
      end,
      currency,
    );

    final profile = await (_db.select(
      _db.userProfiles,
    )..limit(1)).getSingleOrNull();
    final salary = profile?.monthlySalaryMinor ?? 0;
    final remainingSalary = (salary - expenses).clamp(0, 1 << 62);
    final liquid = bank + cash;
    final commitments = await _upcomingCommitments(currency);
    final daysLeft = FinDateUtils.daysLeftInMonth(now);
    final flexible = (remainingSalary - commitments).clamp(0, 1 << 62);
    final daily = daysLeft == 0 ? flexible : flexible ~/ daysLeft;

    final chartFrom = now.subtract(const Duration(days: 400));
    final chartTx =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency))
              ..where((t) => t.occurredAt.isBiggerOrEqualValue(chartFrom))
              ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
            .get();
    final recent = chartTx.take(24).toList();

    final todayStart = DateTime(now.year, now.month, now.day);
    final todayTx = chartTx
        .where(
          (t) =>
              !t.occurredAt.toLocal().isBefore(todayStart) &&
              (t.type == TransactionType.expense.name ||
                  t.type == TransactionType.creditCardPurchase.name ||
                  t.type == TransactionType.remittance.name ||
                  t.type == TransactionType.income.name),
        )
        .toList();
    final todaySpendMinor = todayTx
        .where(
          (t) =>
              t.type == TransactionType.expense.name ||
              t.type == TransactionType.creditCardPurchase.name ||
              t.type == TransactionType.remittance.name,
        )
        .fold<int>(0, (a, b) => a + b.amountMinor);

    final history = await _cashFlowHistory(currency, months: 12);
    final rings = await _categoryRings(currency, start, end);
    final scheduled = await _scheduledSummary(currency);

    // Overall monthly spending limit (Budgets with no category).
    final monthBudgets =
        await (_db.select(_db.budgets)
              ..where((t) => t.isActive.equals(true))
              ..where((t) => t.currency.equals(currency))
              ..where((t) => t.period.equals(BudgetPeriod.monthly.name))
              ..where((t) => t.categoryId.isNull()))
            .get();
    int? limitMinor;
    int? limitSpent;
    int? limitRemaining;
    if (monthBudgets.isNotEmpty) {
      monthBudgets.sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
      final pick = monthBudgets.first;
      limitMinor = pick.amountMinor;
      limitSpent = expenses;
      limitRemaining = pick.amountMinor - expenses;
    }

    final savings = income - expenses;
    final health = _healthScore(
      savingsRate: income == 0 ? 0 : savings / income,
      liquid: liquid,
      liabilities: liabilities + loanOutstanding,
      overdue: commitments,
    );

    return DashboardSnapshot(
      currency: currency,
      liquidBalance: Money.fromMinor(liquid, currency),
      bankBalance: Money.fromMinor(bank, currency),
      cashBalance: Money.fromMinor(cash, currency),
      monthlyIncome: Money.fromMinor(income, currency),
      monthlyExpenses: Money.fromMinor(expenses, currency),
      monthlySavings: Money.fromMinor(savings, currency),
      loanOutstanding: Money.fromMinor(loanOutstanding, currency),
      creditCardOutstanding: Money.fromMinor(ccOutstanding, currency),
      totalLiabilities: Money.fromMinor(
        liabilities + loanOutstanding,
        currency,
      ),
      totalAssets: Money.fromMinor(assets, currency),
      netWorth: Money.fromMinor(
        assets - liabilities - loanOutstanding,
        currency,
      ),
      remainingSalary: Money.fromMinor(remainingSalary, currency),
      availableBudget: Money.fromMinor(flexible, currency),
      dailyAllowance: Money.fromMinor(daily, currency),
      upcomingCommitments: Money.fromMinor(commitments, currency),
      recentTransactions: recent,
      chartTransactions: chartTx,
      healthScore: health,
      cashFlowHistory: history,
      categoryRings: rings,
      todayTransactions: todayTx.take(8).toList(),
      todaySpend: Money.fromMinor(todaySpendMinor, currency),
      scheduledCount: scheduled.$1,
      scheduledTotal: Money.fromMinor(scheduled.$2, currency),
      monthlyLimitMinor: limitMinor,
      monthlyLimitSpentMinor: limitSpent,
      monthlyLimitRemainingMinor: limitRemaining,
    );
  }

  Future<List<MonthlyCashFlowPoint>> _cashFlowHistory(
    String currency, {
    int months = 6,
  }) async {
    final now = DateTime.now();
    final points = <MonthlyCashFlowPoint>[];
    for (var i = months - 1; i >= 0; i--) {
      final monthDate = DateTime(now.year, now.month - i, 1);
      final from = FinDateUtils.startOfMonth(monthDate);
      final to = i == 0 ? now : FinDateUtils.endOfMonth(monthDate);
      final income = await _sumType(
        [TransactionType.income.name],
        from,
        to,
        currency,
      );
      final expense = await _sumType(
        [
          TransactionType.expense.name,
          TransactionType.creditCardPurchase.name,
          TransactionType.remittance.name,
        ],
        from,
        to,
        currency,
      );
      points.add(
        MonthlyCashFlowPoint(
          year: monthDate.year,
          month: monthDate.month,
          incomeMinor: income,
          expenseMinor: expense,
        ),
      );
    }
    return points;
  }

  Future<List<CategorySpendRing>> _categoryRings(
    String currency,
    DateTime from,
    DateTime to,
  ) async {
    final categories =
        await (_db.select(_db.categories)
              ..where((t) => t.kind.equals('expense'))
              ..where((t) => t.archivedAt.isNull()))
            .get();
    final txs =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency)))
            .get();
    final expenseTypes = {
      TransactionType.expense.name,
      TransactionType.creditCardPurchase.name,
    };
    final spent = <String, int>{};
    for (final t in txs) {
      if (!expenseTypes.contains(t.type)) continue;
      if (t.occurredAt.isBefore(from) || t.occurredAt.isAfter(to)) continue;
      final id = t.categoryId;
      if (id == null) continue;
      spent[id] = (spent[id] ?? 0) + t.amountMinor;
    }

    final budgets =
        await (_db.select(_db.budgets)
              ..where((t) => t.isActive.equals(true))
              ..where((t) => t.currency.equals(currency)))
            .get();
    final budgetByCat = <String, int>{};
    for (final b in budgets) {
      if (b.categoryId == null) continue;
      budgetByCat[b.categoryId!] =
          (budgetByCat[b.categoryId!] ?? 0) + b.amountMinor;
    }

    final rings = <CategorySpendRing>[];
    for (final c in categories) {
      final amount = spent[c.id] ?? 0;
      if (amount <= 0 && !budgetByCat.containsKey(c.id)) continue;
      rings.add(
        CategorySpendRing(
          id: c.id,
          name: c.name,
          spentMinor: amount,
          budgetMinor: budgetByCat[c.id] ?? 0,
          colorValue: c.colorValue,
          iconName: c.iconName,
        ),
      );
    }
    rings.sort((a, b) => b.spentMinor.compareTo(a.spentMinor));
    return rings.take(8).toList();
  }

  Future<(int, int)> _scheduledSummary(String currency) async {
    final activeStatuses = {
      PaymentOccurrenceStatus.upcoming.name,
      PaymentOccurrenceStatus.dueToday.name,
      PaymentOccurrenceStatus.overdue.name,
    };
    final rows = await (_db.select(
      _db.recurringPaymentOccurrences,
    )..where((t) => t.currency.equals(currency))).get();
    final filtered =
        rows.where((t) => activeStatuses.contains(t.status)).toList();
    final total = filtered.fold<int>(
      0,
      (a, b) => a + (b.expectedAmountMinor - b.paidAmountMinor),
    );
    return (filtered.length, total);
  }

  bool _isLiquidLike(String type) =>
      type == AccountType.savings.name ||
      type == AccountType.current.name ||
      type == AccountType.salary.name ||
      type == AccountType.digitalWallet.name;

  Future<int> _sumType(
    List<String> types,
    DateTime from,
    DateTime to,
    String currency,
  ) async {
    final rows =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency)))
            .get();
    return rows
        .where((t) => types.contains(t.type))
        .where((t) => !t.occurredAt.isBefore(from) && !t.occurredAt.isAfter(to))
        .fold<int>(0, (a, b) => a + b.amountMinor);
  }

  Future<int> _upcomingCommitments(String currency) async {
    final activeStatuses = {
      PaymentOccurrenceStatus.upcoming.name,
      PaymentOccurrenceStatus.dueToday.name,
      PaymentOccurrenceStatus.overdue.name,
    };
    final rows = await (_db.select(
      _db.recurringPaymentOccurrences,
    )..where((t) => t.currency.equals(currency))).get();
    final filtered = rows
        .where((t) => activeStatuses.contains(t.status))
        .toList();
    return filtered.fold<int>(
      0,
      (a, b) => a + (b.expectedAmountMinor - b.paidAmountMinor),
    );
  }

  double _healthScore({
    required double savingsRate,
    required int liquid,
    required int liabilities,
    required int overdue,
  }) {
    var score = 50.0;
    final rate = savingsRate.isFinite ? savingsRate : 0.0;
    score += (rate * 40).clamp(-20.0, 40.0);
    if (liabilities <= 0) {
      score += 10;
    } else {
      final ratio = liquid / (liabilities + 1);
      final safeRatio = ratio.isFinite ? ratio : 0.0;
      score += (safeRatio * 10).clamp(-15.0, 15.0);
    }
    if (overdue > 0) score -= 15;
    if (!score.isFinite) return 50;
    return score.clamp(0.0, 100.0);
  }
}
