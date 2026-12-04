import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/recurring_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class BillsRepository {
  BillsRepository(this._db, this._recurring);
  final AppDatabase _db;
  final RecurringService _recurring;

  Stream<List<RecurringPaymentRule>> watchRules() {
    return (_db.select(
      _db.recurringPaymentRules,
    )..where((t) => t.isActive.equals(true))).watch();
  }

  Stream<List<RecurringPaymentOccurrence>> watchOccurrences() {
    return (_db.select(
      _db.recurringPaymentOccurrences,
    )..orderBy([(t) => OrderingTerm.asc(t.dueDate)])).watch();
  }

  Future<String> createRule({
    required String name,
    required Money amount,
    required RecurringFrequency frequency,
    required DateTime startDate,
    String? categoryId,
    String? accountId,
    int? dayOfMonth,
    DateTime? endDate,
    String? notes,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.recurringPaymentRules)
        .insert(
          RecurringPaymentRulesCompanion.insert(
            id: id,
            name: name,
            categoryId: Value(categoryId),
            accountId: Value(accountId),
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            frequency: frequency.name,
            startDate: startDate.toUtc(),
            endDate: Value(endDate?.toUtc()),
            dayOfMonth: Value(dayOfMonth ?? startDate.day),
            notes: Value(notes),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await _recurring.generateOccurrences();
    return id;
  }

  Future<void> refresh() => _recurring.generateOccurrences();

  Future<void> confirm({
    required String occurrenceId,
    required int paidAmountMinor,
    required String accountId,
    required String categoryId,
  }) {
    return _recurring.confirmPayment(
      occurrenceId: occurrenceId,
      paidAmountMinor: paidAmountMinor,
      accountId: accountId,
      categoryId: categoryId,
    );
  }

  Future<void> skip(String occurrenceId) async {
    await (_db.update(
      _db.recurringPaymentOccurrences,
    )..where((t) => t.id.equals(occurrenceId))).write(
      RecurringPaymentOccurrencesCompanion(
        status: Value(PaymentOccurrenceStatus.skipped.name),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }
}
