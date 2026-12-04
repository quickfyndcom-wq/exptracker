import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final occurrencesProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(billsRepositoryProvider).watchOccurrences();
});

class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(occurrencesProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Bills & recurring',
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addRule(context, ref),
        child: const Icon(Icons.add),
      ),
      actions: [
        IconButton(
          onPressed: () => ref.read(billsRepositoryProvider).refresh(),
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              title: 'No upcoming bills',
              message:
                  'Create recurring rent, utilities, subscriptions and more.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final o = rows[i];
              return FinCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(o.status),
                  subtitle: Text(
                    'Due ${o.dueDate.toLocal().toString().substring(0, 10)}',
                  ),
                  trailing: Text(
                    Money.fromMinor(
                      o.expectedAmountMinor,
                      o.currency,
                    ).format(hide: hide),
                  ),
                  onTap: o.status == 'paid'
                      ? null
                      : () async {
                          final accounts = await ref
                              .read(accountRepositoryProvider)
                              .getActiveAccounts();
                          final cats = await ref
                              .read(transactionRepositoryProvider)
                              .expenseCategories();
                          if (accounts.isEmpty || cats.isEmpty) return;
                          await ref
                              .read(billsRepositoryProvider)
                              .confirm(
                                occurrenceId: o.id,
                                paidAmountMinor: o.expectedAmountMinor,
                                accountId: accounts.first.id,
                                categoryId: cats.first.id,
                              );
                        },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _addRule(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final amount = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New recurring bill'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: amount,
              decoration: const InputDecoration(labelText: 'Amount'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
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
    await ref
        .read(billsRepositoryProvider)
        .createRule(
          name: name.text.trim(),
          amount: Money.fromMajorString(amount.text, currency),
          frequency: RecurringFrequency.monthly,
          startDate: DateTime.now(),
        );
  }
}
