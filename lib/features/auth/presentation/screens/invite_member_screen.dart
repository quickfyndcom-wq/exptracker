import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fin_form_fields.dart';
import '../../../../core/widgets/fin_widgets.dart';

class InviteMemberScreen extends ConsumerStatefulWidget {
  const InviteMemberScreen({super.key});

  @override
  ConsumerState<InviteMemberScreen> createState() => _InviteMemberScreenState();
}

class _InviteMemberScreenState extends ConsumerState<InviteMemberScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _api = FintrackApiClient();
  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.length < 2 || !email.contains('@')) {
      setState(() {
        _error = true;
        _message = 'Enter a name and email';
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      final data = await _api.inviteMember(name: name, email: email);
      final temp = data['tempPassword'] as String?;
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = temp == null
            ? 'Invite emailed to $email'
            : 'Invite emailed to $email. Temporary password: $temp';
      });
      _name.clear();
      _email.clear();
    } on FintrackApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = true;
        _message = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = true;
        _message = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Invite member',
      subtitle: 'Share this FinTrack account',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'They get email + temporary password, then sign in on the app or website.',
                  style: TextStyle(color: AppColors.slate, height: 1.35),
                ),
                const SizedBox(height: 14),
                FinTextField(
                  controller: _name,
                  label: 'Name',
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 10),
                FinTextField(
                  controller: _email,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ],
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  SelectableText(
                    _message!,
                    style: TextStyle(
                      color: _error ? AppColors.coral : AppColors.teal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FinPrimaryButton(
                  label: _busy ? 'Sending…' : 'Send invite',
                  expand: true,
                  loading: _busy,
                  onPressed: _busy ? null : _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
