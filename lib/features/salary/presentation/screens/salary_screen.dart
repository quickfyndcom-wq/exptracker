import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

class SalaryScreen extends ConsumerStatefulWidget {
  const SalaryScreen({super.key});

  @override
  ConsumerState<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends ConsumerState<SalaryScreen> {
  List<dynamic> _history = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final rows = await ref.read(salaryRepositoryProvider).history();
    setState(() => _history = rows);
  }

  Future<void> _addSchedule() async {
    final accounts = await ref
        .read(accountRepositoryProvider)
        .getActiveAccounts();
    if (accounts.isEmpty || !mounted) return;
    final employer = TextEditingController();
    final net = TextEditingController();
    final day = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Salary schedule'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: employer,
              decoration: const InputDecoration(labelText: 'Employer'),
            ),
            TextField(
              controller: net,
              decoration: const InputDecoration(labelText: 'Net salary'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            TextField(
              controller: day,
              decoration: const InputDecoration(labelText: 'Salary day'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final currency = await ref.read(primaryCurrencyProvider.future);
    final money = Money.fromMajorString(net.text, currency);
    await ref
        .read(salaryRepositoryProvider)
        .createSchedule(
          employerName: employer.text.trim(),
          gross: money,
          deductions: Money.zero(currency),
          net: money,
          salaryDay: int.parse(day.text),
          receivingAccountId: accounts.first.id,
          startDate: DateTime.now(),
        );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Salary',
      floatingActionButton: FloatingActionButton(
        onPressed: _addSchedule,
        child: const Icon(Icons.add),
      ),
      body: _history.isEmpty
          ? const EmptyState(
              title: 'No salary records',
              message: 'Create a schedule. Expected salary will not change balances until confirmed.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _history.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final r = _history[i];
                return FinCard(
                  onTap: r.status == 'received'
                      ? null
                      : () async {
                          final cats = await ref
                              .read(transactionRepositoryProvider)
                              .incomeCategories();
                          if (cats.isEmpty) return;
                          await ref
                              .read(salaryRepositoryProvider)
                              .confirmReceived(
                                incomeRecordId: r.id,
                                actualAmount: Money.fromMinor(
                                  r.expectedAmountMinor,
                                  r.currency,
                                ),
                                receivedDate: DateTime.now(),
                                categoryId: cats.first.id,
                              );
                          await _refresh();
                        },
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(r.incomeType),
                    subtitle: Text(
                      '${r.status} · ${r.expectedDate.toLocal().toString().substring(0, 10)}',
                    ),
                    trailing: Text(
                      Money.fromMinor(
                        r.expectedAmountMinor,
                        r.currency,
                      ).format(hide: hide),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
