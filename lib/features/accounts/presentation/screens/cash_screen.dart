import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../core/widgets/fin_form_fields.dart';

enum _CashMode { add, withdraw }

/// Add physical cash, or withdraw from a bank (auto-deducts the bank).
class CashScreen extends ConsumerStatefulWidget {
  const CashScreen({super.key});

  @override
  ConsumerState<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends ConsumerState<CashScreen> {
  _CashMode _mode = _CashMode.withdraw;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _destAmount = TextEditingController();

  List<Account> _cashAccounts = [];
  List<Account> _bankAccounts = [];
  String? _cashId;
  String? _bankId;
  String? _rateHint;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _destAmount.dispose();
    super.dispose();
  }

  Account? get _cash => _cashAccounts
      .cast<Account?>()
      .firstWhere((a) => a?.id == _cashId, orElse: () => null);

  Account? get _bank => _bankAccounts
      .cast<Account?>()
      .firstWhere((a) => a?.id == _bankId, orElse: () => null);

  bool get _crossCurrency =>
      _mode == _CashMode.withdraw &&
      _bank != null &&
      _cash != null &&
      _bank!.currency != _cash!.currency;

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(accountRepositoryProvider);
      final primary =
          await ref.read(primaryCurrencyProvider.future).catchError((_) => 'AED');
      final cash = await repo.ensureCashAccount(currency: primary);
      final cashList = await repo.getCashAccounts();
      final banks = await repo.getBankAccountsForCash();
      if (!mounted) return;
      setState(() {
        _cashAccounts = cashList.isEmpty ? [cash] : cashList;
        _cashId = _cashAccounts.first.id;
        _bankAccounts = banks;
        _bankId = banks.isEmpty ? null : banks.first.id;
        _loading = false;
      });
      await _refreshFx();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _refreshFx() async {
    if (!_crossCurrency) {
      setState(() => _rateHint = null);
      return;
    }
    try {
      final quote = await ref.read(fxServiceProvider).findRate(
            _bank!.currency,
            _cash!.currency,
          );
      if (!mounted) return;
      if (quote == null) {
        setState(() =>
            _rateHint = 'No FX rate. Enter the cash amount you received.');
        return;
      }
      setState(() {
        _rateHint = '1 ${_bank!.currency} = ${quote.rate} ${_cash!.currency}';
      });
      if (_amount.text.trim().isNotEmpty) {
        final src = Money.fromMajorString(_amount.text, _bank!.currency);
        final converted = src.convertTo(_cash!.currency, quote.rate);
        _destAmount.text = converted.majorDecimal.toStringAsFixed(
          CurrencyCatalog.decimalsFor(_cash!.currency),
        );
      }
    } catch (_) {
      setState(() => _rateHint = 'Unable to load exchange rate');
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(accountRepositoryProvider);
      if (_mode == _CashMode.add) {
        final cash = _cash;
        if (cash == null) throw Exception('Create a cash wallet first');
        await repo.addCash(
          cashAccountId: cash.id,
          amount: Money.fromMajorString(_amount.text, cash.currency),
          description: _note.text.trim().isEmpty ? null : _note.text.trim(),
        );
      } else {
        final bank = _bank;
        final cash = _cash;
        if (bank == null) throw Exception('Choose a bank to withdraw from');
        if (cash == null) throw Exception('Choose a cash wallet');
        Money? dest;
        String? rate;
        DateTime? asOf;
        if (bank.currency != cash.currency) {
          if (_destAmount.text.trim().isEmpty) {
            throw Exception('Enter the cash amount received after conversion');
          }
          dest = Money.fromMajorString(_destAmount.text, cash.currency);
          final quote = await ref
              .read(fxServiceProvider)
              .findRate(bank.currency, cash.currency);
          if (quote != null) {
            rate = quote.rate.toString();
            asOf = quote.asOf;
          } else {
            final src = Money.fromMajorString(_amount.text, bank.currency);
            if (src.minorUnits > 0) {
              final derived = dest.majorDecimal / src.majorDecimal;
              rate = derived.toDecimal(scaleOnInfinitePrecision: 10).toString();
              asOf = DateTime.now().toUtc();
            }
          }
        }
        await repo.withdrawCashFromBank(
          bankAccountId: bank.id,
          cashAccountId: cash.id,
          amount: Money.fromMajorString(_amount.text, bank.currency),
          description: _note.text.trim().isEmpty ? null : _note.text.trim(),
          destinationAmount: dest,
          exchangeRate: rate,
          fxAsOf: asOf,
        );
      }
      if (mounted) context.pop();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.accounts);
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
            'Cash',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ResponsiveBody(
                child: ListView(
                  padding: EdgeInsets.only(bottom: bottomInset + 24),
                  children: [
                    SegmentedButton<_CashMode>(
                      segments: const [
                        ButtonSegment(
                          value: _CashMode.withdraw,
                          label: Text('Withdraw'),
                          icon: Icon(Icons.atm_rounded, size: 18),
                        ),
                        ButtonSegment(
                          value: _CashMode.add,
                          label: Text('Add cash'),
                          icon: Icon(Icons.payments_outlined, size: 18),
                        ),
                      ],
                      selected: {_mode},
                      onSelectionChanged: (s) {
                        setState(() => _mode = s.first);
                        _refreshFx();
                      },
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _mode == _CashMode.withdraw
                          ? 'Choose a bank. The amount is deducted from that bank and added to cash.'
                          : 'Add physical cash you already have (does not touch any bank).',
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_cashAccounts.isNotEmpty)
                      FinDropdown<String>(
                        value: _cashId,
                        label: 'Cash wallet',
                        prefixIcon: Icons.payments_outlined,
                        items: _cashAccounts
                            .map(
                              (a) => DropdownMenuItem(
                                value: a.id,
                                child: Text(
                                  '${a.name} · ${Money.fromMinor(a.currentBalanceMinor, a.currency).format()} · ${CurrencyCatalog.labelFor(a.currency)}',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() => _cashId = v);
                          _refreshFx();
                        },
                      ),
                    if (_mode == _CashMode.withdraw) ...[
                      const SizedBox(height: 12),
                      if (_bankAccounts.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'Add a bank wallet first, then withdraw cash from it.',
                            style: TextStyle(color: AppColors.slate),
                          ),
                        )
                      else
                        FinDropdown<String>(
                          value: _bankId,
                          label: 'Withdraw from bank',
                          prefixIcon: Icons.account_balance_rounded,
                          items: _bankAccounts
                              .map(
                                (a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text(
                                    '${a.bankName ?? a.name} · ${Money.fromMinor(a.currentBalanceMinor, a.currency).format()} · ${CurrencyCatalog.labelFor(a.currency)}',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            setState(() => _bankId = v);
                            _refreshFx();
                          },
                        ),
                    ],
                    const SizedBox(height: 12),
                    FinAmountField(
                      controller: _amount,
                      label: _mode == _CashMode.withdraw
                          ? 'Amount from bank (${_bank?.currency ?? 'AED'})'
                          : 'Cash amount (${_cash?.currency ?? 'AED'})',
                      currency: _mode == _CashMode.withdraw
                          ? (_bank?.currency ?? 'AED')
                          : (_cash?.currency ?? 'AED'),
                      onChanged: (_) {
                        if (_crossCurrency) _refreshFx();
                      },
                    ),
                    if (_crossCurrency) ...[
                      const SizedBox(height: 12),
                      if (_rateHint != null)
                        Text(
                          _rateHint!,
                          style: const TextStyle(color: AppColors.slate),
                        ),
                      const SizedBox(height: 8),
                      FinAmountField(
                        controller: _destAmount,
                        label:
                            'Cash received (${_cash?.currency ?? ''})',
                        currency: _cash?.currency ?? 'AED',
                      ),
                    ],
                    const SizedBox(height: 12),
                    FinTextField(
                      controller: _note,
                      label: 'Note (optional)',
                      prefixIcon: Icons.notes_outlined,
                      hint: _mode == _CashMode.withdraw
                          ? 'ATM · Mall · ENBD'
                          : 'Starting cash · change from trip',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.coral),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FinPrimaryButton(
                      label: _saving
                          ? 'Saving…'
                          : (_mode == _CashMode.withdraw
                              ? 'Withdraw to cash'
                              : 'Add cash'),
                      loading: _saving,
                      expand: true,
                      icon: _mode == _CashMode.withdraw
                          ? Icons.atm_rounded
                          : Icons.payments_outlined,
                      onPressed: _saving ||
                              (_mode == _CashMode.withdraw &&
                                  _bankAccounts.isEmpty)
                          ? null
                          : _save,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
