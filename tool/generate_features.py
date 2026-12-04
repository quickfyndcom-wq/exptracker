#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w(
    "lib/features/transactions/data/repositories/transaction_repository.dart",
    r'''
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
    if (from != null && to != null) {
      q.where((t) => t.occurredAt.isBetweenValues(from, to));
    }
    var rows = await q.get();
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

  Future<Transaction?> getById(String id) =>
      (_db.select(_db.transactions)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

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
  }) {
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
    );
  }

  Future<String> addIncome({
    required Money amount,
    required String accountId,
    required String categoryId,
    DateTime? occurredAt,
    String? description,
    String? operationId,
  }) {
    return _ledger.postIncome(
      operationId: operationId ?? IdGenerator.newId(),
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      occurredAt: occurredAt,
      description: description,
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
    await _db.into(_db.transactionTemplates).insert(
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
    await _db.into(_db.transactionAttachments).insert(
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
''',
)

w(
    "lib/features/loans/data/repositories/loan_repository.dart",
    r'''
import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/ledger_service.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';

class LoanRepository {
  LoanRepository(this._db, this._ledger);
  final AppDatabase _db;
  final LedgerService _ledger;

  Stream<List<Loan>> watchLoans() {
    return (_db.select(_db.loans)
          ..where((t) => t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Future<Loan?> getById(String id) =>
      (_db.select(_db.loans)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<LoanInstallment>> installments(String loanId) {
    return (_db.select(_db.loanInstallments)
          ..where((t) => t.loanId.equals(loanId))
          ..orderBy([(t) => OrderingTerm.asc(t.installmentNumber)]))
        .get();
  }

  Future<String> createLoan({
    required String name,
    required String lender,
    required LoanType loanType,
    required Money principal,
    required Decimal annualRatePercent,
    required InterestMethod method,
    required DateTime startDate,
    required int durationMonths,
    required int paymentDueDay,
    String? paymentAccountId,
    Money? processingFees,
    String? notes,
    bool useManualSchedule = false,
    List<AmortizationRow>? manualRows,
    bool disburseToAccount = true,
    String? assetAccountId,
  }) async {
    if (durationMonths <= 0) {
      throw const ValidationFailure('Duration must be positive');
    }
    final now = DateTime.now().toUtc();
    final liabilityId = IdGenerator.newId();
    await _db.into(_db.accounts).insert(
          AccountsCompanion.insert(
            id: liabilityId,
            name: '$name (liability)',
            type: AccountType.other.name,
            currency: principal.currency,
            openingBalanceMinor: 0,
            openingBalanceDate: startDate.toUtc(),
            currentBalanceMinor: 0,
            iconName: const Value('account_balance_wallet'),
            notes: const Value('Loan liability account'),
            includeInNetWorth: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final schedule = useManualSchedule && manualRows != null
        ? manualRows
        : switch (method) {
            InterestMethod.reducingBalance => FinancialMath.reducingSchedule(
                principal: principal,
                annualRatePercent: annualRatePercent,
                tenureMonths: durationMonths,
                startDate: startDate,
              ),
            InterestMethod.flatRate => FinancialMath.flatSchedule(
                principal: principal,
                annualRatePercent: annualRatePercent,
                tenureMonths: durationMonths,
                startDate: startDate,
              ),
            InterestMethod.zeroInterest || InterestMethod.manual =>
              FinancialMath.zeroInterestSchedule(
                principal: principal,
                tenureMonths: durationMonths,
                startDate: startDate,
              ),
          };

    final emi = schedule.isEmpty
        ? Money.zero(principal.currency)
        : schedule.first.payment;

    final loanId = IdGenerator.newId();
    await _db.into(_db.loans).insert(
          LoansCompanion.insert(
            id: loanId,
            name: name,
            lender: lender,
            loanType: loanType.name,
            originalPrincipalMinor: principal.minorUnits,
            outstandingPrincipalMinor: principal.minorUnits,
            currency: principal.currency,
            interestRate: annualRatePercent.toString(),
            interestMethod: method.name,
            startDate: startDate.toUtc(),
            durationMonths: durationMonths,
            monthlyEmiMinor: emi.minorUnits,
            paymentDueDay: paymentDueDay,
            installmentCount: schedule.length,
            paymentAccountId: Value(paymentAccountId),
            processingFeesMinor:
                Value(processingFees?.minorUnits ?? 0),
            status: LoanStatus.active.name,
            useManualSchedule: Value(useManualSchedule),
            notes: Value(notes),
            liabilityAccountId: liabilityId,
            createdAt: now,
            updatedAt: now,
          ),
        );

    for (final row in schedule) {
      final key = FinDateUtils.occurrenceKey(loanId, row.dueDate);
      await _db.into(_db.loanInstallments).insert(
            LoanInstallmentsCompanion.insert(
              id: IdGenerator.newId(),
              loanId: loanId,
              installmentNumber: row.installmentNumber,
              dueDate: row.dueDate.toUtc(),
              paymentMinor: row.payment.minorUnits,
              principalMinor: row.principal.minorUnits,
              interestMinor: row.interest.minorUnits,
              status: PaymentOccurrenceStatus.upcoming.name,
              occurrenceKey: key,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    if (disburseToAccount && assetAccountId != null) {
      await _ledger.postLoanDisbursement(
        operationId: 'loan-disburse:$loanId',
        principal: principal,
        assetAccountId: assetAccountId,
        liabilityAccountId: liabilityId,
        occurredAt: startDate,
        loanId: loanId,
      );
    } else {
      // Liability only (existing loan onboarding).
      await (_db.update(_db.accounts)..where((t) => t.id.equals(liabilityId)))
          .write(
        AccountsCompanion(
          currentBalanceMinor: Value(principal.minorUnits),
          openingBalanceMinor: Value(principal.minorUnits),
          updatedAt: Value(now),
        ),
      );
    }
    return loanId;
  }

  Future<String> payInstallment({
    required String loanId,
    required String installmentId,
    required String paymentAccountId,
    required String interestCategoryId,
    Money? overrideTotal,
    bool allowPartial = false,
  }) async {
    final loan = await getById(loanId);
    if (loan == null) throw const NotFoundFailure('Loan not found');
    final inst = await (_db.select(_db.loanInstallments)
          ..where((t) => t.id.equals(installmentId)))
        .getSingle();
    if (inst.status == PaymentOccurrenceStatus.paid.name) {
      throw const DuplicateOperationFailure('Installment already paid');
    }

    final remainingPrincipal =
        inst.principalMinor - inst.paidPrincipalMinor;
    final remainingInterest = inst.interestMinor - inst.paidInterestMinor;
    final remainingFee = inst.feeMinor - inst.paidFeeMinor;
    var principal = Money.fromMinor(remainingPrincipal, loan.currency);
    var interest = Money.fromMinor(remainingInterest, loan.currency);
    var fee = Money.fromMinor(remainingFee, loan.currency);

    if (overrideTotal != null && allowPartial) {
      var left = overrideTotal.minorUnits;
      final p = left > principal.minorUnits ? principal.minorUnits : left;
      left -= p;
      final i = left > interest.minorUnits ? interest.minorUnits : left;
      left -= i;
      final f = left > fee.minorUnits ? fee.minorUnits : left;
      principal = Money.fromMinor(p, loan.currency);
      interest = Money.fromMinor(i, loan.currency);
      fee = Money.fromMinor(f, loan.currency);
    }

    final op = 'loan-pay:${inst.occurrenceKey}:${principal.minorUnits}-'
        '${interest.minorUnits}-${fee.minorUnits}';
    final txId = await _ledger.postLoanPayment(
      operationId: op,
      principal: principal,
      interest: interest,
      fee: fee,
      paymentAccountId: paymentAccountId,
      liabilityAccountId: loan.liabilityAccountId,
      interestCategoryId: interestCategoryId,
      loanId: loanId,
    );

    final now = DateTime.now().toUtc();
    await _db.into(_db.loanPayments).insert(
          LoanPaymentsCompanion.insert(
            id: IdGenerator.newId(),
            loanId: loanId,
            installmentId: Value(installmentId),
            operationId: op,
            totalPaidMinor:
                principal.minorUnits + interest.minorUnits + fee.minorUnits,
            principalMinor: principal.minorUnits,
            interestMinor: interest.minorUnits,
            feeMinor: Value(fee.minorUnits),
            currency: loan.currency,
            paymentAccountId: paymentAccountId,
            transactionId: txId,
            paidAt: now,
            createdAt: now,
          ),
        );

    final paidP = inst.paidPrincipalMinor + principal.minorUnits;
    final paidI = inst.paidInterestMinor + interest.minorUnits;
    final paidF = inst.paidFeeMinor + fee.minorUnits;
    final fully = paidP >= inst.principalMinor &&
        paidI >= inst.interestMinor &&
        paidF >= inst.feeMinor;

    await (_db.update(_db.loanInstallments)
          ..where((t) => t.id.equals(installmentId)))
        .write(
      LoanInstallmentsCompanion(
        paidPrincipalMinor: Value(paidP),
        paidInterestMinor: Value(paidI),
        paidFeeMinor: Value(paidF),
        status: Value(
          fully
              ? PaymentOccurrenceStatus.paid.name
              : PaymentOccurrenceStatus.partiallyPaid.name,
        ),
        updatedAt: Value(now),
      ),
    );

    final outstanding =
        (loan.outstandingPrincipalMinor - principal.minorUnits)
            .clamp(0, 1 << 62)
            .toInt();
    await (_db.update(_db.loans)..where((t) => t.id.equals(loanId))).write(
      LoansCompanion(
        outstandingPrincipalMinor: Value(outstanding),
        status: Value(
          outstanding == 0 ? LoanStatus.paidOff.name : loan.status,
        ),
        updatedAt: Value(now),
      ),
    );
    return txId;
  }

  Future<String> extraPrincipalPayment({
    required String loanId,
    required Money amount,
    required String paymentAccountId,
    required String interestCategoryId,
  }) async {
    final loan = await getById(loanId);
    if (loan == null) throw const NotFoundFailure('Loan not found');
    final op = IdGenerator.newId();
    final txId = await _ledger.postLoanPayment(
      operationId: op,
      principal: amount,
      interest: Money.zero(amount.currency),
      fee: Money.zero(amount.currency),
      paymentAccountId: paymentAccountId,
      liabilityAccountId: loan.liabilityAccountId,
      interestCategoryId: interestCategoryId,
      loanId: loanId,
    );
    final now = DateTime.now().toUtc();
    await _db.into(_db.loanPayments).insert(
          LoanPaymentsCompanion.insert(
            id: IdGenerator.newId(),
            loanId: loanId,
            operationId: op,
            totalPaidMinor: amount.minorUnits,
            principalMinor: amount.minorUnits,
            interestMinor: 0,
            currency: loan.currency,
            paymentAccountId: paymentAccountId,
            transactionId: txId,
            isExtraPrincipal: const Value(true),
            paidAt: now,
            createdAt: now,
          ),
        );
    final outstanding =
        (loan.outstandingPrincipalMinor - amount.minorUnits)
            .clamp(0, 1 << 62)
            .toInt();
    await (_db.update(_db.loans)..where((t) => t.id.equals(loanId))).write(
      LoansCompanion(
        outstandingPrincipalMinor: Value(outstanding),
        status: Value(
          outstanding == 0 ? LoanStatus.paidOff.name : loan.status,
        ),
        updatedAt: Value(now),
      ),
    );
    return txId;
  }
}
''',
)

