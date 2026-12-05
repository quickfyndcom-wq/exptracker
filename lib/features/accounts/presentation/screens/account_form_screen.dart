import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_form_fields.dart';

class AccountFormScreen extends ConsumerStatefulWidget {
  const AccountFormScreen({super.key});

  @override
  ConsumerState<AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends ConsumerState<AccountFormScreen> {
  final _name = TextEditingController();
  final _nickname = TextEditingController();
  final _bank = TextEditingController();
  final _lastFour = TextEditingController();
  final _balance = TextEditingController(text: '0');
  final _notes = TextEditingController();
  AccountType _type = AccountType.current;
  String _currency = AppConstants.defaultPrimaryCurrency;
  String _country = 'AE';
  bool _showMore = false;
  bool _saving = false;
  String? _error;

  static const _quickTypes = <AccountType>[
    AccountType.current,
    AccountType.savings,
    AccountType.salary,
    AccountType.cash,
    AccountType.creditCard,
  ];

  bool get _needsBank =>
      _type == AccountType.savings ||
      _type == AccountType.current ||
      _type == AccountType.salary ||
      _type == AccountType.fixedDeposit ||
      _type == AccountType.creditCard ||
      _type == AccountType.digitalWallet;

  @override
  void initState() {
    super.initState();
    ref.read(primaryCurrencyProvider.future).then((c) {
      if (mounted) setState(() => _currency = c);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _nickname.dispose();
    _bank.dispose();
    _lastFour.dispose();
    _balance.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final name = _name.text.trim().isNotEmpty
          ? _name.text.trim()
          : (_nickname.text.trim().isNotEmpty
              ? _nickname.text.trim()
              : _type.label);
      if (_needsBank && _bank.text.trim().isEmpty) {
        throw Exception('Enter the bank or provider name');
      }
      await ref.read(accountRepositoryProvider).createAccount(
            name: name,
            type: _type,
            currency: _currency,
            countryCode: _country,
            openingBalance: Money.fromMajorString(_balance.text, _currency),
            openingBalanceDate: DateTime.now(),
            bankName: _bank.text.trim().isEmpty ? null : _bank.text.trim(),
            nickname:
                _nickname.text.trim().isEmpty ? null : _nickname.text.trim(),
            lastFour:
                _lastFour.text.trim().isEmpty ? null : _lastFour.text.trim(),
            notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          );
      if (mounted) context.pop();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final navBottom = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.pageWash),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Expanded(
                      child: Text(
                        'Add wallet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
                  children: [
                    const Text(
                      'Account type',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _type == AccountType.cash
                          ? 'Cash wallet for everyday spending. After saving, use Cash → Withdraw to pull money from a bank (bank is auto-deducted).'
                          : 'Add as many bank accounts as you need — each keeps its own balance.',
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in _quickTypes)
                          _TypePill(
                            label: t == AccountType.current
                                ? 'Bank account'
                                : t.label,
                            selected: _type == t,
                            onTap: () => setState(() => _type = t),
                          ),
                        _TypePill(
                          label: 'More',
                          selected: !_quickTypes.contains(_type),
                          onTap: () async {
                            final picked = await showModalBottomSheet<AccountType>(
                              context: context,
                              showDragHandle: true,
                              backgroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                              builder: (ctx) => SafeArea(
                                child: ListView(
                                  shrinkWrap: true,
                                  children: [
                                    for (final t in AccountType.values)
                                      ListTile(
                                        title: Text(t.label),
                                        trailing: _type == t
                                            ? const Icon(
                                                Icons.check_circle_rounded,
                                                color: AppColors.purple,
                                              )
                                            : null,
                                        onTap: () => Navigator.pop(ctx, t),
                                      ),
                                  ],
                                ),
                              ),
                            );
                            if (picked != null) {
                              setState(() => _type = picked);
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.purple.withValues(alpha: 0.10),
                            blurRadius: 22,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Opening balance',
                            style: TextStyle(
                              color: AppColors.purple,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 48,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  _currency,
                                  style: const TextStyle(
                                    color: AppColors.slate,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Theme(
                                    data: Theme.of(context).copyWith(
                                      inputDecorationTheme:
                                          const InputDecorationTheme(
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                    ),
                                    child: TextField(
                                      controller: _balance,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.8,
                                        height: 1.0,
                                        color: AppColors.charcoal,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: '0.00',
                                        hintStyle: TextStyle(
                                          color: AppColors.slate
                                              .withValues(alpha: 0.45),
                                          fontWeight: FontWeight.w700,
                                          fontSize: 32,
                                          height: 1.0,
                                        ),
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                      ),
                                      cursorColor: AppColors.purple,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9.,]'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Basics',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FinTextField(
                      controller: _nickname,
                      label: 'Nickname',
                      hint: 'e.g. Salary ADCB',
                      prefixIcon: Icons.bookmark_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                      autofocus: true,
                    ),
                    const SizedBox(height: 12),
                    FinTextField(
                      controller: _name,
                      label: 'Account name',
                      hint: 'Statement / legal name',
                      prefixIcon: Icons.person_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                    ),
                    if (_needsBank) ...[
                      const SizedBox(height: 12),
                      FinTextField(
                        controller: _bank,
                        label: 'Bank / provider',
                        hint: 'e.g. ADCB, Emirates NBD',
                        prefixIcon: Icons.account_balance_rounded,
                        textCapitalization: TextCapitalization.words,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FinDropdown<String>(
                            value: _currency,
                            label: 'Currency',
                            prefixIcon: Icons.attach_money_rounded,
                            items: CurrencyCatalog.popular
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _currency = v ?? 'AED'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FinDropdown<String>(
                            value: _country,
                            label: 'Country',
                            prefixIcon: Icons.flag_outlined,
                            items: CountryCatalog.popular
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.$1,
                                    child: Text(c.$1),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _country = v ?? 'AE'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _showMore = !_showMore),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _showMore
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                color: AppColors.purple,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _showMore
                                    ? 'Hide extra details'
                                    : 'Card digits & notes',
                                style: const TextStyle(
                                  color: AppColors.purple,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_showMore) ...[
                      if (!_needsBank) ...[
                        FinTextField(
                          controller: _bank,
                          label: 'Bank / provider',
                          hint: 'Optional',
                          prefixIcon: Icons.account_balance_rounded,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                      ],
                      FinTextField(
                        controller: _lastFour,
                        label: 'Last 4 digits',
                        hint: 'Optional',
                        prefixIcon: Icons.credit_card_rounded,
                        maxLength: 4,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                      ),
                      const SizedBox(height: 12),
                      FinTextField(
                        controller: _notes,
                        label: 'Notes',
                        hint: 'Optional',
                        prefixIcon: Icons.notes_outlined,
                        maxLines: 3,
                        textInputAction: TextInputAction.done,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.coralSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: AppColors.coral,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Material(
                color: Colors.white.withValues(alpha: 0.96),
                elevation: 8,
                shadowColor: Colors.black26,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + navBottom),
                  child: FinPrimaryButton(
                    label: _saving ? 'Saving…' : 'Save wallet',
                    expand: true,
                    loading: _saving,
                    icon: Icons.check_rounded,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.purple : Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.charcoal,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}
