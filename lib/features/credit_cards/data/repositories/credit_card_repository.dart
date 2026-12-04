import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class CreditCardRepository {
  CreditCardRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<CreditCard>> watchCards() {
    return (_db.select(
      _db.creditCards,
    )..where((t) => t.archivedAt.isNull())).watch();
  }

  Future<CreditCard?> getById(String id) => (_db.select(
    _db.creditCards,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> updateCard(CreditCard card) async {
    await (_db.update(
      _db.creditCards,
    )..where((t) => t.id.equals(card.id))).write(
      CreditCardsCompanion(
        bankName: Value(card.bankName),
        nickname: Value(card.nickname),
        lastFour: Value(card.lastFour),
        creditLimitMinor: Value(card.creditLimitMinor),
        statementBalanceMinor: Value(card.statementBalanceMinor),
        minimumPaymentMinor: Value(card.minimumPaymentMinor),
        billingDay: Value(card.billingDay),
        paymentDueDay: Value(card.paymentDueDay),
        interestRate: Value(card.interestRate),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  double utilization(CreditCard card) {
    if (card.creditLimitMinor <= 0) return 0;
    return card.outstandingMinor / card.creditLimitMinor;
  }

  int availableCredit(CreditCard card) =>
      (card.creditLimitMinor - card.outstandingMinor).clamp(0, 1 << 62);

  Future<String> purchase({
    required String accountId,
    required Money amount,
    required String categoryId,
    String? merchant,
    String? description,
  }) {
    return _ledger.postExpense(
      operationId: IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      merchant: merchant,
      description: description,
      paymentMethod: 'credit_card',
    );
  }

  Future<String> repay({
    required String creditCardId,
    required String fundingAccountId,
    required Money amount,
  }) async {
    final card = await getById(creditCardId);
    if (card == null) throw StateError('Card not found');
    return _ledger.postCreditCardRepayment(
      operationId: IdGenerator.newId(),
      amount: amount,
      fundingAccountId: fundingAccountId,
      creditCardAccountId: card.accountId,
      creditCardId: creditCardId,
    );
  }
}
