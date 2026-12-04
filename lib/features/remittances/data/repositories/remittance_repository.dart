import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class RemittanceRepository {
  RemittanceRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<RemittanceRecipient>> watchRecipients() {
    return (_db.select(_db.remittanceRecipients)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.isActive.equals(true)))
        .watch();
  }

  Future<String> addRecipient({
    required String name,
    required String destinationCountry,
    required String sendingCurrency,
    required String receivingCurrency,
    String? relationship,
    Money? monthlyPlanned,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.remittanceRecipients)
        .insert(
          RemittanceRecipientsCompanion.insert(
            id: id,
            name: name,
            relationship: Value(relationship),
            destinationCountry: destinationCountry,
            monthlyPlannedMinor: Value(monthlyPlanned?.minorUnits ?? 0),
            sendingCurrency: sendingCurrency,
            receivingCurrency: receivingCurrency,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<String> recordTransfer({
    required String recipientId,
    required Money sendAmount,
    required Money receiveAmount,
    required String exchangeRate,
    required String sendingAccountId,
    Money? fee,
    String? transferProvider,
    DateTime? transferDate,
    String? referenceNumber,
    String? receiptPath,
    String? notes,
    bool pending = false,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final op = IdGenerator.newId();
    String? txId;

    // Persist historical exchange rate snapshot — never mutate later.
    await _db
        .into(_db.exchangeRates)
        .insert(
          ExchangeRatesCompanion.insert(
            id: IdGenerator.newId(),
            baseCurrency: sendAmount.currency,
            quoteCurrency: receiveAmount.currency,
            rate: exchangeRate,
            source: const Value('manual'),
            asOf: (transferDate ?? now).toUtc(),
            createdAt: now,
          ),
        );

    if (!pending) {
      final categoryId = await _familySupportCategory();
      txId = await _ledger.postRemittance(
        operationId: op,
        sendAmount: sendAmount,
        fee: fee ?? Money.zero(sendAmount.currency),
        sendingAccountId: sendingAccountId,
        familySupportCategoryId: categoryId,
        transferDate: transferDate,
        remittanceId: id,
        description: notes,
      );
    }

    await _db
        .into(_db.remittances)
        .insert(
          RemittancesCompanion.insert(
            id: id,
            recipientId: recipientId,
            operationId: op,
            sendAmountMinor: sendAmount.minorUnits,
            sendCurrency: sendAmount.currency,
            receiveAmountMinor: receiveAmount.minorUnits,
            receiveCurrency: receiveAmount.currency,
            exchangeRate: exchangeRate,
            transferFeeMinor: Value(fee?.minorUnits ?? 0),
            sendingAccountId: sendingAccountId,
            transferProvider: Value(transferProvider),
            transferDate: (transferDate ?? now).toUtc(),
            referenceNumber: Value(referenceNumber),
            receiptPath: Value(receiptPath),
            notes: Value(notes),
            status: pending
                ? RemittanceStatus.pending.name
                : RemittanceStatus.completed.name,
            transactionId: Value(txId),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<List<Remittance>> history({String? recipientId}) {
    final q = _db.select(_db.remittances)
      ..orderBy([(t) => OrderingTerm.desc(t.transferDate)]);
    if (recipientId != null) {
      q.where((t) => t.recipientId.equals(recipientId));
    }
    return q.get();
  }

  Future<Map<String, int>> totalsByCurrency() async {
    final rows = await (_db.select(
      _db.remittances,
    )..where((t) => t.status.equals(RemittanceStatus.completed.name))).get();
    final map = <String, int>{};
    for (final r in rows) {
      map[r.sendCurrency] = (map[r.sendCurrency] ?? 0) + r.sendAmountMinor;
      map['recv_${r.receiveCurrency}'] =
          (map['recv_${r.receiveCurrency}'] ?? 0) + r.receiveAmountMinor;
    }
    return map;
  }

  Future<String> _familySupportCategory() async {
    final existing =
        await (_db.select(_db.categories)
              ..where((t) => t.name.equals('Family support'))
              ..where((t) => t.kind.equals('expense')))
            .getSingleOrNull();
    if (existing != null) return existing.id;
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: id,
            name: 'Family support',
            kind: 'expense',
            isSystem: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }
}
