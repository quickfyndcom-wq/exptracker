import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';

final goalsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(savingsRepositoryProvider).watchGoals();
});

final _savingsAccountsProvider = FutureProvider.autoDispose((ref) {
  return ref.watch(accountRepositoryProvider).getActiveAccounts();
});

class SavingsScreen extends ConsumerWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(goalsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final accountsAsync = ref.watch(_savingsAccountsProvider);

    return FinScaffold(
      title: 'Savings',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New goal'),
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (goals) {
          if (goals.isEmpty) {
            return EmptyState(
              title: 'No savings goals',
              message:
                  'Create emergency, travel, marriage, house, or custom funds.',
              actionLabel: 'Create goal',
              onAction: () => _add(context, ref),
            );
          }
          final repo = ref.watch(savingsRepositoryProvider);
          final accounts = accountsAsync.valueOrNull ?? <Account>[];
          final total = goals.fold<int>(0, (s, g) => s + g.currentAmountMinor);
          final currency = goals.first.currency;

          final byAccount = <String, int>{};
          for (final g in goals) {
            final key = g.linkedAccountId ?? 'unlinked';
            byAccount[key] = (byAccount[key] ?? 0) + g.currentAmountMinor;
          }

          return ListView(
            padding: EdgeInsets.fromLTRB(
              context.pagePadding.horizontal / 2,
              8,
              context.pagePadding.horizontal / 2,
              88,
            ),
            children: [
              FinCard(
                gradient: AppColors.income,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total saved toward goals',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Money.fromMinor(total, currency).format(hide: hide),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tracked separately from bank balances to avoid double-counting assets',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('Goals'),
              const SizedBox(height: 8),
              for (final g in goals) ...[
                FinCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              g.name,
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            '${(repo.progress(g) * 100).round()}%',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.purple,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: repo.progress(g),
                          minHeight: 10,
                          backgroundColor:
                              AppColors.purple.withValues(alpha: 0.12),
                          color: AppColors.purple,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${Money.fromMinor(g.currentAmountMinor, g.currency).format(hide: hide)} / '
                        '${Money.fromMinor(g.targetAmountMinor, g.currency).format(hide: hide)}',
                      ),
                      Text(
                        'Remaining ${Money.fromMinor((g.targetAmountMinor - g.currentAmountMinor).clamp(0, 1 << 62), g.currency).format(hide: hide)}'
                        '${g.targetDate == null ? '' : ' · target ${DateFormat.yMMMd().format(g.targetDate!.toLocal())}'}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.slate,
                            ),
                      ),
                      if (g.linkedAccountId != null)
                        Text(
                          'Linked: ${accounts.cast<Account?>().firstWhere((a) => a?.id == g.linkedAccountId, orElse: () => null)?.name ?? 'Account'}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => _contribute(context, ref, g),
                          icon: const Icon(Icons.savings_outlined),
                          label: const Text('Allocate'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _contribute(
    BuildContext context,
    WidgetRef ref,
    SavingsGoal goal,
  ) async {
    final amount = TextEditingController();
    final accounts = await ref.read(accountRepositoryProvider).getActiveAccounts();
    String? fromId = accounts
        .where((a) => a.id != goal.linkedAccountId)
        .map((a) => a.id)
        .firstOrNull;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Allocate to ${goal.name}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  const SizedBox(height: 12),
                  FinAmountField(
                    controller: amount,
                    label: 'Amount',
                    currency: goal.currency,
                  ),
                  const SizedBox(height: 12),
                  FinDropdown<String>(
                    value: fromId,
                    label: 'From account',
                    items: accounts
                        .where((a) => a.id != goal.linkedAccountId)
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.name} (${a.currency})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setModal(() => fromId = v),
                  ),
                  const SizedBox(height: 16),
                  FinPrimaryButton(
                    label: 'Transfer to goal',
                    expand: true,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    if (ok != true || fromId == null) return;
    try {
      await ref.read(savingsRepositoryProvider).contribute(
            goalId: goal.id,
            amount: Money.fromMajorString(amount.text, goal.currency),
            fromAccountId: fromId!,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final target = TextEditingController();
    final monthly = TextEditingController(text: '0');
    final accounts =
        await ref.read(accountRepositoryProvider).getActiveAccounts();
    String currency = await ref.read(primaryCurrencyProvider.future);
    String? linked = accounts.isEmpty ? null : accounts.first.id;
    DateTime? targetDate;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: StatefulBuilder(
            builder: (ctx, setModal) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'New savings goal',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                    ),
                    const SizedBox(height: 12),
                    FinTextField(
                      controller: name,
                      label: 'Goal name',
                      hint: 'Emergency Fund, Travel…',
                    ),
                    const SizedBox(height: 12),
                    FinAmountField(
                      controller: target,
                      label: 'Target amount',
                      currency: currency,
                    ),
                    const SizedBox(height: 12),
                    FinAmountField(
                      controller: monthly,
                      label: 'Monthly contribution target',
                      currency: currency,
                    ),
                    const SizedBox(height: 12),
                    FinDropdown<String>(
                      value: currency,
                      label: 'Currency',
                      items: CurrencyCatalog.popular
                          .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                          .toList(),
                      onChanged: (v) => setModal(() => currency = v ?? currency),
                    ),
                    const SizedBox(height: 12),
                    if (accounts.isNotEmpty)
                      FinDropdown<String>(
                        value: linked,
                        label: 'Linked account',
                        items: accounts
                            .map(
                              (a) => DropdownMenuItem(
                                value: a.id,
                                child: Text('${a.name} (${a.currency})'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setModal(() => linked = v),
                      ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          firstDate: DateTime.now(),
                          lastDate: DateTime(2100),
                          initialDate:
                              DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) setModal(() => targetDate = d);
                      },
                      icon: const Icon(Icons.event),
                      label: Text(
                        targetDate == null
                            ? 'Target date (optional)'
                            : DateFormat.yMMMd().format(targetDate!),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FinPrimaryButton(
                      label: 'Create goal',
                      expand: true,
                      onPressed: () => Navigator.pop(ctx, true),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );

    if (ok != true || name.text.trim().isEmpty) return;
    await ref.read(savingsRepositoryProvider).createGoal(
          name: name.text.trim(),
          target: Money.fromMajorString(target.text, currency),
          monthlyContribution: Money.fromMajorString(monthly.text, currency),
          linkedAccountId: linked,
          targetDate: targetDate,
        );
  }
}
