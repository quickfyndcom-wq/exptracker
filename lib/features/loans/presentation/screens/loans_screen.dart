import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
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
              message: 'Track EMIs in AED, INR or USD with dates and payoff.',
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
                      (l.outstandingPrincipalMinor / l.originalPrincipalMinor);
              return FinCard(
                onTap: () => _openInstallments(context, ref, l, hide),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l.name,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete loan',
                          onPressed: () => _deleteLoan(context, ref, l),
                          icon: const Icon(Icons.delete_outline_rounded),
                          color: Colors.red.shade600,
                        ),
                      ],
                    ),
                    Text('${l.lender} · ${l.currency} · ${l.status}'),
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

  Future<void> _deleteLoan(
    BuildContext context,
    WidgetRef ref,
    Loan l,
  ) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete loan?',
      message: 'Remove ${l.name} from your list?',
    );
    if (!ok) return;
    await ref.read(loanRepositoryProvider).deleteLoan(l.id);
  }

  Future<void> _openInstallments(
    BuildContext context,
    WidgetRef ref,
    Loan l,
    bool hide,
  ) async {
    final repo = ref.read(loanRepositoryProvider);
    await repo.refreshInstallmentStatuses(loanId: l.id);
    var installments = await repo.installments(l.id);
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final outstanding = Money.fromMinor(
              l.outstandingPrincipalMinor,
              l.currency,
            );
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.75,
              builder: (_, controller) => ListView(
                controller: controller,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(l.name, style: Theme.of(ctx).textTheme.titleLarge),
                  Text(
                    'Outstanding ${outstanding.format(hide: hide)} · ${l.currency}',
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Paid EMIs are crossed out. Overdue stays open until you pay — balance updates on pay.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _deleteLoan(context, ref, l);
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.red.shade600,
                      ),
                      label: Text(
                        'Delete loan',
                        style: TextStyle(color: Colors.red.shade600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...installments.map((inst) {
                    final paid =
                        inst.status == PaymentOccurrenceStatus.paid.name;
                    final overdue =
                        inst.status == PaymentOccurrenceStatus.overdue.name;
                    final style = TextStyle(
                      decoration:
                          paid ? TextDecoration.lineThrough : TextDecoration.none,
                      color: paid
                          ? Colors.black45
                          : overdue
                              ? Colors.red.shade700
                              : null,
                      fontWeight: overdue ? FontWeight.w700 : null,
                    );
                    return ListTile(
                      title: Text(
                        'EMI #${inst.installmentNumber}',
                        style: style,
                      ),
                      subtitle: Text(
                        '${inst.status} · due ${inst.dueDate.toLocal().toString().substring(0, 10)}',
                        style: style,
                      ),
                      trailing: Text(
                        Money.fromMinor(
                          inst.paymentMinor,
                          l.currency,
                        ).format(hide: hide),
                        style: style,
                      ),
                      onTap: paid
                          ? null
                          : () async {
                              final accounts = await ref
                                  .read(accountRepositoryProvider)
                                  .getActiveAccounts();
                              final matching = accounts
                                  .where((a) => a.currency == l.currency)
                                  .toList();
                              final payFrom = matching.isNotEmpty
                                  ? matching.first
                                  : (accounts.isEmpty ? null : accounts.first);
                              if (payFrom == null) return;
                              final cats = await ref
                                  .read(transactionRepositoryProvider)
                                  .expenseCategories();
                              final interestCat = cats.firstWhere(
                                (c) => c.name
                                    .toLowerCase()
                                    .contains('loan interest'),
                                orElse: () => cats.first,
                              );
                              await repo.payInstallment(
                                loanId: l.id,
                                installmentId: inst.id,
                                paymentAccountId: payFrom.id,
                                interestCategoryId: interestCat.id,
                              );
                              installments = await repo.installments(l.id);
                              if (ctx.mounted) setModal(() {});
                            },
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
