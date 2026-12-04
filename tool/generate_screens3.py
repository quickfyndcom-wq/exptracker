#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


# Compact but functional screens for remaining features

w("lib/features/loans/presentation/screens/loans_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final loansProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(loanRepositoryProvider).watchLoans();
});

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(loansProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Loans',
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRoutes.addLoan),
        child: const Icon(Icons.add),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (loans) {
          if (loans.isEmpty) {
            return EmptyState(
              title: 'No loans',
              message: 'Track EMIs, amortization and payoff progress.',
              actionLabel: 'Add loan',
              onAction: () => context.push(AppRoutes.addLoan),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: loans.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final l = loans[i];
              final outstanding = Money.fromMinor(l.outstandingPrincipalMinor, l.currency);
              final progress = l.originalPrincipalMinor == 0
                  ? 0.0
                  : 1 - (l.outstandingPrincipalMinor / l.originalPrincipalMinor);
              return FinCard(
                onTap: () async {
                  final installments = await ref.read(loanRepositoryProvider).installments(l.id);
                  if (!context.mounted) return;
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (ctx) => DraggableScrollableSheet(
                      expand: false,
                      initialChildSize: 0.7,
                      builder: (_, controller) => ListView(
                        controller: controller,
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text(l.name, style: Theme.of(ctx).textTheme.titleLarge),
                          Text('Outstanding ${outstanding.format(hide: hide)}'),
                          const SizedBox(height: 12),
                          ...installments.map((inst) => ListTile(
                                title: Text('EMI #${inst.installmentNumber}'),
                                subtitle: Text('${inst.status} · due ${inst.dueDate.toLocal().toString().substring(0, 10)}'),
                                trailing: Text(Money.fromMinor(inst.paymentMinor, l.currency).format(hide: hide)),
                                onTap: inst.status == 'paid'
                                    ? null
                                    : () async {
                                        final accounts = await ref.read(accountRepositoryProvider).getActiveAccounts();
                                        final cats = await ref.read(transactionRepositoryProvider).expenseCategories();
                                        final interestCat = cats.firstWhere(
                                          (c) => c.name.toLowerCase().contains('loan interest'),
                                          orElse: () => cats.first,
                                        );
                                        if (accounts.isEmpty) return;
                                        await ref.read(loanRepositoryProvider).payInstallment(
                                              loanId: l.id,
                                              installmentId: inst.id,
                                              paymentAccountId: accounts.first.id,
                                              interestCategoryId: interestCat.id,
                                            );
                                        if (ctx.mounted) Navigator.pop(ctx);
                                      },
                              )),
                        ],
                      ),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.name, style: Theme.of(context).textTheme.titleMedium),
                    Text('${l.lender} · ${l.status}'),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: progress.clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8)),
                    const SizedBox(height: 8),
                    Text(outstanding.format(hide: hide), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
''')

w("lib/features/loans/presentation/screens/loan_form_screen.dart", r'''
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money.dart';

class LoanFormScreen extends ConsumerStatefulWidget {
  const LoanFormScreen({super.key});

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends ConsumerState<LoanFormScreen> {
  final _name = TextEditingController();
  final _lender = TextEditingController();
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _months = TextEditingController(text: '12');
  final _dueDay = TextEditingController(text: '1');
  InterestMethod _method = InterestMethod.reducingBalance;
  LoanType _type = LoanType.personal;
  String? _assetAccountId;
  List<Account> _accounts = [];
  bool _disburse = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      setState(() {
        _accounts = a;
        _assetAccountId = a.isEmpty ? null : a.first.id;
      });
    });
  }

  Future<void> _save() async {
    setState(() { _saving = true; _error = null; });
    try {
      final currency = (await ref.read(primaryCurrencyProvider.future));
      await ref.read(loanRepositoryProvider).createLoan(
            name: _name.text.trim(),
            lender: _lender.text.trim(),
            loanType: _type,
            principal: Money.fromMajorString(_principal.text, currency),
            annualRatePercent: Decimal.parse(_rate.text),
            method: _method,
            startDate: DateTime.now(),
            durationMonths: int.parse(_months.text),
            paymentDueDay: int.parse(_dueDay.text),
            disburseToAccount: _disburse,
            assetAccountId: _assetAccountId,
          );
      if (mounted) context.pop();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add loan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Loan name')),
          const SizedBox(height: 12),
          TextField(controller: _lender, decoration: const InputDecoration(labelText: 'Lender')),
          const SizedBox(height: 12),
          DropdownButtonFormField<LoanType>(
            value: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: LoanType.values.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
            onChanged: (v) => setState(() => _type = v ?? LoanType.personal),
          ),
          const SizedBox(height: 12),
          TextField(controller: _principal, decoration: const InputDecoration(labelText: 'Principal'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          TextField(controller: _rate, decoration: const InputDecoration(labelText: 'Annual interest %'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          DropdownButtonFormField<InterestMethod>(
            value: _method,
            decoration: const InputDecoration(labelText: 'Interest method'),
            items: InterestMethod.values.map((t) => DropdownMenuItem(value: t, child: Text(t.name))).toList(),
            onChanged: (v) => setState(() => _method = v ?? InterestMethod.reducingBalance),
          ),
          const SizedBox(height: 12),
          TextField(controller: _months, decoration: const InputDecoration(labelText: 'Duration (months)'), keyboardType: TextInputType.number),
          const SizedBox(height: 12),
          TextField(controller: _dueDay, decoration: const InputDecoration(labelText: 'Payment due day'), keyboardType: TextInputType.number),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Disburse to account now'),
            subtitle: const Text('Off = existing loan (liability only)'),
            value: _disburse,
            onChanged: (v) => setState(() => _disburse = v),
          ),
          if (_disburse)
            DropdownButtonFormField<String>(
              value: _assetAccountId,
              decoration: const InputDecoration(labelText: 'Receiving account'),
              items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
              onChanged: (v) => setState(() => _assetAccountId = v),
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save loan')),
        ],
      ),
    );
  }
}
''')

# Generic functional screens for remaining modules
for rel, title, body in [
("lib/features/personal_debts/presentation/screens/personal_debts_screen.dart", "Borrowed & lent", "debts"),
("lib/features/credit_cards/presentation/screens/credit_cards_screen.dart", "Credit cards", "cards"),
("lib/features/remittances/presentation/screens/remittances_screen.dart", "Family remittances", "remit"),
("lib/features/bills/presentation/screens/bills_screen.dart", "Bills", "bills"),
("lib/features/budgets/presentation/screens/budgets_screen.dart", "Budgets", "budgets"),
("lib/features/savings/presentation/screens/savings_screen.dart", "Savings goals", "savings"),
("lib/features/calendar/presentation/screens/calendar_screen.dart", "Calendar", "calendar"),
("lib/features/reports/presentation/screens/reports_screen.dart", "Reports", "reports"),
("lib/features/salary/presentation/screens/salary_screen.dart", "Salary", "salary"),
("lib/features/backup/presentation/screens/backup_screen.dart", "Backup", "backup"),
("lib/features/settings/presentation/screens/settings_screen.dart", "Settings", "settings"),
("lib/features/settings/presentation/screens/security_settings_screen.dart", "Security", "security"),
]:
    pass

# Write specialized implementations below
w("lib/features/personal_debts/presentation/screens/personal_debts_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final debtsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(personalDebtRepositoryProvider).watchAll();
});

class PersonalDebtsScreen extends ConsumerWidget {
  const PersonalDebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(debtsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Borrowed & lent',
      floatingActionButton: FloatingActionButton(
        onPressed: () => _add(context, ref),
        child: const Icon(Icons.add),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(title: 'No personal debts', message: 'Track money borrowed from or lent to people.');
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = rows[i];
              return FinCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(d.counterpartyName),
                  subtitle: Text('${d.direction} · ${d.status}'),
                  trailing: Text(Money.fromMinor(d.outstandingMinor, d.currency).format(hide: hide)),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final amount = TextEditingController();
    var borrowed = true;
    final accounts = await ref.read(accountRepositoryProvider).getActiveAccounts();
    if (accounts.isEmpty || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Add personal debt'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Borrowed')),
                  ButtonSegment(value: false, label: Text('Lent')),
                ],
                selected: {borrowed},
                onSelectionChanged: (s) => setState(() => borrowed = s.first),
              ),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Person')),
              TextField(controller: amount, decoration: const InputDecoration(labelText: 'Amount'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final currency = await ref.read(primaryCurrencyProvider.future);
    final money = Money.fromMajorString(amount.text, currency);
    if (borrowed) {
      await ref.read(personalDebtRepositoryProvider).createBorrowed(
            counterpartyName: name.text.trim(),
            amount: money,
            accountId: accounts.first.id,
          );
    } else {
      await ref.read(personalDebtRepositoryProvider).createLent(
            counterpartyName: name.text.trim(),
            amount: money,
            accountId: accounts.first.id,
          );
    }
  }
}
''')

w("lib/features/credit_cards/presentation/screens/credit_cards_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final cardsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(creditCardRepositoryProvider).watchCards();
});

class CreditCardsScreen extends ConsumerWidget {
  const CreditCardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(cardsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Credit cards',
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (cards) {
          if (cards.isEmpty) {
            return const EmptyState(
              title: 'No credit cards',
              message: 'Add a credit card account from Accounts to manage utilization and repayments.',
            );
          }
          final repo = ref.watch(creditCardRepositoryProvider);
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final c = cards[i];
              final util = repo.utilization(c);
              return FinCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nickname, style: Theme.of(context).textTheme.titleMedium),
                    Text('${c.bankName}${c.lastFour == null ? '' : ' · ••${c.lastFour}'}'),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: util.clamp(0, 1), minHeight: 8, borderRadius: BorderRadius.circular(8)),
                    const SizedBox(height: 8),
                    Text('Outstanding ${Money.fromMinor(c.outstandingMinor, c.currency).format(hide: hide)}'),
                    Text('Available ${Money.fromMinor(repo.availableCredit(c), c.currency).format(hide: hide)}'),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonal(
                        onPressed: () async {
                          final accounts = await ref.read(accountRepositoryProvider).getActiveAccounts();
                          if (accounts.isEmpty || !context.mounted) return;
                          final amount = TextEditingController();
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Repay card'),
                              content: TextField(controller: amount, decoration: const InputDecoration(labelText: 'Amount'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Pay')),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await repo.repay(
                              creditCardId: c.id,
                              fundingAccountId: accounts.first.id,
                              amount: Money.fromMajorString(amount.text, c.currency),
                            );
                          }
                        },
                        child: const Text('Repay'),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
''')

print("loans debts cards ok")
