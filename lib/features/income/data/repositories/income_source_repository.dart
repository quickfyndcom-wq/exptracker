import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class IncomeContribution {
  const IncomeContribution({
    required this.source,
    required this.monthlyMinor,
    required this.share,
  });

  final IncomeSource source;
  final int monthlyMinor;
  final double share;
}

class IncomeDashboardData {
  const IncomeDashboardData({
    required this.totalMonthly,
    required this.totalYearly,
    required this.employmentMonthly,
    required this.businessMonthly,
    required this.otherMonthly,
    required this.contributions,
    required this.currency,
  });

  final Money totalMonthly;
  final Money totalYearly;
  final Money employmentMonthly;
  final Money businessMonthly;
  final Money otherMonthly;
  final List<IncomeContribution> contributions;
  final String currency;
}

class IncomeSourceRepository {
  IncomeSourceRepository(this._db);

  final AppDatabase _db;

  Stream<List<IncomeSource>> watchActive() {
    return (_db.select(_db.incomeSources)
          ..where((t) => t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<IncomeSource>> getActive() {
    return (_db.select(_db.incomeSources)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.isActive.equals(true)))
        .get();
  }

  Future<String> create({
    required String name,
    required IncomeSourceCategory category,
    required IncomeFrequency frequency,
    required Money amount,
    int? paymentDay,
    String? receivingAccountId,
    String? description,
  }) async {
    if (name.trim().isEmpty) {
      throw const ValidationFailure('Income source name is required');
    }
    if (amount.minorUnits <= 0) {
      throw const ValidationFailure('Amount must be greater than zero');
    }
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.incomeSources)
        .insert(
          IncomeSourcesCompanion.insert(
            id: id,
            name: name.trim(),
            category: category.name,
            frequency: frequency.name,
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            paymentDay: Value(paymentDay),
            receivingAccountId: Value(receivingAccountId),
            description: Value(description),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> update(IncomeSource source) async {
    await (_db.update(_db.incomeSources)
          ..where((t) => t.id.equals(source.id)))
        .write(
      IncomeSourcesCompanion(
        name: Value(source.name),
        category: Value(source.category),
        frequency: Value(source.frequency),
        amountMinor: Value(source.amountMinor),
        currency: Value(source.currency),
        paymentDay: Value(source.paymentDay),
        receivingAccountId: Value(source.receivingAccountId),
        description: Value(source.description),
        isActive: Value(source.isActive),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<void> deactivate(String id) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.incomeSources)..where((t) => t.id.equals(id))).write(
      IncomeSourcesCompanion(
        isActive: const Value(false),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> activate(String id) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.incomeSources)..where((t) => t.id.equals(id))).write(
      IncomeSourcesCompanion(
        isActive: const Value(true),
        archivedAt: const Value(null),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> delete(String id) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.incomeSources)..where((t) => t.id.equals(id))).write(
      IncomeSourcesCompanion(
        isActive: const Value(false),
        archivedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  int _monthlyMinor(IncomeSource s) {
    if (s.frequency == IncomeFrequency.yearly.name) {
      return (s.amountMinor / 12).round();
    }
    return s.amountMinor;
  }

  Future<IncomeDashboardData> dashboard({required String currency}) async {
    final sources = await getActive();
    final filtered = sources.where((s) => s.currency == currency).toList();
    var employment = 0;
    var business = 0;
    var other = 0;
    final contributions = <IncomeContribution>[];
    var total = 0;

    for (final s in filtered) {
      final monthly = _monthlyMinor(s);
      total += monthly;
      if (s.category == IncomeSourceCategory.employment.name) {
        employment += monthly;
      } else if (s.category == IncomeSourceCategory.business.name) {
        business += monthly;
      } else {
        other += monthly;
      }
    }

    for (final s in filtered) {
      final monthly = _monthlyMinor(s);
      contributions.add(
        IncomeContribution(
          source: s,
          monthlyMinor: monthly,
          share: total == 0 ? 0 : monthly / total,
        ),
      );
    }
    contributions.sort((a, b) => b.monthlyMinor.compareTo(a.monthlyMinor));

    return IncomeDashboardData(
      totalMonthly: Money.fromMinor(total, currency),
      totalYearly: Money.fromMinor(total * 12, currency),
      employmentMonthly: Money.fromMinor(employment, currency),
      businessMonthly: Money.fromMinor(business, currency),
      otherMonthly: Money.fromMinor(other, currency),
      contributions: contributions,
      currency: currency,
    );
  }
}
