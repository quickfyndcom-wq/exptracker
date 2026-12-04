import 'package:decimal/decimal.dart';

import '../constants/enums.dart';
import '../utils/money.dart';

class DebtItemInput {
  const DebtItemInput({
    required this.id,
    required this.name,
    required this.outstanding,
    required this.annualRatePercent,
    required this.minimumPayment,
    required this.category,
  });

  final String id;
  final String name;
  final Money outstanding;
  final Decimal annualRatePercent;
  final Money minimumPayment;
  final DebtUnifiedCategory category;
}

class DebtPayoffPlanResult {
  const DebtPayoffPlanResult({
    required this.strategy,
    required this.monthlyBudget,
    required this.monthsToDebtFree,
    required this.totalInterest,
    required this.totalPaid,
    required this.expectedCloseDate,
    required this.order,
    required this.schedule,
    required this.exceedsCashFlow,
    required this.warning,
  });

  final DebtPayoffStrategy strategy;
  final Money monthlyBudget;
  final int monthsToDebtFree;
  final Money totalInterest;
  final Money totalPaid;
  final DateTime expectedCloseDate;
  final List<String> order;
  final List<DebtPayoffMonth> schedule;
  final bool exceedsCashFlow;
  final String? warning;
}

class DebtPayoffMonth {
  const DebtPayoffMonth({
    required this.monthIndex,
    required this.date,
    required this.payments,
    required this.remainingTotal,
  });

  final int monthIndex;
  final DateTime date;
  final Map<String, Money> payments;
  final Money remainingTotal;
}

class SingleDebtTargetPlan {
  const SingleDebtTargetPlan({
    required this.requiredMonthlyPayment,
    required this.totalInterest,
    required this.totalRepayment,
    required this.expectedCloseDate,
    required this.extraAboveCurrentEmi,
  });

  final Money requiredMonthlyPayment;
  final Money totalInterest;
  final Money totalRepayment;
  final DateTime expectedCloseDate;
  final Money extraAboveCurrentEmi;
}

/// Avalanche / snowball planners and single-debt target calculators.
class DebtPayoffCalculator {
  DebtPayoffCalculator._();

  static SingleDebtTargetPlan planSingleDebt({
    required Money outstanding,
    required Decimal annualRatePercent,
    required int targetMonths,
    Money? currentEmi,
    DateTime? startDate,
  }) {
    if (targetMonths <= 0) {
      throw ArgumentError('Target months must be positive');
    }
    final start = startDate ?? DateTime.now();
    final payment = FinancialMath.calculateEmi(
      principal: outstanding,
      annualRatePercent: annualRatePercent,
      tenureMonths: targetMonths,
    );
    final schedule = annualRatePercent <= Decimal.zero
        ? FinancialMath.zeroInterestSchedule(
            principal: outstanding,
            tenureMonths: targetMonths,
            startDate: start,
          )
        : FinancialMath.reducingSchedule(
            principal: outstanding,
            annualRatePercent: annualRatePercent,
            tenureMonths: targetMonths,
            startDate: start,
          );
    final totalPaid = schedule.fold<Money>(
      Money.zero(outstanding.currency),
      (s, r) => s + r.payment,
    );
    final interest = totalPaid - outstanding;
    final emi = currentEmi ?? Money.zero(outstanding.currency);
    final extra = payment.minorUnits > emi.minorUnits
        ? payment - emi
        : Money.zero(outstanding.currency);
    return SingleDebtTargetPlan(
      requiredMonthlyPayment: payment,
      totalInterest: interest,
      totalRepayment: totalPaid,
      expectedCloseDate: schedule.isEmpty ? start : schedule.last.dueDate,
      extraAboveCurrentEmi: extra,
    );
  }

  static int _accrueInterestMinor({
    required int balanceMinor,
    required Decimal annualRatePercent,
    required String currency,
  }) {
    if (balanceMinor <= 0 || annualRatePercent <= Decimal.zero) return 0;
    final monthlyRate = (annualRatePercent / Decimal.fromInt(1200)).toDecimal(
      scaleOnInfinitePrecision: 16,
    );
    final major = Money.fromMinor(balanceMinor, currency).majorDecimal;
    final interestMajor = major * monthlyRate;
    return Money.fromMajorString(
      interestMajor.toStringAsFixed(CurrencyDecimals.forCode(currency)),
      currency,
    ).minorUnits;
  }

