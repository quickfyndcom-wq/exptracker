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
              final outstanding = Money.fromMinor(
                l.outstandingPrincipalMinor,
                l.currency,
              );
              final progress = l.originalPrincipalMinor == 0
                  ? 0.0
                  : 1 -
                        (l.outstandingPrincipalMinor /
                            l.originalPrincipalMinor);
              return FinCard(
                onTap: () async {
                  final installments = await ref
                      .read(loanRepositoryProvider)
                      .installments(l.id);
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
                          Text(
                            l.name,
                            style: Theme.of(ctx).textTheme.titleLarge,
                          ),
                          Text('Outstanding ${outstanding.format(hide: hide)}'),
                          const SizedBox(height: 12),
                          ...installments.map(
                            (inst) => ListTile(
                              title: Text('EMI #${inst.installmentNumber}'),
                              subtitle: Text(
                                '${inst.status} · due ${inst.dueDate.toLocal().toString().substring(0, 10)}',
                              ),
                              trailing: Text(
                                Money.fromMinor(
                                  inst.paymentMinor,
                                  l.currency,
                                ).format(hide: hide),
                              ),
                              onTap: inst.status == 'paid'
                                  ? null
                                  : () async {
                                      final accounts = await ref
                                          .read(accountRepositoryProvider)
                                          .getActiveAccounts();
                                      final cats = await ref
                                          .read(transactionRepositoryProvider)
                                          .expenseCategories();
                                      final interestCat = cats.firstWhere(
                                        (c) => c.name.toLowerCase().contains(
                                          'loan interest',
                                        ),
                                        orElse: () => cats.first,
                                      );
                                      if (accounts.isEmpty) return;
                                      await ref
                                          .read(loanRepositoryProvider)
                                          .payInstallment(
                                            loanId: l.id,
                                            installmentId: inst.id,
                                            paymentAccountId: accounts.first.id,
                                            interestCategoryId: interestCat.id,
                                          );
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text('${l.lender} · ${l.status}'),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: progress.clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      outstanding.format(hide: hide),
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
