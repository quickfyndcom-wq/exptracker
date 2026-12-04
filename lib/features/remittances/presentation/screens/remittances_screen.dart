import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final recipientsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(remittanceRepositoryProvider).watchRecipients();
});

class RemittancesScreen extends ConsumerWidget {
  const RemittancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recipientsProvider);
    return FinScaffold(
      title: 'Family remittances',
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
              title: 'No recipients',
              message:
                  'Add family recipients for UAE → India and other transfers.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = rows[i];
              return FinCard(
                onTap: () => _transfer(
                  context,
                  ref,
                  r.id,
                  r.sendingCurrency,
                  r.receivingCurrency,
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.name),
                  subtitle: Text(
                    '${r.destinationCountry} · ${r.sendingCurrency}→${r.receivingCurrency}',
                  ),
                  trailing: const Icon(Icons.send),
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
    final country = TextEditingController(text: 'IN');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add recipient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: country,
              decoration: const InputDecoration(labelText: 'Country code'),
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
    final primary = await ref.read(primaryCurrencyProvider.future);
    await ref
        .read(remittanceRepositoryProvider)
        .addRecipient(
          name: name.text.trim(),
          destinationCountry: country.text.trim(),
          sendingCurrency: primary,
          receivingCurrency: 'INR',
        );
  }

  Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    String recipientId,
    String sendCcy,
    String recvCcy,
  ) async {
    final send = TextEditingController();
    final recv = TextEditingController();
    final rate = TextEditingController(text: '22.5');
    final fee = TextEditingController(text: '0');
    final accounts = await ref
        .read(accountRepositoryProvider)
        .getActiveAccounts();
    if (accounts.isEmpty || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record transfer'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: send,
                decoration: InputDecoration(
                  labelText: 'Send amount ($sendCcy)',
                ),
              ),
              TextField(
                controller: rate,
                decoration: const InputDecoration(labelText: 'Exchange rate'),
              ),
              TextField(
                controller: recv,
                decoration: InputDecoration(
                  labelText: 'Amount received ($recvCcy)',
                ),
              ),
              TextField(
                controller: fee,
                decoration: InputDecoration(labelText: 'Fee ($sendCcy)'),
              ),
            ],
          ),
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
    await ref
        .read(remittanceRepositoryProvider)
        .recordTransfer(
          recipientId: recipientId,
          sendAmount: Money.fromMajorString(send.text, sendCcy),
          receiveAmount: Money.fromMajorString(recv.text, recvCcy),
          exchangeRate: rate.text,
          sendingAccountId: accounts.first.id,
          fee: Money.fromMajorString(fee.text, sendCcy),
        );
  }
}
