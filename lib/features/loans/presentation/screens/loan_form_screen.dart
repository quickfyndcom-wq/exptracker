import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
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
  InterestMethod _method = InterestMethod.reducingBalance;
  LoanType _type = LoanType.personal;
  String? _assetAccountId;
  List<Account> _accounts = [];
  bool _disburse = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).getActiveAccounts().then((a) {
      setState(() {
        _accounts = a;
        _assetAccountId = a.isEmpty ? null : a.first.id;
      });
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final currency = (await ref.read(primaryCurrencyProvider.future));
      await ref
          .read(loanRepositoryProvider)
          .createLoan(
            name: _name.text.trim(),
            lender: _lender.text.trim(),
            loanType: _type,
            principal: Money.fromMajorString(_principal.text, currency),
            annualRatePercent: Decimal.parse(_rate.text),
            method: _method,
            startDate: DateTime.now(),
            durationMonths: int.parse(_months.text),
            paymentDueDay: int.parse(_dueDay.text),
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
            'Add loan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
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
          TextField(
            controller: _principal,
            decoration: const InputDecoration(labelText: 'Principal'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rate,
            decoration: const InputDecoration(labelText: 'Annual interest %'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<InterestMethod>(
            value: _method,
            decoration: const InputDecoration(labelText: 'Interest method'),
            items: InterestMethod.values
                .map((t) => DropdownMenuItem(value: t, child: Text(t.name)))
                .toList(),
            onChanged: (v) =>
                setState(() => _method = v ?? InterestMethod.reducingBalance),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _months,
            decoration: const InputDecoration(labelText: 'Duration (months)'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _dueDay,
            decoration: const InputDecoration(labelText: 'Payment due day'),
            keyboardType: TextInputType.number,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Disburse to account now'),
            subtitle: const Text('Off = existing loan (liability only)'),
            value: _disburse,
            onChanged: (v) => setState(() => _disburse = v),
          ),
          if (_disburse)
            DropdownButtonFormField<String>(
              value: _assetAccountId,
              decoration: const InputDecoration(labelText: 'Receiving account'),
              items: _accounts
                  .map(
                    (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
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
