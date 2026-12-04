import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final plannerProvider = FutureProvider.autoDispose((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  final now = DateTime.now();
  final repo = ref.watch(plannerRepositoryProvider);
  await repo.seedDefaults(now.year, now.month, currency);
  final summary = await repo.summarize(
    year: now.year,
    month: now.month,
    currency: currency,
  );
  final rows = await repo.allocationsFor(now.year, now.month);
  return (summary, rows);
});

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(plannerProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final now = DateTime.now();

    return FinScaffold(
      title: 'Monthly planner',
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(plannerProvider),
        ),
        data: (data) {
          final summary = data.$1;
          final rows = data.$2;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              if (summary.warning != null)
                FinCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.warning_amber,
                      color: Colors.orange,
                    ),
                    title: Text(summary.warning!),
                  ),
                ),
              const SizedBox(height: 8),
              FinCard(
                child: Column(
                  children: [
                    _row(
                      'Expected income',
                      summary.expectedIncome.format(hide: hide),
                    ),
                    _row(
                      'Fixed commitments',
                      summary.fixedCommitments.format(hide: hide),
                    ),
                    _row(
                      'Variable budget',
                      summary.variableBudget.format(hide: hide),
                    ),
                    _row(
                      'Savings allocation',
                      summary.savingsAllocation.format(hide: hide),
                    ),
                    const Divider(),
                    _row('Unallocated', summary.unallocated.format(hide: hide)),
                    _row(
                      'Daily allowance',
                      summary.dailyAllowance.format(hide: hide),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('Allocations'),
              const SizedBox(height: 8),
              ...rows.map((r) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FinCard(
                    onTap: () async {
                      final controller = TextEditingController(
                        text: Money.fromMinor(
                          r.plannedMinor,
                          r.currency,
                        ).majorAsDouble.toString(),
                      );
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(r.label),
                          content: TextField(
                            controller: controller,
                            decoration: const InputDecoration(
                              labelText: 'Planned amount',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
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
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await ref
                            .read(plannerRepositoryProvider)
                            .upsertAllocation(
                              year: now.year,
                              month: now.month,
                              label: r.label,
                              planned: Money.fromMajorString(
                                controller.text,
                                r.currency,
                              ),
                              kind: r.kind,
                              existingId: r.id,
                            );
                        ref.invalidate(plannerProvider);
                      }
                    },
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.label),
                      subtitle: Text(r.kind),
                      trailing: Text(
                        Money.fromMinor(
                          r.plannedMinor,
                          r.currency,
                        ).format(hide: hide),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
