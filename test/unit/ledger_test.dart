import 'package:decimal/decimal.dart';
import 'package:fintrack/core/constants/enums.dart';
import 'package:fintrack/core/database/app_database.dart';
import 'package:fintrack/core/errors/failures.dart';
import 'package:fintrack/core/services/ledger_service.dart';
import 'package:fintrack/core/utils/id_generator.dart';
import 'package:fintrack/core/utils/money.dart';
import 'package:fintrack/features/accounts/data/repositories/account_repository.dart';
import 'package:fintrack/features/loans/data/repositories/loan_repository.dart';
import 'package:fintrack/features/transactions/data/repositories/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LedgerService ledger;
  late AccountRepository accounts;
  late TransactionRepository txs;
  late LoanRepository loans;

  setUp(() async {
    db = AppDatabase.memory();
    ledger = LedgerService(db);
    accounts = AccountRepository(db, ledger);
    txs = TransactionRepository(db, ledger);
    loans = LoanRepository(db, ledger);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> expenseCategory() async {
    final cats = await txs.expenseCategories();
    return cats.first.id;
  }

  Future<String> incomeCategory() async {
    final cats = await txs.incomeCategories();
    return cats.first.id;
  }

  test('records income and expense and updates balances', () async {
    final id = await accounts.createAccount(
      name: 'Salary',
      type: AccountType.salary,
      currency: 'AED',
      openingBalance: Money.fromMajorString('1000', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    await txs.addIncome(
      amount: Money.fromMajorString('500', 'AED'),
      accountId: id,
      categoryId: await incomeCategory(),
      operationId: 'inc-1',
    );
    await txs.addExpense(
      amount: Money.fromMajorString('200', 'AED'),
      accountId: id,
      categoryId: await expenseCategory(),
      operationId: 'exp-1',
    );
    final account = await accounts.getById(id);
    expect(account!.currentBalanceMinor, 130000);
  });

  test('transfers between accounts are not expenses', () async {
    final a = await accounts.createAccount(
      name: 'A',
      type: AccountType.savings,
      currency: 'AED',
      openingBalance: Money.fromMajorString('500', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    final b = await accounts.createAccount(
      name: 'B',
      type: AccountType.cash,
      currency: 'AED',
      openingBalance: Money.zero('AED'),
      openingBalanceDate: DateTime.now(),
    );
    await accounts.transfer(
      fromAccountId: a,
      toAccountId: b,
      amount: Money.fromMajorString('100', 'AED'),
    );
    expect((await accounts.getById(a))!.currentBalanceMinor, 40000);
    expect((await accounts.getById(b))!.currentBalanceMinor, 10000);
    final posted = await db.select(db.transactions).get();
    expect(posted.single.type, TransactionType.transfer.name);
  });

  test('prevents duplicate operations', () async {
    final id = await accounts.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currency: 'AED',
      openingBalance: Money.fromMajorString('100', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    final categoryId = await expenseCategory();
    const op = 'dup-op-1';
    await ledger.postExpense(
      operationId: op,
      amount: Money.fromMajorString('10', 'AED'),
      accountId: id,
      categoryId: categoryId,
    );
    await expectLater(
      ledger.postExpense(
        operationId: op,
        amount: Money.fromMajorString('10', 'AED'),
        accountId: id,
        categoryId: categoryId,
      ),
      throwsA(isA<DuplicateOperationFailure>()),
    );
  });

  test('insufficient balance fails expense', () async {
    final id = await accounts.createAccount(
      name: 'Cash',
      type: AccountType.cash,
      currency: 'AED',
      openingBalance: Money.fromMajorString('5', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    await expectLater(
      ledger.postExpense(
        operationId: IdGenerator.newId(),
        amount: Money.fromMajorString('20', 'AED'),
        accountId: id,
        categoryId: await expenseCategory(),
      ),
      throwsA(isA<InsufficientBalanceFailure>()),
    );
  });

  test('loan disbursement increases asset and liability', () async {
    final asset = await accounts.createAccount(
      name: 'Bank',
      type: AccountType.current,
      currency: 'AED',
      openingBalance: Money.zero('AED'),
      openingBalanceDate: DateTime.now(),
    );
    final loanId = await loans.createLoan(
      name: 'Personal',
      lender: 'Bank',
      loanType: LoanType.personal,
      principal: Money.fromMajorString('1000', 'AED'),
      annualRatePercent: Decimal.zero,
      method: InterestMethod.zeroInterest,
      startDate: DateTime(2024, 1, 1),
      durationMonths: 4,
      paymentDueDay: 1,
      disburseToAccount: true,
      assetAccountId: asset,
    );
    expect(loanId, isNotEmpty);
    expect((await accounts.getById(asset))!.currentBalanceMinor, 100000);
    final loan = await loans.getById(loanId);
    expect(loan!.outstandingPrincipalMinor, 100000);
    final installments = await loans.installments(loanId);
    expect(installments.length, 4);
  });

  test('loan payment reduces principal and blocks duplicates', () async {
    final asset = await accounts.createAccount(
      name: 'Bank',
      type: AccountType.current,
      currency: 'AED',
      openingBalance: Money.fromMajorString('5000', 'AED'),
      openingBalanceDate: DateTime.now(),
    );
    final loanId = await loans.createLoan(
      name: 'Car',
      lender: 'Bank',
      loanType: LoanType.car,
      principal: Money.fromMajorString('1200', 'AED'),
      annualRatePercent: Decimal.parse('12'),
      method: InterestMethod.reducingBalance,
      startDate: DateTime(2024, 1, 1),
      durationMonths: 12,
      paymentDueDay: 1,
      disburseToAccount: true,
      assetAccountId: asset,
    );
    final inst = (await loans.installments(loanId)).first;
    final interestCat = await expenseCategory();
    await loans.payInstallment(
      loanId: loanId,
      installmentId: inst.id,
      paymentAccountId: asset,
      interestCategoryId: interestCat,
    );
    final updated = await loans.getById(loanId);
    expect(updated!.outstandingPrincipalMinor, lessThan(120000));
    await expectLater(
      loans.payInstallment(
        loanId: loanId,
        installmentId: inst.id,
        paymentAccountId: asset,
        interestCategoryId: interestCat,
      ),
      throwsA(isA<DuplicateOperationFailure>()),
    );
  });
}
