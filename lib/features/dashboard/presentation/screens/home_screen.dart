import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_charts.dart';
import '../../../../core/widgets/fin_widgets.dart';
import '../../../accounts/presentation/screens/accounts_screen.dart';
import '../../data/repositories/dashboard_repository.dart';

final dashboardProvider = FutureProvider.autoDispose<DashboardSnapshot>((
  ref,
) async {
  final currency = await ref.watch(primaryCurrencyProvider.future);
  return ref.watch(dashboardRepositoryProvider).load(currency: currency);
});

enum _StatsPeriod { day, week, month, year }

enum _ChartKind { trend, compare, categories }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  _StatsPeriod _period = _StatsPeriod.month;
  _ChartKind _chartKind = _ChartKind.trend;
  int _walletPage = 0;
  int? _touchedSpot;
  late final PageController _walletController;

  @override
  void initState() {
    super.initState();
    _walletController = PageController(viewportFraction: 0.92);
  }

  @override
  void dispose() {
    _walletController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dash = ref.watch(dashboardProvider);
    final accounts = ref.watch(accountsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        // Full-bleed wash so it paints behind the transparent bottom bar.
        decoration: const BoxDecoration(gradient: AppColors.pageWash),
        child: SafeArea(
          bottom: false,
          child: dash.when(
            loading: () => const SkeletonList(),
            error: (e, _) => ErrorState(
              message: e.toString(),
              onRetry: () => ref.invalidate(dashboardProvider),
            ),
            data: (s) {
              final wallets = (accounts.valueOrNull ?? [])
                  .where(
                    (a) =>
                        a.type != AccountType.creditCard.name &&
                        !(a.type == AccountType.other.name &&
                            a.name.toLowerCase().contains('liability')),
                  )
                  .toList();

              return RefreshIndicator(
                color: AppColors.purple,
                onRefresh: () async {
                  ref.invalidate(dashboardProvider);
                  ref.invalidate(accountsProvider);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    ShellInsets.clearance +
                        24 +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    _TotalBalanceHeader(
                      balance: s.liquidBalance,
                      income: s.monthlyIncome,
                      spend: s.monthlyExpenses,
                      hide: hide,
                      onMenu: () => context.go(AppRoutes.more),
                      onToggleHide: () => ref
                          .read(privacyHideBalancesProvider.notifier)
                          .toggle(),
                    ),
                    const SizedBox(height: 12),
                    _MetricStrip(snapshot: s, hide: hide),
                    const SizedBox(height: 14),
                    _MonthlyLimitCard(snapshot: s, hide: hide),
                    const SizedBox(height: 14),
                    _WalletBanners(
                      wallets: wallets,
                      hide: hide,
                      page: _walletPage,
                      controller: _walletController,
                      onPage: (p) => setState(() => _walletPage = p),
                      onAdd: () => context.push(AppRoutes.addAccount),
                      onOpenAll: () => context.go(AppRoutes.accounts),
                    ),
                    const SizedBox(height: 14),
                    const _QuickNavGrid(),
                    const SizedBox(height: 14),
                    _HealthWealthRow(snapshot: s, hide: hide),
                    const SizedBox(height: 14),
                    _StatsCard(
                      snapshot: s,
                      period: _period,
                      chartKind: _chartKind,
                      touchedSpot: _touchedSpot,
                      hide: hide,
                      onPeriod: (p) => setState(() {
                        _period = p;
                        _touchedSpot = null;
                      }),
                      onChartKind: (k) => setState(() {
                        _chartKind = k;
                        _touchedSpot = null;
                      }),
                      onTouch: (i) => setState(() => _touchedSpot = i),
                    ),
                    const SizedBox(height: 14),
                    _CashFlowBars(snapshot: s, hide: hide),
                    const SizedBox(height: 14),
                    _SpendSection(snapshot: s, hide: hide),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MetricStrip extends StatelessWidget {
  const _MetricStrip({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, Color, IconData)>[
      (
        'Income',
        snapshot.monthlyIncome.format(hide: hide, compact: true),
        AppColors.teal,
        Icons.south_west_rounded,
      ),
      (
        'Spend',
        snapshot.monthlyExpenses.format(hide: hide, compact: true),
        AppColors.coral,
        Icons.north_east_rounded,
      ),
      (
        'Saved',
        snapshot.monthlySavings.format(hide: hide, compact: true),
        AppColors.blue,
        Icons.savings_rounded,
      ),
      (
        'Net worth',
        snapshot.netWorth.format(hide: hide, compact: true),
        AppColors.purple,
        Icons.account_balance_rounded,
      ),
    ];

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final item = items[i];
          return Container(
            width: 132,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  item.$3.withValues(alpha: 0.18),
                  item.$3.withValues(alpha: 0.06),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: item.$3.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(item.$4, size: 16, color: item.$3),
                    const SizedBox(width: 6),
                    Text(
                      item.$1,
                      style: TextStyle(
                        color: item.$3,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.$2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MonthlyLimitCard extends StatelessWidget {
  const _MonthlyLimitCard({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final currency = snapshot.currency;
    if (!snapshot.hasMonthlyLimit) {
      return Material(
        color: AppColors.purple.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => context.push(AppRoutes.budgets),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.purple.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.flag_rounded,
                    color: AppColors.purple,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Set monthly spending limit',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Track spent vs remaining from your expenses',
                        style: TextStyle(color: AppColors.slate, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.slate),
              ],
            ),
          ),
        ),
      );
    }

    final limit = snapshot.monthlyLimitMinor!;
    final spent = snapshot.monthlyLimitSpentMinor ?? 0;
    final remaining = snapshot.monthlyLimitRemainingMinor ?? (limit - spent);
    final util = snapshot.monthlyLimitUtilization;
    final color = util >= 1
        ? AppColors.coral
        : util >= 0.9
            ? AppColors.orange
            : util >= 0.75
                ? AppColors.yellow
                : AppColors.teal;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => context.push(AppRoutes.budgets),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFEEF0F3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Monthly limit',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                  ),
                  Text(
                    '${(util * 100).clamp(0, 999).round()}% used',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: util.clamp(0, 1),
                  minHeight: 8,
                  backgroundColor: const Color(0xFFEEF0F3),
                  color: color,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _limitKv(
                      'Spent',
                      Money.fromMinor(spent, currency).format(hide: hide),
                      AppColors.coral,
                    ),
                  ),
                  Expanded(
                    child: _limitKv(
                      'Remaining',
                      Money.fromMinor(remaining, currency).format(hide: hide),
                      remaining < 0 ? AppColors.coral : AppColors.teal,
                    ),
                  ),
                  Expanded(
                    child: _limitKv(
                      'Limit',
                      Money.fromMinor(limit, currency).format(hide: hide),
                      AppColors.slate,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _limitKv(String k, String v, Color c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: const TextStyle(color: AppColors.slate, fontSize: 11)),
        Text(
          v,
          style: TextStyle(fontWeight: FontWeight.w800, color: c, fontSize: 13),
        ),
      ],
    );
  }
}

class _HealthWealthRow extends StatelessWidget {
  const _HealthWealthRow({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    // Repository returns 0–100. Guard NaN/Infinity and clamp for the gauge.
    final raw = snapshot.healthScore;
    final score = (!raw.isFinite ? 0.0 : raw).clamp(0.0, 100.0);
    final progress = (score / 100.0).clamp(0.0, 1.0);
    final scoreLabel = score.round();
    final color = scoreLabel >= 70
        ? AppColors.teal
        : scoreLabel >= 40
            ? AppColors.orange
            : AppColors.coral;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 118),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  height: 58,
                  child: CustomPaint(
                    painter: _HealthRingPainter(
                      progress: progress,
                      color: color,
                      track: color.withValues(alpha: 0.14),
                    ),
                    child: Center(
                      child: Text(
                        '$scoreLabel',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: color,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Health score',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Daily ${snapshot.dailyAllowance.format(hide: hide, compact: true)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.slate,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Left ${snapshot.availableBudget.format(hide: hide, compact: true)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.slate,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 118),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: AppColors.walletOrange,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Today spend',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    snapshot.todaySpend.format(hide: hide, compact: true),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  snapshot.scheduledCount > 0
                      ? '${snapshot.scheduledCount} bills due'
                      : 'No bills due soon',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HealthRingPainter extends CustomPainter {
  _HealthRingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 5;
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    final sweep = 2 * 3.141592653589793 * progress.clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.141592653589793 / 2,
      sweep,
      false,
      valuePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HealthRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.track != track;
  }
}

class _CashFlowBars extends StatelessWidget {
  const _CashFlowBars({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final bars = [
      for (final p in snapshot.cashFlowHistory.skip(
        (snapshot.cashFlowHistory.length - 6).clamp(0, 12),
      ))
        (
          label: DateFormat('MMM').format(p.date),
          income: p.incomeMinor.toDouble(),
          expense: p.expenseMinor.toDouble(),
        ),
    ];
    if (bars.every((b) => b.income <= 0 && b.expense <= 0)) {
      return const SizedBox.shrink();
    }
    return FinColorBarCard(
      title: 'Income vs expenses',
      bars: bars,
    );
  }
}

class _TotalBalanceHeader extends StatelessWidget {
  const _TotalBalanceHeader({
    required this.balance,
    required this.income,
    required this.spend,
    required this.hide,
    required this.onMenu,
    required this.onToggleHide,
  });

  final Money balance;
  final Money income;
  final Money spend;
  final bool hide;
  final VoidCallback onMenu;
  final VoidCallback onToggleHide;

  @override
  Widget build(BuildContext context) {
    final month = DateFormat.MMM().format(DateTime.now());
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF5B4AD6),
            Color(0xFF7C5CFC),
            Color(0xFF4F8CFF),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5B4AD6).withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -48,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              left: -28,
              bottom: -40,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 56,
              bottom: 18,
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 2,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$month overview',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      const Spacer(),
                      _HeroIconButton(
                        icon: hide
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        onTap: onToggleHide,
                      ),
                      const SizedBox(width: 8),
                      _HeroIconButton(
                        icon: Icons.apps_rounded,
                        onTap: onMenu,
                        filled: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Total Balance',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      balance.format(hide: hide),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 32,
                        letterSpacing: -0.8,
                        height: 1.05,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroStatChip(
                          label: 'Income',
                          value: income.format(hide: hide, compact: true),
                          icon: Icons.south_west_rounded,
                          tint: const Color(0xFF7DFFC8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _HeroStatChip(
                          label: 'Spend',
                          value: spend.format(hide: hide, compact: true),
                          icon: Icons.north_east_rounded,
                          tint: const Color(0xFFFFC4A8),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroIconButton extends StatelessWidget {
  const _HeroIconButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled
          ? Colors.white
          : Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            icon,
            size: 20,
            color: filled ? const Color(0xFF5B4AD6) : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _HeroStatChip extends StatelessWidget {
  const _HeroStatChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: tint),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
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

class _WalletBanners extends StatelessWidget {
  const _WalletBanners({
    required this.wallets,
    required this.hide,
    required this.page,
    required this.controller,
    required this.onPage,
    required this.onAdd,
    required this.onOpenAll,
  });

  final List<Account> wallets;
  final bool hide;
  final int page;
  final PageController controller;
  final ValueChanged<int> onPage;
  final VoidCallback onAdd;
  final VoidCallback onOpenAll;

  String _typeLabel(String type) {
    for (final t in AccountType.values) {
      if (t.name == type) return t.label;
    }
    return type;
  }

  @override
  Widget build(BuildContext context) {
    if (wallets.isEmpty) {
      return GestureDetector(
        onTap: onAdd,
        child: Container(
          height: 148,
          decoration: BoxDecoration(
            gradient: AppColors.walletPurple,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(18),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add your first wallet',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Bank, cash, salary or digital wallet',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Spacer(),
              Icon(Icons.add_circle_outline, color: Colors.white, size: 28),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 152,
          child: PageView.builder(
            controller: controller,
            itemCount: wallets.length,
            onPageChanged: onPage,
            itemBuilder: (context, i) {
              final a = wallets[i];
              final gradient =
                  AppColors.walletBanners[i % AppColors.walletBanners.length];
              final money =
                  Money.fromMinor(a.currentBalanceMinor, a.currency);
              final subtitle = [
                if (a.bankName != null && a.bankName!.trim().isNotEmpty)
                  a.bankName!,
                _typeLabel(a.type),
              ].join(' · ');
              return Padding(
                padding: EdgeInsets.only(right: i == wallets.length - 1 ? 0 : 10),
                child: GestureDetector(
                  onTap: onOpenAll,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: gradient,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.account_balance_wallet_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              a.currency,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          (a.nickname?.trim().isNotEmpty ?? false)
                              ? a.nickname!.trim()
                              : a.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (a.nickname?.trim().isNotEmpty ?? false) a.name,
                            if (subtitle.isNotEmpty) subtitle,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          money.format(hide: hide),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < wallets.length && i < 8; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: page == i ? 14 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: page == i ? AppColors.purple : const Color(0xFFD1D5DB),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _QuickNavGrid extends StatelessWidget {
  const _QuickNavGrid();

  @override
  Widget build(BuildContext context) {
    final items = <(String, IconData, Color, String)>[
      ('Income', Icons.trending_up_rounded, AppColors.teal, AppRoutes.income),
      (
        'Wallets',
        Icons.account_balance_wallet_rounded,
        AppColors.purple,
        AppRoutes.accounts,
      ),
      ('Expenses', Icons.receipt_long_rounded, AppColors.coral, AppRoutes.expenses),
      ('Budgets', Icons.pie_chart_rounded, AppColors.orange, AppRoutes.budgets),
      ('Savings', Icons.savings_rounded, AppColors.blue, AppRoutes.savings),
      ('Debt', Icons.credit_score_rounded, AppColors.pink, AppRoutes.debtHub),
      ('Reports', Icons.auto_graph_rounded, AppColors.purple, AppRoutes.reports),
      ('More', Icons.apps_rounded, AppColors.slate, AppRoutes.more),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Go to',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.95,
          ),
          itemBuilder: (context, i) {
            final item = items[i];
            return InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                if (item.$4 == AppRoutes.accounts ||
                    item.$4 == AppRoutes.expenses ||
                    item.$4 == AppRoutes.more ||
                    item.$4 == AppRoutes.home) {
                  context.go(item.$4);
                } else {
                  context.push(item.$4);
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: item.$3.withValues(alpha: 0.10),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: item.$3.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.$2, color: item.$3, size: 18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.snapshot,
    required this.period,
    required this.chartKind,
    required this.touchedSpot,
    required this.hide,
    required this.onPeriod,
    required this.onChartKind,
    required this.onTouch,
  });

  final DashboardSnapshot snapshot;
  final _StatsPeriod period;
  final _ChartKind chartKind;
  final int? touchedSpot;
  final bool hide;
  final ValueChanged<_StatsPeriod> onPeriod;
  final ValueChanged<_ChartKind> onChartKind;
  final ValueChanged<int?> onTouch;

  List<({String label, double value})> _points() {
    final now = DateTime.now();
    final txs = snapshot.chartTransactions
        .where(
          (t) =>
              t.type == TransactionType.expense.name ||
              t.type == TransactionType.creditCardPurchase.name ||
              t.type == TransactionType.remittance.name,
        )
        .toList();

    switch (period) {
      case _StatsPeriod.day:
        final start = DateTime(now.year, now.month, now.day);
        final buckets = List<double>.filled(6, 0);
        for (final t in txs) {
          final local = t.occurredAt.toLocal();
          if (local.isBefore(start)) continue;
          final slot = (local.hour / 4).floor().clamp(0, 5);
          buckets[slot] += t.amountMinor.toDouble();
        }
        const labels = ['00', '04', '08', '12', '16', '20'];
        return [
          for (var i = 0; i < 6; i++) (label: labels[i], value: buckets[i]),
        ];
      case _StatsPeriod.week:
        final start = now.subtract(Duration(days: now.weekday - 1));
        final dayStart = DateTime(start.year, start.month, start.day);
        final buckets = List<double>.filled(7, 0);
        for (final t in txs) {
          final local = t.occurredAt.toLocal();
          if (local.isBefore(dayStart)) continue;
          final idx = local.difference(dayStart).inDays;
          if (idx < 0 || idx > 6) continue;
          buckets[idx] += t.amountMinor.toDouble();
        }
        const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        return [
          for (var i = 0; i < 7; i++) (label: labels[i], value: buckets[i]),
        ];
      case _StatsPeriod.month:
        return [
          for (final p in snapshot.cashFlowHistory.skip(
            (snapshot.cashFlowHistory.length - 6).clamp(0, 12),
          ))
            (
              label: DateFormat('MMM').format(p.date),
              value: p.expenseMinor.toDouble(),
            ),
        ];
      case _StatsPeriod.year:
        final buckets = List<double>.filled(12, 0);
        for (final p in snapshot.cashFlowHistory) {
          if (p.year != now.year) continue;
          buckets[p.month - 1] = p.expenseMinor.toDouble();
        }
        return [
          for (var m = 0; m < now.month; m++)
            (
              label: DateFormat('MMM').format(DateTime(now.year, m + 1)),
              value: buckets[m],
            ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = _points();
    final maxY = points.fold<double>(1, (a, b) => a > b.value ? a : b.value);
    final touched = touchedSpot;
    final tip = touched != null && touched >= 0 && touched < points.length
        ? Money.fromMinor(points[touched].value.round(), snapshot.currency)
            .format(hide: hide)
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'All Statistic',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
              ),
              const Spacer(),
              Text(
                'Spend ${snapshot.monthlyExpenses.format(hide: hide, compact: true)}',
                style: const TextStyle(
                  color: AppColors.purple,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F0F8),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                for (final p in _StatsPeriod.values)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => onPeriod(p),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: period == p ? AppColors.purple : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          p.name[0].toUpperCase() + p.name.substring(1),
                          style: TextStyle(
                            color: period == p ? Colors.white : AppColors.slate,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final k in _ChartKind.values) ...[
                if (k != _ChartKind.values.first) const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChartKind(k),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: chartKind == k
                            ? AppColors.blueSoft
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: chartKind == k
                              ? AppColors.blue
                              : AppColors.slate.withValues(alpha: 0.15),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        switch (k) {
                          _ChartKind.trend => 'Trend',
                          _ChartKind.compare => 'Compare',
                          _ChartKind.categories => 'Categories',
                        },
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                          color: chartKind == k
                              ? AppColors.blue
                              : AppColors.slate,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          if (chartKind == _ChartKind.categories)
            _CategoryDonut(snapshot: snapshot, hide: hide)
          else if (chartKind == _ChartKind.compare)
            _CompareBars(snapshot: snapshot, hide: hide)
          else if (points.every((p) => p.value <= 0))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Text(
                  'No spending in this period yet',
                  style: TextStyle(color: AppColors.slate),
                ),
              ),
            )
          else
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: maxY * 1.25,
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: true,
                    touchCallback: (event, response) {
                      if (!event.isInterestedForInteractions ||
                          response?.lineBarSpots == null ||
                          response!.lineBarSpots!.isEmpty) {
                        onTouch(null);
                        return;
                      }
                      onTouch(response.lineBarSpots!.first.x.toInt());
                    },
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => AppColors.purple,
                      getTooltipItems: (spots) => spots
                          .map(
                            (s) => LineTooltipItem(
                              Money.fromMinor(
                                s.y.round(),
                                snapshot.currency,
                              ).format(hide: hide),
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: AppColors.slate.withValues(alpha: 0.08),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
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
                        interval: 1,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              points[i].label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.slate,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < points.length; i++)
                          FlSpot(i.toDouble(), points[i].value),
                      ],
                      isCurved: true,
                      barWidth: 3.5,
                      color: AppColors.blue,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, bar, index) =>
                            FlDotCirclePainter(
                          radius: touched == spot.x.toInt() ? 5 : 3.5,
                          color: Colors.white,
                          strokeWidth: 3,
                          strokeColor: touched == spot.x.toInt()
                              ? AppColors.purple
                              : AppColors.blue,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.blue.withValues(alpha: 0.28),
                            AppColors.blue.withValues(alpha: 0.02),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ],
                  extraLinesData: ExtraLinesData(
                    verticalLines: [
                      if (touched != null)
                        VerticalLine(
                          x: touched.toDouble(),
                          color: AppColors.purple.withValues(alpha: 0.35),
                          strokeWidth: 18,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (tip != null) ...[
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.purpleSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  tip,
                  style: const TextStyle(
                    color: AppColors.purple,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryDonut extends StatelessWidget {
  const _CategoryDonut({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final rings = snapshot.categoryRings;
    if (rings.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            'No category spend yet',
            style: TextStyle(color: AppColors.slate),
          ),
        ),
      );
    }
    return FinDonutCard(
      title: 'Spend by category',
      currency: snapshot.currency,
      hide: hide,
      centerLabel: 'Spend',
      slices: [
        for (var i = 0; i < rings.length; i++)
          ChartSlice(
            label: rings[i].name,
            valueMinor: rings[i].spentMinor,
            color: AppColors.chartPalette[i % AppColors.chartPalette.length],
          ),
      ],
    );
  }
}

class _CompareBars extends StatelessWidget {
  const _CompareBars({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final bars = [
      for (final p in snapshot.cashFlowHistory.skip(
        (snapshot.cashFlowHistory.length - 6).clamp(0, 12),
      ))
        (
          label: DateFormat('MMM').format(p.date),
          income: p.incomeMinor.toDouble(),
          expense: p.expenseMinor.toDouble(),
        ),
    ];
    if (bars.every((b) => b.income <= 0 && b.expense <= 0)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(
            'No income/expense history yet',
            style: TextStyle(color: AppColors.slate),
          ),
        ),
      );
    }
    return FinColorBarCard(title: 'Income vs spend', bars: bars);
  }
}

class _SpendSection extends StatelessWidget {
  const _SpendSection({required this.snapshot, required this.hide});
  final DashboardSnapshot snapshot;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final txs = snapshot.todayTransactions.isNotEmpty
        ? snapshot.todayTransactions
        : snapshot.recentTransactions.take(6).toList();
    final cats = snapshot.categoryRings.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'All Spend',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => context.go(AppRoutes.expenses),
              child: const Text('See all', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        if (cats.isNotEmpty) ...[
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cats.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
            ),
            itemBuilder: (context, i) {
              final c = cats[i];
              final color =
                  AppColors.chartPalette[i % AppColors.chartPalette.length];
              final total = snapshot.monthlyExpenses.minorUnits;
              final pct = total <= 0
                  ? 0
                  : ((c.spentMinor / total) * 100).round();
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.category_rounded, color: color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '$pct%',
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: txs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      const Text(
                        'No spending yet',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add a real expense to fill this list and the graph.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.slate),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.purple,
                        ),
                        onPressed: () =>
                            context.push(AppRoutes.addTransaction),
                        child: const Text('Add expense'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < txs.length; i++) ...[
                      _SpendRow(tx: txs[i], hide: hide),
                      if (i < txs.length - 1)
                        const Divider(height: 1, indent: 70, endIndent: 16),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SpendRow extends StatelessWidget {
  const _SpendRow({required this.tx, required this.hide});
  final Transaction tx;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TransactionType.income.name;
    final money = Money.fromMinor(tx.amountMinor, tx.currency);
    final color = isIncome ? AppColors.teal : AppColors.orange;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.merchant ?? tx.description ?? tx.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  DateFormat.MMMd().add_jm().format(tx.occurredAt.toLocal()),
                  style: const TextStyle(color: AppColors.slate, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '${isIncome ? '+' : '-'}${money.format(hide: hide)}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: isIncome ? AppColors.teal : AppColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }
}
