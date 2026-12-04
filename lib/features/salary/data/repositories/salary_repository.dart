import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class SalaryRepository {
  SalaryRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Future<List<SalarySchedule>> schedules() => (_db.select(
    _db.salarySchedules,
  )..where((t) => t.isActive.equals(true))).get();

  Future<String> createSchedule({
    required String employerName,
    required Money gross,
    required Money deductions,
    required Money net,
    required int salaryDay,
    required String receivingAccountId,
    required DateTime startDate,
    DateTime? endDate,
    String frequency = 'monthly',
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.salarySchedules)
        .insert(
          SalarySchedulesCompanion.insert(
            id: id,
            employerName: employerName,
            grossSalaryMinor: gross.minorUnits,
            deductionsMinor: Value(deductions.minorUnits),
            netSalaryMinor: net.minorUnits,
            currency: net.currency,
            salaryDay: salaryDay,
            receivingAccountId: receivingAccountId,
            frequency: frequency,
            startDate: startDate.toUtc(),
            endDate: Value(endDate?.toUtc()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await generateExpected(scheduleId: id, monthsAhead: 3);
    return id;
  }

  Future<int> generateExpected({
    required String scheduleId,
    int monthsAhead = 3,
  }) async {
    final schedule = await (_db.select(
      _db.salarySchedules,
    )..where((t) => t.id.equals(scheduleId))).getSingle();
    var created = 0;
    final start = FinDateUtils.startOfMonth(DateTime.now());
    for (var i = 0; i < monthsAhead; i++) {
      final month = FinDateUtils.addMonthsClamped(start, i);
      final last = DateTime(month.year, month.month + 1, 0).day;
      final day = schedule.salaryDay > last ? last : schedule.salaryDay;
      final expectedDate = DateTime(month.year, month.month, day);
      if (expectedDate.isBefore(FinDateUtils.dateOnly(schedule.startDate))) {
        continue;
      }
      if (schedule.endDate != null && expectedDate.isAfter(schedule.endDate!)) {
        continue;
      }
      final key = FinDateUtils.occurrenceKey(scheduleId, expectedDate);
      final existing = await (_db.select(
        _db.incomeRecords,
      )..where((t) => t.occurrenceKey.equals(key))).getSingleOrNull();
      if (existing != null) continue;
      final now = DateTime.now().toUtc();
      await _db
          .into(_db.incomeRecords)
          .insert(
            IncomeRecordsCompanion.insert(
              id: IdGenerator.newId(),
              scheduleId: Value(scheduleId),
              incomeType: IncomeType.salary.name,
              status: 'expected',
              expectedAmountMinor: schedule.netSalaryMinor,
              currency: schedule.currency,
              expectedDate: expectedDate.toUtc(),
              accountId: Value(schedule.receivingAccountId),
              occurrenceKey: key,
              createdAt: now,
              updatedAt: now,
            ),
          );
      created++;
    }
    return created;
  }

  /// Expected salary does NOT increase balances until confirmed.
  Future<String> confirmReceived({
    required String incomeRecordId,
    required Money actualAmount,
    required DateTime receivedDate,
    required String categoryId,
  }) async {
    final record = await (_db.select(
      _db.incomeRecords,
    )..where((t) => t.id.equals(incomeRecordId))).getSingle();
    if (record.status == 'received') {
      return record.transactionId!;
    }
    final accountId = record.accountId;
    if (accountId == null) {
      throw StateError('Receiving account required');
    }
    final op = 'salary:${record.occurrenceKey}';
    final txId = await _ledger.postIncome(
      operationId: op,
      amount: actualAmount,
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: receivedDate,
      description: 'Salary received',
      relatedEntityType: 'income_record',
      relatedEntityId: incomeRecordId,
    );
    await (_db.update(
      _db.incomeRecords,
    )..where((t) => t.id.equals(incomeRecordId))).write(
      IncomeRecordsCompanion(
        status: const Value('received'),
        actualAmountMinor: Value(actualAmount.minorUnits),
        receivedDate: Value(receivedDate.toUtc()),
        transactionId: Value(txId),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    return txId;
  }

  Future<List<IncomeRecord>> history() {
    return (_db.select(
      _db.incomeRecords,
    )..orderBy([(t) => OrderingTerm.desc(t.expectedDate)])).get();
  }
}
