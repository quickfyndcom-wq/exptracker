import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/app_constants.dart';
import '../core/services/providers.dart';
import '../features/accounts/presentation/screens/account_form_screen.dart';
import '../features/accounts/presentation/screens/accounts_screen.dart';
import '../features/accounts/presentation/screens/cash_screen.dart';
import '../features/accounts/presentation/screens/transfer_screen.dart';
import '../features/backup/presentation/screens/backup_screen.dart';
import '../features/bills/presentation/screens/bills_screen.dart';
import '../features/budgets/presentation/screens/budgets_screen.dart';
import '../features/calendar/presentation/screens/calendar_screen.dart';
import '../features/auth/presentation/screens/invite_member_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/cloud/presentation/screens/cloud_connect_screen.dart';
import '../features/credit_cards/presentation/screens/credit_cards_screen.dart';
import '../features/dashboard/presentation/screens/home_screen.dart';
import '../features/debt_hub/presentation/screens/debt_hub_screen.dart';
import '../features/income/presentation/screens/income_screen.dart';
import '../features/loans/presentation/screens/loan_form_screen.dart';
import '../features/loans/presentation/screens/loans_screen.dart';
import '../features/onboarding/presentation/screens/lock_screen.dart';
import '../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../features/onboarding/presentation/screens/splash_screen.dart';
import '../features/personal_debts/presentation/screens/personal_debts_screen.dart';
import '../features/planner/presentation/screens/planner_screen.dart';
import '../features/remittances/presentation/screens/remittances_screen.dart';
import '../features/reports/presentation/screens/reports_screen.dart';
import '../features/salary/presentation/screens/salary_screen.dart';
import '../features/savings/presentation/screens/savings_screen.dart';
import '../features/settings/presentation/screens/more_screen.dart';
import '../features/settings/presentation/screens/plans_screen.dart';
import '../features/settings/presentation/screens/security_settings_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/transactions/presentation/screens/add_transaction_screen.dart';
import '../features/transactions/presentation/screens/transactions_screen.dart';
import 'shell_scaffold.dart';

final _rootKey = GlobalKey<NavigatorState>();
final _shellKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.splash,
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (_, _) => const OnboardingScreen(),
      ),
      GoRoute(path: AppRoutes.lock, builder: (_, _) => const LockScreen()),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.inviteMember,
        builder: (_, _) => const InviteMemberScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          // 0 Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          // 1 Search / transactions
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.expenses,
                builder: (_, _) => const TransactionsScreen(),
              ),
            ],
          ),
          // 2 Wallets / accounts
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.accounts,
                builder: (_, _) => const AccountsScreen(),
              ),
            ],
          ),
          // 3 Profile / more
          StatefulShellBranch(
            navigatorKey: _shellKey,
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (_, _) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.budgets,
        builder: (_, _) => const BudgetsScreen(),
      ),
      GoRoute(
        path: AppRoutes.addTransaction,
        builder: (_, _) => const AddTransactionScreen(),
      ),
      GoRoute(
        path: AppRoutes.addAccount,
        builder: (_, _) => const AccountFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.transfer,
        builder: (_, _) => const TransferScreen(),
      ),
      GoRoute(
        path: AppRoutes.cash,
        builder: (_, _) => const CashScreen(),
      ),
      GoRoute(path: AppRoutes.loans, builder: (_, _) => const LoansScreen()),
      GoRoute(
        path: AppRoutes.addLoan,
        builder: (_, _) => const LoanFormScreen(),
      ),
      GoRoute(
        path: AppRoutes.personalDebts,
        builder: (_, _) => const PersonalDebtsScreen(),
      ),
      GoRoute(
        path: AppRoutes.debtHub,
        builder: (_, _) => const DebtHubScreen(),
      ),
      GoRoute(
        path: AppRoutes.debtPlanner,
        builder: (_, _) => const DebtPlannerScreen(),
      ),
      GoRoute(
        path: AppRoutes.creditCards,
        builder: (_, _) => const CreditCardsScreen(),
      ),
      GoRoute(
        path: AppRoutes.remittances,
        builder: (_, _) => const RemittancesScreen(),
      ),
      GoRoute(path: AppRoutes.bills, builder: (_, _) => const BillsScreen()),
      GoRoute(
        path: AppRoutes.savings,
        builder: (_, _) => const SavingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.calendar,
        builder: (_, _) => const CalendarScreen(),
      ),
      GoRoute(
        path: AppRoutes.reports,
        builder: (_, _) => const ReportsScreen(),
      ),
      GoRoute(path: AppRoutes.salary, builder: (_, _) => const SalaryScreen()),
      GoRoute(
        path: AppRoutes.income,
        builder: (_, _) => const IncomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.planner,
        builder: (_, _) => const PlannerScreen(),
      ),
      GoRoute(
        path: AppRoutes.transactions,
        builder: (_, _) => const TransactionsScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.plans,
        builder: (_, _) => const PlansScreen(),
      ),
      GoRoute(
        path: AppRoutes.security,
        builder: (_, _) => const SecuritySettingsScreen(),
      ),
      GoRoute(path: AppRoutes.backup, builder: (_, _) => const BackupScreen()),
      GoRoute(
        path: AppRoutes.cloud,
        builder: (_, _) => const CloudConnectScreen(),
      ),
    ],
    redirect: (context, state) async {
      return null;
    },
  );
});

final appLockListenerProvider = Provider<void>((ref) {
  ref.watch(securityServiceProvider);
});
