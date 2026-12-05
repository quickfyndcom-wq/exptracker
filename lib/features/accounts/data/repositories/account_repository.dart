import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class AccountRepository {
  AccountRepository(this._db, this._ledger);

  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<Account>> watchActiveAccounts() {
    return (_db.select(_db.accounts)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.isActive.equals(true))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<List<Account>> getActiveAccounts() {
    return (_db.select(_db.accounts)
          ..where((t) => t.archivedAt.isNull())
          ..where((t) => t.isActive.equals(true)))
        .get();
  }

  Future<Account?> getById(String id) {
    return (_db.select(
      _db.accounts,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<String> createAccount({
    required String name,
    required AccountType type,
    required String currency,
    required Money openingBalance,
    required DateTime openingBalanceDate,
    String? bankName,
    String? nickname,
    String? lastFour,
    String countryCode = 'AE',
    int colorValue = 0xFF2F3E9E,
    String iconName = 'account_balance',
    String? notes,
  }) async {
    final trimmedName = name.trim();
    final trimmedBank = bankName?.trim();
    final trimmedNick = nickname?.trim();
    if (trimmedName.isEmpty) {
      throw const ValidationFailure('Account name is required');
    }
    final needsBank = type == AccountType.savings ||
        type == AccountType.current ||
        type == AccountType.salary ||
        type == AccountType.fixedDeposit ||
        type == AccountType.creditCard ||
        type == AccountType.digitalWallet;
    if (needsBank && (trimmedBank == null || trimmedBank.isEmpty)) {
      throw const ValidationFailure('Bank / provider name is required');
    }
    if (lastFour != null &&
        lastFour.isNotEmpty &&
        (lastFour.length != 4 || int.tryParse(lastFour) == null)) {
      throw const ValidationFailure(
        'Last four digits must be exactly 4 numbers',
      );
    }

    final id = IdGenerator.newId();
    final now = DateTime.now().toUtc();
    await _db
        .into(_db.accounts)
        .insert(
          AccountsCompanion.insert(
            id: id,
            name: trimmedName,
            type: type.name,
            bankName: Value(
              trimmedBank == null || trimmedBank.isEmpty ? null : trimmedBank,
            ),
            nickname: Value(
              trimmedNick == null || trimmedNick.isEmpty ? null : trimmedNick,
            ),
            lastFour: Value(lastFour),
            countryCode: Value(countryCode.toUpperCase()),
            currency: currency.toUpperCase(),
            openingBalanceMinor: openingBalance.minorUnits,
            openingBalanceDate: openingBalanceDate.toUtc(),
            currentBalanceMinor: openingBalance.minorUnits,
            colorValue: Value(colorValue),
            iconName: Value(iconName),
            notes: Value(notes),
            createdAt: now,
            updatedAt: now,
          ),
        );

    if (type == AccountType.creditCard) {
      await _db
          .into(_db.creditCards)
          .insert(
            CreditCardsCompanion.insert(
              id: IdGenerator.newId(),
              accountId: id,
              bankName: trimmedBank ?? trimmedName,
              nickname: trimmedNick ?? trimmedName,
              lastFour: Value(lastFour),
              creditLimitMinor: 0,
              outstandingMinor: openingBalance.minorUnits,
              billingDay: 1,
              paymentDueDay: 20,
              currency: currency.toUpperCase(),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    return id;
  }

  Future<void> updateAccount(Account account) async {
    await (_db.update(
      _db.accounts,
    )..where((t) => t.id.equals(account.id))).write(
      AccountsCompanion(
        name: Value(account.name),
        bankName: Value(account.bankName),
        nickname: Value(account.nickname),
        lastFour: Value(account.lastFour),
        countryCode: Value(account.countryCode),
        colorValue: Value(account.colorValue),
        iconName: Value(account.iconName),
        notes: Value(account.notes),
        isActive: Value(account.isActive),
        includeInNetWorth: Value(account.includeInNetWorth),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<List<Transaction>> recentForAccount(String accountId, {int limit = 8}) {
    return (_db.select(_db.transactions)
          ..where((t) => t.archivedAt.isNull())
          ..where(
            (t) =>
                t.accountId.equals(accountId) |
                t.counterAccountId.equals(accountId),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
          ..limit(limit))
        .get();
  }

  Future<void> archiveAccount(String id) async {
    final now = DateTime.now().toUtc();
    await (_db.update(_db.accounts)..where((t) => t.id.equals(id))).write(
      AccountsCompanion(
        isActive: const Value(false),
        archivedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
  }

  Future<String> deposit({
    required String accountId,
    required Money amount,
    required String categoryId,
    String? description,
  }) {
    return _ledger.postIncome(
      operationId: IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      description: description ?? 'Deposit',
    );
  }

  Future<String> withdraw({
    required String accountId,
    required Money amount,
    required String categoryId,
    String? description,
  }) {
    return _ledger.postExpense(
      operationId: IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      description: description ?? 'Withdrawal',
    );
  }

  /// Active cash wallets (optionally filtered by currency).
  Future<List<Account>> getCashAccounts({String? currency}) async {
    final all = await getActiveAccounts();
    return all
        .where((a) => a.type == AccountType.cash.name)
        .where(
          (a) =>
              currency == null ||
              a.currency.toUpperCase() == currency.toUpperCase(),
        )
        .toList();
  }

  /// Bank-like wallets that can fund a cash withdrawal.
  Future<List<Account>> getBankAccountsForCash({String? currency}) async {
    final all = await getActiveAccounts();
    const bankTypes = {
      AccountType.current,
      AccountType.savings,
      AccountType.salary,
      AccountType.digitalWallet,
    };
    return all
        .where((a) => bankTypes.any((t) => t.name == a.type))
        .where((a) => !a.name.contains('(liability)'))
        .where(
          (a) =>
              currency == null ||
              a.currency.toUpperCase() == currency.toUpperCase(),
        )
        .toList();
  }

  /// Create a Cash wallet if none exists for [currency].
  Future<Account> ensureCashAccount({
    required String currency,
    String countryCode = 'AE',
  }) async {
    final existing = await getCashAccounts(currency: currency);
    if (existing.isNotEmpty) return existing.first;
    final id = await createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currency: currency.toUpperCase(),
      countryCode: countryCode,
      openingBalance: Money.zero(currency),
      openingBalanceDate: DateTime.now(),
      colorValue: 0xFFF4B860,
      iconName: 'payments',
      notes: 'Physical cash wallet',
    );
    final created = await getById(id);
    if (created == null) {
      throw const ValidationFailure('Failed to create cash wallet');
    }
    return created;
  }

  /// Top up physical cash without touching a bank (found cash / starting cash).
  Future<String> addCash({
    required String cashAccountId,
    required Money amount,
    String? description,
  }) async {
    if (amount.minorUnits <= 0) {
      throw const ValidationFailure('Enter a cash amount greater than zero');
    }
    final cash = await getById(cashAccountId);
    if (cash == null || cash.type != AccountType.cash.name) {
      throw const ValidationFailure('Select a cash wallet');
    }
    if (cash.currency != amount.currency) {
      throw const ValidationFailure('Cash amount currency must match wallet');
    }
    final next = Money.fromMinor(
      cash.currentBalanceMinor + amount.minorUnits,
      cash.currency,
    );
    return reconcile(
      accountId: cashAccountId,
      actualBalance: next,
      reason: description?.trim().isNotEmpty == true
          ? description!.trim()
          : 'Add cash',
    );
  }

  /// ATM / bank cash withdrawal: deduct bank, credit cash wallet.
  Future<String> withdrawCashFromBank({
    required String bankAccountId,
    required String cashAccountId,
    required Money amount,
    String? description,
    Money? destinationAmount,
    String? exchangeRate,
    DateTime? fxAsOf,
  }) async {
    if (amount.minorUnits <= 0) {
      throw const ValidationFailure('Enter a withdrawal amount greater than zero');
    }
    final bank = await getById(bankAccountId);
    final cash = await getById(cashAccountId);
    if (bank == null) {
      throw const ValidationFailure('Select a bank account');
    }
    if (cash == null || cash.type != AccountType.cash.name) {
      throw const ValidationFailure('Select a cash wallet');
    }
    if (bank.id == cash.id) {
      throw const ValidationFailure('Bank and cash must be different wallets');
    }
    if (bank.currency != amount.currency) {
      throw const ValidationFailure('Amount must match the bank currency');
    }
    if (bank.type == AccountType.cash.name) {
      throw const ValidationFailure('Choose a bank account, not cash');
    }
    final note = description?.trim().isNotEmpty == true
        ? description!.trim()
        : 'Cash withdrawal from ${bank.bankName ?? bank.name}';
    return transfer(
      fromAccountId: bankAccountId,
      toAccountId: cashAccountId,
      amount: amount,
      description: note,
      destinationAmount: destinationAmount,
      exchangeRate: exchangeRate,
      fxAsOf: fxAsOf,
    );
  }

  Future<String> transfer({
    required String fromAccountId,
    required String toAccountId,
    required Money amount,
    Money? fee,
    String? description,
    Money? destinationAmount,
    String? exchangeRate,
    DateTime? fxAsOf,
  }) {
    return _ledger.transfer(
      operationId: IdGenerator.newId(),
      amount: amount,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      fee: fee,
      description: description,
      destinationAmount: destinationAmount,
      exchangeRate: exchangeRate,
      fxAsOf: fxAsOf,
    );
  }

  Future<String> reconcile({
    required String accountId,
    required Money actualBalance,
    required String reason,
  }) {
    return _ledger.adjustBalance(
      operationId: IdGenerator.newId(),
      accountId: accountId,
      newBalance: actualBalance,
      reason: reason,
    );
  }

  Future<Map<String, int>> totalsByCurrency() async {
    final accounts = await getActiveAccounts();
    final map = <String, int>{};
    for (final a in accounts) {
      if (a.type == AccountType.creditCard.name) continue;
      map[a.currency] = (map[a.currency] ?? 0) + a.currentBalanceMinor;
    }
    return map;
  }
}
