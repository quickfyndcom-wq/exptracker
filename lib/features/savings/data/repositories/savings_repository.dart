import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class SavingsRepository {
  SavingsRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<SavingsGoal>> watchGoals() {
    return (_db.select(_db.savingsGoals)
          ..where((t) => t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.priority)]))
        .watch();
  }

  Future<String> createGoal({
    required String name,
    required Money target,
    DateTime? targetDate,
    Money? monthlyContribution,
    String? linkedAccountId,
    int priority = 3,
    Money? currentSaved,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.savingsGoals)
        .insert(
          SavingsGoalsCompanion.insert(
            id: id,
            name: name,
            targetAmountMinor: target.minorUnits,
            currentAmountMinor: Value(currentSaved?.minorUnits ?? 0),
            currency: target.currency,
            targetDate: Value(targetDate?.toUtc()),
            monthlyContributionMinor: Value(
              monthlyContribution?.minorUnits ?? 0,
            ),
            linkedAccountId: Value(linkedAccountId),
            priority: Value(priority),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  /// Contribution is a transfer into linked savings account — not an expense.
  Future<String> contribute({
    required String goalId,
    required Money amount,
    required String fromAccountId,
  }) async {
    final goal = await (_db.select(
      _db.savingsGoals,
    )..where((t) => t.id.equals(goalId))).getSingle();
    final toAccountId = goal.linkedAccountId;
    if (toAccountId == null) {
      throw const ValidationFailure('Goal has no linked savings account');
    }
    if (toAccountId == fromAccountId) {
      throw const ValidationFailure('Source and destination must differ');
    }

    final op = IdGenerator.newId();
    final txId = await _ledger.transfer(
      operationId: op,
      amount: amount,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      description: 'Savings: ${goal.name}',
    );

    final now = DateTime.now().toUtc();
    await _db
        .into(_db.savingsContributions)
        .insert(
          SavingsContributionsCompanion.insert(
            id: IdGenerator.newId(),
            goalId: goalId,
            operationId: op,
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            fromAccountId: fromAccountId,
            transactionId: txId,
            contributedAt: now,
            createdAt: now,
          ),
        );

    final current = goal.currentAmountMinor + amount.minorUnits;
    await (_db.update(
      _db.savingsGoals,
    )..where((t) => t.id.equals(goalId))).write(
      SavingsGoalsCompanion(
        currentAmountMinor: Value(current),
        status: Value(
          current >= goal.targetAmountMinor ? 'completed' : 'active',
        ),
        updatedAt: Value(now),
      ),
    );
    return txId;
  }

  double progress(SavingsGoal goal) {
    if (goal.targetAmountMinor <= 0) return 0;
    return (goal.currentAmountMinor / goal.targetAmountMinor).clamp(0.0, 1.0);
  }

  DateTime? estimatedCompletion(SavingsGoal goal) {
    if (goal.monthlyContributionMinor <= 0) return null;
    final remaining = goal.targetAmountMinor - goal.currentAmountMinor;
    if (remaining <= 0) return DateTime.now();
    final months = (remaining / goal.monthlyContributionMinor).ceil().clamp(
      0,
      1200,
    );
    final now = DateTime.now();
    return DateTime(now.year, now.month + months, now.day);
  }
}
