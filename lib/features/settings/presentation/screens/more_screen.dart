import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/cloud_session_store.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';

final _profileNameProvider = FutureProvider.autoDispose<String>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final row = await (db.select(db.userProfiles)..limit(1)).getSingleOrNull();
  final name = row?.name.trim();
  if (name == null || name.isEmpty) return 'FinTrack user';
  return name;
});

final _accountSessionProvider =
    FutureProvider.autoDispose<({bool signedIn, String? email, String? org})>(
  (ref) async {
    final store = CloudSessionStore();
    return (
      signedIn: await store.isConnected,
      email: await store.email,
      org: await store.organizationName,
    );
  },
);

/// Profile tab — account identity + shortcuts to every module.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(primaryCurrencyProvider).valueOrNull ?? 'AED';
    final hide = ref.watch(privacyHideBalancesProvider);
    final name = ref.watch(_profileNameProvider).valueOrNull ?? 'FinTrack user';
    final session = ref.watch(_accountSessionProvider).valueOrNull;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final hPad = context.pagePadding.horizontal / 2;

    final finance = <_ProfileLink>[
      _ProfileLink('Income', 'Salary & sources', Icons.trending_up_rounded,
          AppRoutes.income, AppColors.teal),
      _ProfileLink('Budgets', 'Limits & alerts', Icons.pie_chart_rounded,
          AppRoutes.budgets, AppColors.orange),
      _ProfileLink('Savings', 'Goals & allocate', Icons.savings_rounded,
          AppRoutes.savings, AppColors.blue),
      _ProfileLink('Debt hub', 'Loans & cards', Icons.credit_score_rounded,
          AppRoutes.debtHub, AppColors.coral),
      _ProfileLink('Reports', 'Charts & export', Icons.auto_graph_rounded,
          AppRoutes.reports, AppColors.purple),
      _ProfileLink('Planner', 'Month plan', Icons.event_note_rounded,
          AppRoutes.planner, AppColors.pink),
    ];

    final tools = <_ProfileLink>[
      _ProfileLink('Salary', 'Schedules', Icons.payments_outlined,
          AppRoutes.salary, AppColors.purple),
      _ProfileLink('Loans', 'EMI tracking', Icons.account_balance_outlined,
          AppRoutes.loans, AppColors.purple),
      _ProfileLink('Credit cards', 'Limits & due', Icons.credit_card_rounded,
          AppRoutes.creditCards, AppColors.coral),
      _ProfileLink('Borrowed', 'Personal debt', Icons.people_outline_rounded,
          AppRoutes.personalDebts, AppColors.orange),
      _ProfileLink('Remittances', 'Family FX', Icons.send_outlined,
          AppRoutes.remittances, AppColors.blue),
      _ProfileLink('Bills', 'Recurring', Icons.event_repeat_rounded,
          AppRoutes.bills, AppColors.pink),
      _ProfileLink('Calendar', 'Timeline', Icons.calendar_month_rounded,
          AppRoutes.calendar, AppColors.purple),
      _ProfileLink('Backup', 'Export data', Icons.backup_outlined,
          AppRoutes.backup, AppColors.slate),
      _ProfileLink('Cloud', 'License & sync', Icons.cloud_outlined,
          AppRoutes.cloud, AppColors.teal),
      _ProfileLink('Plans', 'Free · trial · paid', Icons.workspace_premium_outlined,
          AppRoutes.plans, AppColors.purple),
    ];

    return FinScaffold(
      title: 'Profile',
      subtitle: 'Account & tools',
      actions: [
        IconButton(
          tooltip: hide ? 'Show balances' : 'Hide balances',
          onPressed: () =>
              ref.read(privacyHideBalancesProvider.notifier).toggle(),
          icon: Icon(hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        ),
        IconButton(
          tooltip: 'Settings',
          onPressed: () => context.push(AppRoutes.settings),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          hPad,
          8,
          hPad,
          ShellInsets.clearance + 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _ProfileHero(name: name, currency: currency, hide: hide),
          const SizedBox(height: 14),
          _AccountCard(
            signedIn: session?.signedIn == true,
            email: session?.email,
            org: session?.org,
            onSignIn: () => context.push(AppRoutes.login),
            onInvite: () => context.push(AppRoutes.inviteMember),
            onSignOut: () async {
              await FintrackApiClient().logout();
              await ref.read(securityServiceProvider).setLocked(true);
              ref.invalidate(_accountSessionProvider);
              if (context.mounted) context.go(AppRoutes.login);
            },
          ),
          const SizedBox(height: 14),
          _QuickRow(
            items: [
              (
                'Settings',
                Icons.tune_rounded,
                AppColors.purple,
                () => context.push(AppRoutes.settings),
              ),
              (
                'Security',
                Icons.lock_outline_rounded,
                AppColors.orange,
                () => context.push(AppRoutes.security),
              ),
              (
                'Backup',
                Icons.cloud_upload_outlined,
                AppColors.blue,
                () => context.push(AppRoutes.backup),
              ),
              (
                'Cloud',
                Icons.cloud_sync_outlined,
                AppColors.teal,
                () => context.push(AppRoutes.cloud),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionHeader('Finance', color: AppColors.purple),
          const SizedBox(height: 10),
          _LinkGrid(links: finance, landscape: isLandscape),
          const SizedBox(height: 18),
          SectionHeader('More tools', color: AppColors.orange),
          const SizedBox(height: 10),
          _LinkGrid(links: tools, landscape: isLandscape),
          const SizedBox(height: 16),
          const Center(child: BrandLogo(height: 28)),
          const SizedBox(height: 8),
          Text(
            currency,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.slate,
                ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.signedIn,
    required this.email,
    required this.org,
    required this.onSignIn,
    required this.onInvite,
    required this.onSignOut,
  });

  final bool signedIn;
  final String? email;
  final String? org;
  final VoidCallback onSignIn;
  final VoidCallback onInvite;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            signedIn ? 'Signed in' : 'Account',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            signedIn
                ? '${email ?? 'Connected'}${org != null ? '\n$org' : ''}'
                : 'Sign in so wallets & expenses restore after reinstall.',
            style: const TextStyle(color: AppColors.slate, height: 1.35),
          ),
          const SizedBox(height: 12),
          if (!signedIn)
            FinPrimaryButton(
              label: 'Sign in / Create account',
              expand: true,
              onPressed: onSignIn,
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onInvite,
                    child: const Text('Invite'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSignOut,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.coral,
                    ),
                    child: const Text('Sign out'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.name,
    required this.currency,
    required this.hide,
  });
  final String name;
  final String currency;
  final bool hide;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.hero,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Primary currency · $currency',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hide ? 'Balances hidden' : 'Balances visible',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => context.push(AppRoutes.settings),
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.18),
            ),
            icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}

class _QuickRow extends StatelessWidget {
  const _QuickRow({required this.items});
  final List<(String, IconData, Color, VoidCallback)> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: items[i].$4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: items[i].$3.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(items[i].$2, color: items[i].$3, size: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        items[i].$1,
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
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProfileLink {
  const _ProfileLink(
    this.title,
    this.subtitle,
    this.icon,
    this.route,
    this.color,
  );
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final Color color;
}

class _LinkGrid extends StatelessWidget {
  const _LinkGrid({required this.links, required this.landscape});
  final List<_ProfileLink> links;
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = landscape
        ? (width >= 900 ? 4 : 3)
        : (width >= 600 ? 3 : 2);

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: links.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: landscape ? 1.55 : 1.35,
      ),
      itemBuilder: (context, i) {
        final item = links[i];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => context.push(item.route),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.icon, color: item.color, size: 18),
                  ),
                  const Spacer(),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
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
          ),
        );
      },
    );
  }
}
