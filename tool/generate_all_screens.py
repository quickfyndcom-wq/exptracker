#!/usr/bin/env python3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def w(rel: str, content: str) -> None:
    path = ROOT / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content.strip() + "\n", encoding="utf-8")
    print("wrote", rel)


w("lib/features/dashboard/presentation/screens/home_screen.dart", r'''
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';
import '../../data/repositories/dashboard_repository.dart';

final dashboardProvider = FutureProvider.autoDispose<DashboardSnapshot>((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  return ref.watch(dashboardRepositoryProvider).load(currency: currency);
});

final insightsProvider = FutureProvider.autoDispose((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  return ref.watch(insightsEngineProvider).generate(currency: currency);
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    final insights = ref.watch(insightsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FinTrack'),
        actions: [
          IconButton(
            tooltip: hide ? 'Show balances' : 'Hide balances',
            onPressed: () => ref.read(privacyHideBalancesProvider.notifier).toggle(),
            icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
          ),
        ],
      ),
      body: dash.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(dashboardProvider),
        ),
        data: (s) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(dashboardProvider);
            ref.invalidate(insightsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              FinCard(
                gradient: const LinearGradient(
                  colors: [AppColors.navy, AppColors.indigo],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Liquid balance',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.white70,
                            )),
                    const SizedBox(height: 6),
                    Text(
                      s.liquidBalance.format(hide: hide),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Bank ${s.bankBalance.format(hide: hide, compact: true)}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Cash ${s.cashBalance.format(hide: hide, compact: true)}',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Income',
                      value: s.monthlyIncome.format(hide: hide, compact: true),
                      icon: Icons.arrow_downward,
                      color: AppColors.emerald,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatTile(
                      label: 'Expenses',
                      value: s.monthlyExpenses.format(hide: hide, compact: true),
                      icon: Icons.arrow_upward,
                      color: AppColors.coral,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Net worth',
                      value: s.netWorth.format(hide: hide, compact: true),
                      icon: Icons.savings_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatTile(
                      label: 'Daily allowance',
                      value: s.dailyAllowance.format(hide: hide, compact: true),
                      icon: Icons.today,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FinCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      'Financial health',
                      trailing: Text('${s.healthScore.round()}'),
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: s.healthScore / 100,
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _chip(context, 'Savings', s.monthlySavings.format(hide: hide)),
                        _chip(context, 'Loans', s.loanOutstanding.format(hide: hide)),
                        _chip(context, 'Cards', s.creditCardOutstanding.format(hide: hide)),
                        _chip(context, 'Commitments', s.upcomingCommitments.format(hide: hide)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('Income vs expenses'),
              const SizedBox(height: 8),
              FinCard(
                child: SizedBox(
                  height: 180,
                  child: BarChart(
                    BarChartData(
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) => Text(
                              v == 0 ? 'Income' : 'Expense',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      gridData: const FlGridData(show: false),
                      barGroups: [
                        BarChartGroupData(x: 0, barRods: [
                          BarChartRodData(
                            toY: s.monthlyIncome.majorAsDouble.abs(),
                            color: AppColors.emerald,
                            width: 28,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ]),
                        BarChartGroupData(x: 1, barRods: [
                          BarChartRodData(
                            toY: s.monthlyExpenses.majorAsDouble.abs(),
                            color: AppColors.coral,
                            width: 28,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('Insights'),
              const SizedBox(height: 8),
              insights.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(e.toString()),
                data: (items) => Column(
                  children: items
                      .take(4)
                      .map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: FinCard(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(i.title),
                              subtitle: Text(i.message),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 8),
              const SectionHeader('Recent transactions'),
              const SizedBox(height: 8),
              if (s.recentTransactions.isEmpty)
                const EmptyState(
                  title: 'No transactions yet',
                  message: 'Tap + to record your first expense or income.',
                  icon: Icons.receipt_long_outlined,
                )
              else
                ...s.recentTransactions.map((t) {
                  final money = Money.fromMinor(t.amountMinor, t.currency);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FinCard(
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.merchant ?? t.description ?? t.type),
                        subtitle: Text(
                          DateFormat.yMMMd().add_jm().format(t.occurredAt.toLocal()),
                        ),
                        trailing: Text(
                          money.format(hide: hide),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, String value) {
    return Chip(label: Text('$label: $value'));
  }
}
''')

