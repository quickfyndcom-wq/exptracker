import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';

final debtsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(personalDebtRepositoryProvider).watchAll();
});

class PersonalDebtsScreen extends ConsumerWidget {
  const PersonalDebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(debtsProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Borrowed & lent',
      subtitle: 'Interest on remaining principal',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add debt'),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              title: 'No personal debts',
              message:
                  'Example: borrow 10,000 at 10%/month → month interest 1,000. '
                  'Pay interest + any principal; next month 10% is on the new balance.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final d = rows[i];
              return _DebtCard(
                debt: d,
                hide: hide,
                onPay: () => _pay(context, ref, d),
                onAccrue: () => _accrue(context, ref, d),
                onDelete: () => _delete(context, ref, d),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PersonalDebt debt,
  ) async {
    final ok = await confirmDelete(
      context,
      title: 'Delete debt?',
      message: 'Remove ${debt.counterpartyName} from your list?',
    );
    if (!ok) return;
    await ref.read(personalDebtRepositoryProvider).deleteDebt(debt.id);
  }

  Future<void> _accrue(
    BuildContext context,
    WidgetRef ref,
    PersonalDebt debt,
  ) async {
    try {
      final updated = await ref
          .read(personalDebtRepositoryProvider)
          .accrueMonthlyInterest(debt.id);
      if (!context.mounted) return;
      final interest = Money.fromMinor(
        updated.accruedInterestMinor,
        updated.currency,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Interest added. Interest due now ${interest.format()}. '
            'Principal stays ${Money.fromMinor(updated.outstandingMinor, updated.currency).format()}.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _pay(
    BuildContext context,
    WidgetRef ref,
    PersonalDebt debt,
  ) async {
    final repo = ref.read(personalDebtRepositoryProvider);
    final accounts = await ref
        .read(accountRepositoryProvider)
        .getActiveAccounts();
    if (accounts.isEmpty || !context.mounted) return;

    final amountCtrl = TextEditingController();
    String accountId = accounts.first.id;
    String? preview;

    void refreshPreview(StateSetter setLocal) {
      final pay = Money.fromMajorString(amountCtrl.text, debt.currency);
      if (pay.minorUnits <= 0) {
        setLocal(() => preview = null);
        return;
      }
      final split = FinancialMath.splitDebtPayment(
        payment: pay,
        accruedInterest:
            Money.fromMinor(debt.accruedInterestMinor, debt.currency),
        outstandingPrincipal:
            Money.fromMinor(debt.outstandingMinor, debt.currency),
      );
      final nextPrincipal = debt.outstandingMinor - split.principal.minorUnits;
      final nextInterestOnNew = FinancialMath.periodInterestOnBalance(
        principal: Money.fromMinor(
          nextPrincipal < 0 ? 0 : nextPrincipal,
          debt.currency,
        ),
        ratePercent: repo.rateOf(debt),
      );
      setLocal(() {
        preview =
            'Pays interest ${split.interest.format()} + principal ${split.principal.format()}.\n'
            'New principal ${Money.fromMinor(nextPrincipal < 0 ? 0 : nextPrincipal, debt.currency).format()}.\n'
            'Next month interest (~${repo.rateOf(debt)}%) ≈ ${nextInterestOnNew.format()}.';
      });
    }

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        final bottom = MediaQuery.viewInsetsOf(ctx).bottom;
        return StatefulBuilder(
          builder: (ctx, setLocal) => Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pay · ${debt.counterpartyName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Interest due ${Money.fromMinor(debt.accruedInterestMinor, debt.currency).format()} · '
                  'Principal ${Money.fromMinor(debt.outstandingMinor, debt.currency).format()}',
                  style: const TextStyle(color: AppColors.slate, height: 1.35),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Payment goes to interest first, then reduces principal.',
                  style: TextStyle(fontSize: 12, color: AppColors.slate),
                ),
                const SizedBox(height: 14),
                FinDropdown<String>(
                  value: accountId,
                  label: 'From / into account',
                  prefixIcon: Icons.account_balance_wallet_outlined,
                  items: accounts
                      .map(
                        (a) => DropdownMenuItem(
                          value: a.id,
                          child: Text('${a.name} (${a.currency})'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setLocal(() => accountId = v ?? accountId),
                ),
                const SizedBox(height: 12),
                FinAmountField(
                  controller: amountCtrl,
                  label: 'Payment amount (${debt.currency})',
                  currency: debt.currency,
                  onChanged: (_) => refreshPreview(setLocal),
                ),
                if (preview != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.lavender,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(preview!, style: const TextStyle(height: 1.4)),
                  ),
                ],
                const SizedBox(height: 16),
                FinPrimaryButton(
                  label: 'Record payment',
                  expand: true,
                  icon: Icons.check_rounded,
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (ok != true) return;
    try {
      final result = await repo.repay(
        debtId: debt.id,
        amount: Money.fromMajorString(amountCtrl.text, debt.currency),
        accountId: accountId,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Paid interest ${result.interest.format()} and principal ${result.principal.format()}.',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      amountCtrl.dispose();
    }
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final amount = TextEditingController();
    final rate = TextEditingController(text: '0');
    var borrowed = true;
    String? tip;

    final accounts = await ref
        .read(accountRepositoryProvider)
        .getActiveAccounts();
    if (accounts.isEmpty || !context.mounted) return;
    var accountId = accounts.first.id;
    final currency = await ref.read(primaryCurrencyProvider.future);

    void updateTip(StateSetter setLocal) {
      final principal = Money.fromMajorString(amount.text, currency);
      final r = Decimal.tryParse(rate.text) ?? Decimal.zero;
      if (principal.minorUnits <= 0) {
        setLocal(() => tip = null);
        return;
      }
      final month = FinancialMath.periodInterestOnBalance(
        principal: principal,
        ratePercent: r,
      );
      setLocal(() {
        tip = r <= Decimal.zero
            ? 'No interest. Outstanding stays ${principal.format()} until you repay.'
            : 'Month 1 interest ≈ ${month.format()} ( ${rate.text}% of ${principal.format()} ).\n'
                'If you pay that interest + some principal, next month’s ${rate.text}% is only on the remaining principal.';
      });
    }

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        final bottom = MediaQuery.viewInsetsOf(ctx).bottom;
        return StatefulBuilder(
          builder: (ctx, setLocal) => Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add personal debt',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Interest is % per month on remaining principal — not on the original amount after you repay part of it.',
                    style: TextStyle(
                      color: AppColors.slate,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('I borrowed')),
                      ButtonSegment(value: false, label: Text('I lent')),
                    ],
                    selected: {borrowed},
                    onSelectionChanged: (s) =>
                        setLocal(() => borrowed = s.first),
                  ),
                  const SizedBox(height: 12),
                  FinTextField(
                    controller: name,
                    label: 'Person',
                    prefixIcon: Icons.person_outline,
                  ),
                  const SizedBox(height: 12),
                  FinDropdown<String>(
                    value: accountId,
                    label: borrowed ? 'Money received into' : 'Money sent from',
                    prefixIcon: Icons.account_balance_wallet_outlined,
                    items: accounts
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text('${a.name} (${a.currency})'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setLocal(() => accountId = v ?? accountId),
                  ),
                  const SizedBox(height: 12),
                  FinAmountField(
                    controller: amount,
                    label: 'Principal ($currency)',
                    currency: currency,
                    onChanged: (_) => updateTip(setLocal),
                  ),
                  const SizedBox(height: 12),
                  FinTextField(
                    controller: rate,
                    label: 'Interest % per month (on remaining principal)',
                    hint: 'e.g. 10',
                    prefixIcon: Icons.percent,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => updateTip(setLocal),
                    helper:
                        'Example: 10,000 @ 10% → 1,000 interest. Pay 1,000 + 2,000 principal → balance 8,000 → next interest 800.',
                  ),
                  if (tip != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.lavender,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(tip!, style: const TextStyle(height: 1.4)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FinPrimaryButton(
                    label: 'Save debt',
                    expand: true,
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (ok != true) return;
    try {
      final money = Money.fromMajorString(amount.text, currency);
      final rateText = rate.text.trim().isEmpty ? '0' : rate.text.trim();
      if (borrowed) {
        await ref.read(personalDebtRepositoryProvider).createBorrowed(
              counterpartyName: name.text.trim(),
              amount: money,
              accountId: accountId,
              interestRate: rateText,
            );
      } else {
        await ref.read(personalDebtRepositoryProvider).createLent(
              counterpartyName: name.text.trim(),
              amount: money,
              accountId: accountId,
              interestRate: rateText,
            );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      name.dispose();
      amount.dispose();
      rate.dispose();
    }
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    required this.hide,
    required this.onPay,
    required this.onAccrue,
    required this.onDelete,
  });

  final PersonalDebt debt;
  final bool hide;
  final VoidCallback onPay;
  final VoidCallback onAccrue;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final principal =
        Money.fromMinor(debt.outstandingMinor, debt.currency);
    final interest =
        Money.fromMinor(debt.accruedInterestMinor, debt.currency);
    final total = Money.fromMinor(
      debt.outstandingMinor + debt.accruedInterestMinor,
      debt.currency,
    );
    final rate = debt.interestRate ?? '0';
    final next = FinancialMath.periodInterestOnBalance(
      principal: principal,
      ratePercent: Decimal.tryParse(rate) ?? Decimal.zero,
    );
    final borrowed = debt.direction == DebtDirection.borrowed.name;
    final active = debt.status == 'active';

    return FinCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.counterpartyName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${borrowed ? 'Borrowed' : 'Lent'} · ${debt.status}'
                      '${rate != '0' && rate.isNotEmpty ? ' · $rate%/mo' : ''}',
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                total.format(hide: hide),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
                color: AppColors.coral,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _row('Principal left', principal.format(hide: hide)),
          _row('Interest due', interest.format(hide: hide)),
          if (active && (Decimal.tryParse(rate) ?? Decimal.zero) > Decimal.zero)
            _row('Next month interest if charged', next.format(hide: hide)),
          if (active) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if ((Decimal.tryParse(rate) ?? Decimal.zero) > Decimal.zero)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onAccrue,
                      icon: const Icon(Icons.percent, size: 18),
                      label: const Text('Add month interest'),
                    ),
                  ),
                if ((Decimal.tryParse(rate) ?? Decimal.zero) > Decimal.zero)
                  const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onPay,
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(borrowed ? 'Pay' : 'Collect'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: const TextStyle(color: AppColors.slate)),
          ),
          Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
