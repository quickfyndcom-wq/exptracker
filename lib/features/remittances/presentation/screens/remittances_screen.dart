import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/fin_widgets.dart';

final recipientsProvider = StreamProvider.autoDispose((ref) {
  return ref.watch(remittanceRepositoryProvider).watchRecipients();
});

class RemittancesScreen extends ConsumerWidget {
  const RemittancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(recipientsProvider);
    return FinScaffold(
      title: 'Family support',
      subtitle: 'Send from AED or INR wallets',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Recipient'),
      ),
      body: async.when(
        loading: () => const SkeletonList(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (rows) {
          if (rows.isEmpty) {
            return const EmptyState(
              title: 'No family recipients',
              message:
                  'Add a recipient, then choose AED or INR and the bank to deduct from.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final r = rows[i];
              return FinCard(
                onTap: () => _transfer(context, ref, r),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.blueSoft,
                    child: Icon(
                      Icons.favorite_rounded,
                      color: AppColors.blue,
                    ),
                  ),
                  title: Text(r.name),
                  subtitle: Text(
                    '${r.destinationCountry} · receive ${r.receivingCurrency}',
                  ),
                  trailing: const Icon(Icons.send_rounded),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final country = TextEditingController(text: 'IN');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add family recipient'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
              textCapitalization: TextCapitalization.words,
            ),
            TextField(
              controller: country,
              decoration: const InputDecoration(
                labelText: 'Country code',
                helperText: 'e.g. IN',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final primary = await ref.read(primaryCurrencyProvider.future);
    await ref.read(remittanceRepositoryProvider).addRecipient(
          name: name.text.trim(),
          destinationCountry: country.text.trim().toUpperCase(),
          sendingCurrency: primary,
          receivingCurrency: 'INR',
        );
  }

  Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    RemittanceRecipient recipient,
  ) async {
    final accounts =
        await ref.read(accountRepositoryProvider).getActiveAccounts();
    if (!context.mounted) return;
    if (accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a wallet/bank first')),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _FamilySupportSheet(
        recipient: recipient,
        accounts: accounts,
        onSave: (data) async {
          await ref.read(remittanceRepositoryProvider).recordTransfer(
                recipientId: recipient.id,
                sendAmount: data.sendAmount,
                receiveAmount: data.receiveAmount,
                exchangeRate: data.rate,
                sendingAccountId: data.accountId,
                fee: data.fee,
                notes: data.notes,
              );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Deducted ${data.sendAmount.format()} from ${data.accountName}',
                ),
              ),
            );
          }
        },
      ),
    );
  }
}

class _TransferData {
  const _TransferData({
    required this.accountId,
    required this.accountName,
    required this.sendAmount,
    required this.receiveAmount,
    required this.fee,
    required this.rate,
    this.notes,
  });

  final String accountId;
  final String accountName;
  final Money sendAmount;
  final Money receiveAmount;
  final Money fee;
  final String rate;
  final String? notes;
}

class _FamilySupportSheet extends StatefulWidget {
  const _FamilySupportSheet({
    required this.recipient,
    required this.accounts,
    required this.onSave,
  });

  final RemittanceRecipient recipient;
  final List<Account> accounts;
  final Future<void> Function(_TransferData data) onSave;

  @override
  State<_FamilySupportSheet> createState() => _FamilySupportSheetState();
}