w("lib/features/transactions/presentation/screens/transactions_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final transactionsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(transactionRepositoryProvider).watchRecent(limit: 200);
});

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transactionsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return FinScaffold(
      title: 'Transactions',
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push(AppRoutes.addTransaction),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search merchant, notes, tags',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorState(message: e.toString()),
              data: (rows) {
                final q = _search.text.trim().toLowerCase();
                final filtered = q.isEmpty
                    ? rows
                    : rows
                        .where((t) =>
                            (t.merchant ?? '').toLowerCase().contains(q) ||
                            (t.description ?? '').toLowerCase().contains(q) ||
                            t.tagsJson.toLowerCase().contains(q))
                        .toList();
                if (filtered.isEmpty) {
                  return EmptyState(
                    title: 'No transactions',
                    message: 'Record expenses and income to see them here.',
                    actionLabel: 'Add transaction',
                    onAction: () => context.push(AppRoutes.addTransaction),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final t = filtered[i];
                    final money = Money.fromMinor(t.amountMinor, t.currency);
                    return FinCard(
                      onTap: () async {
                        final ok = await confirmDelete(context, title: 'Delete transaction?');
                        if (ok) {
                          await ref.read(transactionRepositoryProvider).softDelete(t.id);
                        }
                      },
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.merchant ?? t.description ?? t.type),
                        subtitle: Text(
                          '${t.type} · ${DateFormat.yMMMd().format(t.occurredAt.toLocal())}',
                        ),
                        trailing: Text(
                          money.format(hide: hide),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
''')

w("lib/features/transactions/presentation/screens/add_transaction_screen.dart", r'''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  bool _isExpense = true;
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _description = TextEditingController();
  final _location = TextEditingController();
  final _tags = TextEditingController();
  String? _accountId;
  String? _categoryId;
  DateTime _when = DateTime.now();
  String? _receiptPath;
  bool _saving = false;
  String? _error;
  List<Account> _accounts = [];
  List<Category> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await ref.read(accountRepositoryProvider).getActiveAccounts();
    final cats = _isExpense
        ? await ref.read(transactionRepositoryProvider).expenseCategories()
        : await ref.read(transactionRepositoryProvider).incomeCategories();
    setState(() {
      _accounts = accounts.where((a) => a.type != AccountType.other.name || !a.name.contains('liability')).toList();
      _categories = cats;
      _accountId ??= _accounts.isEmpty ? null : _accounts.first.id;
      _categoryId ??= _categories.isEmpty ? null : _categories.first.id;
    });
  }

  Future<void> _pickReceipt() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null) setState(() => _receiptPath = file.path);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_accountId == null || _categoryId == null) {
        throw Exception('Account and category are required');
      }
      final account = _accounts.firstWhere((a) => a.id == _accountId);
      final money = Money.fromMajorString(_amount.text, account.currency);
      if (money.minorUnits <= 0) throw Exception('Amount must be positive');
      final tags = _tags.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final repo = ref.read(transactionRepositoryProvider);
      final id = _isExpense
          ? await repo.addExpense(
              amount: money,
              accountId: _accountId!,
              categoryId: _categoryId!,
              occurredAt: _when,
              merchant: _merchant.text.trim().isEmpty ? null : _merchant.text.trim(),
              description: _description.text.trim().isEmpty ? null : _description.text.trim(),
              location: _location.text.trim().isEmpty ? null : _location.text.trim(),
              tags: tags,
            )
          : await repo.addIncome(
              amount: money,
              accountId: _accountId!,
              categoryId: _categoryId!,
              occurredAt: _when,
              description: _description.text.trim().isEmpty ? null : _description.text.trim(),
            );
      if (_receiptPath != null) {
        await repo.addAttachment(transactionId: id, filePath: _receiptPath!);
      }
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
      appBar: AppBar(title: Text(_isExpense ? 'Add expense' : 'Add income')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Expense'), icon: Icon(Icons.remove)),
              ButtonSegment(value: false, label: Text('Income'), icon: Icon(Icons.add)),
            ],
            selected: {_isExpense},
            onSelectionChanged: (s) async {
              setState(() => _isExpense = s.first);
              await _load();
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            decoration: const InputDecoration(labelText: 'Amount'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _accountId,
            decoration: const InputDecoration(labelText: 'Account'),
            items: _accounts
                .map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currency})')))
                .toList(),
            onChanged: (v) => setState(() => _accountId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _categoryId,
            decoration: const InputDecoration(labelText: 'Category'),
            items: _categories
                .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                .toList(),
            onChanged: (v) => setState(() => _categoryId = v),
          ),
          const SizedBox(height: 12),
          if (_isExpense)
            TextField(
              controller: _merchant,
              decoration: const InputDecoration(labelText: 'Merchant'),
            ),
          if (_isExpense) const SizedBox(height: 12),
          TextField(
            controller: _description,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 12),
          if (_isExpense)
            TextField(
              controller: _location,
              decoration: const InputDecoration(labelText: 'Location (optional)'),
            ),
          if (_isExpense) const SizedBox(height: 12),
          TextField(
            controller: _tags,
            decoration: const InputDecoration(labelText: 'Tags (comma separated)'),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Date & time'),
            subtitle: Text(_when.toLocal().toString()),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
                initialDate: _when,
              );
              if (d == null) return;
              final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(_when),
              );
              setState(() {
                _when = DateTime(d.year, d.month, d.day, t?.hour ?? 0, t?.minute ?? 0);
              });
            },
          ),
          if (_isExpense)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_receiptPath == null ? 'Attach receipt' : 'Receipt attached'),
              trailing: const Icon(Icons.attach_file),
              onTap: _pickReceipt,
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}
''')

print("home/tx ok")
