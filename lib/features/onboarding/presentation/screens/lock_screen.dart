import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _biometricReady = false;
  bool _checkingBio = true;
  String _bioLabel = 'Biometrics';
  IconData _bioIcon = Icons.fingerprint_rounded;

  @override
  void initState() {
    super.initState();
    _prepareBiometrics();
  }

  Future<void> _prepareBiometrics() async {
    final security = ref.read(securityServiceProvider);
    final ready = await security.isBiometricUnlockReady();
    final label = await security.biometricLabel();
    final kind = await security.biometricKind();
    if (!mounted) return;
    setState(() {
      _biometricReady = ready;
      _bioLabel = label;
      _bioIcon = switch (kind) {
        'face' => Icons.face_unlock_rounded,
        _ => Icons.fingerprint_rounded,
      };
      _checkingBio = false;
    });
    if (ready) {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      if (mounted) await _tryBiometric(auto: true);
    }
  }

  Future<void> _tryBiometric({bool auto = false}) async {
    if (_busy) return;
    final security = ref.read(securityServiceProvider);
    if (!await security.isBiometricUnlockReady()) {
      if (!auto && mounted) {
        setState(() {
          _error =
              'Biometrics are off or unavailable. Turn them on in Profile → Security.';
        });
      }
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await security.authenticateBiometric(
        reason: 'Unlock FinTrack with $_bioLabel',
      );
      if (!ok) {
        if (!auto && mounted) {
          setState(() => _error = 'Biometric unlock cancelled');
        }
        return;
      }
      await security.setLocked(false);
      if (!mounted) return;
      context.go(AppRoutes.home);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDigit(String digit) async {
    if (_busy || _pin.length >= AppConstants.pinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length == AppConstants.pinLength) {
      await _submitPin();
    }
  }

  void _onBackspace() {
    if (_pin.isEmpty || _busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = null;
    });
  }

  Future<void> _submitPin() async {
    setState(() => _busy = true);
    final security = ref.read(securityServiceProvider);
    final ok = await security.verifyPin(_pin);
    if (ok) {
      await security.setLocked(false);
      if (mounted) context.go(AppRoutes.home);
      return;
    }
    HapticFeedback.heavyImpact();
    if (mounted) {
      setState(() {
        _pin = '';
        _error = 'Incorrect PIN';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF07111F),
              Color(0xFF12203A),
              Color(0xFF0E1A2E),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 12, 24, 12 + bottom * 0.2),
            child: Column(
              children: [
                const SizedBox(height: 12),
                const BrandLogo(onDark: true, height: 44),
                const Spacer(flex: 2),
                Text(
                  'Welcome back',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter your PIN to unlock FinTrack',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(AppConstants.pinLength, (i) {
                    final filled = i < _pin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? AppColors.teal
                            : Colors.white.withValues(alpha: 0.18),
                        border: Border.all(
                          color: filled
                              ? AppColors.teal
                              : Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 22,
                  child: _error == null
                      ? null
                      : Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFF8A80),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                ),
                const Spacer(),
                if (!_checkingBio && _biometricReady) ...[
                  _BioButton(
                    icon: _bioIcon,
                    label: 'Unlock with $_bioLabel',
                    busy: _busy,
                    onTap: () => _tryBiometric(),
                  ),
                  const SizedBox(height: 18),
                ],
                _PinPad(
                  enabled: !_busy,
                  onDigit: _onDigit,
                  onBackspace: _onBackspace,
                  biometricReady: _biometricReady,
                  bioIcon: _bioIcon,
                  onBio: () => _tryBiometric(),
                ),
                if (!_checkingBio && !_biometricReady) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Biometrics off — enable in Profile → Security',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BioButton extends StatelessWidget {
  const _BioButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.busy,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            gradient: LinearGradient(
              colors: [
                AppColors.teal.withValues(alpha: 0.28),
                AppColors.blue.withValues(alpha: 0.22),
              ],
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 26),
              const SizedBox(width: 10),
              Text(
                busy ? 'Waiting…' : label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinPad extends StatelessWidget {
  const _PinPad({
    required this.enabled,
    required this.onDigit,
    required this.onBackspace,
    required this.biometricReady,
    required this.bioIcon,
    required this.onBio,
  });

  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool biometricReady;
  final IconData bioIcon;
  final VoidCallback onBio;

  @override
  Widget build(BuildContext context) {
    final keys = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['bio', '0', 'del'],
    ];

    return Column(
      children: keys.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: row.map((key) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: _PadKey(
                    label: key,
                    enabled: enabled,
                    biometricReady: biometricReady,
                    bioIcon: bioIcon,
                    onTap: () {
                      if (key == 'del') {
                        onBackspace();
                      } else if (key == 'bio') {
                        if (biometricReady) onBio();
                      } else {
                        onDigit(key);
                      }
                    },
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}

class _PadKey extends StatelessWidget {
  const _PadKey({
    required this.label,
    required this.onTap,
    required this.enabled,
    required this.biometricReady,
    required this.bioIcon,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool biometricReady;
  final IconData bioIcon;

  @override
  Widget build(BuildContext context) {
    final isBio = label == 'bio';
    final isDel = label == 'del';
    final showBio = isBio && biometricReady;

    return AspectRatio(
      aspectRatio: 1.55,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: (!enabled || (isBio && !biometricReady)) ? null : onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: Colors.white.withValues(alpha: isBio || isDel ? 0.06 : 0.1),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            child: Center(
              child: isDel
                  ? Icon(
                      Icons.backspace_outlined,
                      color: Colors.white.withValues(alpha: 0.9),
                    )
                  : showBio
                      ? Icon(bioIcon, color: AppColors.teal, size: 28)
                      : isBio
                          ? Icon(
                              Icons.lock_outline_rounded,
                              color: Colors.white.withValues(alpha: 0.25),
                            )
                          : Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
            ),
          ),
        ),
      ),
    );
  }
}
