import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_form_fields.dart';

class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  List<Account> _accounts = [];
  String? _from;
  String? _to;
  final _amount = TextEditingController();
  final _fee = TextEditingController(text: '0');
  final _destAmount = TextEditingController();
  bool _saving = false;
  String? _error;
  String? _rateHint;
  String? _aiTip;
  bool _aiBusy = false;
  String? _lastGuidePair;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      setState(() {
        _accounts = a
            .where((x) => !x.name.contains('(liability)'))
            .toList();
        if (_accounts.length >= 2) {
          _from = _accounts[0].id;
          _to = _accounts[1].id;
        }
      });
      _refreshRateHint();
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _fee.dispose();
    _destAmount.dispose();
    super.dispose();
  }

  Account? get _fromAcc =>
      _accounts.cast<Account?>().firstWhere((a) => a?.id == _from, orElse: () => null);
  Account? get _toAcc =>
      _accounts.cast<Account?>().firstWhere((a) => a?.id == _to, orElse: () => null);

  bool get _crossCurrency =>
      _fromAcc != null &&
      _toAcc != null &&
      _fromAcc!.currency != _toAcc!.currency;

  Future<void> _refreshRateHint() async {
    if (!_crossCurrency) {
      setState(() {
        _rateHint = null;
        _aiTip = null;
        _lastGuidePair = null;
      });
      return;
    }
    try {
      final fromCcy = _fromAcc!.currency;
      final toCcy = _toAcc!.currency;
      final quote = await ref.read(fxServiceProvider).findRate(fromCcy, toCcy);
      if (!mounted) return;
      if (quote == null) {
        setState(() =>
            _rateHint = 'No rate found. Enter destination amount manually.');
        await _loadAiGuide(
          fromCcy: fromCcy,
          toCcy: toCcy,
          amountMajor: double.tryParse(_amount.text),
        );
        return;
      }
      double? convertedMajor;
      if (_amount.text.trim().isNotEmpty) {
        final src = Money.fromMajorString(_amount.text, fromCcy);
        final converted = src.convertTo(toCcy, quote.rate);
        _destAmount.text = converted.majorDecimal.toStringAsFixed(
          CurrencyCatalog.decimalsFor(toCcy),
        );
        convertedMajor = converted.majorDecimal.toDouble();
      }
      setState(() {
        _rateHint =
            '1 $fromCcy = ${quote.rate} $toCcy · ${CurrencyCatalog.labelFor(fromCcy)} → ${CurrencyCatalog.labelFor(toCcy)}';
      });
      await _loadAiGuide(
        fromCcy: fromCcy,
        toCcy: toCcy,
        amountMajor: double.tryParse(_amount.text),
        convertedAmountMajor: convertedMajor,
        rate: quote.rate.toDouble(),
      );
    } catch (_) {
      setState(() => _rateHint = 'Unable to load exchange rate');
    }
  }

  Future<void> _loadAiGuide({
    required String fromCcy,
    required String toCcy,
    double? amountMajor,
    double? convertedAmountMajor,
    double? rate,
  }) async {
    final pair = '$fromCcy>$toCcy';
    if (_lastGuidePair == pair && _aiTip != null) return;
    _lastGuidePair = pair;
    setState(() => _aiBusy = true);
    try {
      final guide = await FintrackApiClient().currencyGuide(
        fromCurrency: fromCcy,
        toCurrency: toCcy,
        context: 'transfer',
        amountMajor: amountMajor,
        convertedAmountMajor: convertedAmountMajor,
        rate: rate,
      );
      if (!mounted) return;
      final tips = (guide['tips'] is List)
          ? (guide['tips'] as List).whereType<String>().take(2).join(' · ')
          : '';
      setState(() {
        _aiTip =
            '${guide['summary'] ?? ''}${tips.isEmpty ? '' : '\n$tips'}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiTip =
            'Sending ${CurrencyCatalog.labelFor(fromCcy)} → ${CurrencyCatalog.labelFor(toCcy)}. Destination amount uses your FX rate.';
      });
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final from = _fromAcc!;
      final to = _toAcc!;
      final amount = Money.fromMajorString(_amount.text, from.currency);
      final fee = Money.fromMajorString(_fee.text, from.currency);
      Money? dest;
      String? rate;
      DateTime? asOf;
      if (from.currency != to.currency) {
        if (_destAmount.text.trim().isEmpty) {
          throw Exception('Enter the destination amount after conversion');
        }
        dest = Money.fromMajorString(_destAmount.text, to.currency);
        final quote =
            await ref.read(fxServiceProvider).findRate(from.currency, to.currency);
        if (quote != null) {
          rate = quote.rate.toString();
          asOf = quote.asOf;
        } else if (amount.minorUnits > 0) {
          // Derive rate from user-entered destination amount.
          final derived = dest.majorDecimal / amount.majorDecimal;
          rate = derived.toDecimal(scaleOnInfinitePrecision: 10).toString();
          asOf = DateTime.now().toUtc();
        }
      }
      await ref.read(accountRepositoryProvider).transfer(
            fromAccountId: from.id,
            toAccountId: to.id,
            amount: amount,
            fee: fee,
            description: 'Transfer',
            destinationAmount: dest,
            exchangeRate: rate,
            fxAsOf: asOf,
          );
      if (mounted) context.pop();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.lavender,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => _back(context),
          ),
          title: const Text(
            'Transfer',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        body: ResponsiveBody(
          child: ListView(
            padding: EdgeInsets.only(bottom: bottomInset + 24),
            children: [
            FinDropdown<String>(
              value: _from,
              label: 'From account',
              prefixIcon: Icons.north_east,
              items: _accounts
                  .map(
                    (a) => DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.name} · ${CurrencyCatalog.labelFor(a.currency)}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                setState(() {
                  _from = v;
                  _lastGuidePair = null;
                });
                _refreshRateHint();
              },
            ),
            const SizedBox(height: 12),
            FinDropdown<String>(
              value: _to,
              label: 'To account',
              prefixIcon: Icons.south_west,
              items: _accounts
                  .map(
                    (a) => DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.name} · ${CurrencyCatalog.labelFor(a.currency)}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                setState(() {
                  _to = v;
                  _lastGuidePair = null;
                });
                _refreshRateHint();
              },
            ),
            const SizedBox(height: 12),
            FinAmountField(
              controller: _amount,
              label: 'Amount${_fromAcc == null ? '' : ' (${_fromAcc!.currency})'}',
              currency: _fromAcc?.currency ?? 'AED',
              onChanged: (_) {
                if (_crossCurrency) _refreshRateHint();
              },
            ),
            if (_crossCurrency) ...[
              const SizedBox(height: 12),
              FinCardLike(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cross-currency · ${CurrencyCatalog.labelFor(_fromAcc!.currency)} → ${CurrencyCatalog.labelFor(_toAcc!.currency)}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (_rateHint != null)
                      Text(
                        _rateHint!,
                        style: const TextStyle(color: AppColors.slate),
                      ),
                    if (_aiBusy)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (_aiTip != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _aiTip!,
                        style: const TextStyle(fontSize: 13, height: 1.35),
                      ),
                    ],
                    const SizedBox(height: 8),
                    FinAmountField(
                      controller: _destAmount,
                      label:
                          'Destination amount (${_toAcc?.currency ?? ''})',
                      currency: _toAcc?.currency ?? 'AED',
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            FinAmountField(
              controller: _fee,
              label: 'Transfer fee',
              currency: _fromAcc?.currency ?? 'AED',
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.coral)),
            ],
            const SizedBox(height: 20),
            FinPrimaryButton(
              label: _saving ? 'Transferring…' : 'Transfer',
              loading: _saving,
              expand: true,
              icon: Icons.swap_horiz,
              onPressed: _saving ? null : _save,
            ),
          ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight card wrapper without importing fin_widgets circularly issues.
class FinCardLike extends StatelessWidget {
  const FinCardLike({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: child,
    );
  }
}
