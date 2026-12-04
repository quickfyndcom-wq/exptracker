import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class TransactionRepository {
  TransactionRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<Transaction>> watchRecent({int limit = 50}) {
    return (_db.select(_db.transactions)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.status.equals(TransactionStatus.posted.name))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
          ..limit(limit))
        .watch();
  }

  Future<List<Transaction>> search({
    String? query,
    String? type,
    String? accountId,
    String? categoryId,
    DateTime? from,
    DateTime? to,
  }) async {
    final q = _db.select(_db.transactions)
      ..where((t) => t.archivedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]);
    if (type != null) q.where((t) => t.type.equals(type));
    if (accountId != null) q.where((t) => t.accountId.equals(accountId));
    if (categoryId != null) q.where((t) => t.categoryId.equals(categoryId));
    var rows = await q.get();
    if (from != null && to != null) {
      rows = rows
          .where(
            (t) => !t.occurredAt.isBefore(from) && !t.occurredAt.isAfter(to),
          )
          .toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final needle = query.toLowerCase();
      rows = rows
          .where(
            (t) =>
                (t.merchant ?? '').toLowerCase().contains(needle) ||
                (t.description ?? '').toLowerCase().contains(needle) ||
                t.tagsJson.toLowerCase().contains(needle),
          )
          .toList();
    }
    return rows;
  }

  Future<Transaction?> getById(String id) => (_db.select(
    _db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<String> addExpense({
    required Money amount,
    required String accountId,
    required String categoryId,
    String? subcategoryId,
    DateTime? occurredAt,
    String? merchant,
    String? description,
    String? paymentMethod,
    String? location,
    List<String> tags = const [],
    String? operationId,
    bool? isMandatory,
  }) async {
    var mandatory = isMandatory;
    if (mandatory == null) {
      final cat = await (_db.select(_db.categories)
            ..where((t) => t.id.equals(categoryId)))
          .getSingleOrNull();
      mandatory = cat?.isMandatory;
    }
    return _ledger.postExpense(
      operationId: operationId ?? IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      occurredAt: occurredAt,
      merchant: merchant,
      description: description,
      paymentMethod: paymentMethod,
      location: location,
      tags: tags,
      isMandatory: mandatory,
    );
  }

  Future<({int mandatory, int nonMandatory, int total})> expenseSplit({
    required String currency,
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.status.equals(TransactionStatus.posted.name))
          ..where(
            (t) =>
                t.type.equals(TransactionType.expense.name) |
                t.type.equals(TransactionType.creditCardPurchase.name),
          )
          ..where((t) => t.currency.equals(currency)))
        .get();
    var mandatory = 0;
    var nonMandatory = 0;
    var total = 0;
    for (final t in rows) {
      if (t.occurredAt.isBefore(from) || t.occurredAt.isAfter(to)) continue;
      total += t.amountMinor;
      if (t.isMandatory == true) {
        mandatory += t.amountMinor;
      } else {
        nonMandatory += t.amountMinor;
      }
    }
    return (mandatory: mandatory, nonMandatory: nonMandatory, total: total);
  }

  Future<String> addIncome({
    required Money amount,
    required String accountId,
    required String categoryId,
    DateTime? occurredAt,
    String? description,
    String? merchant,
    String? paymentMethod,
    String? operationId,
  }) {
    return _ledger.postIncome(
      operationId: operationId ?? IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: occurredAt,
      description: description,
      merchant: merchant,
      paymentMethod: paymentMethod,
    );
  }

  Future<void> softDelete(String id) async {
    await (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        archivedAt: Value(DateTime.now().toUtc()),
        status: Value(TransactionStatus.cancelled.name),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<String> reverse(String id, {String reason = 'user correction'}) {
    return _ledger.reverseTransaction(
      originalTransactionId: id,
      operationId: IdGenerator.newId(),
      reason: reason,
    );
  }

  Future<List<Category>> expenseCategories() {
    return (_db.select(_db.categories)
          ..where((t) => t.kind.equals('expense'))
          ..where((t) => t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }

  Future<List<Category>> incomeCategories() {
    return (_db.select(_db.categories)
          ..where((t) => t.kind.equals('income'))
          ..where((t) => t.archivedAt.isNull()))
        .get();
  }

  Future<String> saveTemplate({
    required String name,
    required TransactionType type,
    required Money amount,
    String? categoryId,
    String? accountId,
    String? merchant,
    String? description,
    String? paymentMethod,
  }) async {
    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.transactionTemplates)
        .insert(
          TransactionTemplatesCompanion.insert(
            id: id,
            name: name,
            type: type.name,
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            categoryId: Value(categoryId),
            accountId: Value(accountId),
            merchant: Value(merchant),
            description: Value(description),
            paymentMethod: Value(paymentMethod),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<List<TransactionTemplate>> templates() =>
      _db.select(_db.transactionTemplates).get();

  Future<void> addAttachment({
    required String transactionId,
    required String filePath,
    String? mimeType,
    int sizeBytes = 0,
  }) async {
    await _db
        .into(_db.transactionAttachments)
        .insert(
          TransactionAttachmentsCompanion.insert(
            id: IdGenerator.newId(),
            transactionId: transactionId,
            filePath: filePath,
            mimeType: Value(mimeType),
            sizeBytes: Value(sizeBytes),
            createdAt: DateTime.now().toUtc(),
          ),
        );
  }

  List<String> decodeTags(String json) {
    try {
      return (jsonDecode(json) as List).cast<String>();
    } catch (_) {
      return const [];
    }
  }
}
