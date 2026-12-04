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
            return const EmptyState(
              title: 'No personal debts',
              message: 'Track money borrowed from or lent to people.',
            );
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
                  trailing: Text(
                    Money.fromMinor(
                      d.outstandingMinor,
                      d.currency,
                    ).format(hide: hide),
                  ),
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
    final accounts = await ref
        .read(accountRepositoryProvider)
        .getActiveAccounts();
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
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Person'),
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
      ),
    );
    if (ok != true) return;
    final currency = await ref.read(primaryCurrencyProvider.future);
    final money = Money.fromMajorString(amount.text, currency);
    if (borrowed) {
      await ref
          .read(personalDebtRepositoryProvider)
          .createBorrowed(
            counterpartyName: name.text.trim(),
            amount: money,
            accountId: accounts.first.id,
          );
    } else {
      await ref
          .read(personalDebtRepositoryProvider)
          .createLent(
            counterpartyName: name.text.trim(),
            amount: money,
            accountId: accounts.first.id,
          );
    }
  }
}
