import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final plannerProvider = FutureProvider.autoDispose((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  final now = DateTime.now();
  final repo = ref.watch(plannerRepositoryProvider);
  final summary = await repo.summarize(
    year: now.year,
    month: now.month,
    currency: currency,
  );
  final rows = await repo.allocationsFor(now.year, now.month);
  return (summary, rows, currency);
});

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  Future<void> _addOrEdit(
    BuildContext context,
    WidgetRef ref, {
    String? existingId,
    String? label,
    String kind = 'commitment',
    int plannedMinor = 0,
    required String currency,
  }) async {
    final now = DateTime.now();
    final labelCtrl = TextEditingController(text: label ?? '');
    final amountCtrl = TextEditingController(
      text: plannedMinor <= 0
          ? ''
          : Money.fromMinor(plannedMinor, currency).majorAsDouble.toString(),
    );
    var selectedKind = kind;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: Text(existingId == null ? 'Add allocation' : 'Edit allocation'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'Label'),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedKind,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'commitment',
                      child: Text('Fixed commitment'),
                    ),
                    DropdownMenuItem(
                      value: 'variable',
                      child: Text('Variable'),
                    ),
                    DropdownMenuItem(
                      value: 'savings',
                      child: Text('Savings'),
                    ),
                  ],
                  onChanged: (v) =>
                      setLocal(() => selectedKind = v ?? 'commitment'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  decoration: InputDecoration(
                    labelText: 'Planned amount ($currency)',
                  ),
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
          );
        },
      ),
    );
    if (ok != true) return;
    final trimmed = labelCtrl.text.trim();
    if (trimmed.isEmpty) return;
    await ref.read(plannerRepositoryProvider).upsertAllocation(
          year: now.year,
          month: now.month,
          label: trimmed,
          planned: Money.fromMajorString(
            amountCtrl.text.trim().isEmpty ? '0' : amountCtrl.text,
            currency,
          ),
          kind: selectedKind,
          existingId: existingId,
        );
    ref.invalidate(plannerProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(plannerProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final now = DateTime.now();

    return FinScaffold(
      title: 'Monthly planner',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final currency = await ref.read(primaryCurrencyProvider.future);
          if (!context.mounted) return;
          await _addOrEdit(context, ref, currency: currency);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Allocation'),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(plannerProvider),
        ),
        data: (data) {
          final summary = data.$1;
          final rows = data.$2;
          final currency = data.$3;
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
              const SectionHeader('Your allocations'),
              const SizedBox(height: 8),
              if (rows.isEmpty)
                const EmptyState(
                  title: 'No allocations yet',
                  message:
                      'Add real planned amounts for rent, EMI, food, savings, and more. Nothing is pre-filled.',
                )
              else
                ...rows.map((r) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FinCard(
                      onTap: () => _addOrEdit(
                        context,
                        ref,
                        existingId: r.id,
                        label: r.label,
                        kind: r.kind,
                        plannedMinor: r.plannedMinor,
                        currency: currency,
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(r.label),
                        subtitle: Text(r.kind),
                        trailing: Text(
                          Money.fromMinor(
                            r.plannedMinor,
                            r.currency,
                          ).format(hide: hide),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 8),
              Text(
                '${DateFormat('MMMM yyyy').format(now)} · only amounts you enter are shown',
                style: const TextStyle(
                  color: AppColors.slate,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
