import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/imagekit_upload.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_form_fields.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  bool _isExpense = true;
  bool _showMore = false;
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _description = TextEditingController();
  final _location = TextEditingController();
  final _tags = TextEditingController();
  String? _accountId;
  String? _categoryId;
  DateTime _when = DateTime.now();
  String? _receiptPath;
  bool? _isMandatory;
  String? _paymentMethod;
  bool _saving = false;
  String? _error;
  List<Account> _accounts = [];
  List<Category> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _description.dispose();
    _location.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final accounts =
        await ref.read(accountRepositoryProvider).getActiveAccounts();
    final cats = _isExpense
        ? await ref.read(transactionRepositoryProvider).expenseCategories()
        : await ref.read(transactionRepositoryProvider).incomeCategories();
    if (!mounted) return;
    setState(() {
      // Pay-from / receive-into: bank wallets + cash (multiple banks supported).
      _accounts = accounts
          .where((a) {
            if (a.type == AccountType.other.name &&
                a.name.toLowerCase().contains('liability')) {
              return false;
            }
            return a.type == AccountType.savings.name ||
                a.type == AccountType.current.name ||
                a.type == AccountType.salary.name ||
                a.type == AccountType.cash.name ||
                a.type == AccountType.digitalWallet.name ||
                a.type == AccountType.creditCard.name;
          })
          .toList()
        ..sort((a, b) {
          final aCash = a.type == AccountType.cash.name ? 1 : 0;
          final bCash = b.type == AccountType.cash.name ? 1 : 0;
          if (aCash != bCash) return aCash.compareTo(bCash);
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      _categories = cats;
      _accountId = _accounts.any((a) => a.id == _accountId)
          ? _accountId
          : (_accounts.isEmpty ? null : _accounts.first.id);
      _categoryId = _categories.any((c) => c.id == _categoryId)
          ? _categoryId
          : (_categories.isEmpty ? null : _categories.first.id);
      _syncPaymentMethodFromAccount();
    });
  }

  void _syncPaymentMethodFromAccount() {
    final a = _accounts.cast<Account?>().firstWhere(
          (x) => x?.id == _accountId,
          orElse: () => null,
        );
    if (a == null) return;
    if (a.type == AccountType.cash.name) {
      _paymentMethod = 'cash';
    } else if (a.type == AccountType.creditCard.name) {
      _paymentMethod = 'card';
    } else {
      _paymentMethod = 'account';
    }
  }

  String _accountTitle(Account a) {
    final nick = a.nickname?.trim();
    if (nick != null && nick.isNotEmpty) return nick;
    return a.name;
  }

  String _accountSubtitle(Account a) {
    AccountType? type;
    try {
      type = AccountType.values.byName(a.type);
    } catch (_) {}
    final bank = a.bankName?.trim();
    final parts = <String>[
      if (bank != null && bank.isNotEmpty) bank,
      if (type != null) type.label,
      a.currency,
    ];
    return parts.join(' · ');
  }

  String? get _currency => _accounts
      .where((a) => a.id == _accountId)
      .map((a) => a.currency)
      .firstOrNull;

  Future<void> _pickReceipt(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      imageQuality: 85,
    );
    if (file != null) setState(() => _receiptPath = file.path);
  }

  Future<void> _pickWhen() async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: _when,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    setState(() {
      _when = DateTime(
        d.year,
        d.month,
        d.day,
        t?.hour ?? _when.hour,
        t?.minute ?? _when.minute,
      );
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_accountId == null || _categoryId == null) {
        throw Exception('Choose an account and category');
      }
      final account = _accounts.firstWhere((a) => a.id == _accountId);
      final money = Money.fromMajorString(_amount.text, account.currency);
      if (money.minorUnits <= 0) throw Exception('Enter an amount greater than 0');
      final tags = _tags.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final repo = ref.read(transactionRepositoryProvider);
      final selectedCat = _categories.cast<Category?>().firstWhere(
            (c) => c?.id == _categoryId,
            orElse: () => null,
          );
      final mandatory = _isMandatory ?? selectedCat?.isMandatory;
      final id = _isExpense
          ? await repo.addExpense(
              amount: money,
              accountId: _accountId!,
              categoryId: _categoryId!,
              occurredAt: _when,
              merchant: _merchant.text.trim().isEmpty
                  ? null
                  : _merchant.text.trim(),
              description: _description.text.trim().isEmpty
                  ? null
                  : _description.text.trim(),
              location: _location.text.trim().isEmpty
                  ? null
                  : _location.text.trim(),
              paymentMethod: _paymentMethod,
              tags: tags,
              isMandatory: mandatory,
            )
          : await repo.addIncome(
              amount: money,
              accountId: _accountId!,
              categoryId: _categoryId!,
              occurredAt: _when,
              merchant: _merchant.text.trim().isEmpty
                  ? null
                  : _merchant.text.trim(),
              paymentMethod: _paymentMethod ?? 'account',
              description: _description.text.trim().isEmpty
                  ? null
                  : _description.text.trim(),
            );
      if (_receiptPath != null) {
        var storedPath = _receiptPath!;
        try {
          final uploaded =
              await ImageKitUpload().uploadReceipt(_receiptPath!);
          storedPath = uploaded.url;
        } catch (_) {
          // Keep local path if ImageKit/API is unreachable.
        }
        await repo.addAttachment(
          transactionId: id,
          filePath: storedPath,
          mimeType: 'image/jpeg',
        );
      }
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
    final accent = _isExpense ? AppColors.coral : AppColors.teal;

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
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Text(
                        _isExpense ? 'Add expense' : 'Add income',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _pickWhen,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded, size: 16, color: accent),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('MMM d').format(_when),
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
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
                    _TypeToggle(
                      isExpense: _isExpense,
                      onChanged: (expense) async {
                        setState(() {
                          _isExpense = expense;
                          _categoryId = null;
                          _isMandatory = null;
                        });
                        await _load();
                      },
                    ),
                    const SizedBox(height: 18),
                    _AmountHero(
                      controller: _amount,
                      currency: _currency ?? 'AED',
                      accent: accent,
                    ),
                    const SizedBox(height: 18),
                    _SectionLabel(
                      _isExpense ? 'Paid how?' : 'Received how?',
                    ),
                    const SizedBox(height: 10),
                    _PayFromField(
                      fieldLabel: _isExpense
                          ? 'Bank, card, or cash'
                          : 'Deposit into which account',
                      emptyHint: _isExpense
                          ? 'Tap to choose bank, card, or cash'
                          : 'Tap to choose where income lands',
                      sheetTitle:
                          _isExpense ? 'Paid how?' : 'Receive into',
                      deductHint: _isExpense
                          ? 'Amount will be deducted from the account you pick'
                          : 'Amount will be credited to the account you pick',
                      addLabel: 'Add another account',
                      accounts: _accounts,
                      selectedId: _accountId,
                      hide: ref.watch(privacyHideBalancesProvider),
                      titleOf: _accountTitle,
                      subtitleOf: _accountSubtitle,
                      onSelect: (id) => setState(() {
                        _accountId = id;
                        _syncPaymentMethodFromAccount();
                      }),
                      onAddBank: () async {
                        await context.push(AppRoutes.addAccount);
                        if (mounted) await _load();
                      },
                    ),
                    const SizedBox(height: 12),
                    FinDropdown<String>(
                      value: _categoryId,
                      label: 'Category',
                      prefixIcon: Icons.category_outlined,
                      items: _categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        final cat = _categories.cast<Category?>().firstWhere(
                              (c) => c?.id == v,
                              orElse: () => null,
                            );
                        setState(() {
                          _categoryId = v;
                          _isMandatory = cat?.isMandatory;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    FinTextField(
                      controller: _merchant,
                      label: _isExpense ? 'Merchant' : 'Received from',
                      hint: _isExpense
                          ? 'Who did you pay?'
                          : 'Employer, client, person…',
                      prefixIcon: _isExpense
                          ? Icons.storefront_outlined
                          : Icons.person_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                    ),
                    if (_isExpense) ...[
                      const SizedBox(height: 16),
                      _SectionLabel('Invoice / receipt'),
                      const SizedBox(height: 10),
                      _ReceiptPhotoSection(
                        path: _receiptPath,
                        onCamera: () => _pickReceipt(ImageSource.camera),
                        onGallery: () => _pickReceipt(ImageSource.gallery),
                        onClear: () => setState(() => _receiptPath = null),
                      ),
                    ],
                    const SizedBox(height: 8),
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
                                    : 'Add notes, tags & more',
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
                      const SizedBox(height: 4),
                      if (_isExpense) ...[
                        FinDropdown<bool>(
                          value: _isMandatory ?? true,
                          label: 'Classification',
                          prefixIcon: Icons.priority_high_rounded,
                          items: const [
                            DropdownMenuItem(
                              value: true,
                              child: Text('Mandatory'),
                            ),
                            DropdownMenuItem(
                              value: false,
                              child: Text('Optional'),
                            ),
                          ],
                          onChanged: (v) => setState(() => _isMandatory = v),
                        ),
                        const SizedBox(height: 12),
                      ],
                      FinTextField(
                        controller: _description,
                        label: 'Notes',
                        hint: 'Optional description',
                        prefixIcon: Icons.notes_outlined,
                        maxLines: 2,
                      ),
                      if (_isExpense) ...[
                        const SizedBox(height: 12),
                        FinTextField(
                          controller: _location,
                          label: 'Location',
                          hint: 'Optional',
                          prefixIcon: Icons.place_outlined,
                        ),
                      ],
                      const SizedBox(height: 12),
                      FinTextField(
                        controller: _tags,
                        label: 'Tags',
                        hint: 'salary, freelance',
                        helper: 'Separate with commas',
                        prefixIcon: Icons.tag_rounded,
                      ),
                      const SizedBox(height: 12),
                      _ActionTile(
                        icon: Icons.event_rounded,
                        color: AppColors.blue,
                        title: 'Date & time',
                        subtitle:
                            DateFormat.yMMMd().add_jm().format(_when.toLocal()),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.slate,
                        ),
                        onTap: _pickWhen,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 14),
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
                elevation: 8,
                shadowColor: Colors.black26,
                color: Colors.white.withValues(alpha: 0.96),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    // Keep Save fully above the Android system nav bar.
                    12 + navBottom,
                  ),
                  child: FinPrimaryButton(
                    label: _saving
                        ? 'Saving…'
                        : (_isExpense ? 'Save expense' : 'Save income'),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 13,
        color: AppColors.charcoal,
        letterSpacing: -0.1,
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle({
    required this.isExpense,
    required this.onChanged,
  });

  final bool isExpense;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _TypeChip(
              label: 'Expense',
              icon: Icons.north_east_rounded,
              selected: isExpense,
              color: AppColors.coral,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _TypeChip(
              label: 'Income',
              icon: Icons.south_west_rounded,
              selected: !isExpense,
              color: AppColors.teal,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? color : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : AppColors.slate,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: selected ? Colors.white : AppColors.slate,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountHero extends StatelessWidget {
  const _AmountHero({
    required this.controller,
    required this.currency,
    required this.accent,
  });

  final TextEditingController controller;
  final String currency;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Amount',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  currency,
                  style: TextStyle(
                    color: AppColors.slate.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      inputDecorationTheme: const InputDecorationTheme(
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
                      controller: controller,
                      autofocus: true,
                      keyboardType: const TextInputType.numberWithOptions(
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
                          color: AppColors.slate.withValues(alpha: 0.45),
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
                      cursorColor: accent,
                    ),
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

class _PayFromField extends StatelessWidget {
  const _PayFromField({
    required this.fieldLabel,
    required this.emptyHint,
    required this.sheetTitle,
    required this.deductHint,
    required this.addLabel,
    required this.accounts,
    required this.selectedId,
    required this.hide,
    required this.titleOf,
    required this.subtitleOf,
    required this.onSelect,
    required this.onAddBank,
  });

  final String fieldLabel;
  final String emptyHint;
  final String sheetTitle;
  final String deductHint;
  final String addLabel;
  final List<Account> accounts;
  final String? selectedId;
  final bool hide;
  final String Function(Account) titleOf;
  final String Function(Account) subtitleOf;
  final ValueChanged<String> onSelect;
  final Future<void> Function() onAddBank;

  Account? get _selected {
    for (final a in accounts) {
      if (a.id == selectedId) return a;
    }
    return null;
  }

  bool _isCash(Account a) => a.type == AccountType.cash.name;
  bool _isCard(Account a) => a.type == AccountType.creditCard.name;
  bool _isBank(Account a) => !_isCash(a) && !_isCard(a);

  IconData _iconFor(Account a) {
    if (_isCash(a)) return Icons.payments_outlined;
    if (_isCard(a)) return Icons.credit_card_rounded;
    if (a.type == AccountType.digitalWallet.name) {
      return Icons.account_balance_wallet_outlined;
    }
    return Icons.account_balance_rounded;
  }

  Color _colorFor(Account a) {
    if (_isCash(a)) return AppColors.teal;
    if (_isCard(a)) return AppColors.coral;
    return AppColors.purple;
  }

  Future<void> _open(BuildContext context) async {
    var filter = 'all'; // all | bank | card | cash
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final filtered = accounts.where((a) {
              if (filter == 'cash') return _isCash(a);
              if (filter == 'card') return _isCard(a);
              if (filter == 'bank') return _isBank(a);
              return true;
            }).toList();
            final height = MediaQuery.sizeOf(ctx).height * 0.68;
            return Container(
              height: height,
              decoration: const BoxDecoration(
                color: Color(0xFFF8F5FC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            sheetTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text(
                      deductHint,
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        for (final entry in const [
                          ('all', 'All'),
                          ('bank', 'Banks'),
                          ('card', 'Cards'),
                          ('cash', 'Cash'),
                        ]) ...[
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(entry.$2),
                              selected: filter == entry.$1,
                              onSelected: (_) =>
                                  setModal(() => filter = entry.$1),
                              selectedColor: AppColors.purpleSoft,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: filter == entry.$1
                                    ? AppColors.purple
                                    : AppColors.slate,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'No accounts in this filter',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Add a bank, card, or cash wallet — the expense amount will be deducted from it.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: AppColors.slate),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: () async {
                                      Navigator.pop(ctx);
                                      await onAddBank();
                                    },
                                    icon: const Icon(Icons.add_rounded),
                                    label: Text(addLabel),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                            itemCount: filtered.length + 1,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              if (i == filtered.length) {
                                return OutlinedButton.icon(
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await onAddBank();
                                  },
                                  icon: const Icon(Icons.add_rounded),
                                  label: Text(addLabel),
                                );
                              }
                              final a = filtered[i];
                              final selected = a.id == selectedId;
                              final bal = Money.fromMinor(
                                a.currentBalanceMinor,
                                a.currency,
                              );
                              final tint = _colorFor(a);
                              return Material(
                                color: selected
                                    ? AppColors.purpleSoft
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => Navigator.pop(ctx, a.id),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        Icon(
                                          selected
                                              ? Icons.check_circle_rounded
                                              : Icons.radio_button_unchecked,
                                          color: selected
                                              ? AppColors.purple
                                              : const Color(0xFFCBD5E1),
                                          size: 22,
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: tint.withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            _iconFor(a),
                                            color: tint,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                titleOf(a),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                  color: selected
                                                      ? AppColors.purple
                                                      : AppColors.charcoal,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                subtitleOf(a),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: AppColors.slate,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              bal.format(
                                                hide: hide,
                                                compact: true,
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              _isCard(a)
                                                  ? 'Charge card'
                                                  : 'Deduct',
                                              style: TextStyle(
                                                color: tint,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (picked != null) onSelect(picked);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final bal = selected == null
        ? null
        : Money.fromMinor(selected.currentBalanceMinor, selected.currency);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            fieldLabel,
            style: const TextStyle(
              color: AppColors.charcoal,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _open(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.purple.withValues(alpha: 0.12),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: (selected == null
                              ? AppColors.purple
                              : _colorFor(selected))
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      selected == null
                          ? Icons.payments_outlined
                          : _iconFor(selected),
                      color: selected == null
                          ? AppColors.purple
                          : _colorFor(selected),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: selected == null
                        ? Text(
                            emptyHint,
                            style: const TextStyle(
                              color: AppColors.slate,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                titleOf(selected),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                subtitleOf(selected),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.slate,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (bal != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      bal.format(hide: hide, compact: true),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppColors.purple,
                      ),
                    ),
                  ],
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: AppColors.purple,
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 6),
          child: Text(
            selected == null
                ? deductHint
                : (_isCard(selected)
                    ? 'Will charge ${titleOf(selected)}'
                    : 'Will deduct from ${titleOf(selected)}'),
            style: const TextStyle(
              color: AppColors.slate,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: onAddBank,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(addLabel),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.purple,
              padding: const EdgeInsets.only(left: 4),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptPhotoSection extends StatelessWidget {
  const _ReceiptPhotoSection({
    required this.path,
    required this.onCamera,
    required this.onGallery,
    required this.onClear,
  });

  final String? path;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onClear;

  Widget _brokenReceipt() => Container(
        color: AppColors.purpleSoft,
        alignment: Alignment.center,
        child: const Icon(
          Icons.broken_image_outlined,
          color: AppColors.purple,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.purple.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (path != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: path!.startsWith('http')
                    ? Image.network(
                        path!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _brokenReceipt(),
                      )
                    : Image.file(
                        File(path!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _brokenReceipt(),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.teal,
                  size: 18,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Invoice / receipt attached',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onClear,
                  child: const Text('Remove'),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCamera,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.purple,
                    side: BorderSide(
                      color: AppColors.purple.withValues(alpha: 0.35),
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(path == null ? 'Take photo' : 'Retake'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onGallery,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.purple,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(path == null ? 'Gallery' : 'Replace'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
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
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.slate,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
