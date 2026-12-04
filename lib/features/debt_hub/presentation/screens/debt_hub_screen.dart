import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/services/debt_payoff_calculator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';
import '../../data/repositories/debt_hub_repository.dart';

final _debtHubProvider = FutureProvider.autoDispose<DebtHubSnapshot>((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  return ref.watch(debtHubRepositoryProvider).load(currency: currency);
});

class DebtHubScreen extends ConsumerWidget {
  const DebtHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_debtHubProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return FinScaffold(
      title: 'Debt',
      actions: [
        IconButton(
          onPressed: () =>
              ref.read(privacyHideBalancesProvider.notifier).toggle(),
          icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
        ),
        IconButton(
          tooltip: 'Debt-free planner',
          onPressed: () => context.push(AppRoutes.debtPlanner),
          icon: const Icon(Icons.auto_graph),
        ),
      ],
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (snap) {
          if (snap.items.isEmpty) {
            return EmptyState(
              title: 'No outstanding debts',
              message:
                  'Add loans, credit cards, or borrowed money to track payoff.',
              actionLabel: 'Add loan',
              onAction: () => context.push(AppRoutes.addLoan),
            );
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(
              context.pagePadding.horizontal / 2,
              8,
              context.pagePadding.horizontal / 2,
              100,
            ),
            children: [
              FinCard(
                gradient: AppColors.expense,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total outstanding',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      snap.totalOutstanding.format(hide: hide),
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('Loans'),
                          onPressed: () => context.push(AppRoutes.loans),
                        ),
                        ActionChip(
                          label: const Text('Cards'),
                          onPressed: () => context.push(AppRoutes.creditCards),
                        ),
                        ActionChip(
                          label: const Text('Borrowed'),
                          onPressed: () =>
                              context.push(AppRoutes.personalDebts),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.calculate_outlined, size: 18),
                          label: const Text('Debt-free plan'),
                          onPressed: () =>
                              context.push(AppRoutes.debtPlanner),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader('All debts'),
              const SizedBox(height: 8),
              for (final item in snap.items) ...[
                _DebtCard(item: item, hide: hide),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({required this.item, required this.hide});
  final UnifiedDebtItem item;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.coral.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.account_balance_wallet_outlined,
                    color: AppColors.coral),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${item.category.label} · ${item.institution}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.slate,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _kv(
                  context,
                  'Outstanding',
                  item.outstanding.format(hide: hide),
                ),
              ),
              Expanded(
                child: _kv(
                  context,
                  'Original',
                  item.original.format(hide: hide),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _kv(
                  context,
                  'Interest',
                  '${item.interestRate.toStringAsFixed(2)}%',
                ),
              ),
              Expanded(
                child: _kv(
                  context,
                  item.source == 'card' ? 'Min due' : 'EMI',
                  item.monthlyPayment.format(hide: hide),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.slate,
            )),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class DebtPlannerScreen extends ConsumerStatefulWidget {
  const DebtPlannerScreen({super.key});

  @override
  ConsumerState<DebtPlannerScreen> createState() => _DebtPlannerScreenState();
}

class _DebtPlannerScreenState extends ConsumerState<DebtPlannerScreen> {
  int _months = 24;
  final _budget = TextEditingController();
  DebtPayoffStrategy _strategy = DebtPayoffStrategy.avalanche;
  DebtPayoffPlanResult? _avalanche;
  DebtPayoffPlanResult? _snowball;
  SingleDebtTargetPlan? _single;
  String? _selectedDebtId;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await ref.read(_debtHubProvider.future);
      final currency = snap.currency;
      if (_budget.text.trim().isEmpty) {
        final mins = snap.items.fold<int>(
          0,
          (s, i) => s + (i.minimumPaymentMinor > 0
              ? i.minimumPaymentMinor
              : (i.outstandingMinor / 24).ceil()),
        );
        _budget.text = Money.fromMinor(mins, currency).majorDecimal.toString();
      }
      final budget = Money.fromMajorString(_budget.text, currency);
      final inputs =
          ref.read(debtHubRepositoryProvider).toCalculatorInputs(snap.items);

      final dash = await ref.read(dashboardRepositoryProvider).load(
            currency: currency,
          );
      final cashFlow = dash.monthlyIncome - dash.monthlyExpenses;

      final avalanche = DebtPayoffCalculator.compareStrategy(
        debts: inputs,
        monthlyBudget: budget,
        strategy: DebtPayoffStrategy.avalanche,
        availableCashFlow: cashFlow.isPositive ? cashFlow : null,
      );
      final snowball = DebtPayoffCalculator.compareStrategy(
        debts: inputs,
        monthlyBudget: budget,
        strategy: DebtPayoffStrategy.snowball,
        availableCashFlow: cashFlow.isPositive ? cashFlow : null,
      );

      SingleDebtTargetPlan? single;
      final selected = _selectedDebtId ??
          (snap.items.isNotEmpty ? snap.items.first.id : null);
      if (selected != null) {
        final item = snap.items.firstWhere((e) => e.id == selected);
        single = DebtPayoffCalculator.planSingleDebt(
          outstanding: item.outstanding,
          annualRatePercent: item.interestRate,
          targetMonths: _months,
          currentEmi: item.monthlyPayment,
        );
      }

      setState(() {
        _avalanche = avalanche;
        _snowball = snowball;
        _single = single;
        _selectedDebtId = selected;
        _strategy = DebtPayoffStrategy.avalanche;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hide = ref.watch(privacyHideBalancesProvider);
    final snapAsync = ref.watch(_debtHubProvider);
    final active = _strategy == DebtPayoffStrategy.avalanche
        ? _avalanche
        : _snowball;

    return FinScaffold(
      title: 'Debt-free planner',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Target period',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in [6, 12, 18, 24, 36])
                      ChoiceChip(
                        label: Text(m < 12 ? '$m mo' : '${m ~/ 12} yr'),
                        selected: _months == m,
                        onSelected: (_) => setState(() => _months = m),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                FinAmountField(
                  controller: _budget,
                  label: 'Monthly repayment budget',
                  currency: 'AED',
                ),
                const SizedBox(height: 12),
                snapAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('$e'),
                  data: (snap) => FinDropdown<String>(
                    value: _selectedDebtId ??
                        (snap.items.isEmpty ? null : snap.items.first.id),
                    label: 'Focus debt (target calculator)',
                    items: snap.items
                        .map(
                          (i) => DropdownMenuItem(
                            value: i.id,
                            child: Text(i.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedDebtId = v),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: const TextStyle(color: AppColors.coral)),
                ],
                const SizedBox(height: 12),
                FinPrimaryButton(
                  label: _loading ? 'Calculating…' : 'Calculate plans',
                  loading: _loading,
                  expand: true,
                  icon: Icons.auto_awesome,
                  onPressed: _loading ? null : _run,
                ),
              ],
            ),
          ),
          if (_single != null) ...[
            const SizedBox(height: 16),
            FinCard(
              gradient: AppColors.accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Single-debt target',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pay ${_single!.requiredMonthlyPayment.format(hide: hide)} / month',
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                  ),
                  Text(
                    'Interest ${_single!.totalInterest.format(hide: hide)} · '
                    'Total ${_single!.totalRepayment.format(hide: hide)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  Text(
                    'Extra vs EMI: ${_single!.extraAboveCurrentEmi.format(hide: hide)}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_avalanche != null && _snowball != null) ...[
            const SizedBox(height: 16),
            SegmentedButton<DebtPayoffStrategy>(
              segments: const [
                ButtonSegment(
                  value: DebtPayoffStrategy.avalanche,
                  label: Text('Avalanche'),
                  icon: Icon(Icons.trending_down),
                ),
                ButtonSegment(
                  value: DebtPayoffStrategy.snowball,
                  label: Text('Snowball'),
                  icon: Icon(Icons.ac_unit),
                ),
              ],
              selected: {_strategy},
              onSelectionChanged: (s) => setState(() => _strategy = s.first),
            ),
            const SizedBox(height: 12),
            _StrategyCompareCard(
              avalanche: _avalanche!,
              snowball: _snowball!,
              hide: hide,
            ),
            if (active != null) ...[
              const SizedBox(height: 12),
              FinCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _strategy == DebtPayoffStrategy.avalanche
                          ? 'Avalanche schedule'
                          : 'Snowball schedule',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Debt-free in ${active.monthsToDebtFree} months · '
                      'Interest ${active.totalInterest.format(hide: hide)}',
                    ),
                    if (active.warning != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        active.warning!,
                        style: const TextStyle(color: AppColors.amber),
                      ),
                    ],
                    const SizedBox(height: 8),
                    for (final m in active.schedule.take(6))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Month ${m.monthIndex}: remaining '
                          '${m.remainingTotal.format(hide: hide)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (active.schedule.length > 6)
                      Text(
                        '+ ${active.schedule.length - 6} more months…',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _StrategyCompareCard extends StatelessWidget {
  const _StrategyCompareCard({
    required this.avalanche,
    required this.snowball,
    required this.hide,
  });

  final DebtPayoffPlanResult avalanche;
  final DebtPayoffPlanResult snowball;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    return FinCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _col(
                  context,
                  'Avalanche',
                  '${avalanche.monthsToDebtFree} mo',
                  avalanche.totalInterest.format(hide: hide),
                  AppColors.indigo,
                ),
              ),
              Expanded(
                child: _col(
                  context,
                  'Snowball',
                  '${snowball.monthsToDebtFree} mo',
                  snowball.totalInterest.format(hide: hide),
                  AppColors.cyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            avalanche.totalInterest.minorUnits <= snowball.totalInterest.minorUnits
                ? 'Avalanche saves more interest overall.'
                : 'Snowball may clear small debts faster for momentum.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _col(
    BuildContext context,
    String title,
    String months,
    String interest,
    Color color,
  ) {
    return Column(
      children: [
        Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w800)),
        Text(months, style: Theme.of(context).textTheme.titleLarge),
        Text('Interest $interest', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