  static DebtPayoffPlanResult compareStrategy({
    required List<DebtItemInput> debts,
    required Money monthlyBudget,
    required DebtPayoffStrategy strategy,
    Money? availableCashFlow,
    DateTime? startDate,
  }) {
    if (debts.isEmpty) {
      throw ArgumentError('No debts to plan');
    }
    final currency = monthlyBudget.currency;
    final ordered = [...debts]
      ..sort((a, b) {
        if (strategy == DebtPayoffStrategy.avalanche) {
          final cmp = b.annualRatePercent.compareTo(a.annualRatePercent);
          if (cmp != 0) return cmp;
          return a.outstanding.minorUnits.compareTo(b.outstanding.minorUnits);
        }
        final cmp =
            a.outstanding.minorUnits.compareTo(b.outstanding.minorUnits);
        if (cmp != 0) return cmp;
        return b.annualRatePercent.compareTo(a.annualRatePercent);
      });

    final balances = {
      for (final d in ordered) d.id: d.outstanding.minorUnits,
    };
    final rates = {for (final d in ordered) d.id: d.annualRatePercent};
    final mins = {for (final d in ordered) d.id: d.minimumPayment.minorUnits};

    final minTotal = mins.values.fold<int>(0, (a, b) => a + b);
    final exceeds = monthlyBudget.minorUnits < minTotal ||
        (availableCashFlow != null &&
            monthlyBudget.minorUnits > availableCashFlow.minorUnits);
    String? warning;
    if (monthlyBudget.minorUnits < minTotal) {
      warning =
          'Monthly budget is below combined minimum payments. '
          'Increase repayment capacity or extend the timeline.';
    } else if (availableCashFlow != null &&
        monthlyBudget.minorUnits > availableCashFlow.minorUnits) {
      warning =
          'Recommended repayment exceeds available cash flow after '
          'mandatory expenses. Reduce the monthly amount or free up income.';
    }

    final schedule = <DebtPayoffMonth>[];
    var month = 0;
    var totalInterest = 0;
    var totalPaid = 0;
    final start = startDate ?? DateTime.now();
    const maxMonths = 600;

    while (balances.values.any((v) => v > 0) && month < maxMonths) {
      month++;
      final date = DateTime(start.year, start.month + month, start.day);
      final payments = <String, Money>{};
      var remainingBudget = monthlyBudget.minorUnits;

      for (final d in ordered) {
        final bal = balances[d.id]!;
        if (bal <= 0) continue;
        final interestMinor = _accrueInterestMinor(
          balanceMinor: bal,
          annualRatePercent: rates[d.id]!,
          currency: currency,
        );
        balances[d.id] = bal + interestMinor;
        totalInterest += interestMinor;
      }

      for (final d in ordered) {
        final bal = balances[d.id]!;
        if (bal <= 0) continue;
        final minPay = mins[d.id]!.clamp(0, bal);
        final pay = minPay.clamp(0, remainingBudget);
        balances[d.id] = bal - pay;
        remainingBudget -= pay;
        payments[d.id] = Money.fromMinor(pay, currency);
        totalPaid += pay;
      }

      for (final d in ordered) {
        if (remainingBudget <= 0) break;
        final bal = balances[d.id]!;
        if (bal <= 0) continue;
        final extra = remainingBudget.clamp(0, bal);
        balances[d.id] = bal - extra;
        remainingBudget -= extra;
        payments[d.id] = Money.fromMinor(
          (payments[d.id]?.minorUnits ?? 0) + extra,
          currency,
        );
        totalPaid += extra;
        break;
      }

      final remainingTotal = balances.values.fold<int>(0, (a, b) => a + b);
      schedule.add(
        DebtPayoffMonth(
          monthIndex: month,
          date: date,
          payments: payments,
          remainingTotal: Money.fromMinor(remainingTotal, currency),
        ),
      );
    }

    return DebtPayoffPlanResult(
      strategy: strategy,
      monthlyBudget: monthlyBudget,
      monthsToDebtFree: month,
      totalInterest: Money.fromMinor(totalInterest, currency),
      totalPaid: Money.fromMinor(totalPaid, currency),
      expectedCloseDate: schedule.isEmpty ? start : schedule.last.date,
      order: ordered.map((e) => e.id).toList(),
      schedule: schedule,
      exceedsCashFlow: exceeds,
      warning: warning,
    );
  }
}

/// Local helper so calculator does not depend on CurrencyCatalog import name.
class CurrencyDecimals {
  static int forCode(String code) => Money.fromMinor(0, code).decimals;
}
