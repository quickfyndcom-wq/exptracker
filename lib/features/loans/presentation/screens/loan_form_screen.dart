import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';

class LoanFormScreen extends ConsumerStatefulWidget {
  const LoanFormScreen({super.key});

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormScreenState();
}

class _LoanFormScreenState extends ConsumerState<LoanFormScreen> {
  final _name = TextEditingController();
  final _lender = TextEditingController();
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '0');
  final _months = TextEditingController(text: '12');
  final _dueDay = TextEditingController(text: '1');
  final _aiPrompt = TextEditingController();
  InterestMethod _method = InterestMethod.reducingBalance;
  LoanType _type = LoanType.personal;
  String _currency = AppConstants.defaultPrimaryCurrency;
  DateTime _startDate = DateTime.now();
  String? _assetAccountId;
  List<Account> _accounts = [];
  bool _disburse = false;
  bool _saving = false;
  bool _aiBusy = false;
  String? _error;
  String? _aiTip;
  String? _emiPreview;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      if (!mounted) return;
      setState(() {
        _accounts = a;
        _assetAccountId = a.isEmpty ? null : a.first.id;
        if (a.isNotEmpty) _currency = a.first.currency;
      });
      _refreshEmiPreview();
    });
    ref.read(primaryCurrencyProvider.future).then((c) {
      if (!mounted || _accounts.isNotEmpty) return;
      setState(() => _currency = c);
      _refreshEmiPreview();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _lender.dispose();
    _principal.dispose();
    _rate.dispose();
    _months.dispose();
    _dueDay.dispose();
    _aiPrompt.dispose();
    super.dispose();
  }

  List<Account> get _currencyAccounts =>
      _accounts.where((a) => a.currency == _currency).toList();

  void _refreshEmiPreview() {
    try {
      final principal = Money.fromMajorString(_principal.text, _currency);
      final months = int.tryParse(_months.text) ?? 0;
      final rate = Decimal.tryParse(_rate.text) ?? Decimal.zero;
      if (months <= 0 || principal.minorUnits <= 0) {
        setState(() => _emiPreview = null);
        return;
      }
      final schedule = switch (_method) {
        InterestMethod.reducingBalance => FinancialMath.reducingSchedule(
            principal: principal,
            annualRatePercent: rate,
            tenureMonths: months,
            startDate: _startDate,
            dueDay: int.tryParse(_dueDay.text) ?? _startDate.day,
          ),
        InterestMethod.flatRate => FinancialMath.flatSchedule(
            principal: principal,
            annualRatePercent: rate,
            tenureMonths: months,
            startDate: _startDate,
            dueDay: int.tryParse(_dueDay.text) ?? _startDate.day,
          ),
        InterestMethod.zeroInterest ||
        InterestMethod.manual =>
          FinancialMath.zeroInterestSchedule(
            principal: principal,
            tenureMonths: months,
            startDate: _startDate,
            dueDay: int.tryParse(_dueDay.text) ?? _startDate.day,
          ),
      };
      if (schedule.isEmpty) {
        setState(() => _emiPreview = null);
        return;
      }
      final first = schedule.first;
      setState(() {
        _emiPreview =
            'EMI ~ ${first.payment.format()} · first due ${DateFormat.yMMMd().format(first.dueDate)} · $_currency';
      });
    } catch (_) {
      setState(() => _emiPreview = null);
    }
  }

  Future<void> _onCurrencyChanged(String? code) async {
    if (code == null || code == _currency) return;
    final from = _currency;
    final previousPrincipal = _principal.text.trim();
    final amountMajor = double.tryParse(previousPrincipal);
    double? convertedMajor;
    double? rateUsed;
    String? convertNote;

    // Recalculate principal into the new currency (AED ↔ INR, etc.).
    if (amountMajor != null && amountMajor > 0) {
      try {
        final src = Money.fromMajorString(previousPrincipal, from);
        final result =
            await ref.read(fxServiceProvider).convertWithQuote(src, code);
        convertedMajor = result.converted.majorDecimal.toDouble();
        rateUsed = result.quote.rate.toDouble();
        _principal.text = result.converted.majorDecimal.toStringAsFixed(
          CurrencyCatalog.decimalsFor(code),
        );
        convertNote =
            '${src.format()} → ${result.converted.format()} (1 $from ≈ ${result.quote.rate} $code)';
      } catch (_) {
        convertNote =
            'Could not convert $from → $code automatically. Enter principal in $code, or add an FX rate in Settings.';
      }
    }

    setState(() {
      _currency = code;
      final match = _currencyAccounts;
      _assetAccountId = match.isEmpty ? null : match.first.id;
      if (convertNote != null) _aiTip = convertNote;
    });
    _refreshEmiPreview();

    setState(() => _aiBusy = true);
    try {
      final guide = await FintrackApiClient().currencyGuide(
        fromCurrency: from,
        toCurrency: code,
        context: 'loan_emi',
        amountMajor: amountMajor,
        convertedAmountMajor: convertedMajor,
        rate: rateUsed,
      );
      if (!mounted) return;
      final tips = (guide['tips'] is List)
          ? (guide['tips'] as List).whereType<String>().take(3).join(' · ')
          : '';
      final summary = guide['summary'] as String? ?? '';
      final approx = guide['approxNote'] as String?;
      setState(() {
        _aiTip = [
          if (convertNote != null) convertNote,
          if (summary.isNotEmpty) summary,
          if (tips.isNotEmpty) tips,
          if (approx != null && approx.isNotEmpty) approx,
        ].join('\n');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiTip = convertNote ??
            'Loan principal and EMI will use $_currency (${CurrencyCatalog.labelFor(_currency)}). Pay from a matching wallet.';
      });
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked == null) return;
    setState(() {
      _startDate = picked;
      _dueDay.text = '${picked.day.clamp(1, 28)}';
    });
    _refreshEmiPreview();
  }

  Future<void> _aiAutofill() async {
    final prompt = _aiPrompt.text.trim();
    if (prompt.length < 3) return;
    setState(() {
      _aiBusy = true;
      _error = null;
    });
    try {
      final data = await FintrackApiClient().aiAutofill(
        kind: 'loan',
        prompt: prompt,
        preferredCurrency: _currency,
      );
      if (!mounted) return;
      setState(() {
        if ((data['name'] as String?)?.isNotEmpty == true) {
          _name.text = data['name'] as String;
        }
        if ((data['lender'] as String?)?.isNotEmpty == true) {
          _lender.text = data['lender'] as String;
        }
        final aiCcy = ((data['currency'] as String?)?.toUpperCase());
        if (aiCcy != null &&
            aiCcy.isNotEmpty &&
            CurrencyCatalog.popular.contains(aiCcy)) {
          _currency = aiCcy;
          final match = _currencyAccounts;
          _assetAccountId = match.isEmpty ? null : match.first.id;
        }
        if (data['amount'] is num) {
          _principal.text = (data['amount'] as num).toString();
        }
        _aiTip =
            'AI filled this loan in ${CurrencyCatalog.labelFor(_currency)}. Principal and EMI stay in $_currency.';
        if (data['tenureMonths'] is num) {
          _months.text = '${(data['tenureMonths'] as num).round()}';
        }
        if (data['dueDay'] is num) {
          _dueDay.text = '${(data['dueDay'] as num).round().clamp(1, 28)}';
        }
        if (data['interestRatePercent'] is num) {
          _rate.text = '${data['interestRatePercent']}';
        }
      });
      _refreshEmiPreview();
    } catch (e) {
      setState(() => _error = e.toString());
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
      final dueDay = int.parse(_dueDay.text).clamp(1, 28);
      await ref.read(loanRepositoryProvider).createLoan(
            name: _name.text.trim(),
            lender: _lender.text.trim(),
            loanType: _type,
            principal: Money.fromMajorString(_principal.text, _currency),
            annualRatePercent: Decimal.parse(_rate.text),
            method: _method,
            startDate: _startDate,
            durationMonths: int.parse(_months.text),
            paymentDueDay: dueDay,
            disburseToAccount: _disburse,
            assetAccountId: _assetAccountId,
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
    final receiveAccounts =
        _disburse ? _currencyAccounts : _accounts;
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
            'Add loan / EMI',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _aiPrompt,
              decoration: InputDecoration(
                labelText: 'AI autofill (optional)',
                hintText: 'e.g. Car loan 80,000 AED 5 years 3.5%',
                suffixIcon: IconButton(
                  tooltip: 'Autofill with AI',
                  onPressed: _aiBusy ? null : _aiAutofill,
                  icon: _aiBusy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome),
                ),
              ),
              minLines: 1,
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Loan name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lender,
              decoration: const InputDecoration(labelText: 'Lender'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<LoanType>(
              value: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: LoanType.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                  .toList(),
              onChanged: (v) => setState(() => _type = v ?? LoanType.personal),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: CurrencyCatalog.popular.contains(_currency)
                  ? _currency
                  : 'AED',
              decoration: const InputDecoration(
                labelText: 'Loan country / currency',
                helperText: 'India → INR · UAE → AED (principal & EMI convert)',
              ),
              items: CurrencyCatalog.popular
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(CurrencyCatalog.labelFor(c)),
                    ),
                  )
                  .toList(),
              onChanged: (v) => _onCurrencyChanged(v),
            ),
            if (_aiTip != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _aiTip!,
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _principal,
              decoration: InputDecoration(labelText: 'Principal ($_currency)'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _refreshEmiPreview(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rate,
              decoration: const InputDecoration(labelText: 'Annual interest %'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _refreshEmiPreview(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<InterestMethod>(
              value: _method,
              decoration: const InputDecoration(labelText: 'Interest method'),
              items: InterestMethod.values
                  .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                  .toList(),
              onChanged: (v) {
                setState(
                  () => _method = v ?? InterestMethod.reducingBalance,
                );
                _refreshEmiPreview();
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _months,
              decoration: const InputDecoration(labelText: 'Duration (months)'),
              keyboardType: TextInputType.number,
              onChanged: (_) => _refreshEmiPreview(),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('First EMI / start month'),
              subtitle: Text(DateFormat.yMMMMd().format(_startDate)),
              trailing: const Icon(Icons.calendar_month_outlined),
              onTap: _pickStartDate,
            ),
            TextField(
              controller: _dueDay,
              decoration: const InputDecoration(
                labelText: 'Payment due day of month (1–28)',
              ),
              keyboardType: TextInputType.number,
              onChanged: (_) => _refreshEmiPreview(),
            ),
            if (_emiPreview != null) ...[
              const SizedBox(height: 8),
              Text(
                _emiPreview!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.teal,
                ),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Disburse to account now'),
              subtitle: const Text('Off = existing loan (liability only)'),
              value: _disburse,
              onChanged: (v) => setState(() => _disburse = v),
            ),
            if (_disburse)
              DropdownButtonFormField<String>(
                value: receiveAccounts.any((a) => a.id == _assetAccountId)
                    ? _assetAccountId
                    : (receiveAccounts.isEmpty
                        ? null
                        : receiveAccounts.first.id),
                decoration: InputDecoration(
                  labelText: 'Receiving account ($_currency)',
                ),
                items: receiveAccounts
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text('${a.name} · ${a.currency}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _assetAccountId = v),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save loan'),
            ),
          ],
        ),
      ),
    );
  }
}