w(
    "lib/features/onboarding/data/repositories/onboarding_repository.dart",
    r'''
import 'package:drift/drift.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/security/security_service.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/utils/money.dart';
import '../../../accounts/data/repositories/account_repository.dart';

class OnboardingData {
  OnboardingData({
    required this.name,
    required this.countryCode,
    required this.primaryCurrency,
    required this.secondaryCurrency,
    this.monthlySalary,
    this.salaryDay,
    this.cashBalance,
    this.bankAccounts = const [],
    this.existingLoans = const [],
    this.creditCards = const [],
    this.monthlyFamilySupport,
    this.monthlySavingsTarget,
    this.pin,
    this.enableBiometric = false,
  });

  final String name;
  final String countryCode;
  final String primaryCurrency;
  final String secondaryCurrency;
  final Money? monthlySalary;
  final int? salaryDay;
  final Money? cashBalance;
  final List<SeedAccount> bankAccounts;
  final List<SeedLoan> existingLoans;
  final List<SeedCard> creditCards;
  final Money? monthlyFamilySupport;
  final Money? monthlySavingsTarget;
  final String? pin;
  final bool enableBiometric;
}

class SeedAccount {
  SeedAccount({
    required this.name,
    required this.type,
    required this.balance,
    this.bankName,
    this.lastFour,
  });
  final String name;
  final AccountType type;
  final Money balance;
  final String? bankName;
  final String? lastFour;
}

class SeedLoan {
  SeedLoan({
    required this.name,
    required this.lender,
    required this.outstanding,
  });
  final String name;
  final String lender;
  final Money outstanding;
}

class SeedCard {
  SeedCard({
    required this.nickname,
    required this.bankName,
    required this.outstanding,
    this.lastFour,
    this.limit,
  });
  final String nickname;
  final String bankName;
  final Money outstanding;
  final String? lastFour;
  final Money? limit;
}

class OnboardingRepository {
  OnboardingRepository(this._db, this._accounts, this._security);
  final AppDatabase _db;
  final AccountRepository _accounts;
  final SecurityService _security;

  Future<bool> isComplete() async {
    final profile = await (_db.select(_db.userProfiles)
          ..where((t) => t.onboardingCompleted.equals(true)))
        .getSingleOrNull();
    return profile != null;
  }

  Future<UserProfile?> currentProfile() {
    return (_db.select(_db.userProfiles)
          ..where((t) => t.archivedAt.isNull())
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> complete(OnboardingData data) async {
    final now = DateTime.now().toUtc();
    final profileId = IdGenerator.newId();
    await _db.into(_db.userProfiles).insert(
          UserProfilesCompanion.insert(
            id: profileId,
            name: data.name.trim(),
            countryCode: data.countryCode,
            primaryCurrency: data.primaryCurrency,
            secondaryCurrency: data.secondaryCurrency,
            monthlySalaryMinor:
                Value(data.monthlySalary?.minorUnits ?? 0),
            salaryDay: Value(data.salaryDay),
            monthlyFamilySupportMinor:
                Value(data.monthlyFamilySupport?.minorUnits ?? 0),
            monthlySavingsTargetMinor:
                Value(data.monthlySavingsTarget?.minorUnits ?? 0),
            onboardingCompleted: const Value(true),
            createdAt: now,
            updatedAt: now,
          ),
        );

    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'primary_currency',
            value: data.primaryCurrency,
            updatedAt: now,
          ),
        );
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'secondary_currency',
            value: data.secondaryCurrency,
            updatedAt: now,
          ),
        );

    if (data.cashBalance != null) {
      await _accounts.createAccount(
        name: 'Cash',
        type: AccountType.cash,
        currency: data.primaryCurrency,
        openingBalance: data.cashBalance!,
        openingBalanceDate: now,
        iconName: 'payments',
      );
    }

    for (final a in data.bankAccounts) {
      await _accounts.createAccount(
        name: a.name,
        type: a.type,
        currency: a.balance.currency,
        openingBalance: a.balance,
        openingBalanceDate: now,
        bankName: a.bankName,
        lastFour: a.lastFour,
      );
    }

    for (final c in data.creditCards) {
      final accountId = await _accounts.createAccount(
        name: c.nickname,
        type: AccountType.creditCard,
        currency: c.outstanding.currency,
        openingBalance: c.outstanding,
        openingBalanceDate: now,
        bankName: c.bankName,
        lastFour: c.lastFour,
        iconName: 'credit_card',
      );
      final card = await (_db.select(_db.creditCards)
            ..where((t) => t.accountId.equals(accountId)))
          .getSingleOrNull();
      if (card != null && c.limit != null) {
        await (_db.update(_db.creditCards)..where((t) => t.id.equals(card.id)))
            .write(
          CreditCardsCompanion(
            creditLimitMinor: Value(c.limit!.minorUnits),
            updatedAt: Value(now),
          ),
        );
      }
    }

    // Existing loans as liabilities without disbursement.
    for (final loan in data.existingLoans) {
      final liabilityId = IdGenerator.newId();
      await _db.into(_db.accounts).insert(
            AccountsCompanion.insert(
              id: liabilityId,
              name: '${loan.name} (liability)',
              type: AccountType.other.name,
              currency: loan.outstanding.currency,
              openingBalanceMinor: loan.outstanding.minorUnits,
              openingBalanceDate: now,
              currentBalanceMinor: loan.outstanding.minorUnits,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _db.into(_db.loans).insert(
            LoansCompanion.insert(
              id: IdGenerator.newId(),
              name: loan.name,
              lender: loan.lender,
              loanType: LoanType.other.name,
              originalPrincipalMinor: loan.outstanding.minorUnits,
              outstandingPrincipalMinor: loan.outstanding.minorUnits,
              currency: loan.outstanding.currency,
              interestRate: '0',
              interestMethod: InterestMethod.zeroInterest.name,
              startDate: now,
              durationMonths: 1,
              monthlyEmiMinor: loan.outstanding.minorUnits,
              paymentDueDay: now.day,
              installmentCount: 1,
              status: LoanStatus.active.name,
              liabilityAccountId: liabilityId,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }

    if (data.pin != null && data.pin!.isNotEmpty) {
      await _security.setPin(data.pin!);
      await _security.setBiometricEnabled(data.enableBiometric);
      await _security.setLocked(false);
    }
  }
}
''',
)

print("features repos ok")
