import 'dart:convert';

import 'package:drift/drift.dart';

import '../constants/enums.dart';
import '../database/app_database.dart';
import '../errors/failures.dart';
import '../utils/id_generator.dart';
import '../utils/money.dart';

/// Balanced double-entry ledger operations.
/// All multi-entry financial mutations run inside a single Drift transaction.
class LedgerService {
  LedgerService(this._db);

  final AppDatabase _db;

  Future<String> postExpense({
    required String operationId,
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
    String? relatedEntityType,
    String? relatedEntityId,
    bool? isMandatory,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final account = await _requireAccount(accountId);
      if (account.type == AccountType.creditCard.name) {
        return _postCreditCardPurchase(
          operationId: operationId,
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
          isMandatory: isMandatory,
        );
      }

      _assertCurrency(account.currency, amount.currency);
      if (account.currentBalanceMinor < amount.minorUnits) {
        throw const InsufficientBalanceFailure('Insufficient balance');
      }
      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = occurredAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.expense,
        amount: amount,
        occurredAt: when,
        categoryId: categoryId,
        subcategoryId: subcategoryId,
        accountId: accountId,
        merchant: merchant,
        description: description,
        paymentMethod: paymentMethod,
        location: location,
        tags: tags,
        relatedEntityType: relatedEntityType,
        relatedEntityId: relatedEntityId,
        isMandatory: isMandatory,
        now: now,
      );

      await _insertLedgerPair(
        transactionId: txId,
        debitAccountId: accountId, // expense funded from asset (balance down)
        creditAccountId: accountId,
        amount: amount,
        now: now,
        singleAccountExpense: true,
      );

      // For asset accounts: decrease balance.
      await _adjustAccountBalance(accountId, -amount.minorUnits, now);
      await _audit('expense.posted', 'transaction', txId, operationId, null, {
        'amount': amount.minorUnits,
        'accountId': accountId,
      });
      return txId;
    });
  }

  Future<String> postIncome({
    required String operationId,
    required Money amount,
    required String accountId,
    required String categoryId,
    DateTime? occurredAt,
    String? description,
    String? merchant,
    String? paymentMethod,
    String? relatedEntityType,
    String? relatedEntityId,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final account = await _requireAccount(accountId);
      _assertCurrency(account.currency, amount.currency);
      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = occurredAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.income,
        amount: amount,
        occurredAt: when,
        categoryId: categoryId,
        accountId: accountId,
        merchant: merchant,
        paymentMethod: paymentMethod,
        description: description,
        relatedEntityType: relatedEntityType,
        relatedEntityId: relatedEntityId,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: accountId,
              kind: 'debit',
              amountMinor: amount.minorUnits,
              currency: amount.currency,
              createdAt: now,
              memo: const Value('income'),
            ),
          );

      await _adjustAccountBalance(accountId, amount.minorUnits, now);
      await _audit('income.posted', 'transaction', txId, operationId, null, {
        'amount': amount.minorUnits,
      });
      return txId;
    });
  }

  Future<String> transfer({
    required String operationId,
    required Money amount,
    required String fromAccountId,
    required String toAccountId,
    DateTime? occurredAt,
    String? description,
    Money? fee,
    Money? destinationAmount,
    String? exchangeRate,
    DateTime? fxAsOf,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      if (fromAccountId == toAccountId) {
        throw const ValidationFailure('Cannot transfer to the same account');
      }
      final from = await _requireAccount(fromAccountId);
      final to = await _requireAccount(toAccountId);
      _assertCurrency(from.currency, amount.currency);

      final sameCurrency = from.currency == to.currency;
      final credited = sameCurrency
          ? amount
          : (destinationAmount ??
              (throw const ValidationFailure(
                'Cross-currency transfer requires destination amount and rate',
              )));
      if (!sameCurrency) {
        _assertCurrency(to.currency, credited.currency);
        if (exchangeRate == null || exchangeRate.isEmpty) {
          throw const ValidationFailure(
            'Exchange rate is required for cross-currency transfers',
          );
        }
      }

      final totalOut = amount + (fee ?? Money.zero(amount.currency));
      if (from.currentBalanceMinor < totalOut.minorUnits &&
          from.type != AccountType.creditCard.name) {
        throw const InsufficientBalanceFailure('Insufficient balance');
      }

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = occurredAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.transfer,
        amount: amount,
        occurredAt: when,
        accountId: fromAccountId,
        counterAccountId: toAccountId,
        description: description,
        fee: fee,
        exchangeRate: exchangeRate,
        baseAmountMinor: sameCurrency ? null : credited.minorUnits,
        baseCurrency: sameCurrency ? null : credited.currency,
        fxAsOf: fxAsOf,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: fromAccountId,
              kind: 'credit',
              amountMinor: amount.minorUnits,
              currency: amount.currency,
              createdAt: now,
              memo: const Value('transfer_out'),
            ),
          );
      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: toAccountId,
              kind: 'debit',
              amountMinor: credited.minorUnits,
              currency: credited.currency,
              createdAt: now,
              memo: const Value('transfer_in'),
            ),
          );

      await _adjustAccountBalance(fromAccountId, -amount.minorUnits, now);
      await _adjustAccountBalance(toAccountId, credited.minorUnits, now);

      if (fee != null && fee.minorUnits > 0) {
        await _adjustAccountBalance(fromAccountId, -fee.minorUnits, now);
      }

      await _audit('transfer.posted', 'transaction', txId, operationId, null, {
        'from': fromAccountId,
        'to': toAccountId,
        'amount': amount.minorUnits,
      });
      return txId;
    });
  }

  Future<String> adjustBalance({
    required String operationId,
    required String accountId,
    required Money newBalance,
    required String reason,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final account = await _requireAccount(accountId);
      _assertCurrency(account.currency, newBalance.currency);
      final previous = account.currentBalanceMinor;
      final delta = newBalance.minorUnits - previous;
      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.adjustment,
        amount: Money.fromMinor(delta.abs(), newBalance.currency),
        occurredAt: now,
        accountId: accountId,
        description: reason,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: accountId,
              kind: delta >= 0 ? 'debit' : 'credit',
              amountMinor: delta.abs(),
              currency: newBalance.currency,
              createdAt: now,
              memo: Value(reason),
            ),
          );

      await (_db.update(
        _db.accounts,
      )..where((t) => t.id.equals(accountId))).write(
        AccountsCompanion(
          currentBalanceMinor: Value(newBalance.minorUnits),
          updatedAt: Value(now),
        ),
      );

      await _db
          .into(_db.balanceAdjustments)
          .insert(
            BalanceAdjustmentsCompanion.insert(
              id: IdGenerator.newId(),
              accountId: accountId,
              operationId: operationId,
              previousBalanceMinor: previous,
              newBalanceMinor: newBalance.minorUnits,
              deltaMinor: delta,
              reason: reason,
              transactionId: txId,
              createdAt: now,
            ),
          );

      await _audit(
        'balance.adjusted',
        'account',
        accountId,
        operationId,
        {'balance': previous},
        {'balance': newBalance.minorUnits, 'reason': reason},
      );
      return txId;
    });
  }

  Future<String> postLoanDisbursement({
    required String operationId,
    required Money principal,
    required String assetAccountId,
    required String liabilityAccountId,
    DateTime? occurredAt,
    String? loanId,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final asset = await _requireAccount(assetAccountId);
      final liability = await _requireAccount(liabilityAccountId);
      _assertCurrency(asset.currency, principal.currency);
      _assertCurrency(liability.currency, principal.currency);

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = occurredAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.loanDisbursement,
        amount: principal,
        occurredAt: when,
        accountId: assetAccountId,
        counterAccountId: liabilityAccountId,
        relatedEntityType: 'loan',
        relatedEntityId: loanId,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: assetAccountId,
              kind: 'debit',
              amountMinor: principal.minorUnits,
              currency: principal.currency,
              createdAt: now,
              memo: const Value('loan_proceeds'),
            ),
          );
      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: liabilityAccountId,
              kind: 'credit',
              amountMinor: principal.minorUnits,
              currency: principal.currency,
              createdAt: now,
              memo: const Value('loan_liability'),
            ),
          );

      await _adjustAccountBalance(assetAccountId, principal.minorUnits, now);
      // Liability account balance stored as positive outstanding.
      await _adjustAccountBalance(
        liabilityAccountId,
        principal.minorUnits,
        now,
      );
      return txId;
    });
  }

  Future<String> postLoanPayment({
    required String operationId,
    required Money principal,
    required Money interest,
    required Money fee,
    required String paymentAccountId,
    required String liabilityAccountId,
    required String interestCategoryId,
    DateTime? paidAt,
    String? loanId,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final paymentAccount = await _requireAccount(paymentAccountId);
      final total = principal + interest + fee;
      _assertCurrency(paymentAccount.currency, total.currency);

      if (paymentAccount.currentBalanceMinor < total.minorUnits) {
        throw const InsufficientBalanceFailure(
          'Insufficient balance for loan payment',
        );
      }

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = paidAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.loanPayment,
        amount: total,
        occurredAt: when,
        accountId: paymentAccountId,
        counterAccountId: liabilityAccountId,
        categoryId: interest.minorUnits > 0 ? interestCategoryId : null,
        relatedEntityType: 'loan',
        relatedEntityId: loanId,
        now: now,
      );

      // Reduce asset by total payment.
      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: paymentAccountId,
              kind: 'credit',
              amountMinor: total.minorUnits,
              currency: total.currency,
              createdAt: now,
              memo: const Value('loan_payment_out'),
            ),
          );

      if (principal.minorUnits > 0) {
        await _db
            .into(_db.ledgerEntries)
            .insert(
              LedgerEntriesCompanion.insert(
                id: IdGenerator.newId(),
                transactionId: txId,
                accountId: liabilityAccountId,
                kind: 'debit',
                amountMinor: principal.minorUnits,
                currency: principal.currency,
                createdAt: now,
                memo: const Value('principal_reduction'),
              ),
            );
        await _adjustAccountBalance(
          liabilityAccountId,
          -principal.minorUnits,
          now,
        );
      }

      await _adjustAccountBalance(paymentAccountId, -total.minorUnits, now);
      // Interest/fees are expenses but do not create assets — already deducted.
      return txId;
    });
  }

  Future<String> _postCreditCardPurchase({
    required String operationId,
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
    bool? isMandatory,
  }) async {
    final txId = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    final when = occurredAt?.toUtc() ?? now;

    await _insertTransaction(
      id: txId,
      operationId: operationId,
      type: TransactionType.creditCardPurchase,
      amount: amount,
      occurredAt: when,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      accountId: accountId,
      merchant: merchant,
      description: description,
      paymentMethod: paymentMethod ?? 'credit_card',
      location: location,
      tags: tags,
      isMandatory: isMandatory,
      now: now,
    );

    await _db
        .into(_db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: IdGenerator.newId(),
            transactionId: txId,
            accountId: accountId,
            kind: 'credit',
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            createdAt: now,
            memo: const Value('cc_purchase'),
          ),
        );

    // Outstanding liability increases.
    await _adjustAccountBalance(accountId, amount.minorUnits, now);

    final card = await (_db.select(
      _db.creditCards,
    )..where((t) => t.accountId.equals(accountId))).getSingleOrNull();
    if (card != null) {
      await (_db.update(
        _db.creditCards,
      )..where((t) => t.id.equals(card.id))).write(
        CreditCardsCompanion(
          outstandingMinor: Value(card.outstandingMinor + amount.minorUnits),
          updatedAt: Value(now),
        ),
      );
    }
    return txId;
  }

  Future<String> postCreditCardRepayment({
    required String operationId,
    required Money amount,
    required String fundingAccountId,
    required String creditCardAccountId,
    DateTime? paidAt,
    String? creditCardId,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final funding = await _requireAccount(fundingAccountId);
      _assertCurrency(funding.currency, amount.currency);
      if (funding.currentBalanceMinor < amount.minorUnits) {
        throw const InsufficientBalanceFailure('Insufficient balance');
      }

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = paidAt?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.creditCardPayment,
        amount: amount,
        occurredAt: when,
        accountId: fundingAccountId,
        counterAccountId: creditCardAccountId,
        relatedEntityType: 'credit_card',
        relatedEntityId: creditCardId,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: fundingAccountId,
              kind: 'credit',
              amountMinor: amount.minorUnits,
              currency: amount.currency,
              createdAt: now,
              memo: const Value('cc_repayment_out'),
            ),
          );
      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: creditCardAccountId,
              kind: 'debit',
              amountMinor: amount.minorUnits,
              currency: amount.currency,
              createdAt: now,
              memo: const Value('cc_liability_reduction'),
            ),
          );

      await _adjustAccountBalance(fundingAccountId, -amount.minorUnits, now);
      await _adjustAccountBalance(creditCardAccountId, -amount.minorUnits, now);

      if (creditCardId != null) {
        final card = await (_db.select(
          _db.creditCards,
        )..where((t) => t.id.equals(creditCardId))).getSingle();
        final next = (card.outstandingMinor - amount.minorUnits)
            .clamp(0, 1 << 62)
            .toInt();
        await (_db.update(
          _db.creditCards,
        )..where((t) => t.id.equals(creditCardId))).write(
          CreditCardsCompanion(
            outstandingMinor: Value(next),
            updatedAt: Value(now),
          ),
        );
      }
      return txId;
    });
  }

  Future<String> postRemittance({
    required String operationId,
    required Money sendAmount,
    required Money fee,
    required String sendingAccountId,
    required String familySupportCategoryId,
    DateTime? transferDate,
    String? remittanceId,
    String? description,
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final account = await _requireAccount(sendingAccountId);
      final total = sendAmount + fee;
      _assertCurrency(account.currency, total.currency);
      if (account.currentBalanceMinor < total.minorUnits) {
        throw const InsufficientBalanceFailure('Insufficient balance');
      }

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();
      final when = transferDate?.toUtc() ?? now;

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.remittance,
        amount: sendAmount,
        occurredAt: when,
        accountId: sendingAccountId,
        categoryId: familySupportCategoryId,
        description: description ?? 'Family support remittance',
        fee: fee,
        relatedEntityType: 'remittance',
        relatedEntityId: remittanceId,
        now: now,
      );

      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: txId,
              accountId: sendingAccountId,
              kind: 'credit',
              amountMinor: total.minorUnits,
              currency: total.currency,
              createdAt: now,
              memo: const Value('remittance'),
            ),
          );

      await _adjustAccountBalance(sendingAccountId, -total.minorUnits, now);
      return txId;
    });
  }

  Future<String> reverseTransaction({
    required String originalTransactionId,
    required String operationId,
    String reason = 'correction',
  }) {
    return _db.transaction(() async {
      await _ensureUniqueOperation(operationId);
      final original = await (_db.select(
        _db.transactions,
      )..where((t) => t.id.equals(originalTransactionId))).getSingle();
      if (original.status == TransactionStatus.reversed.name) {
        throw const ValidationFailure('Transaction already reversed');
      }

      final entries = await (_db.select(
        _db.ledgerEntries,
      )..where((t) => t.transactionId.equals(originalTransactionId))).get();

      final txId = IdGenerator.newId();
      final now = DateTime.now().toUtc();

      await _insertTransaction(
        id: txId,
        operationId: operationId,
        type: TransactionType.values.byName(original.type),
        amount: Money.fromMinor(original.amountMinor, original.currency),
        occurredAt: now,
        accountId: original.accountId,
        counterAccountId: original.counterAccountId,
        categoryId: original.categoryId,
        description: 'Reversal: $reason',
        now: now,
        status: TransactionStatus.posted,
      );

      for (final entry in entries) {
        final opposite = entry.kind == 'debit' ? 'credit' : 'debit';
        await _db
            .into(_db.ledgerEntries)
            .insert(
              LedgerEntriesCompanion.insert(
                id: IdGenerator.newId(),
                transactionId: txId,
                accountId: entry.accountId,
                kind: opposite,
                amountMinor: entry.amountMinor,
                currency: entry.currency,
                createdAt: now,
                memo: Value('reversal of ${entry.id}'),
              ),
            );

        await _adjustAccountBalance(
          entry.accountId,
          -_balanceDeltaFor(entry),
          now,
        );
      }

      await (_db.update(
        _db.transactions,
      )..where((t) => t.id.equals(originalTransactionId))).write(
        TransactionsCompanion(
          status: Value(TransactionStatus.reversed.name),
          updatedAt: Value(now),
        ),
      );

      await _audit(
        'transaction.reversed',
        'transaction',
        originalTransactionId,
        operationId,
        null,
        {'reversalId': txId, 'reason': reason},
      );
      return txId;
    });
  }

  int _balanceDeltaFor(LedgerEntry entry) {
    // Convention: debit on asset increases; credit decreases.
    // For liability accounts balances are stored as positive outstanding;
    // credit increases outstanding.
    return entry.kind == 'debit' ? entry.amountMinor : -entry.amountMinor;
  }

  Future<void> _ensureUniqueOperation(String operationId) async {
    final existing = await (_db.select(
      _db.transactions,
    )..where((t) => t.operationId.equals(operationId))).getSingleOrNull();
    if (existing != null) {
      throw DuplicateOperationFailure('Duplicate operation: $operationId');
    }
  }

  Future<Account> _requireAccount(String id) async {
    final account = await (_db.select(
      _db.accounts,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (account == null) {
      throw NotFoundFailure('Account not found: $id');
    }
    if (account.archivedAt != null) {
      throw const ValidationFailure('Account is archived');
    }
    return account;
  }

  void _assertCurrency(String accountCurrency, String amountCurrency) {
    if (accountCurrency.toUpperCase() != amountCurrency.toUpperCase()) {
      throw ValidationFailure(
        'Currency mismatch: account $accountCurrency vs ${amountCurrency}',
      );
    }
  }

  Future<void> _adjustAccountBalance(
    String accountId,
    int deltaMinor,
    DateTime now,
  ) async {
    final account = await _requireAccount(accountId);
    await (_db.update(
      _db.accounts,
    )..where((t) => t.id.equals(accountId))).write(
      AccountsCompanion(
        currentBalanceMinor: Value(account.currentBalanceMinor + deltaMinor),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> _insertTransaction({
    required String id,
    required String operationId,
    required TransactionType type,
    required Money amount,
    required DateTime occurredAt,
    required DateTime now,
    String? categoryId,
    String? subcategoryId,
    String? accountId,
    String? counterAccountId,
    String? merchant,
    String? description,
    String? paymentMethod,
    String? location,
    List<String> tags = const [],
    String? relatedEntityType,
    String? relatedEntityId,
    Money? fee,
    String? exchangeRate,
    int? baseAmountMinor,
    String? baseCurrency,
    DateTime? fxAsOf,
    bool? isMandatory,
    TransactionStatus status = TransactionStatus.posted,
  }) {
    return _db
        .into(_db.transactions)
        .insert(
          TransactionsCompanion.insert(
            id: id,
            operationId: operationId,
            type: type.name,
            status: status.name,
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            occurredAt: occurredAt,
            categoryId: Value(categoryId),
            subcategoryId: Value(subcategoryId),
            accountId: Value(accountId),
            counterAccountId: Value(counterAccountId),
            paymentMethod: Value(paymentMethod),
            merchant: Value(merchant),
            description: Value(description),
            location: Value(location),
            tagsJson: Value(jsonEncode(tags)),
            relatedEntityType: Value(relatedEntityType),
            relatedEntityId: Value(relatedEntityId),
            feeMinor: Value(fee?.minorUnits ?? 0),
            feeCurrency: Value(fee?.currency),
            exchangeRate: Value(exchangeRate),
            baseAmountMinor: Value(baseAmountMinor),
            baseCurrency: Value(baseCurrency),
            fxAsOf: Value(fxAsOf),
            isMandatory: Value(isMandatory),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> _insertLedgerPair({
    required String transactionId,
    required String debitAccountId,
    required String creditAccountId,
    required Money amount,
    required DateTime now,
    bool singleAccountExpense = false,
  }) async {
    if (singleAccountExpense) {
      await _db
          .into(_db.ledgerEntries)
          .insert(
            LedgerEntriesCompanion.insert(
              id: IdGenerator.newId(),
              transactionId: transactionId,
              accountId: debitAccountId,
              kind: 'credit',
              amountMinor: amount.minorUnits,
              currency: amount.currency,
              createdAt: now,
              memo: const Value('expense'),
            ),
          );
      return;
    }
    await _db
        .into(_db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: IdGenerator.newId(),
            transactionId: transactionId,
            accountId: debitAccountId,
            kind: 'debit',
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            createdAt: now,
          ),
        );
    await _db
        .into(_db.ledgerEntries)
        .insert(
          LedgerEntriesCompanion.insert(
            id: IdGenerator.newId(),
            transactionId: transactionId,
            accountId: creditAccountId,
            kind: 'credit',
            amountMinor: amount.minorUnits,
            currency: amount.currency,
            createdAt: now,
          ),
        );
  }

  Future<void> _audit(
    String action,
    String entityType,
    String entityId,
    String? operationId,
    Map<String, dynamic>? before,
    Map<String, dynamic>? after,
  ) {
    return _db
        .into(_db.auditLogs)
        .insert(
          AuditLogsCompanion.insert(
            id: IdGenerator.newId(),
            action: action,
            entityType: entityType,
            entityId: entityId,
            beforeJson: Value(before == null ? null : jsonEncode(before)),
            afterJson: Value(after == null ? null : jsonEncode(after)),
            operationId: Value(operationId),
            createdAt: DateTime.now().toUtc(),
          ),
        );
  }
}
