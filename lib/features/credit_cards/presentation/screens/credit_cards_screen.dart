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
                    Text(
                      c.nickname,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${c.bankName}${c.lastFour == null ? '' : ' · ••${c.lastFour}'}',
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: util.clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Outstanding ${Money.fromMinor(c.outstandingMinor, c.currency).format(hide: hide)}',
                    ),
                    Text(
                      'Available ${Money.fromMinor(repo.availableCredit(c), c.currency).format(hide: hide)}',
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonal(
                        onPressed: () async {
                          final accounts = await ref
                              .read(accountRepositoryProvider)
                              .getActiveAccounts();
                          if (accounts.isEmpty || !context.mounted) return;
                          final amount = TextEditingController();
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Repay card'),
                              content: TextField(
                                controller: amount,
                                decoration: const InputDecoration(
                                  labelText: 'Amount',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Pay'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await repo.repay(
                              creditCardId: c.id,
                              fundingAccountId: accounts.first.id,
                              amount: Money.fromMajorString(
                                amount.text,
                                c.currency,
                              ),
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
