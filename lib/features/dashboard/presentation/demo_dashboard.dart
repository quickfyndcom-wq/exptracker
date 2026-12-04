import '../../../core/constants/enums.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/money.dart';
import '../data/repositories/dashboard_repository.dart';

/// Fills empty charts/metrics with sample stats so Home looks populated.
/// Real posted data always wins — demo only fills gaps.
class DemoDashboard {
  DemoDashboard._();

  static DashboardSnapshot enrich(DashboardSnapshot s) {
    final now = DateTime.now();
    final currency = s.currency;

    var history = s.cashFlowHistory;
    final historyEmpty = history.every(
      (p) => p.incomeMinor <= 0 && p.expenseMinor <= 0,
    );
    if (historyEmpty) {
      history = [
        for (var i = 5; i >= 0; i--)
          MonthlyCashFlowPoint(
            year: DateTime(now.year, now.month - i, 1).year,
            month: DateTime(now.year, now.month - i, 1).month,
            incomeMinor: 420000 + (5 - i) * 28000 + (i.isEven ? 15000 : 0),
            expenseMinor: 260000 + i * 18000 + (i % 3) * 9000,
          ),
      ];
    }

    var rings = s.categoryRings;
    if (rings.isEmpty) {
      const samples = [
        ('Groceries', 0xFF1DB489, 82000),
        ('Transport', 0xFF5B8DEF, 45000),
        ('Dining', 0xFFFF9F43, 38000),
        ('Shopping', 0xFFFF6B9D, 52000),
        ('Bills', 0xFF8B7CF6, 96000),
        ('Health', 0xFFF07167, 21000),
      ];
      rings = [
        for (final (name, color, spent) in samples)
          CategorySpendRing(
            id: 'demo-$name',
            name: name,
            spentMinor: spent,
            budgetMinor: spent + 20000,
            colorValue: color,
            iconName: 'category',
          ),
      ];
    }

    var chartTx = s.chartTransactions;
    if (chartTx.isEmpty) {
      chartTx = [
        for (var d = 0; d < 14; d++)
          Transaction(
            id: 'demo-tx-$d',
            operationId: 'demo-op-$d',
            type: d.isEven
                ? TransactionType.expense.name
                : TransactionType.income.name,
            status: TransactionStatus.posted.name,
            amountMinor: d.isEven ? 3500 + d * 420 : 12000 + d * 800,
            currency: currency,
            occurredAt: now.subtract(Duration(days: d, hours: d % 5)),
            merchant: d.isEven ? 'Demo Store ${d + 1}' : 'Demo Salary',
            description: 'Sample ${d.isEven ? 'expense' : 'income'}',
            tagsJson: '[]',
            isRecurring: false,
            feeMinor: 0,
            createdAt: now,
            updatedAt: now,
          ),
      ];
    }

    final income = historyEmpty
        ? Money.fromMinor(history.last.incomeMinor, currency)
        : s.monthlyIncome;
    final expense = historyEmpty
        ? Money.fromMinor(history.last.expenseMinor, currency)
        : s.monthlyExpenses;
    final savings = Money.fromMinor(
      income.minorUnits - expense.minorUnits,
      currency,
    );

    final liquidEmpty = s.liquidBalance.minorUnits <= 0;
    final liquid = liquidEmpty
        ? Money.fromMinor(459220, currency)
        : s.liquidBalance;

    return DashboardSnapshot(
      currency: currency,
      liquidBalance: liquid,
      bankBalance:
          liquidEmpty ? Money.fromMinor(338340, currency) : s.bankBalance,
      cashBalance:
          liquidEmpty ? Money.fromMinor(120880, currency) : s.cashBalance,
      monthlyIncome: income,
      monthlyExpenses: expense,
      monthlySavings: savings,
      loanOutstanding: s.loanOutstanding,
      creditCardOutstanding: s.creditCardOutstanding,
      totalLiabilities: s.totalLiabilities,
      totalAssets: liquidEmpty ? liquid : s.totalAssets,
      netWorth: liquidEmpty
          ? Money.fromMinor(
              liquid.minorUnits - s.totalLiabilities.minorUnits,
              currency,
            )
          : s.netWorth,
      remainingSalary: s.remainingSalary.minorUnits > 0
          ? s.remainingSalary
          : Money.fromMinor(185000, currency),
      availableBudget: s.availableBudget.minorUnits > 0
          ? s.availableBudget
          : Money.fromMinor(92000, currency),
      dailyAllowance: s.dailyAllowance.minorUnits > 0
          ? s.dailyAllowance
          : Money.fromMinor(4500, currency),
      upcomingCommitments: s.upcomingCommitments,
      recentTransactions: s.recentTransactions.isNotEmpty
          ? s.recentTransactions
          : chartTx.take(8).toList(),
      chartTransactions: chartTx,
      healthScore: s.healthScore > 0 ? s.healthScore : 72,
      cashFlowHistory: history,
      categoryRings: rings,
      todayTransactions: s.todayTransactions.isNotEmpty
          ? s.todayTransactions
          : chartTx.take(3).toList(),
      todaySpend: s.todaySpend.minorUnits > 0
          ? s.todaySpend
          : Money.fromMinor(15230, currency),
      scheduledCount: s.scheduledCount,
      scheduledTotal: s.scheduledTotal,
    );
  }
}
