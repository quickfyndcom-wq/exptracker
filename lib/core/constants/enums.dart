enum AccountType {
  savings,
  current,
  salary,
  fixedDeposit,
  cash,
  digitalWallet,
  creditCard,
  investment,
  other,
}

enum IncomeSourceCategory {
  employment,
  business,
  freelancing,
  rental,
  investment,
  other,
}

enum IncomeFrequency { monthly, yearly }

enum ExpenseNecessity { mandatory, nonMandatory }

enum DebtUnifiedCategory {
  creditCard,
  personalLoan,
  bankLoan,
  bnpl,
  educationLoan,
  vehicleLoan,
  homeLoan,
  borrowedMoney,
  other,
}

enum DebtPayoffStrategy { avalanche, snowball }

enum TransactionType {
  income,
  expense,
  transfer,
  adjustment,
  loanDisbursement,
  loanPayment,
  creditCardPurchase,
  creditCardPayment,
  remittance,
  debtLent,
  debtBorrowed,
  debtRepayment,
  savingsContribution,
}

enum TransactionStatus { pending, posted, reversed, cancelled }

enum LedgerAccountKind { asset, liability, equity, income, expense }

enum IncomeType {
  salary,
  bonus,
  overtime,
  freelance,
  business,
  commission,
  rental,
  refund,
  other,
}

enum LoanType {
  personal,
  car,
  bank,
  education,
  home,
  creditCardInstallment,
  bnpl,
  friends,
  family,
  other,
}

enum InterestMethod { reducingBalance, flatRate, zeroInterest, manual }

enum LoanStatus { active, paidOff, overdue, settled, cancelled }

enum DebtDirection { borrowed, lent }

enum RecurringFrequency { daily, weekly, monthly, quarterly, yearly }

enum PaymentOccurrenceStatus {
  upcoming,
  dueToday,
  overdue,
  partiallyPaid,
  paid,
  skipped,
  cancelled,
}

enum BudgetPeriod { daily, weekly, monthly, custom }

enum RemittanceStatus { planned, pending, completed, cancelled }

enum ThemePreference { system, light, dark }

enum InsightSeverity { info, warning, critical, positive }

extension AccountTypeX on AccountType {
  String get label => switch (this) {
    AccountType.savings => 'Savings account',
    AccountType.current => 'Current account',
    AccountType.salary => 'Salary account',
    AccountType.fixedDeposit => 'Fixed deposit',
    AccountType.cash => 'Cash / physical wallet',
    AccountType.digitalWallet => 'Digital wallet',
    AccountType.creditCard => 'Credit card',
    AccountType.investment => 'Investment account',
    AccountType.other => 'Other financial account',
  };

  bool get isLiability => this == AccountType.creditCard;
  bool get isLiquid =>
      this == AccountType.savings ||
      this == AccountType.current ||
      this == AccountType.salary ||
      this == AccountType.cash ||
      this == AccountType.digitalWallet;
  bool get isBankLike =>
      this == AccountType.savings ||
      this == AccountType.current ||
      this == AccountType.salary ||
      this == AccountType.fixedDeposit ||
      this == AccountType.digitalWallet;
}

extension IncomeSourceCategoryX on IncomeSourceCategory {
  String get label => switch (this) {
    IncomeSourceCategory.employment => 'Employment / Salary',
    IncomeSourceCategory.business => 'Business Income',
    IncomeSourceCategory.freelancing => 'Freelancing',
    IncomeSourceCategory.rental => 'Rental Income',
    IncomeSourceCategory.investment => 'Investment Income',
    IncomeSourceCategory.other => 'Other Income',
  };
}

extension ExpenseNecessityX on ExpenseNecessity {
  String get label => switch (this) {
    ExpenseNecessity.mandatory => 'Mandatory',
    ExpenseNecessity.nonMandatory => 'Non-mandatory',
  };
}

extension DebtUnifiedCategoryX on DebtUnifiedCategory {
  String get label => switch (this) {
    DebtUnifiedCategory.creditCard => 'Credit Card Outstanding',
    DebtUnifiedCategory.personalLoan => 'Personal Loans',
    DebtUnifiedCategory.bankLoan => 'Bank Loans',
    DebtUnifiedCategory.bnpl => 'Buy Now Pay Later',
    DebtUnifiedCategory.educationLoan => 'Education Loans',
    DebtUnifiedCategory.vehicleLoan => 'Vehicle Loans',
    DebtUnifiedCategory.homeLoan => 'Home Loans',
    DebtUnifiedCategory.borrowedMoney => 'Borrowed Money',
    DebtUnifiedCategory.other => 'Other Liabilities',
  };
}
