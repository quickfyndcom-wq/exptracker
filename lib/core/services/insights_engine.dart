import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/date_utils.dart';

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
          message: 'Your expenses increased compared with last month.',
          severity: InsightSeverity.warning,
        ),
      );
    }

    final budgets = await (_db.select(
      _db.budgets,
    )..where((t) => t.isActive.equals(true))).get();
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

    final overdue =
        await (_db.select(_db.recurringPaymentOccurrences)..where(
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

    final dueSoon =
        await (_db.select(_db.recurringPaymentOccurrences)..where(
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

    final goals = await (_db.select(
      _db.savingsGoals,
    )..where((t) => t.status.equals('active'))).get();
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
      final savingsRate = ((income - thisMonthExpenses) * 100) ~/ income;
      if (savingsRate >= 20) {
        insights.add(
          FinancialInsight(
            title: 'Healthy savings',
            message: 'Your monthly savings rate is about $savingsRate%.',
            severity: InsightSeverity.positive,
          ),
        );
      } else if (savingsRate < 5) {
        insights.add(
          FinancialInsight(
            title: 'Low savings rate',
            message:
                'Your savings rate is about $savingsRate%. Review non-mandatory spending.',
            severity: InsightSeverity.warning,
          ),
        );
      }
    }

    final monthRows =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency)))
            .get();
    final monthExpenses = monthRows.where(
      (t) =>
          (t.type == TransactionType.expense.name ||
              t.type == TransactionType.creditCardPurchase.name) &&
          !t.occurredAt.isBefore(monthStart) &&
          !t.occurredAt.isAfter(now),
    );
    final mandatory = monthExpenses
        .where((t) => t.isMandatory == true)
        .fold<int>(0, (a, b) => a + b.amountMinor);
    final discretionary = monthExpenses
        .where((t) => t.isMandatory != true)
        .fold<int>(0, (a, b) => a + b.amountMinor);
    final spent = mandatory + discretionary;
    if (spent > 0 && discretionary * 100 ~/ spent >= 30) {
      insights.add(
        FinancialInsight(
          title: 'Discretionary spending',
          message:
              'Non-mandatory expenses are about ${discretionary * 100 ~/ spent}% of this month’s spending.',
          severity: InsightSeverity.info,
        ),
      );
    }

    final loans =
        await (_db.select(_db.loans)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.currency.equals(currency)))
            .get();
    if (loans.isNotEmpty && income > 0) {
      final debt = loans.fold<int>(0, (s, l) => s + l.outstandingPrincipalMinor);
      final dti = debt * 100 ~/ income;
      if (dti > 0) {
        insights.add(
          FinancialInsight(
            title: 'Debt vs income',
            message:
                'Outstanding loan principal is about ${dti}% of this month’s income. Open Debt → planner to compare avalanche vs snowball.',
            severity: dti > 300 ? InsightSeverity.warning : InsightSeverity.info,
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
    final expenseTypes = {
      TransactionType.expense.name,
      TransactionType.creditCardPurchase.name,
      TransactionType.remittance.name,
    };
    final rows =
        await (_db.select(_db.transactions)
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency)))
            .get();
    return rows
        .where((t) => expenseTypes.contains(t.type))
        .where((t) => !t.occurredAt.isBefore(from) && !t.occurredAt.isAfter(to))
        .where((t) => categoryId == null || t.categoryId == categoryId)
        .fold<int>(0, (a, b) => a + b.amountMinor);
  }

  Future<int> _sumIncome(DateTime from, DateTime to, String currency) async {
    final rows =
        await (_db.select(_db.transactions)
              ..where((t) => t.type.equals(TransactionType.income.name))
              ..where((t) => t.status.equals(TransactionStatus.posted.name))
              ..where((t) => t.currency.equals(currency)))
            .get();
    return rows
        .where((t) => !t.occurredAt.isBefore(from) && !t.occurredAt.isAfter(to))
        .fold<int>(0, (a, b) => a + b.amountMinor);
  }
}
