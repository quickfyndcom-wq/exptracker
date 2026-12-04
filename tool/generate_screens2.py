#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w("lib/features/accounts/presentation/screens/accounts_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final accountsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(accountRepositoryProvider).watchActiveAccounts();
});

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(accountsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return FinScaffold(
      title: 'Accounts',
      actions: [
        IconButton(
          onPressed: () => context.push(AppRoutes.transfer),
          icon: const Icon(Icons.swap_horiz),
          tooltip: 'Transfer',
        ),
      ],
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRoutes.addAccount),
        child: const Icon(Icons.add),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (accounts) {
          final visible = accounts
              .where((a) => !(a.type == AccountType.other.name && a.name.contains('liability')))
              .toList();
          if (visible.isEmpty) {
            return EmptyState(
              title: 'No accounts',
              message: 'Add a bank, cash, or wallet account to start tracking.',
              actionLabel: 'Add account',
              onAction: () => context.push(AppRoutes.addAccount),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: visible.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final a = visible[i];
              final money = Money.fromMinor(a.currentBalanceMinor, a.currency);
              return FinCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: Color(a.colorValue).withValues(alpha: 0.15),
                    child: Icon(Icons.account_balance, color: Color(a.colorValue)),
                  ),
                  title: Text(a.name),
                  subtitle: Text(
                    '${AccountType.values.byName(a.type).label}'
                    '${a.bankName == null ? '' : ' · ${a.bankName}'}'
                    '${a.lastFour == null ? '' : ' · ••${a.lastFour}'}',
                  ),
                  trailing: Text(
                    money.format(hide: hide),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onLongPress: () async {
                    final ok = await confirmDelete(context, title: 'Archive account?');
                    if (ok) {
                      await ref.read(accountRepositoryProvider).archiveAccount(a.id);
                    }
                  },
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

w("lib/features/accounts/presentation/screens/account_form_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/utils/money.dart';

class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({super.key});

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final _name = TextEditingController();
  final _bank = TextEditingController();
  final _lastFour = TextEditingController();
  final _balance = TextEditingController(text: '0');
  final _notes = TextEditingController();
  AccountType _type = AccountType.savings;
  String _currency = AppConstants.defaultPrimaryCurrency;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(primaryCurrencyProvider.future).then((c) {
      if (mounted) setState(() => _currency = c);
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).createAccount(
            name: _name.text,
            type: _type,
            currency: _currency,
            openingBalance: Money.fromMajorString(_balance.text, _currency),
            openingBalanceDate: DateTime.now(),
            bankName: _bank.text.trim().isEmpty ? null : _bank.text.trim(),
            lastFour: _lastFour.text.trim().isEmpty ? null : _lastFour.text.trim(),
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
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
      appBar: AppBar(title: const Text('Add account')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Account name')),
          const SizedBox(height: 12),
          DropdownButtonFormField<AccountType>(
            value: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: AccountType.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                .toList(),
            onChanged: (v) => setState(() => _type = v ?? AccountType.savings),
          ),
          const SizedBox(height: 12),
          TextField(controller: _bank, decoration: const InputDecoration(labelText: 'Bank name')),
          const SizedBox(height: 12),
          TextField(
            controller: _lastFour,
            decoration: const InputDecoration(labelText: 'Last 4 digits (optional)'),
            maxLength: 4,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _currency,
            decoration: const InputDecoration(labelText: 'Currency'),
            items: CurrencyCatalog.popular
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _currency = v ?? 'AED'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _balance,
            decoration: const InputDecoration(labelText: 'Opening balance'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes')),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
        ],
      ),
    );
  }
}
''')

w("lib/features/accounts/presentation/screens/transfer_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money.dart';

class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  List<Account> _accounts = [];
  String? _from;
  String? _to;
  final _amount = TextEditingController();
  final _fee = TextEditingController(text: '0');
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      setState(() {
        _accounts = a;
        if (a.length >= 2) {
          _from = a[0].id;
          _to = a[1].id;
        }
      });
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final from = _accounts.firstWhere((a) => a.id == _from);
      await ref.read(accountRepositoryProvider).transfer(
            fromAccountId: _from!,
            toAccountId: _to!,
            amount: Money.fromMajorString(_amount.text, from.currency),
            fee: Money.fromMajorString(_fee.text, from.currency),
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
      appBar: AppBar(title: const Text('Transfer')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: _from,
            decoration: const InputDecoration(labelText: 'From'),
            items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
            onChanged: (v) => setState(() => _from = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _to,
            decoration: const InputDecoration(labelText: 'To'),
            items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
            onChanged: (v) => setState(() => _to = v),
          ),
          const SizedBox(height: 12),
          TextField(controller: _amount, decoration: const InputDecoration(labelText: 'Amount'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          TextField(controller: _fee, decoration: const InputDecoration(labelText: 'Fee'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Transferring…' : 'Transfer')),
        ],
      ),
    );
  }
}
''')

w("lib/features/planner/presentation/screens/planner_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final plannerProvider = FutureProvider.autoDispose((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  final now = DateTime.now();
  final repo = ref.watch(plannerRepositoryProvider);
  await repo.seedDefaults(now.year, now.month, currency);
  final summary = await repo.summarize(year: now.year, month: now.month, currency: currency);
  final rows = await repo.allocationsFor(now.year, now.month);
  return (summary, rows);
});

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(plannerProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final now = DateTime.now();

    return FinScaffold(
      title: 'Monthly planner',
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString(), onRetry: () => ref.invalidate(plannerProvider)),
        data: (data) {
          final summary = data.$1;
          final rows = data.$2;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              if (summary.warning != null)
                FinCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.warning_amber, color: Colors.orange),
                    title: Text(summary.warning!),
                  ),
                ),
              const SizedBox(height: 8),
              FinCard(
                child: Column(
                  children: [
                    _row('Expected income', summary.expectedIncome.format(hide: hide)),
                    _row('Fixed commitments', summary.fixedCommitments.format(hide: hide)),
                    _row('Variable budget', summary.variableBudget.format(hide: hide)),
                    _row('Savings allocation', summary.savingsAllocation.format(hide: hide)),
                    const Divider(),
                    _row('Unallocated', summary.unallocated.format(hide: hide)),
                    _row('Daily allowance', summary.dailyAllowance.format(hide: hide)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('Allocations'),
              const SizedBox(height: 8),
              ...rows.map((r) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FinCard(
                    onTap: () async {
                      final controller = TextEditingController(
                        text: Money.fromMinor(r.plannedMinor, r.currency).majorAsDouble.toString(),
                      );
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(r.label),
                          content: TextField(
                            controller: controller,
                            decoration: const InputDecoration(labelText: 'Planned amount'),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await ref.read(plannerRepositoryProvider).upsertAllocation(
                              year: now.year,
                              month: now.month,
                              label: r.label,
                              planned: Money.fromMajorString(controller.text, r.currency),
                              kind: r.kind,
                              existingId: r.id,
                            );
                        ref.invalidate(plannerProvider);
                      }
                    },
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.label),
                      subtitle: Text(r.kind),
                      trailing: Text(Money.fromMinor(r.plannedMinor, r.currency).format(hide: hide)),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
''')

w("lib/features/settings/presentation/screens/more_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/fin_widgets.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String)>[
      (Icons.payments_outlined, 'Salary', AppRoutes.salary),
      (Icons.account_balance_outlined, 'Loans', AppRoutes.loans),
      (Icons.people_outline, 'Borrowed & lent', AppRoutes.personalDebts),
      (Icons.credit_card, 'Credit cards', AppRoutes.creditCards),
      (Icons.send_outlined, 'Family remittances', AppRoutes.remittances),
      (Icons.event_repeat, 'Bills & recurring', AppRoutes.bills),
      (Icons.savings_outlined, 'Savings goals', AppRoutes.savings),
      (Icons.pie_chart_outline, 'Budgets', AppRoutes.budgets),
      (Icons.calendar_month, 'Financial calendar', AppRoutes.calendar),
      (Icons.assessment_outlined, 'Reports', AppRoutes.reports),
      (Icons.backup_outlined, 'Backup & sync', AppRoutes.backup),
      (Icons.settings_outlined, 'Settings', AppRoutes.settings),
      (Icons.lock_outline, 'Security', AppRoutes.security),
    ];

    return FinScaffold(
      title: 'More',
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final item = items[i];
          return FinCard(
            onTap: () => context.push(item.$3),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(item.$1),
              title: Text(item.$2),
              trailing: const Icon(Icons.chevron_right),
            ),
          );
        },
      ),
    );
  }
}
''')

print("accounts/planner/more ok")
