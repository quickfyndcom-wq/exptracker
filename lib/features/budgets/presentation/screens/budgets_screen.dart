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
      subtitle: 'Limits, remaining & daily spend',
      floatingActionButton: FloatingActionButton(
        onPressed: () => _add(context, ref),
        backgroundColor: AppColors.purple,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (budgets) {
          if (budgets.isEmpty) {
            return EmptyState(
              title: 'No budgets yet',
              message:
                  'Set a total spending limit or category budgets. Alerts trigger at 75%, 90% and 100%.',
              actionLabel: 'Create budget',
              onAction: () => _add(context, ref),
              color: AppColors.purple,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            itemCount: budgets.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final b = budgets[i];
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
                      ? '100% used'
                      : util >= 0.9
                          ? '90% alert'
                          : util >= 0.75
                              ? '75% alert'
                              : 'On track';

                  return FinCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                b.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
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
                        const SizedBox(height: 4),
                        Text(
                          '${b.period[0].toUpperCase()}${b.period.substring(1)} budget',
                          style: const TextStyle(color: AppColors.slate),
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
                              ),
                            ),
                            Expanded(
                              child: _kv(
                                'Remaining',
                                Money.fromMinor(remaining, b.currency)
                                    .format(hide: hide),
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
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: const TextStyle(color: AppColors.slate, fontSize: 12)),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final amount = TextEditingController();
    var period = BudgetPeriod.monthly;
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
                  const Text(
                    'New budget',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                  const SizedBox(height: 12),
                  FinTextField(controller: name, label: 'Budget name'),
                  const SizedBox(height: 12),
                  FinAmountField(
                    controller: amount,
                    label: 'Amount',
                    currency: currency,
                  ),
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
                  const SizedBox(height: 16),
                  FinPrimaryButton(
                    label: 'Create budget',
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
    if (ok != true || name.text.trim().isEmpty) return;
    await ref.read(budgetRepositoryProvider).create(
          name: name.text.trim(),
          period: period,
          amount: Money.fromMajorString(amount.text, currency),
        );
  }
}
