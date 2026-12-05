import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';

final budgetsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(budgetRepositoryProvider).watchActive();
});

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(budgetsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Budgets',
      subtitle: 'Monthly limit · spent · remaining',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        backgroundColor: AppColors.purple,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Add limit',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (budgets) {
          if (budgets.isEmpty) {
            return EmptyState(
              title: 'No monthly limit yet',
              message:
                  'Set how much you can spend this month. FinTrack tracks spent vs remaining from your expenses.',
              actionLabel: 'Set monthly limit',
              onAction: () => _add(context, ref, monthlyLimit: true),
              color: AppColors.purple,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: budgets.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i == 0) {
                return _HintBanner(onSetLimit: () => _add(context, ref, monthlyLimit: true));
              }
              final b = budgets[i - 1];
              return FutureBuilder(
                future: ref.read(budgetRepositoryProvider).statusFor(b),
                builder: (context, snap) {
                  final status = snap.data;
                  final util = status?.utilization ?? 0;
                  final spent = status?.spentMinor ?? 0;
                  final remaining = status?.remainingMinor ?? b.amountMinor;
                  final daysLeft = FinDateUtils.daysLeftInMonth(DateTime.now());
                  final daily = daysLeft <= 0
                      ? remaining
                      : (remaining / daysLeft).floor();
                  final alertColor = util >= 1
                      ? AppColors.coral
                      : util >= 0.9
                          ? AppColors.orange
                          : util >= 0.75
                              ? AppColors.yellow
                              : AppColors.purple;
                  final alertLabel = util >= 1
                      ? 'Over limit'
                      : util >= 0.9
                          ? '90% used'
                          : util >= 0.75
                              ? '75% used'
                              : 'On track';
                  final isOverall = b.categoryId == null &&
                      b.period == BudgetPeriod.monthly.name;

                  return Dismissible(
                    key: ValueKey(b.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(
                        color: AppColors.coral.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.delete_outline, color: AppColors.coral),
                    ),
                    confirmDismiss: (_) => _confirmDelete(context),
                    onDismissed: (_) async {
                      await ref.read(budgetRepositoryProvider).deleteBudget(b.id);
                    },
                    child: FinCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isOverall
                                          ? 'Monthly spending limit · all expenses'
                                          : '${b.period[0].toUpperCase()}${b.period.substring(1)} budget',
                                      style: const TextStyle(
                                        color: AppColors.slate,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: alertColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  alertLabel,
                                  style: TextStyle(
                                    color: alertColor,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: util.clamp(0, 1),
                              minHeight: 10,
                              backgroundColor: const Color(0xFFEEF0F3),
                              color: alertColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _kv(
                                  'Spent',
                                  Money.fromMinor(spent, b.currency)
                                      .format(hide: hide),
                                  valueColor: AppColors.coral,
                                ),
                              ),
                              Expanded(
                                child: _kv(
                                  'Remaining',
                                  Money.fromMinor(remaining, b.currency)
                                      .format(hide: hide),
                                  valueColor: remaining < 0
                                      ? AppColors.coral
                                      : AppColors.teal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _kv(
                                  'Limit',
                                  Money.fromMinor(b.amountMinor, b.currency)
                                      .format(hide: hide),
                                ),
                              ),
                              Expanded(
                                child: _kv(
                                  'Daily left',
                                  Money.fromMinor(
                                    daily < 0 ? 0 : daily,
                                    b.currency,
                                  ).format(hide: hide),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _kv(String k, String v, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: const TextStyle(color: AppColors.slate, fontSize: 12)),
        Text(
          v,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove budget?'),
        content: const Text('This removes the limit. Expenses stay unchanged.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: AppColors.coral)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref, {
    bool monthlyLimit = false,
  }) async {
    final name = TextEditingController(
      text: monthlyLimit ? 'Monthly limit' : '',
    );
    final amount = TextEditingController();
    var period = BudgetPeriod.monthly;
    var asMonthlyLimit = monthlyLimit;
    final currency = await ref.read(primaryCurrencyProvider.future);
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
                    asMonthlyLimit ? 'Monthly spending limit' : 'New budget',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    asMonthlyLimit
                        ? 'Cap all expenses this month. Home shows spent and remaining balance.'
                        : 'Category or custom period budget.',
                    style: const TextStyle(color: AppColors.slate, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Monthly limit'),
                        icon: Icon(Icons.calendar_month_rounded, size: 16),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Custom'),
                        icon: Icon(Icons.tune_rounded, size: 16),
                      ),
                    ],
                    selected: {asMonthlyLimit},
                    onSelectionChanged: (s) {
                      setModal(() {
                        asMonthlyLimit = s.first;
                        if (asMonthlyLimit) {
                          period = BudgetPeriod.monthly;
                          if (name.text.trim().isEmpty ||
                              name.text == 'Monthly limit') {
                            name.text = 'Monthly limit';
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (!asMonthlyLimit) ...[
                    FinTextField(controller: name, label: 'Budget name'),
                    const SizedBox(height: 12),
                  ],
                  FinAmountField(
                    controller: amount,
                    label: asMonthlyLimit
                        ? 'How much can you spend this month?'
                        : 'Limit amount',
                    currency: currency,
                  ),
                  if (!asMonthlyLimit) ...[
                    const SizedBox(height: 12),
                    FinDropdown<BudgetPeriod>(
                      value: period,
                      label: 'Period',
                      items: BudgetPeriod.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setModal(() => period = v ?? BudgetPeriod.monthly),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FinPrimaryButton(
                    label: asMonthlyLimit ? 'Save monthly limit' : 'Create budget',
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
    if (ok != true) return;
    final label = asMonthlyLimit
        ? (name.text.trim().isEmpty ? 'Monthly limit' : name.text.trim())
        : name.text.trim();
    if (!asMonthlyLimit && label.isEmpty) return;
    await ref.read(budgetRepositoryProvider).create(
          name: label,
          period: asMonthlyLimit ? BudgetPeriod.monthly : period,
          amount: Money.fromMajorString(amount.text, currency),
        );
  }
}

class _HintBanner extends StatelessWidget {
  const _HintBanner({required this.onSetLimit});
  final VoidCallback onSetLimit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.purple.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onSetLimit,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.flag_rounded, color: AppColors.purple),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Tip: set one Monthly limit for all expenses — spent and remaining update from what you log.',
                  style: TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: AppColors.purple.withValues(alpha: 0.7)),
            ],
          ),
        ),
      ),
    );
  }
}
