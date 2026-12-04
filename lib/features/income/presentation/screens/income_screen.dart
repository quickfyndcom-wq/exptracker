import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';
import '../../data/repositories/income_source_repository.dart';

final _incomeSourcesProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(incomeSourceRepositoryProvider).watchActive();
});

final _incomeDashboardProvider =
    FutureProvider.autoDispose<IncomeDashboardData>((ref) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  return ref.watch(incomeSourceRepositoryProvider).dashboard(currency: currency);
});

class IncomeScreen extends ConsumerWidget {
  const IncomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hide = ref.watch(privacyHideBalancesProvider);
    final dash = ref.watch(_incomeDashboardProvider);
    final sources = ref.watch(_incomeSourcesProvider);

    return FinScaffold(
      title: 'Income',
      actions: [
        IconButton(
          tooltip: 'Hide balances',
          onPressed: () => ref.read(privacyHideBalancesProvider.notifier).toggle(),
          icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
        ),
        IconButton(
          tooltip: 'Salary schedules',
          onPressed: () => context.push(AppRoutes.salary),
          icon: const Icon(Icons.event_available_outlined),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add income'),
        backgroundColor: AppColors.purple,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(_incomeDashboardProvider);
          ref.invalidate(_incomeSourcesProvider);
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            context.pagePadding.horizontal / 2,
            8,
            context.pagePadding.horizontal / 2,
            88,
          ),
          children: [
            dash.when(
              loading: () => const SkeletonList(count: 2),
              error: (e, _) => ErrorState(message: e.toString()),
              data: (data) => _IncomeHero(data: data, hide: hide),
            ),
            const SizedBox(height: 16),
            const SectionHeader('Income sources'),
            const SizedBox(height: 8),
            sources.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorState(message: e.toString()),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    title: 'No income sources',
                    message:
                        'Add salary, business, freelance, rental, or other income.',
                    actionLabel: 'Add income source',
                    onAction: () => _openAddSheet(context, ref),
                  );
                }
                return Column(
                  children: [
                    for (final s in list) ...[
                      _IncomeSourceCard(
                        source: s,
                        hide: hide,
                        onToggle: () async {
                          final repo = ref.read(incomeSourceRepositoryProvider);
                          if (s.isActive) {
                            await repo.deactivate(s.id);
                          } else {
                            await repo.activate(s.id);
                          }
                          ref.invalidate(_incomeDashboardProvider);
                        },
                        onDelete: () async {
                          final ok = await confirmDelete(
                            context,
                            title: 'Remove income source?',
                          );
                          if (!ok) return;
                          await ref
                              .read(incomeSourceRepositoryProvider)
                              .delete(s.id);
                          ref.invalidate(_incomeDashboardProvider);
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AddIncomeSourceSheet(),
    );
    ref.invalidate(_incomeDashboardProvider);
  }
}

class _IncomeHero extends StatelessWidget {
  const _IncomeHero({required this.data, required this.hide});
  final IncomeDashboardData data;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final sections = data.contributions
        .where((c) => c.monthlyMinor > 0)
        .toList();
    final colors = [
      AppColors.emerald,
      AppColors.cyan,
      AppColors.violet,
      AppColors.amber,
      AppColors.indigoSoft,
      AppColors.coral,
    ];

    return Column(
      children: [
        FinCard(
          gradient: AppColors.income,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total monthly income',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                data.totalMonthly.format(hide: hide),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Yearly · ${data.totalYearly.format(hide: hide)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > 520;
            final stats = [
              StatTile(
                label: 'Employment',
                value: data.employmentMonthly.format(hide: hide, compact: true),
                icon: Icons.work_outline,
                color: AppColors.emerald,
              ),
              StatTile(
                label: 'Business',
                value: data.businessMonthly.format(hide: hide, compact: true),
                icon: Icons.storefront_outlined,
                color: AppColors.cyan,
              ),
              StatTile(
                label: 'Other',
                value: data.otherMonthly.format(hide: hide, compact: true),
                icon: Icons.payments_outlined,
                color: AppColors.violet,
              ),
            ];
            if (wide) {
              return Row(
                children: [
                  for (var i = 0; i < stats.length; i++) ...[
                    Expanded(child: stats[i]),
                    if (i < stats.length - 1) const SizedBox(width: 8),
                  ],
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: stats[0]),
                    const SizedBox(width: 8),
                    Expanded(child: stats[1]),
                  ],
                ),
                const SizedBox(height: 8),
                stats[2],
              ],
            );
          },
        ),
        if (sections.isNotEmpty) ...[
          const SizedBox(height: 16),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contribution mix',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: Row(
                    children: [
                      Expanded(
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 42,
                            sections: [
                              for (var i = 0; i < sections.length; i++)
                                PieChartSectionData(
                                  color: colors[i % colors.length],
                                  value: sections[i].monthlyMinor.toDouble(),
                                  title:
                                      '${(sections[i].share * 100).round()}%',
                                  radius: 52,
                                  titleStyle: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < sections.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: colors[i % colors.length],
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        sections[i].source.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                    Text(
                                      Money.fromMinor(
                                        sections[i].monthlyMinor,
                                        data.currency,
                                      ).format(hide: hide, compact: true),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _IncomeSourceCard extends StatelessWidget {
  const _IncomeSourceCard({
    required this.source,
    required this.hide,
    required this.onToggle,
    required this.onDelete,
  });

  final dynamic source;
  final bool hide;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final category = IncomeSourceCategory.values.byName(source.category as String);
    final freq = IncomeFrequency.values.byName(source.frequency as String);
    final money = Money.fromMinor(
      source.amountMinor as int,
      source.currency as String,
    );
    final active = source.isActive as bool;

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
                  color: AppColors.emerald.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.trending_up, color: AppColors.emerald),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      source.name as String,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${category.label} · ${freq.name}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.slate,
                          ),
                    ),
                  ],
                ),
              ),
              Text(
                money.format(hide: hide),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Chip(
                label: Text(active ? 'Active' : 'Inactive'),
                visualDensity: VisualDensity.compact,
                backgroundColor: active
                    ? AppColors.emerald.withValues(alpha: 0.15)
                    : AppColors.slate.withValues(alpha: 0.15),
              ),
              const Spacer(),
              TextButton(
                onPressed: onToggle,
                child: Text(active ? 'Deactivate' : 'Activate'),
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: AppColors.coral),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddIncomeSourceSheet extends ConsumerStatefulWidget {
  const _AddIncomeSourceSheet();

  @override
  ConsumerState<_AddIncomeSourceSheet> createState() =>
      _AddIncomeSourceSheetState();
}

class _AddIncomeSourceSheetState extends ConsumerState<_AddIncomeSourceSheet> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _day = TextEditingController(text: '1');
  final _notes = TextEditingController();
  IncomeSourceCategory _category = IncomeSourceCategory.employment;
  IncomeFrequency _frequency = IncomeFrequency.monthly;
  String _currency = 'AED';
  String? _accountId;
  bool _saving = false;
  String? _error;
  List<dynamic> _accounts = [];

  @override
  void initState() {
    super.initState();
    ref.read(primaryCurrencyProvider.future).then((c) {
      if (mounted) setState(() => _currency = c);
    });
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      if (mounted) {
        setState(() {
          _accounts = a;
          if (a.isNotEmpty) _accountId = a.first.id;
        });
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _day.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(incomeSourceRepositoryProvider).create(
            name: _name.text,
            category: _category,
            frequency: _frequency,
            amount: Money.fromMajorString(_amount.text, _currency),
            paymentDay: int.tryParse(_day.text),
            receivingAccountId: _accountId,
            description:
                _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, 16, inset + 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add income source',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 16),
            FinTextField(
              controller: _name,
              label: 'Income source name',
              prefixIcon: Icons.badge_outlined,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            FinDropdown<IncomeSourceCategory>(
              value: _category,
              label: 'Category',
              items: IncomeSourceCategory.values
                  .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                  .toList(),
              onChanged: (v) =>
                  setState(() => _category = v ?? IncomeSourceCategory.employment),
            ),
            const SizedBox(height: 12),
            FinDropdown<IncomeFrequency>(
              value: _frequency,
              label: 'Frequency',
              items: IncomeFrequency.values
                  .map(
                    (f) => DropdownMenuItem(
                      value: f,
                      child: Text(f.name[0].toUpperCase() + f.name.substring(1)),
                    ),
                  )
                  .toList(),
              onChanged: (v) =>
                  setState(() => _frequency = v ?? IncomeFrequency.monthly),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FinAmountField(
                    controller: _amount,
                    label: 'Amount',
                    currency: _currency,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FinDropdown<String>(
                    value: _currency,
                    label: 'Currency',
                    items: CurrencyCatalog.popular
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => setState(() => _currency = v ?? 'AED'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FinTextField(
              controller: _day,
              label: 'Payment day (1-28)',
              prefixIcon: Icons.calendar_today_outlined,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            if (_accounts.isNotEmpty)
              FinDropdown<String>(
                value: _accountId,
                label: 'Receiving account',
                items: _accounts
                    .map(
                      (a) => DropdownMenuItem<String>(
                        value: a.id as String,
                        child: Text('${a.name} (${a.currency})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _accountId = v),
              ),
            const SizedBox(height: 12),
            FinTextField(
              controller: _notes,
              label: 'Description (optional)',
              maxLines: 2,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.coral)),
            ],
            const SizedBox(height: 16),
            FinPrimaryButton(
              label: _saving ? 'Saving…' : 'Save income source',
              loading: _saving,
              expand: true,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
