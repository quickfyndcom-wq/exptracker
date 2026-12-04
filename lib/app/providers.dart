import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/services/providers.dart';
import '../features/accounts/data/repositories/account_repository.dart';
import '../features/dashboard/data/repositories/dashboard_repository.dart';
import '../features/loans/data/repositories/loan_repository.dart';
import '../features/onboarding/data/repositories/onboarding_repository.dart';
import '../features/transactions/data/repositories/transaction_repository.dart';
import '../features/salary/data/repositories/salary_repository.dart';
import '../features/personal_debts/data/repositories/personal_debt_repository.dart';
import '../features/credit_cards/data/repositories/credit_card_repository.dart';
import '../features/remittances/data/repositories/remittance_repository.dart';
import '../features/budgets/data/repositories/budget_repository.dart';
import '../features/savings/data/repositories/savings_repository.dart';
import '../features/planner/data/repositories/planner_repository.dart';
import '../features/bills/data/repositories/bills_repository.dart';
import '../features/income/data/repositories/income_source_repository.dart';
import '../features/debt_hub/data/repositories/debt_hub_repository.dart';

export '../core/services/providers.dart';

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final loanRepositoryProvider = Provider<LoanRepository>((ref) {
  return LoanRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return OnboardingRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(accountRepositoryProvider),
    ref.watch(securityServiceProvider),
  );
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(appDatabaseProvider));
});

final salaryRepositoryProvider = Provider<SalaryRepository>((ref) {
  return SalaryRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final personalDebtRepositoryProvider = Provider<PersonalDebtRepository>((ref) {
  return PersonalDebtRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final creditCardRepositoryProvider = Provider<CreditCardRepository>((ref) {
  return CreditCardRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final remittanceRepositoryProvider = Provider<RemittanceRepository>((ref) {
  return RemittanceRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final budgetRepositoryProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(appDatabaseProvider));
});

final savingsRepositoryProvider = Provider<SavingsRepository>((ref) {
  return SavingsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(ledgerServiceProvider),
  );
});

final plannerRepositoryProvider = Provider<PlannerRepository>((ref) {
  return PlannerRepository(ref.watch(appDatabaseProvider));
});

final billsRepositoryProvider = Provider<BillsRepository>((ref) {
  return BillsRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(recurringServiceProvider),
  );
});

final incomeSourceRepositoryProvider = Provider<IncomeSourceRepository>((ref) {
  return IncomeSourceRepository(ref.watch(appDatabaseProvider));
});

final debtHubRepositoryProvider = Provider<DebtHubRepository>((ref) {
  return DebtHubRepository(ref.watch(appDatabaseProvider));
});

final onboardingCompleteProvider = FutureProvider<bool>((ref) async {
  return ref.watch(onboardingRepositoryProvider).isComplete();
});

final primaryCurrencyProvider = FutureProvider<String>((ref) async {
  final value = await ref
      .watch(settingsServiceProvider)
      .get('primary_currency');
  return value ?? 'AED';
});
