import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/debt_payoff_calculator.dart';
import '../../../../core/utils/money.dart';

class UnifiedDebtItem {
  const UnifiedDebtItem({
    required this.id,
    required this.name,
    required this.institution,
    required this.category,
    required this.originalMinor,
    required this.outstandingMinor,
    required this.currency,
    required this.interestRate,
    required this.monthlyPaymentMinor,
    required this.minimumPaymentMinor,
    required this.source,
    this.dueDay,
    this.notes,
  });

  final String id;
  final String name;
  final String institution;
  final DebtUnifiedCategory category;
  final int originalMinor;
  final int outstandingMinor;
  final String currency;
  final Decimal interestRate;
  final int monthlyPaymentMinor;
  final int minimumPaymentMinor;
  final String source; // loan | card | personal
  final int? dueDay;
  final String? notes;

  Money get outstanding => Money.fromMinor(outstandingMinor, currency);
  Money get original => Money.fromMinor(originalMinor, currency);
  Money get monthlyPayment => Money.fromMinor(monthlyPaymentMinor, currency);
  Money get minimumPayment => Money.fromMinor(minimumPaymentMinor, currency);
}

class DebtHubSnapshot {
  const DebtHubSnapshot({
    required this.items,
    required this.totalOutstanding,
    required this.currency,
  });

  final List<UnifiedDebtItem> items;
  final Money totalOutstanding;
  final String currency;
}

class DebtHubRepository {
  DebtHubRepository(this._db);

  final AppDatabase _db;

  DebtUnifiedCategory _mapLoanType(String loanType) {
    return switch (loanType) {
      'personal' => DebtUnifiedCategory.personalLoan,
      'car' => DebtUnifiedCategory.vehicleLoan,
      'bank' => DebtUnifiedCategory.bankLoan,
      'education' => DebtUnifiedCategory.educationLoan,
      'home' => DebtUnifiedCategory.homeLoan,
      'bnpl' => DebtUnifiedCategory.bnpl,
      'creditCardInstallment' => DebtUnifiedCategory.creditCard,
      _ => DebtUnifiedCategory.other,
    };
  }

  Future<DebtHubSnapshot> load({required String currency}) async {
    final items = <UnifiedDebtItem>[];

    final loans =
        await (_db.select(_db.loans)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.status.equals(LoanStatus.active.name) |
                  t.status.equals(LoanStatus.overdue.name)))
            .get();
    for (final l in loans.where((l) => l.currency == currency)) {
      items.add(
        UnifiedDebtItem(
          id: 'loan:${l.id}',
          name: l.name,
          institution: l.lender,
          category: _mapLoanType(l.loanType),
          originalMinor: l.originalPrincipalMinor,
          outstandingMinor: l.outstandingPrincipalMinor,
          currency: l.currency,
          interestRate: Decimal.parse(l.interestRate),
          monthlyPaymentMinor: l.monthlyEmiMinor,
          minimumPaymentMinor: l.monthlyEmiMinor,
          source: 'loan',
          dueDay: l.paymentDueDay,
          notes: l.notes,
        ),
      );
    }

    final cards =
        await (_db.select(_db.creditCards)
              ..where((t) => t.archivedAt.isNull()))
            .get();
    for (final c in cards.where((c) => c.currency == currency)) {
      if (c.outstandingMinor <= 0) continue;
      items.add(
        UnifiedDebtItem(
          id: 'card:${c.id}',
          name: c.nickname,
          institution: c.bankName,
          category: DebtUnifiedCategory.creditCard,
          originalMinor: c.creditLimitMinor,
          outstandingMinor: c.outstandingMinor,
          currency: c.currency,
          interestRate: Decimal.parse(c.interestRate),
          monthlyPaymentMinor: c.minimumPaymentMinor,
          minimumPaymentMinor: c.minimumPaymentMinor,
          source: 'card',
          dueDay: c.paymentDueDay,
        ),
      );
    }

    final debts =
        await (_db.select(_db.personalDebts)
              ..where((t) => t.archivedAt.isNull())
              ..where((t) => t.direction.equals(DebtDirection.borrowed.name))
              ..where((t) => t.status.equals(LoanStatus.active.name) |
                  t.status.equals('open')))
            .get();
    for (final d in debts.where((d) => d.currency == currency)) {
      if (d.outstandingMinor <= 0) continue;
      items.add(
        UnifiedDebtItem(
          id: 'personal:${d.id}',
          name: 'Borrowed from ${d.counterpartyName}',
          institution: d.counterpartyName,
          category: DebtUnifiedCategory.borrowedMoney,
          originalMinor: d.originalAmountMinor,
          outstandingMinor: d.outstandingMinor,
          currency: d.currency,
          interestRate: Decimal.parse(d.interestRate ?? '0'),
          monthlyPaymentMinor: 0,
          minimumPaymentMinor: 0,
          source: 'personal',
          notes: d.notes,
        ),
      );
    }

    items.sort((a, b) => b.outstandingMinor.compareTo(a.outstandingMinor));
    final total = items.fold<int>(0, (s, i) => s + i.outstandingMinor);
    return DebtHubSnapshot(
      items: items,
      totalOutstanding: Money.fromMinor(total, currency),
      currency: currency,
    );
  }

  List<DebtItemInput> toCalculatorInputs(List<UnifiedDebtItem> items) {
    return items
        .map(
          (i) => DebtItemInput(
            id: i.id,
            name: i.name,
            outstanding: i.outstanding,
            annualRatePercent: i.interestRate,
            minimumPayment: i.minimumPayment.minorUnits > 0
                ? i.minimumPayment
                : Money.fromMinor(
                    (i.outstandingMinor / 24).ceil().clamp(1, i.outstandingMinor),
                    i.currency,
                  ),
            category: i.category,
          ),
        )
        .toList();
  }
}
