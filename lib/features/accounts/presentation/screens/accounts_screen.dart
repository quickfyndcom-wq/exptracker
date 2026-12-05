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
import '../../../../core/widgets/fin_widgets.dart';

final accountsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(accountRepositoryProvider).watchActiveAccounts();
});

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(accountsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    final currencyAsync = ref.watch(primaryCurrencyProvider);

    return FinScaffold(
      title: 'Wallets',
      subtitle: 'Banks, cash & cards',
      actions: [
        IconButton(
          tooltip: hide ? 'Show balances' : 'Hide balances',
          onPressed: () =>
              ref.read(privacyHideBalancesProvider.notifier).toggle(),
          icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
        ),
        IconButton(
          onPressed: () => context.push(AppRoutes.cash),
          icon: const Icon(Icons.payments_outlined),
          tooltip: 'Cash / withdraw',
        ),
        IconButton(
          onPressed: () => context.push(AppRoutes.transfer),
          icon: const Icon(Icons.swap_horiz_rounded),
          tooltip: 'Transfer',
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton.filled(
            onPressed: () => context.push(AppRoutes.addAccount),
            style: IconButton.styleFrom(
              backgroundColor: AppColors.purple,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Add wallet',
          ),
        ),
      ],
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (accounts) {
          final visible = accounts
              .where(
                (a) =>
                    !(a.type == AccountType.other.name &&
                        a.name.contains('liability')),
              )
              .toList();
          if (visible.isEmpty) {
            return _WalletsEmpty(
              onAdd: () => context.push(AppRoutes.addAccount),
            );
          }

          final byCountry = <String, List<Account>>{};
          for (final a in visible) {
            byCountry.putIfAbsent(a.countryCode, () => []).add(a);
          }
          final primary = currencyAsync.valueOrNull ?? 'AED';
          final combined = visible
              .where((a) => a.includeInNetWorth && a.currency == primary)
              .fold<int>(0, (s, a) {
            if (a.type == AccountType.creditCard.name) return s;
            return s + a.currentBalanceMinor;
          });

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              ShellInsets.clearance +
                  24 +
                  MediaQuery.viewPaddingOf(context).bottom,
            ),
            children: [
              _CombinedHero(
                balance: Money.fromMinor(combined, primary),
                walletCount: visible.length,
                hide: hide,
                onAdd: () => context.push(AppRoutes.addAccount),
                onTransfer: () => context.push(AppRoutes.transfer),
                onCash: () => context.push(AppRoutes.cash),
              ),
              const SizedBox(height: 18),
              for (final entry in byCountry.entries) ...[
                SectionHeader(
                  CountryCatalog.labelFor(entry.key),
                  color: AppColors.purple,
                ),
                const SizedBox(height: 8),
                for (final a in entry.value) ...[
                  _ExpandableAccountCard(
                    account: a,
                    hide: hide,
                    primaryCurrency: primary,
                    onArchive: () async {
                      final ok = await confirmDelete(
                        context,
                        title: 'Archive wallet?',
                      );
                      if (ok) {
                        await ref
                            .read(accountRepositoryProvider)
                            .archiveAccount(a.id);
                      }
                    },
                    onToggleOverview: () async {
                      await ref.read(accountRepositoryProvider).updateAccount(
                            a.copyWith(includeInNetWorth: !a.includeInNetWorth),
                          );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CombinedHero extends StatelessWidget {
  const _CombinedHero({
    required this.balance,
    required this.walletCount,
    required this.hide,
    required this.onAdd,
    required this.onTransfer,
    required this.onCash,
  });

  final Money balance;
  final int walletCount;
  final bool hide;
  final VoidCallback onAdd;
  final VoidCallback onTransfer;
  final VoidCallback onCash;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1DB489), Color(0xFF0F9F76), Color(0xFF5B8DEF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Combined balance',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$walletCount wallets',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            balance.format(hide: hide),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 28,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HeroAction(
                  icon: Icons.add_rounded,
                  label: 'Add',
                  onTap: onAdd,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroAction(
                  icon: Icons.payments_outlined,
                  label: 'Cash',
                  onTap: onCash,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _HeroAction(
                  icon: Icons.swap_horiz_rounded,
                  label: 'Transfer',
                  onTap: onTransfer,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroAction extends StatelessWidget {
  const _HeroAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletsEmpty extends StatelessWidget {
  const _WalletsEmpty({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        ShellInsets.clearance + 24 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF7C5CFC),
                Color(0xFF8B7CF6),
                Color(0xFF5B8DEF),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: AppColors.purple.withValues(alpha: 0.30),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Add your bank accounts',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Track multiple banks and cash. When you pay an expense, pick which account to use.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.86),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onAdd,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.purple,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.account_balance_rounded),
                  label: const Text(
                    'Add bank account',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _HintTile(
          icon: Icons.account_balance_rounded,
          title: 'Multiple banks',
          subtitle: 'ADCB, Emirates NBD, salary account…',
          color: AppColors.blue,
        ),
        const SizedBox(height: 10),
        const _HintTile(
          icon: Icons.payments_outlined,
          title: 'Cash wallet',
          subtitle: 'Pay expenses from cash when needed',
          color: AppColors.teal,
        ),
        const SizedBox(height: 10),
        const _HintTile(
          icon: Icons.swap_horiz_rounded,
          title: 'Choose while paying',
          subtitle: 'Pick bank or cash on every expense',
          color: AppColors.orange,
        ),
      ],
    );
  }
}

class _HintTile extends StatelessWidget {
  const _HintTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.slate,
                    fontSize: 12,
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

class _ExpandableAccountCard extends ConsumerStatefulWidget {
  const _ExpandableAccountCard({
    required this.account,
    required this.hide,
    required this.primaryCurrency,
    required this.onArchive,
    required this.onToggleOverview,
  });

  final Account account;
  final bool hide;
  final String primaryCurrency;
  final VoidCallback onArchive;
  final VoidCallback onToggleOverview;

  @override
  ConsumerState<_ExpandableAccountCard> createState() =>
      _ExpandableAccountCardState();
}

class _ExpandableAccountCardState
    extends ConsumerState<_ExpandableAccountCard> {
  bool _open = false;
  List<Transaction> _txs = [];
  String? _converted;
  String? _rateLine;
  bool _loadingTx = false;

  Future<void> _toggle() async {
    setState(() => _open = !_open);
    if (!_open) return;
    setState(() => _loadingTx = true);
    try {
      final repo = ref.read(accountRepositoryProvider);
      final txs = await repo.recentForAccount(widget.account.id);
      final money = Money.fromMinor(
        widget.account.currentBalanceMinor,
        widget.account.currency,
      );
      String? converted;
      String? rateLine;
      if (widget.account.currency != widget.primaryCurrency) {
        try {
          final fx = ref.read(fxServiceProvider);
          final result =
              await fx.convertWithQuote(money, widget.primaryCurrency);
          converted = result.converted.format(hide: widget.hide);
          rateLine =
              '1 ${widget.account.currency} = ${result.quote.rate} '
              '${widget.primaryCurrency} · '
              '${DateFormat.yMMMd().format(result.quote.asOf.toLocal())}';
        } catch (_) {
          converted = 'Rate unavailable';
          rateLine = 'Add an exchange rate to convert this balance';
        }
      }
      if (mounted) {
        setState(() {
          _txs = txs;
          _converted = converted;
          _rateLine = rateLine;
          _loadingTx = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingTx = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    final money = Money.fromMinor(a.currentBalanceMinor, a.currency);
    AccountType type;
    try {
      type = AccountType.values.byName(a.type);
    } catch (_) {
      type = AccountType.other;
    }

    return FinCard(
      onTap: _toggle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(a.colorValue).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_balance_rounded,
                  color: Color(a.colorValue),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (a.nickname?.trim().isNotEmpty ?? false)
                          ? a.nickname!.trim()
                          : a.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      [
                        if (a.nickname?.trim().isNotEmpty ?? false) a.name,
                        type.label,
                        if (a.bankName != null && a.bankName!.trim().isNotEmpty)
                          a.bankName!,
                        CountryCatalog.labelFor(a.countryCode),
                      ].join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.slate,
                          ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money.format(hide: widget.hide),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.slate,
                  ),
                ],
              ),
            ],
          ),
          if (_open) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            _detailRow('Account name', a.name),
            _detailRow(
              'Nickname',
              a.nickname?.trim().isNotEmpty == true ? a.nickname! : '—',
            ),
            _detailRow('Bank / provider', a.bankName ?? '—'),
            _detailRow('Last 4', a.lastFour ?? '—'),
            _detailRow('Country', CountryCatalog.labelFor(a.countryCode)),
            _detailRow('Type', type.label),
            _detailRow('Currency', a.currency),
            _detailRow('Balance', money.format(hide: widget.hide)),
            if (a.notes?.trim().isNotEmpty == true)
              _detailRow('Notes', a.notes!),
            if (_converted != null)
              _detailRow('In ${widget.primaryCurrency}', _converted!),
            if (_rateLine != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  _rateLine!,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.slate,
                      ),
                ),
              ),
            Text(
              'Recent transactions',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            if (_loadingTx)
              const LinearProgressIndicator()
            else if (_txs.isEmpty)
              Text(
                'No recent transactions',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              for (final tx in _txs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tx.description ?? tx.merchant ?? tx.type,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        Money.fromMinor(tx.amountMinor, tx.currency)
                            .format(hide: widget.hide, compact: true),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: tx.type == TransactionType.income.name
                              ? AppColors.emerald
                              : AppColors.coral,
                        ),
                      ),
                    ],
                  ),
                ),
            if (a.type == AccountType.cash.name) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(AppRoutes.cash),
                      icon: const Icon(Icons.atm_rounded, size: 18),
                      label: const Text('Withdraw'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.cash),
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Add cash'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Include in overview',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Turn off to exclude this wallet from combined balance',
              ),
              value: a.includeInNetWorth,
              activeThumbColor: AppColors.purple,
              onChanged: (_) => widget.onToggleOverview(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onArchive,
                child: const Text('Archive'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(k, style: const TextStyle(color: AppColors.slate)),
          ),
          Expanded(
            child: Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
