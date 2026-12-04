import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/fin_charts.dart';
import '../../../../core/widgets/fin_widgets.dart';
import '../../../dashboard/presentation/screens/home_screen.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  String? _message;
  bool _busy = false;

  Future<void> _export(String type) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final now = DateTime.now();
      final from = FinDateUtils.startOfMonth(now);
      final service = ref.read(reportServiceProvider);
      final file = switch (type) {
        'pdf' => await service.exportPdf(from: from, to: now),
        'xlsx' => await service.exportExcel(from: from, to: now),
        _ => await service.exportCsv(from: from, to: now),
      };
      await Share.shareXFiles([XFile(file.path)], text: 'FinTrack report');
      setState(() => _message = 'Exported ${file.path.split('/').last}');
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return FinScaffold(
      title: 'Reports',
      subtitle: 'Charts & exports from your real data',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          dash.when(
            loading: () => const SkeletonList(count: 2),
            error: (e, _) => ErrorState(message: e.toString()),
            data: (s) => Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Income',
                        value: s.monthlyIncome.format(hide: hide, compact: true),
                        icon: Icons.trending_up_rounded,
                        color: AppColors.purple,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        label: 'Expenses',
                        value:
                            s.monthlyExpenses.format(hide: hide, compact: true),
                        icon: Icons.trending_down_rounded,
                        color: AppColors.coral,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Net worth',
                        value: s.netWorth.format(hide: hide, compact: true),
                        icon: Icons.savings_outlined,
                        color: AppColors.purple,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        label: 'Cash flow',
                        value: (s.monthlyIncome - s.monthlyExpenses)
                            .format(hide: hide, compact: true),
                        icon: Icons.waterfall_chart_rounded,
                        color: AppColors.blue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FinColorBarCard(
                  title: '6-month cash flow',
                  bars: [
                    for (final p in s.cashFlowHistory)
                      (
                        label: DateFormat('MMM').format(p.date),
                        income: p.incomeMinor.toDouble(),
                        expense: p.expenseMinor.toDouble(),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                FinDonutCard(
                  title: 'Wealth mix',
                  currency: s.currency,
                  hide: hide,
                  centerLabel: 'Assets',
                  slices: [
                    ChartSlice(
                      label: 'Bank',
                      valueMinor: s.bankBalance.minorUnits,
                      color: AppColors.purple,
                    ),
                    ChartSlice(
                      label: 'Cash',
                      valueMinor: s.cashBalance.minorUnits,
                      color: AppColors.orange,
                    ),
                    ChartSlice(
                      label: 'Other assets',
                      valueMinor: (s.totalAssets.minorUnits -
                              s.bankBalance.minorUnits -
                              s.cashBalance.minorUnits)
                          .clamp(0, 1 << 62),
                      color: AppColors.blue,
                    ),
                    ChartSlice(
                      label: 'Liabilities',
                      valueMinor: s.totalLiabilities.minorUnits,
                      color: AppColors.coral,
                    ),
                  ],
                ),
                if (s.categoryRings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FinDonutCard(
                    title: 'Category spending',
                    currency: s.currency,
                    hide: hide,
                    slices: [
                      for (var i = 0; i < s.categoryRings.length; i++)
                        ChartSlice(
                          label: s.categoryRings[i].name,
                          valueMinor: s.categoryRings[i].spentMinor,
                          color: AppColors
                              .chartPalette[i % AppColors.chartPalette.length],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionHeader('Export', color: AppColors.purple),
          const SizedBox(height: 8),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Export this month from your recorded transactions.',
                  style: TextStyle(color: AppColors.slate),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _export('pdf'),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Export PDF'),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _export('xlsx'),
                  icon: const Icon(Icons.table_chart_outlined),
                  label: const Text('Export Excel'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _export('csv'),
                  icon: const Icon(Icons.file_present_outlined),
                  label: const Text('Export CSV'),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
