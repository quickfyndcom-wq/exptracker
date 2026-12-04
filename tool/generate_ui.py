#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w(
    "lib/features/dashboard/data/repositories/dashboard_repository.dart",
    r'''
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';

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
    required this.healthScore,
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
  final double healthScore;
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
    final accounts = await (_db.select(_db.accounts)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.isActive.equals(true)))
        .get();

    var bank = 0;
    var cash = 0;
    var assets = 0;
    var liabilities = 0;
    for (final a in accounts.where((a) => a.currency == currency)) {
      if (a.type == AccountType.creditCard.name) {
        liabilities += a.currentBalanceMinor;
      } else if (a.type == AccountType.other.name &&
          a.name.contains('(liability)')) {
        liabilities += a.currentBalanceMinor;
      } else if (a.type == AccountType.cash.name) {
        cash += a.currentBalanceMinor;
        assets += a.currentBalanceMinor;
      } else if (a.isLiquidLike) {
        bank += a.currentBalanceMinor;
        assets += a.currentBalanceMinor;
      } else {
        assets += a.currentBalanceMinor;
      }
    }

    final loans = await (_db.select(_db.loans)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.currency.equals(currency)))
        .get();
    final loanOutstanding =
        loans.fold<int>(0, (s, l) => s + l.outstandingPrincipalMinor);

    final cards = await (_db.select(_db.creditCards)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.currency.equals(currency)))
        .get();
    final ccOutstanding =
        cards.fold<int>(0, (s, c) => s + c.outstandingMinor);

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

    final profile = await (_db.select(_db.userProfiles)..limit(1)).getSingleOrNull();
    final salary = profile?.monthlySalaryMinor ?? 0;
    final remainingSalary = (salary - expenses).clamp(0, 1 << 62);
    final liquid = bank + cash;
    final commitments = await _upcomingCommitments(currency);
    final daysLeft = FinDateUtils.daysLeftInMonth(now);
    final flexible = (remainingSalary - commitments).clamp(0, 1 << 62);
    final daily = daysLeft == 0 ? flexible : flexible ~/ daysLeft;

    final recent = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.posted.name))
          ..where((t) => t.currency.equals(currency))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
          ..limit(8))
        .get();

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
      totalLiabilities:
          Money.fromMinor(liabilities + loanOutstanding, currency),
      totalAssets: Money.fromMinor(assets, currency),
      netWorth: Money.fromMinor(assets - liabilities - loanOutstanding, currency),
      remainingSalary: Money.fromMinor(remainingSalary, currency),
      availableBudget: Money.fromMinor(flexible, currency),
      dailyAllowance: Money.fromMinor(daily, currency),
      upcomingCommitments: Money.fromMinor(commitments, currency),
      recentTransactions: recent,
      healthScore: health,
    );
  }

  Future<int> _sumType(
    List<String> types,
    DateTime from,
    DateTime to,
    String currency,
  ) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.status.equals(TransactionStatus.posted.name))
          ..where((t) => t.currency.equals(currency))
          ..where((t) => t.occurredAt.isBetweenValues(from, to)))
        .get();
    return rows
        .where((t) => types.contains(t.type))
        .fold<int>(0, (a, b) => a + b.amountMinor);
  }

  Future<int> _upcomingCommitments(String currency) async {
    final rows = await (_db.select(_db.recurringPaymentOccurrences)
          ..where(
            (t) =>
                t.status.equals(PaymentOccurrenceStatus.upcoming.name) |
                t.status.equals(PaymentOccurrenceStatus.dueToday.name) |
                t.status.equals(PaymentOccurrenceStatus.overdue.name),
          )
          ..where((t) => t.currency.equals(currency)))
        .get();
    return rows.fold<int>(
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
    score += (savingsRate * 40).clamp(-20, 40);
    if (liabilities == 0) {
      score += 10;
    } else {
      final ratio = liquid / (liabilities + 1);
      score += (ratio * 10).clamp(-15, 15);
    }
    if (overdue > 0) score -= 15;
    return score.clamp(0, 100);
  }
}

extension on Account {
  bool get isLiquidLike =>
      type == AccountType.savings.name ||
      type == AccountType.current.name ||
      type == AccountType.salary.name ||
      type == AccountType.digitalWallet.name;
}
''',
)

# Need OrderingTerm import - add drift import in file later if needed

w(
    "lib/features/dashboard/data/repositories/dashboard_repository.dart",
    open("/Users/rohithsagarm/Desktop/expense tracker/lib/features/dashboard/data/repositories/dashboard_repository.dart").read().replace(
        "import '../../../../core/constants/enums.dart';",
        "import 'package:drift/drift.dart';\n\nimport '../../../../core/constants/enums.dart';",
    )
    if False
    else None,
)

print("skip rewrite")
