import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fin_widgets.dart';

class SecuritySettingsScreen extends ConsumerStatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  ConsumerState<SecuritySettingsScreen> createState() =>
      _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState
    extends ConsumerState<SecuritySettingsScreen> {
  final _pin = TextEditingController();
  bool _biometric = false;
  bool _deviceReady = false;
  bool _saving = false;
  String _bioLabel = 'Biometrics';
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final security = ref.read(securityServiceProvider);
    final enabled = await security.isBiometricEnabled();
    final ready = await security.canCheckBiometrics();
    final label = await security.biometricLabel();
    if (!mounted) return;
    setState(() {
      _biometric = enabled && ready;
      _deviceReady = ready;
      _bioLabel = label;
      if (enabled && !ready) {
        // Stale preference — device can't unlock with biometrics right now.
        _biometric = false;
      }
    });
  }

  Future<void> _toggleBiometric(bool value) async {
    final security = ref.read(securityServiceProvider);
    setState(() {
      _saving = true;
      _error = null;
      _message = null;
    });
    try {
      if (!value) {
        await security.setBiometricEnabled(false);
        setState(() {
          _biometric = false;
          _message = 'Biometric unlock turned off';
        });
        return;
      }
      if (!await security.canCheckBiometrics()) {
        setState(() {
          _error =
              'No Face ID / fingerprint enrolled on this device. Add one in system settings first.';
        });
        return;
      }
      final ok = await security.enableBiometricUnlock(
        reason: 'Confirm $_bioLabel to enable unlock',
      );
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _biometric = false;
          _error = 'Could not verify $_bioLabel. Try again.';
        });
        return;
      }
      setState(() {
        _biometric = true;
        _message = '$_bioLabel unlock enabled';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Security',
      subtitle: 'PIN & biometrics',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _pin,
            obscureText: true,
            maxLength: AppConstants.pinLength,
            decoration: const InputDecoration(
              labelText: 'Set / update PIN',
              helperText: '4 digits required for lock screen',
              counterText: '',
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              try {
                await ref.read(securityServiceProvider).setPin(_pin.text);
                setState(() {
                  _message = 'PIN saved';
                  _error = null;
                });
              } catch (e) {
                setState(() => _error = e.toString());
              }
            },
            child: const Text('Save PIN'),
          ),
          const SizedBox(height: 20),
          Card(
            child: SwitchListTile(
              secondary: Icon(
                _bioLabel.toLowerCase().contains('face')
                    ? Icons.face_unlock_rounded
                    : Icons.fingerprint_rounded,
                color: AppColors.teal,
              ),
              title: Text('$_bioLabel unlock'),
              subtitle: Text(
                _deviceReady
                    ? 'Use $_bioLabel on the lock screen'
                    : 'Enroll Face ID / fingerprint in system settings first',
              ),
              value: _biometric,
              onChanged: (!_deviceReady || _saving)
                  ? null
                  : (v) => _toggleBiometric(v),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              style: const TextStyle(
                color: AppColors.tealDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
