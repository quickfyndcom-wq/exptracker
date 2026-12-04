import 'package:drift/drift.dart';

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../utils/date_utils.dart';
import '../utils/id_generator.dart';
import '../utils/money.dart';
import 'ledger_service.dart';

class RecurringService {
  RecurringService(this._db, this._ledger);

  final AppDatabase _db;
  final LedgerService _ledger;

  /// Generates occurrences up to [horizon] without duplicating keys.
  Future<int> generateOccurrences({DateTime? horizon}) async {
    final until =
        horizon ?? DateTime.now().toUtc().add(const Duration(days: 90));
    final rules = await (_db.select(
      _db.recurringPaymentRules,
    )..where((t) => t.isActive.equals(true))).get();
    var created = 0;
    for (final rule in rules) {
      created += await _generateForRule(rule, until);
    }
    return created;
  }

  Future<int> _generateForRule(
    RecurringPaymentRule rule,
    DateTime until,
  ) async {
    var cursor = FinDateUtils.dateOnly(rule.startDate);
    final end = rule.endDate == null
        ? until
        : (rule.endDate!.isBefore(until) ? rule.endDate! : until);
    var created = 0;
    var guard = 0;
    while (!cursor.isAfter(end) && guard < 500) {
      guard++;
      final due = _clampDue(rule, cursor);
      if (!due.isBefore(FinDateUtils.dateOnly(rule.startDate)) &&
          !due.isAfter(end)) {
        final key = FinDateUtils.occurrenceKey(rule.id, due);
        final existing = await (_db.select(
          _db.recurringPaymentOccurrences,
        )..where((t) => t.occurrenceKey.equals(key))).getSingleOrNull();
        if (existing == null) {
          final now = DateTime.now().toUtc();
          final today = FinDateUtils.dateOnly(DateTime.now());
          final status = due.isBefore(today)
              ? PaymentOccurrenceStatus.overdue.name
              : FinDateUtils.isSameDay(due, today)
              ? PaymentOccurrenceStatus.dueToday.name
              : PaymentOccurrenceStatus.upcoming.name;
          await _db
              .into(_db.recurringPaymentOccurrences)
              .insert(
                RecurringPaymentOccurrencesCompanion.insert(
                  id: IdGenerator.newId(),
                  ruleId: rule.id,
                  occurrenceKey: key,
                  dueDate: due,
                  expectedAmountMinor: rule.amountMinor,
                  currency: rule.currency,
                  status: status,
                  createdAt: now,
                  updatedAt: now,
                ),
              );
          created++;
        }
      }
      cursor = _next(rule, cursor);
    }
    return created;
  }

  DateTime _clampDue(RecurringPaymentRule rule, DateTime cursor) {
    if (rule.frequency == RecurringFrequency.monthly.name ||
        rule.frequency == RecurringFrequency.quarterly.name ||
        rule.frequency == RecurringFrequency.yearly.name) {
      final day = rule.dayOfMonth ?? rule.startDate.day;
      final last = DateTime(cursor.year, cursor.month + 1, 0).day;
      return DateTime(cursor.year, cursor.month, day > last ? last : day);
    }
    return FinDateUtils.dateOnly(cursor);
  }

  DateTime _next(RecurringPaymentRule rule, DateTime cursor) {
    final n = rule.intervalCount <= 0 ? 1 : rule.intervalCount;
    return switch (RecurringFrequency.values.byName(rule.frequency)) {
      RecurringFrequency.daily => cursor.add(Duration(days: n)),
      RecurringFrequency.weekly => cursor.add(Duration(days: 7 * n)),
      RecurringFrequency.monthly => FinDateUtils.addMonthsClamped(cursor, n),
      RecurringFrequency.quarterly => FinDateUtils.addMonthsClamped(
        cursor,
        3 * n,
      ),
      RecurringFrequency.yearly => FinDateUtils.addMonthsClamped(
        cursor,
        12 * n,
      ),
    };
  }

  Future<void> confirmPayment({
    required String occurrenceId,
    required int paidAmountMinor,
    required String accountId,
    required String categoryId,
    String? operationId,
  }) async {
    final occ = await (_db.select(
      _db.recurringPaymentOccurrences,
    )..where((t) => t.id.equals(occurrenceId))).getSingle();
    if (occ.status == PaymentOccurrenceStatus.paid.name) {
      return;
    }
    final op = operationId ?? 'bill:${occ.occurrenceKey}';
    final txId = await _ledger.postExpense(
      operationId: op,
      amount: Money.fromMinor(paidAmountMinor, occ.currency),
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: DateTime.now().toUtc(),
      description: 'Bill payment',
      relatedEntityType: 'recurring_occurrence',
      relatedEntityId: occurrenceId,
    );
    final now = DateTime.now().toUtc();
    final fullyPaid = paidAmountMinor >= occ.expectedAmountMinor;
    await (_db.update(
      _db.recurringPaymentOccurrences,
    )..where((t) => t.id.equals(occurrenceId))).write(
      RecurringPaymentOccurrencesCompanion(
        paidAmountMinor: Value(paidAmountMinor),
        status: Value(
          fullyPaid
              ? PaymentOccurrenceStatus.paid.name
              : PaymentOccurrenceStatus.partiallyPaid.name,
        ),
        transactionId: Value(txId),
        paidAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }
}
