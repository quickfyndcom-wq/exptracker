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

  /// Mark unpaid EMIs as dueToday / overdue from calendar dates.
  Future<void> refreshInstallmentStatuses({String? loanId}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rows = await (_db.select(_db.loanInstallments)
          ..where(
            (t) => t.status.isNotIn([
              PaymentOccurrenceStatus.paid.name,
              PaymentOccurrenceStatus.partiallyPaid.name,
            ]),
          ))
        .get();
    for (final row in rows) {
      if (loanId != null && row.loanId != loanId) continue;
      final local = row.dueDate.toLocal();
      final due = DateTime(local.year, local.month, local.day);
      final next = due.isBefore(today)
          ? PaymentOccurrenceStatus.overdue.name
          : due.isAtSameMomentAs(today)
              ? PaymentOccurrenceStatus.dueToday.name
              : PaymentOccurrenceStatus.upcoming.name;
      if (next == row.status) continue;
      await (_db.update(_db.loanInstallments)
            ..where((t) => t.id.equals(row.id)))
          .write(
        LoanInstallmentsCompanion(
          status: Value(next),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
    }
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
    await _db
        .into(_db.accounts)
        .insert(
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
              dueDay: paymentDueDay,
            ),
            InterestMethod.flatRate => FinancialMath.flatSchedule(
              principal: principal,
              annualRatePercent: annualRatePercent,
              tenureMonths: durationMonths,
              startDate: startDate,
              dueDay: paymentDueDay,
            ),
            InterestMethod.zeroInterest ||
            InterestMethod.manual => FinancialMath.zeroInterestSchedule(
              principal: principal,
              tenureMonths: durationMonths,
              startDate: startDate,
              dueDay: paymentDueDay,
            ),
          };

    final emi = schedule.isEmpty
        ? Money.zero(principal.currency)
        : schedule.first.payment;

    final loanId = IdGenerator.newId();
    await _db
        .into(_db.loans)
        .insert(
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
            processingFeesMinor: Value(processingFees?.minorUnits ?? 0),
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
      await _db
          .into(_db.loanInstallments)
          .insert(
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
      await (_db.update(
        _db.accounts,
      )..where((t) => t.id.equals(liabilityId))).write(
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
    final inst = await (_db.select(
      _db.loanInstallments,
    )..where((t) => t.id.equals(installmentId))).getSingle();
    if (inst.status == PaymentOccurrenceStatus.paid.name) {
      throw const DuplicateOperationFailure('Installment already paid');
    }

    final remainingPrincipal = inst.principalMinor - inst.paidPrincipalMinor;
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

    final op =
        'loan-pay:${inst.occurrenceKey}:${principal.minorUnits}-'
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
    await _db
        .into(_db.loanPayments)
        .insert(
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
    final fully =
        paidP >= inst.principalMinor &&
        paidI >= inst.interestMinor &&
        paidF >= inst.feeMinor;

    await (_db.update(
      _db.loanInstallments,
    )..where((t) => t.id.equals(installmentId))).write(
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

    final outstanding = (loan.outstandingPrincipalMinor - principal.minorUnits)
        .clamp(0, 1 << 62)
        .toInt();
    await (_db.update(_db.loans)..where((t) => t.id.equals(loanId))).write(
      LoansCompanion(
        outstandingPrincipalMinor: Value(outstanding),
        status: Value(outstanding == 0 ? LoanStatus.paidOff.name : loan.status),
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
    await _db
        .into(_db.loanPayments)
        .insert(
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
    final outstanding = (loan.outstandingPrincipalMinor - amount.minorUnits)
        .clamp(0, 1 << 62)
        .toInt();
    await (_db.update(_db.loans)..where((t) => t.id.equals(loanId))).write(
      LoansCompanion(
        outstandingPrincipalMinor: Value(outstanding),
        status: Value(outstanding == 0 ? LoanStatus.paidOff.name : loan.status),
        updatedAt: Value(now),
      ),
    );
    return txId;
  }

  /// Soft-delete (archive) — removes loan from the list in one step.
  Future<void> deleteLoan(String loanId) async {
    final now = DateTime.now().toUtc();
    final n = await (_db.update(_db.loans)..where((t) => t.id.equals(loanId)))
        .write(
      LoansCompanion(
        archivedAt: Value(now),
        status: Value(LoanStatus.cancelled.name),
        updatedAt: Value(now),
      ),
    );
    if (n == 0) throw const ValidationFailure('Loan not found');
  }
}