class _FamilySupportSheetState extends State<_FamilySupportSheet> {
  String _sendCurrency = 'AED';
  String? _accountId;
  final _amount = TextEditingController();
  final _fee = TextEditingController(text: '0');
  final _rate = TextEditingController(text: '22.70');
  final _receive = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pickDefaultAccount();
    _amount.addListener(_recalcReceive);
    _rate.addListener(_recalcReceive);
  }

  @override
  void dispose() {
    _amount.dispose();
    _fee.dispose();
    _rate.dispose();
    _receive.dispose();
    _notes.dispose();
    super.dispose();
  }

  List<Account> get _filtered => widget.accounts
      .where((a) => a.currency.toUpperCase() == _sendCurrency)
      .toList();

  void _pickDefaultAccount() {
    final list = _filtered;
    _accountId = list.isEmpty ? null : list.first.id;
  }

  void _setCurrency(String ccy) {
    setState(() {
      _sendCurrency = ccy;
      _pickDefaultAccount();
      _error = null;
      if (ccy == 'INR') {
        _receive.text = _amount.text;
        _rate.text = '1';
      } else if (_rate.text == '1') {
        _rate.text = '22.70';
      }
      _recalcReceive();
    });
  }

  void _recalcReceive() {
    if (_sendCurrency == 'INR') {
      _receive.text = _amount.text;
      return;
    }
    final send = double.tryParse(_amount.text.replaceAll(',', ''));
    final rate = double.tryParse(_rate.text.replaceAll(',', ''));
    if (send == null || rate == null) return;
    _receive.text = (send * rate).toStringAsFixed(2);
  }

  Future<void> _submit() async {
    final account = _filtered.cast<Account?>().firstWhere(
          (a) => a?.id == _accountId,
          orElse: () => null,
        );
    if (account == null) {
      setState(() => _error = 'Choose a $_sendCurrency bank / wallet');
      return;
    }
    if (_amount.text.trim().isEmpty) {
      setState(() => _error = 'Enter the amount to send');
      return;
    }

    final send = Money.fromMajorString(_amount.text, _sendCurrency);
    final fee = Money.fromMajorString(
      _fee.text.trim().isEmpty ? '0' : _fee.text,
      _sendCurrency,
    );
    final total = send.minorUnits + fee.minorUnits;
    if (account.currentBalanceMinor < total) {
      setState(() {
        _error =
            'Insufficient balance in ${account.name} (${Money.fromMinor(account.currentBalanceMinor, account.currency).format()})';
      });
      return;
    }

    final recvCcy = widget.recipient.receivingCurrency;
    final receive = _sendCurrency == 'INR'
        ? send
        : Money.fromMajorString(
            _receive.text.trim().isEmpty ? '0' : _receive.text,
            recvCcy,
          );

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        _TransferData(
          accountId: account.id,
          accountName: account.name,
          sendAmount: send,
          receiveAmount: receive,
          fee: fee,
          rate: _sendCurrency == 'INR' ? '1' : _rate.text.trim(),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final selected = _filtered.cast<Account?>().firstWhere(
          (a) => a?.id == _accountId,
          orElse: () => null,
        );

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Send to ${widget.recipient.name}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose AED or INR, pick the bank, amount is deducted automatically.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate,
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              'Send currency',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _CurrencyChip(
                    label: 'AED',
                    selected: _sendCurrency == 'AED',
                    onTap: () => _setCurrency('AED'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CurrencyChip(
                    label: 'INR',
                    selected: _sendCurrency == 'INR',
                    onTap: () => _setCurrency('INR'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _accountId,
              decoration: InputDecoration(
                labelText: 'From bank / wallet ($_sendCurrency)',
                helperText: _filtered.isEmpty
                    ? 'No $_sendCurrency wallets — add one in Wallets first'
                    : selected == null
                        ? null
                        : 'Balance ${Money.fromMinor(selected.currentBalanceMinor, selected.currency).format()}',
              ),
              items: _filtered
                  .map(
                    (a) => DropdownMenuItem(
                      value: a.id,
                      child: Text(
                        '${a.name} · ${Money.fromMinor(a.currentBalanceMinor, a.currency).format()}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _filtered.isEmpty
                  ? null
                  : (v) => setState(() {
                        _accountId = v;
                        _error = null;
                      }),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: 'Amount ($_sendCurrency)',
                helperText: 'This amount is deducted from the selected wallet',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _fee,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Fee ($_sendCurrency)',
              ),
            ),
            if (_sendCurrency == 'AED') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _rate,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'FX rate (AED → INR)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _receive,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText:
                      'Family receives (${widget.recipient.receivingCurrency})',
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving || _filtered.isEmpty ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(
                _saving
                    ? 'Saving…'
                    : 'Send & deduct from $_sendCurrency wallet',
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _CurrencyChip extends StatelessWidget {
  const _CurrencyChip({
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
      color: selected ? AppColors.teal : AppColors.mist,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : AppColors.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
