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

  Future<String> createBorrowed({
    required String counterpartyName,
    required Money amount,
    required String accountId,
    DateTime? startDate,
    DateTime? expectedSettlementDate,
    String? notes,
    String? interestRate,
  }) async {
    // Borrowed money: increase asset, track liability (not ordinary income).
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final when = startDate?.toUtc() ?? now;
    final op = IdGenerator.newId();

    await _db
        .into(_db.personalDebts)
        .insert(
          PersonalDebtsCompanion.insert(
            id: id,
            direction: DebtDirection.borrowed.name,
            counterpartyName: counterpartyName,
            originalAmountMinor: amount.minorUnits,
            outstandingMinor: amount.minorUnits,
            currency: amount.currency,
            startDate: when,
            expectedSettlementDate: Value(expectedSettlementDate?.toUtc()),
            interestRate: Value(interestRate),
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
    // Reclassify: borrowed proceeds are liability-linked; mark tx type via related entity.
    return id;
  }

  Future<String> createLent({
    required String counterpartyName,
    required Money amount,
    required String accountId,
    DateTime? startDate,
    DateTime? expectedSettlementDate,
    String? notes,
  }) async {
    // Lent money: decrease asset, create receivable (not ordinary expense).
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final when = startDate?.toUtc() ?? now;
    final op = IdGenerator.newId();

    await _db
        .into(_db.personalDebts)
        .insert(
          PersonalDebtsCompanion.insert(
            id: id,
            direction: DebtDirection.lent.name,
            counterpartyName: counterpartyName,
            originalAmountMinor: amount.minorUnits,
            outstandingMinor: amount.minorUnits,
            currency: amount.currency,
            startDate: when,
            expectedSettlementDate: Value(expectedSettlementDate?.toUtc()),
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

  Future<String> repay({
    required String debtId,
    required Money amount,
    required String accountId,
  }) async {
    final debt = await (_db.select(
      _db.personalDebts,
    )..where((t) => t.id.equals(debtId))).getSingle();
    if (amount.minorUnits > debt.outstandingMinor) {
      throw const ValidationFailure('Amount exceeds outstanding balance');
    }
    final op = IdGenerator.newId();
    late String txId;
    if (debt.direction == DebtDirection.borrowed.name) {
      // User repays lender: asset down, liability down.
      txId = await _ledger.postExpense(
        operationId: op,
        amount: amount,
        accountId: accountId,
        categoryId: await _ensureCategory('Debt repayment', 'expense'),
        description: 'Repayment to ${debt.counterpartyName}',
        relatedEntityType: 'personal_debt',
        relatedEntityId: debtId,
      );
    } else {
      // Collection from borrower: asset up, receivable down.
      txId = await _ledger.postIncome(
        operationId: op,
        amount: amount,
        accountId: accountId,
        categoryId: await _ensureCategory('Debt collection', 'income'),
        description: 'Collection from ${debt.counterpartyName}',
        relatedEntityType: 'personal_debt',
        relatedEntityId: debtId,
      );
    }

    final now = DateTime.now().toUtc();
    await _db
        .into(_db.debtRepayments)
        .insert(
          DebtRepaymentsCompanion.insert(
            id: IdGenerator.newId(),
            debtId: debtId,
            operationId: op,
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            accountId: accountId,
            transactionId: txId,
            paidAt: now,
            createdAt: now,
          ),
        );

    final outstanding = debt.outstandingMinor - amount.minorUnits;
    await (_db.update(
      _db.personalDebts,
    )..where((t) => t.id.equals(debtId))).write(
      PersonalDebtsCompanion(
        outstandingMinor: Value(outstanding),
        status: Value(outstanding == 0 ? 'settled' : 'active'),
        updatedAt: Value(now),
      ),
    );
    return txId;
  }

  Future<String> _ensureCategory(String name, String kind) async {
    final existing =
        await (_db.select(_db.categories)
              ..where((t) => t.name.equals(name))
              ..where((t) => t.kind.equals(kind)))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.categories)
        .insert(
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
