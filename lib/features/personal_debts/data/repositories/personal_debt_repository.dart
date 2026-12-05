import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class PersonalDebtRepository {
  PersonalDebtRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<PersonalDebt>> watchAll() {
    return (_db.select(_db.personalDebts)
          ..where((t) => t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.startDate)]))
        .watch();
  }

  Future<PersonalDebt?> getById(String id) {
    return (_db.select(_db.personalDebts)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<List<DebtRepayment>> repaymentsFor(String debtId) {
    return (_db.select(_db.debtRepayments)
          ..where((t) => t.debtId.equals(debtId))
          ..orderBy([(t) => OrderingTerm.desc(t.paidAt)]))
        .get();
  }

  Decimal rateOf(PersonalDebt debt) =>
      Decimal.tryParse(debt.interestRate ?? '0') ?? Decimal.zero;

  /// Interest for one month on the current principal.
  Money nextPeriodInterest(PersonalDebt debt) {
    final principal =
        Money.fromMinor(debt.outstandingMinor, debt.currency);
    return FinancialMath.periodInterestOnBalance(
      principal: principal,
      ratePercent: rateOf(debt),
    );
  }

  Money totalDue(PersonalDebt debt) => Money.fromMinor(
        debt.outstandingMinor + debt.accruedInterestMinor,
        debt.currency,
      );

  Future<String> createBorrowed({
    required String counterpartyName,
    required Money amount,
    required String accountId,
    DateTime? startDate,
    DateTime? expectedSettlementDate,
    String? notes,
    String? interestRate,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final when = startDate?.toUtc() ?? now;
    final op = IdGenerator.newId();
    final rate = (interestRate ?? '0').trim();

    await _db.into(_db.personalDebts).insert(
          PersonalDebtsCompanion.insert(
            id: id,
            direction: DebtDirection.borrowed.name,
            counterpartyName: counterpartyName,
            originalAmountMinor: amount.minorUnits,
            outstandingMinor: amount.minorUnits,
            accruedInterestMinor: const Value(0),
            currency: amount.currency,
            startDate: when,
            expectedSettlementDate: Value(expectedSettlementDate?.toUtc()),
            interestRate: Value(rate.isEmpty ? '0' : rate),
            notes: Value(notes),
            linkedAccountId: Value(accountId),
            status: 'active',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await _ledger.postIncome(
      operationId: op,
      amount: amount,
      accountId: accountId,
      categoryId: await _ensureCategory('Personal debt inflow', 'income'),
      occurredAt: when,
      description: 'Money borrowed from $counterpartyName',
      relatedEntityType: 'personal_debt',
      relatedEntityId: id,
    );
    return id;
  }

  Future<String> createLent({
    required String counterpartyName,
    required Money amount,
    required String accountId,
    DateTime? startDate,
    DateTime? expectedSettlementDate,
    String? notes,
    String? interestRate,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final when = startDate?.toUtc() ?? now;
    final op = IdGenerator.newId();
    final rate = (interestRate ?? '0').trim();

    await _db.into(_db.personalDebts).insert(
          PersonalDebtsCompanion.insert(
            id: id,
            direction: DebtDirection.lent.name,
            counterpartyName: counterpartyName,
            originalAmountMinor: amount.minorUnits,
            outstandingMinor: amount.minorUnits,
            accruedInterestMinor: const Value(0),
            currency: amount.currency,
            startDate: when,
            expectedSettlementDate: Value(expectedSettlementDate?.toUtc()),
            interestRate: Value(rate.isEmpty ? '0' : rate),
            notes: Value(notes),
            linkedAccountId: Value(accountId),
            status: 'active',
            createdAt: now,
            updatedAt: now,
          ),
        );

    await _ledger.postExpense(
      operationId: op,
      amount: amount,
      accountId: accountId,
      categoryId: await _ensureCategory('Money lent', 'expense'),
      occurredAt: when,
      description: 'Money lent to $counterpartyName',
      relatedEntityType: 'personal_debt',
      relatedEntityId: id,
    );
    return id;
  }

  /// Charge one month of interest on remaining principal (reducing balance).
  /// Example: 10,000 @ 10% → accrued += 1,000. After principal drops, next
  /// charge is 10% of the new principal only.
  Future<PersonalDebt> accrueMonthlyInterest(String debtId) async {
    final debt = await getById(debtId);
    if (debt == null) throw const ValidationFailure('Debt not found');
    if (debt.status != 'active') {
      throw const ValidationFailure('Debt is already settled');
    }
    final rate = rateOf(debt);
    if (rate <= Decimal.zero) {
      throw const ValidationFailure('Set an interest % on this debt first');
    }
    if (debt.outstandingMinor <= 0) {
      throw const ValidationFailure('No principal left to charge interest on');
    }

    final interest = nextPeriodInterest(debt);
    if (interest.minorUnits <= 0) {
      throw const ValidationFailure('Interest amount is zero');
    }

    final now = DateTime.now().toUtc();
    await (_db.update(_db.personalDebts)..where((t) => t.id.equals(debtId)))
        .write(
      PersonalDebtsCompanion(
        accruedInterestMinor: Value(
          debt.accruedInterestMinor + interest.minorUnits,
        ),
        lastInterestAccruedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    final updated = await getById(debtId);
    return updated!;
  }

  /// Pay toward debt: interest first, then principal.
  Future<({String txId, Money interest, Money principal})> repay({
    required String debtId,
    required Money amount,
    required String accountId,
  }) async {
    final debt = await getById(debtId);
    if (debt == null) throw const ValidationFailure('Debt not found');
    if (amount.minorUnits <= 0) {
      throw const ValidationFailure('Enter a payment amount');
    }
    if (amount.currency != debt.currency) {
      throw const ValidationFailure('Payment currency must match the debt');
    }

    final accrued = Money.fromMinor(debt.accruedInterestMinor, debt.currency);
    final principal =
        Money.fromMinor(debt.outstandingMinor, debt.currency);
    final total = accrued + principal;
    if (amount.minorUnits > total.minorUnits) {
      throw ValidationFailure(
        'Amount exceeds total due (${total.format()}). '
        'Interest due ${accrued.format()} + principal ${principal.format()}.',
      );
    }

    final split = FinancialMath.splitDebtPayment(
      payment: amount,
      accruedInterest: accrued,
      outstandingPrincipal: principal,
    );

    final op = IdGenerator.newId();
    late String txId;
    final label = debt.direction == DebtDirection.borrowed.name
        ? 'Repayment to ${debt.counterpartyName}'
        : 'Collection from ${debt.counterpartyName}';
    final detail =
        '$label · interest ${split.interest.format()} · principal ${split.principal.format()}';

    if (debt.direction == DebtDirection.borrowed.name) {
      txId = await _ledger.postExpense(
        operationId: op,
        amount: amount,
        accountId: accountId,
        categoryId: await _ensureCategory('Debt repayment', 'expense'),
        description: detail,
        relatedEntityType: 'personal_debt',
        relatedEntityId: debtId,
      );
    } else {
      txId = await _ledger.postIncome(
        operationId: op,
        amount: amount,
        accountId: accountId,
        categoryId: await _ensureCategory('Debt collection', 'income'),
        description: detail,
        relatedEntityType: 'personal_debt',
        relatedEntityId: debtId,
      );
    }

    final now = DateTime.now().toUtc();
    await _db.into(_db.debtRepayments).insert(
          DebtRepaymentsCompanion.insert(
            id: IdGenerator.newId(),
            debtId: debtId,
            operationId: op,
            amountMinor: amount.minorUnits,
            principalAppliedMinor: Value(split.principal.minorUnits),
            interestAppliedMinor: Value(split.interest.minorUnits),
            currency: amount.currency,
            accountId: accountId,
            transactionId: txId,
            paidAt: now,
            createdAt: now,
            notes: Value(
              'Interest ${split.interest.minorUnits}; principal ${split.principal.minorUnits}',
            ),
          ),
        );

    final nextPrincipal = debt.outstandingMinor - split.principal.minorUnits;
    final nextInterest = debt.accruedInterestMinor - split.interest.minorUnits;
    final settled = nextPrincipal <= 0 && nextInterest <= 0;

    await (_db.update(_db.personalDebts)..where((t) => t.id.equals(debtId)))
        .write(
      PersonalDebtsCompanion(
        outstandingMinor: Value(nextPrincipal < 0 ? 0 : nextPrincipal),
        accruedInterestMinor: Value(nextInterest < 0 ? 0 : nextInterest),
        status: Value(settled ? 'settled' : 'active'),
        updatedAt: Value(now),
      ),
    );

    return (txId: txId, interest: split.interest, principal: split.principal);
  }

  /// Soft-delete (archive) — one tap, debt disappears from the list.
  Future<void> deleteDebt(String debtId) async {
    final now = DateTime.now().toUtc();
    final n = await (_db.update(_db.personalDebts)
          ..where((t) => t.id.equals(debtId)))
        .write(
      PersonalDebtsCompanion(
        archivedAt: Value(now),
        status: const Value('deleted'),
        updatedAt: Value(now),
      ),
    );
    if (n == 0) throw const ValidationFailure('Debt not found');
  }

  Future<String> _ensureCategory(String name, String kind) async {
    final existing = await (_db.select(_db.categories)
          ..where((t) => t.name.equals(name))
          ..where((t) => t.kind.equals(kind)))
        .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db.into(_db.categories).insert(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            kind: kind,
            isSystem: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }
}
