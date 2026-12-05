import 'package:drift/drift.dart';

/// User profile created during onboarding.
class UserProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get countryCode => text().withLength(min: 2, max: 3)();
  TextColumn get primaryCurrency => text().withLength(min: 3, max: 3)();
  TextColumn get secondaryCurrency => text().withLength(min: 3, max: 3)();
  IntColumn get monthlySalaryMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get salaryDay => integer().nullable()();
  IntColumn get monthlyFamilySupportMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get monthlySavingsTargetMinor =>
      integer().withDefault(const Constant(0))();
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get type => text()(); // AccountType name
  TextColumn get bankName => text().nullable()();
  TextColumn get nickname => text().nullable()();
  TextColumn get lastFour => text().nullable()();
  TextColumn get countryCode =>
      text().withLength(min: 2, max: 3).withDefault(const Constant('AE'))();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  IntColumn get openingBalanceMinor => integer()();
  DateTimeColumn get openingBalanceDate => dateTime()();
  IntColumn get currentBalanceMinor => integer()();
  IntColumn get colorValue =>
      integer().withDefault(const Constant(0xFF2F3E9E))();
  TextColumn get iconName =>
      text().withDefault(const Constant('account_balance'))();
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get includeInNetWorth =>
      boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get parentId => text().nullable().references(Categories, #id)();
  TextColumn get kind => text()(); // expense | income
  TextColumn get iconName => text().withDefault(const Constant('category'))();
  IntColumn get colorValue =>
      integer().withDefault(const Constant(0xFF0F9F6E))();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  BoolColumn get isMandatory => boolean().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Recurring or standing income sources (salary, business, freelance, etc.).
class IncomeSources extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get category => text()(); // IncomeSourceCategory
  TextColumn get frequency => text()(); // monthly | yearly
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  IntColumn get paymentDay => integer().nullable()();
  TextColumn get receivingAccountId =>
      text().nullable().references(Accounts, #id)();
  TextColumn get description => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Persisted debt payoff plans for avalanche/snowball strategies.
class DebtPayoffPlans extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get strategy => text()(); // avalanche | snowball
  IntColumn get targetMonths => integer()();
  IntColumn get monthlyBudgetMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get debtIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get scheduleJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get operationId => text().unique()();
  TextColumn get type => text()();
  TextColumn get status => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get occurredAt => dateTime()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get subcategoryId =>
      text().nullable().references(Categories, #id)();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  TextColumn get counterAccountId =>
      text().nullable().references(Accounts, #id)();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get merchant => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get location => text().nullable()();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  TextColumn get recurringRuleId => text().nullable()();
  TextColumn get relatedEntityType => text().nullable()();
  TextColumn get relatedEntityId => text().nullable()();
  IntColumn get feeMinor => integer().withDefault(const Constant(0))();
  TextColumn get feeCurrency => text().nullable()();
  TextColumn get exchangeRate => text().nullable()(); // Decimal string
  IntColumn get baseAmountMinor => integer().nullable()();
  TextColumn get baseCurrency => text().nullable()();
  DateTimeColumn get fxAsOf => dateTime().nullable()();
  BoolColumn get isMandatory => boolean().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Double-entry ledger lines. Sum of signed minor units per transaction must be 0
/// within a single currency group (FX differences recorded explicitly).
class LedgerEntries extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId =>
      text().references(Transactions, #id, onDelete: KeyAction.cascade)();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get kind => text()(); // debit | credit
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get memo => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class TransactionAttachments extends Table {
  TextColumn get id => text()();
  TextColumn get transactionId =>
      text().references(Transactions, #id, onDelete: KeyAction.cascade)();
  TextColumn get filePath => text()();
  TextColumn get mimeType => text().nullable()();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  TextColumn get ocrRawJson => text().nullable()();
  IntColumn get ocrAmountMinor => integer().nullable()();
  DateTimeColumn get ocrDate => dateTime().nullable()();
  TextColumn get ocrMerchant => text().nullable()();
  BoolColumn get ocrConfirmed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class TransactionTemplates extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get accountId => text().nullable()();
  TextColumn get merchant => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get paymentMethod => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class SalarySchedules extends Table {
  TextColumn get id => text()();
  TextColumn get employerName => text()();
  IntColumn get grossSalaryMinor => integer()();
  IntColumn get deductionsMinor => integer().withDefault(const Constant(0))();
  IntColumn get netSalaryMinor => integer()();
  TextColumn get currency => text()();
  IntColumn get salaryDay => integer()();
  TextColumn get receivingAccountId => text().references(Accounts, #id)();
  TextColumn get frequency => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class IncomeRecords extends Table {
  TextColumn get id => text()();
  TextColumn get scheduleId =>
      text().nullable().references(SalarySchedules, #id)();
  TextColumn get incomeType => text()();
  TextColumn get status => text()(); // expected | received | skipped
  IntColumn get expectedAmountMinor => integer()();
  IntColumn get actualAmountMinor => integer().nullable()();
  TextColumn get currency => text()();
  DateTimeColumn get expectedDate => dateTime()();
  DateTimeColumn get receivedDate => dateTime().nullable()();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  TextColumn get transactionId => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get occurrenceKey => text().unique()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Loans extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get lender => text()();
  TextColumn get loanType => text()();
  IntColumn get originalPrincipalMinor => integer()();
  IntColumn get outstandingPrincipalMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get interestRate => text()(); // Decimal string percent
  TextColumn get interestMethod => text()();
  DateTimeColumn get startDate => dateTime()();
  IntColumn get durationMonths => integer()();
  IntColumn get monthlyEmiMinor => integer()();
  IntColumn get paymentDueDay => integer()();
  IntColumn get installmentCount => integer()();
  TextColumn get paymentAccountId =>
      text().nullable().references(Accounts, #id)();
  IntColumn get processingFeesMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get status => text()();
  BoolColumn get useManualSchedule =>
      boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();
  TextColumn get liabilityAccountId => text().references(Accounts, #id)();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class LoanInstallments extends Table {
  TextColumn get id => text()();
  TextColumn get loanId =>
      text().references(Loans, #id, onDelete: KeyAction.cascade)();
  IntColumn get installmentNumber => integer()();
  DateTimeColumn get dueDate => dateTime()();
  IntColumn get paymentMinor => integer()();
  IntColumn get principalMinor => integer()();
  IntColumn get interestMinor => integer()();
  IntColumn get feeMinor => integer().withDefault(const Constant(0))();
  IntColumn get paidPrincipalMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get paidInterestMinor => integer().withDefault(const Constant(0))();
  IntColumn get paidFeeMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text()();
  TextColumn get occurrenceKey => text().unique()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LoanPayments extends Table {
  TextColumn get id => text()();
  TextColumn get loanId => text().references(Loans, #id)();
  TextColumn get installmentId =>
      text().nullable().references(LoanInstallments, #id)();
  TextColumn get operationId => text().unique()();
  IntColumn get totalPaidMinor => integer()();
  IntColumn get principalMinor => integer()();
  IntColumn get interestMinor => integer()();
  IntColumn get feeMinor => integer().withDefault(const Constant(0))();
  TextColumn get currency => text()();
  TextColumn get paymentAccountId => text().references(Accounts, #id)();
  TextColumn get transactionId => text()();
  BoolColumn get isExtraPrincipal =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isSettlement => boolean().withDefault(const Constant(false))();
  DateTimeColumn get paidAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class CreditCards extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get bankName => text()();
  TextColumn get nickname => text()();
  TextColumn get lastFour => text().nullable()();
  IntColumn get creditLimitMinor => integer()();
  IntColumn get outstandingMinor => integer()();
  IntColumn get statementBalanceMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get minimumPaymentMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get billingDay => integer()();
  IntColumn get paymentDueDay => integer()();
  TextColumn get interestRate => text().withDefault(const Constant('0'))();
  TextColumn get currency => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class CreditCardStatements extends Table {
  TextColumn get id => text()();
  TextColumn get creditCardId =>
      text().references(CreditCards, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get statementDate => dateTime()();
  DateTimeColumn get dueDate => dateTime()();
  IntColumn get statementBalanceMinor => integer()();
  IntColumn get minimumPaymentMinor => integer()();
  IntColumn get paidMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class PersonalDebts extends Table {
  TextColumn get id => text()();
  TextColumn get direction => text()(); // borrowed | lent
  TextColumn get counterpartyName => text()();
  IntColumn get originalAmountMinor => integer()();
  /// Remaining principal (excludes unpaid interest).
  IntColumn get outstandingMinor => integer()();
  /// Unpaid interest accrued on the current principal.
  IntColumn get accruedInterestMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get currency => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get expectedSettlementDate => dateTime().nullable()();
  /// Monthly % charged on remaining principal (e.g. "10" = 10%/month).
  TextColumn get interestRate => text().nullable()();
  DateTimeColumn get lastInterestAccruedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get linkedAccountId =>
      text().nullable().references(Accounts, #id)();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class DebtRepayments extends Table {
  TextColumn get id => text()();
  TextColumn get debtId =>
      text().references(PersonalDebts, #id, onDelete: KeyAction.cascade)();
  TextColumn get operationId => text().unique()();
  IntColumn get amountMinor => integer()();
  IntColumn get principalAppliedMinor =>
      integer().withDefault(const Constant(0))();
  IntColumn get interestAppliedMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get currency => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get transactionId => text()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class RemittanceRecipients extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get relationship => text().nullable()();
  TextColumn get destinationCountry => text()();
  IntColumn get monthlyPlannedMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get sendingCurrency => text()();
  TextColumn get receivingCurrency => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class Remittances extends Table {
  TextColumn get id => text()();
  TextColumn get recipientId => text().references(RemittanceRecipients, #id)();
  TextColumn get operationId => text().unique()();
  IntColumn get sendAmountMinor => integer()();
  TextColumn get sendCurrency => text()();
  IntColumn get receiveAmountMinor => integer()();
  TextColumn get receiveCurrency => text()();
  TextColumn get exchangeRate => text()();
  IntColumn get transferFeeMinor => integer().withDefault(const Constant(0))();
  TextColumn get sendingAccountId => text().references(Accounts, #id)();
  TextColumn get transferProvider => text().nullable()();
  DateTimeColumn get transferDate => dateTime()();
  TextColumn get referenceNumber => text().nullable()();
  TextColumn get receiptPath => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text()();
  TextColumn get transactionId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class RecurringPaymentRules extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get accountId => text().nullable().references(Accounts, #id)();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get frequency => text()();
  IntColumn get intervalCount => integer().withDefault(const Constant(1))();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  IntColumn get dayOfMonth => integer().nullable()();
  IntColumn get dayOfWeek => integer().nullable()();
  TextColumn get relatedEntityType => text().nullable()();
  TextColumn get relatedEntityId => text().nullable()();
  BoolColumn get autoGenerate => boolean().withDefault(const Constant(true))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class RecurringPaymentOccurrences extends Table {
  TextColumn get id => text()();
  TextColumn get ruleId => text().references(
    RecurringPaymentRules,
    #id,
    onDelete: KeyAction.cascade,
  )();
  TextColumn get occurrenceKey => text().unique()();
  DateTimeColumn get dueDate => dateTime()();
  IntColumn get expectedAmountMinor => integer()();
  IntColumn get paidAmountMinor => integer().withDefault(const Constant(0))();
  TextColumn get currency => text()();
  TextColumn get status => text()();
  TextColumn get transactionId => text().nullable()();
  DateTimeColumn get paidAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get period => text()();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmountMinor => integer()();
  IntColumn get currentAmountMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get currency => text()();
  DateTimeColumn get targetDate => dateTime().nullable()();
  IntColumn get monthlyContributionMinor =>
      integer().withDefault(const Constant(0))();
  TextColumn get linkedAccountId =>
      text().nullable().references(Accounts, #id)();
  IntColumn get priority => integer().withDefault(const Constant(3))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SavingsContributions extends Table {
  TextColumn get id => text()();
  TextColumn get goalId =>
      text().references(SavingsGoals, #id, onDelete: KeyAction.cascade)();
  TextColumn get operationId => text().unique()();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get fromAccountId => text().references(Accounts, #id)();
  TextColumn get transactionId => text()();
  DateTimeColumn get contributedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class PlannerAllocations extends Table {
  TextColumn get id => text()();
  IntColumn get year => integer()();
  IntColumn get month => integer()();
  TextColumn get label => text()();
  TextColumn get categoryId => text().nullable()();
  IntColumn get plannedMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get kind => text()(); // commitment | variable | savings | other
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class ExchangeRates extends Table {
  TextColumn get id => text()();
  TextColumn get baseCurrency => text()();
  TextColumn get quoteCurrency => text()();
  TextColumn get rate => text()(); // Decimal string
  TextColumn get source => text().withDefault(const Constant('manual'))();
  DateTimeColumn get asOf => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class NotificationRecords extends Table {
  TextColumn get id => text()();
  IntColumn get localNotificationId => integer()();
  TextColumn get title => text()();
  TextColumn get body => text()();
  TextColumn get payload => text().nullable()();
  DateTimeColumn get scheduledAt => dateTime()();
  TextColumn get relatedEntityType => text().nullable()();
  TextColumn get relatedEntityId => text().nullable()();
  BoolColumn get delivered => boolean().withDefault(const Constant(false))();
  BoolColumn get cancelled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class AuditLogs extends Table {
  TextColumn get id => text()();
  TextColumn get action => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get beforeJson => text().nullable()();
  TextColumn get afterJson => text().nullable()();
  TextColumn get operationId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class BackupMetadata extends Table {
  TextColumn get id => text()();
  TextColumn get filePath => text()();
  TextColumn get checksum => text()();
  IntColumn get version => integer()();
  TextColumn get source => text()(); // local | cloud
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class BalanceAdjustments extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get operationId => text().unique()();
  IntColumn get previousBalanceMinor => integer()();
  IntColumn get newBalanceMinor => integer()();
  IntColumn get deltaMinor => integer()();
  TextColumn get reason => text()();
  TextColumn get transactionId => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Local bill splits (synced invite code from cloud when online).
class ExpenseSplits extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get totalMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get splitMode => text().withDefault(const Constant('equal'))();
  TextColumn get inviteCode => text().unique()();
  TextColumn get cloudId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('open'))();
  TextColumn get notes => text().nullable()();
  TextColumn get createdByName => text().withDefault(const Constant('Me'))();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class SplitMembers extends Table {
  TextColumn get id => text()();
  TextColumn get splitId =>
      text().references(ExpenseSplits, #id, onDelete: KeyAction.cascade)();
  TextColumn get displayName => text()();
  TextColumn get email => text().nullable()();
  TextColumn get phone => text().nullable()();
  IntColumn get shareMinor => integer()();
  IntColumn get paidMinor => integer().withDefault(const Constant(0))();
  TextColumn get role => text().withDefault(const Constant('member'))();
  TextColumn get status => text().withDefault(const Constant('owing'))();
  TextColumn get cloudId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class SplitSettlements extends Table {
  TextColumn get id => text()();
  TextColumn get splitId =>
      text().references(ExpenseSplits, #id, onDelete: KeyAction.cascade)();
  TextColumn get memberId =>
      text().references(SplitMembers, #id, onDelete: KeyAction.cascade)();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text()();
  TextColumn get method => text().withDefault(const Constant('mark'))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get paidAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}
