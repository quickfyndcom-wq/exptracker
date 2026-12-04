import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/money.dart';
import 'fin_widgets.dart';

class ChartSlice {
  const ChartSlice({
    required this.label,
    required this.valueMinor,
    required this.color,
  });

  final String label;
  final int valueMinor;
  final Color color;
}

class FinDonutCard extends StatelessWidget {
  const FinDonutCard({
    super.key,
    required this.title,
    required this.slices,
    required this.currency,
    this.hide = false,
    this.centerLabel,
  });

  final String title;
  final List<ChartSlice> slices;
  final String currency;
  final bool hide;
  final String? centerLabel;

  @override
  Widget build(BuildContext context) {
    final positive = slices.where((s) => s.valueMinor > 0).toList();
    final total = positive.fold<int>(0, (a, b) => a + b.valueMinor);

    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 12),
          if (positive.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No data for this chart yet',
                  style: TextStyle(color: AppColors.slate),
                ),
              ),
            )
          else
            SizedBox(
              height: 190,
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 3,
                            centerSpaceRadius: 46,
                            startDegreeOffset: -90,
                            sections: [
                              for (var i = 0; i < positive.length; i++)
                                PieChartSectionData(
                                  color: positive[i].color,
                                  value: positive[i].valueMinor.toDouble(),
                                  title: total == 0
                                      ? ''
                                      : '${((positive[i].valueMinor / total) * 100).round()}%',
                                  radius: 34,
                                  titleStyle: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              centerLabel ?? 'Total',
                              style: const TextStyle(
                                color: AppColors.slate,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              Money.fromMinor(total, currency)
                                  .format(hide: hide, compact: true),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: ListView(
                      children: [
                        for (final s in positive)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: s.color,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    s.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                Text(
                                  Money.fromMinor(s.valueMinor, currency)
                                      .format(hide: hide, compact: true),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11,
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
    );
  }
}

class FinColorBarCard extends StatelessWidget {
  const FinColorBarCard({
    super.key,
    required this.title,
    required this.bars,
    this.maxY,
  });

  final String title;
  final List<({String label, double income, double expense})> bars;
  final double? maxY;

  @override
  Widget build(BuildContext context) {
    final computedMax = bars
        .expand((b) => [b.income, b.expense])
        .fold<double>(1, (a, b) => a > b ? a : b);

    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _legend('Income', AppColors.teal),
              const SizedBox(width: 14),
              _legend('Expense', AppColors.coral),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: (maxY ?? computedMax) * 1.2,
                barTouchData: BarTouchData(enabled: true),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= bars.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            bars[i].label,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppColors.slate.withValues(alpha: 0.08),
                    strokeWidth: 1,
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < bars.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: bars[i].income,
                          width: 11,
                          borderRadius: BorderRadius.circular(8),
                          gradient: AppColors.income,
                        ),
                        BarChartRodData(
                          toY: bars[i].expense,
                          width: 11,
                          borderRadius: BorderRadius.circular(8),
                          gradient: AppColors.expense,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: AppColors.slate,
          ),
        ),
      ],
    );
  }
}
