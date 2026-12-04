import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class PlannerSummary {
  PlannerSummary({
    required this.expectedIncome,
    required this.fixedCommitments,
    required this.variableBudget,
    required this.savingsAllocation,
    required this.unallocated,
    required this.dailyAllowance,
    required this.warning,
  });

  final Money expectedIncome;
  final Money fixedCommitments;
  final Money variableBudget;
  final Money savingsAllocation;
  final Money unallocated;
  final Money dailyAllowance;
  final String? warning;
}

class PlannerRepository {
  PlannerRepository(this._db);
  final AppDatabase _db;

  Future<List<PlannerAllocation>> allocationsFor(int year, int month) {
    return (_db.select(_db.plannerAllocations)
          ..where((t) => t.year.equals(year))
          ..where((t) => t.month.equals(month)))
        .get();
  }

  Future<String> upsertAllocation({
    required int year,
    required int month,
    required String label,
    required Money planned,
    required String kind,
    String? categoryId,
    String? existingId,
  }) async {
    final now = DateTime.now().toUtc();
    if (existingId != null) {
      await (_db.update(
        _db.plannerAllocations,
      )..where((t) => t.id.equals(existingId))).write(
        PlannerAllocationsCompanion(
          label: Value(label),
          plannedMinor: Value(planned.minorUnits),
          kind: Value(kind),
          categoryId: Value(categoryId),
          updatedAt: Value(now),
        ),
      );
      return existingId;
    }
    final id = IdGenerator.newId();
    await _db
        .into(_db.plannerAllocations)
        .insert(
          PlannerAllocationsCompanion.insert(
            id: id,
            year: year,
            month: month,
            label: label,
            categoryId: Value(categoryId),
            plannedMinor: planned.minorUnits,
            currency: planned.currency,
            kind: kind,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<PlannerSummary> summarize({
    required int year,
    required int month,
    required String currency,
  }) async {
    final profile = await (_db.select(
      _db.userProfiles,
    )..limit(1)).getSingleOrNull();
    final income = profile?.monthlySalaryMinor ?? 0;
    final rows = await allocationsFor(year, month);
    var fixed = 0;
    var variable = 0;
    var savings = 0;
    for (final r in rows.where((r) => r.currency == currency)) {
      switch (r.kind) {
        case 'commitment':
          fixed += r.plannedMinor;
        case 'variable':
          variable += r.plannedMinor;
        case 'savings':
          savings += r.plannedMinor;
        default:
          fixed += r.plannedMinor;
      }
    }
    final allocated = fixed + variable + savings;
    final unallocated = income - allocated;
    final daysLeft =
        DateTime(year, month + 1, 0).day -
        (DateTime.now().year == year && DateTime.now().month == month
            ? DateTime.now().day - 1
            : 0);
    final daily = daysLeft <= 0
        ? 0
        : (variable + (unallocated > 0 ? unallocated : 0)) ~/ daysLeft;

    String? warning;
    if (allocated > income) {
      warning = 'Monthly commitments exceed expected income.';
    } else if (unallocated < 0) {
      warning = 'Projected liquid balance may be insufficient.';
    }

    return PlannerSummary(
      expectedIncome: Money.fromMinor(income, currency),
      fixedCommitments: Money.fromMinor(fixed, currency),
      variableBudget: Money.fromMinor(variable, currency),
      savingsAllocation: Money.fromMinor(savings, currency),
      unallocated: Money.fromMinor(unallocated, currency),
      dailyAllowance: Money.fromMinor(daily, currency),
      warning: warning,
    );
  }

  Future<void> seedDefaults(int year, int month, String currency) async {
    final existing = await allocationsFor(year, month);
    if (existing.isNotEmpty) return;
    const defaults = [
      ('Loan EMI', 'commitment'),
      ('Credit card payments', 'commitment'),
      ('Family support', 'commitment'),
      ('Room rent', 'commitment'),
      ('Utility bills', 'commitment'),
      ('Food', 'variable'),
      ('Transportation', 'variable'),
      ('Insurance', 'commitment'),
      ('Subscriptions', 'commitment'),
      ('Emergency savings', 'savings'),
      ('Investments', 'savings'),
      ('Other commitments', 'commitment'),
    ];
    for (final (label, kind) in defaults) {
      await upsertAllocation(
        year: year,
        month: month,
        label: label,
        planned: Money.zero(currency),
        kind: kind,
      );
    }
  }
}
