import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/cloud_session_store.dart';
import '../../../../core/api/cloud_sync_service.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/api/google_sign_in_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/analytics_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/fin_form_fields.dart';

enum _AuthMode { signIn, create }

/// App sign-in: Google / email-password / create account / recent + PIN.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.allowSkip = true});

  final bool allowSkip;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _orgCtrl = TextEditingController();
  final _api = FintrackApiClient();
  final _store = CloudSessionStore();

  _AuthMode _mode = _AuthMode.signIn;
  bool _busy = false;
  String? _message;
  bool _error = false;
  List<RecentAccount> _recents = const [];
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _orgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecents() async {
    final list = await _store.recentAccounts();
    if (!mounted) return;
    setState(() => _recents = list);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      await action();
    } on FintrackApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = true;
          _message = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _afterAuth({String? note}) async {
    await AnalyticsService.instance.logLogin();
    // Pull cloud data so reinstall / new device gets wallets & expenses back.
    try {
      final db = ref.read(appDatabaseProvider);
      final sync = CloudSyncService(db, _api);
      await sync.pull();
    } catch (_) {
      // Sync failures shouldn't block login; user can retry from Cloud.
    }

    final security = ref.read(securityServiceProvider);
    await security.setLocked(false);

    if (!mounted) return;
    if (note != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
    }

    final hasPin = await security.hasPin();
    if (!mounted) return;
    if (!hasPin) {
      final setPin = await _promptSetupPin();
      if (setPin == true && mounted) {
        // PIN saved inside sheet.
      }
    }
    if (!mounted) return;
    context.go(AppRoutes.home);
  }

  Future<bool?> _promptSetupPin() {
    final pin = TextEditingController();
    final confirm = TextEditingController();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Set a 4-digit PIN',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              const SizedBox(height: 6),
              const Text(
                'After logout, tap your recent account and unlock with this PIN.',
                style: TextStyle(color: AppColors.slate, fontSize: 13),
              ),
              const SizedBox(height: 12),
              FinTextField(
                controller: pin,
                label: 'PIN',
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(AppConstants.pinLength),
                ],
                obscureText: true,
              ),
              const SizedBox(height: 10),
              FinTextField(
                controller: confirm,
                label: 'Confirm PIN',
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(AppConstants.pinLength),
                ],
                obscureText: true,
              ),
              const SizedBox(height: 16),
              FinPrimaryButton(
                label: 'Save PIN',
                expand: true,
                onPressed: () async {
                  if (pin.text != confirm.text ||
                      pin.text.length != AppConstants.pinLength) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Enter matching 4-digit PINs'),
                      ),
                    );
                    return;
                  }
                  await ref.read(securityServiceProvider).setPin(pin.text);
                  if (ctx.mounted) Navigator.pop(ctx, true);
                },
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Skip for now'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _signIn() async {
    final id = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (id.isEmpty || password.length < 6) {
      setState(() {
        _error = true;
        _message = 'Enter email/username and password (min 6 characters)';
      });
      return;
    }
    await _run(() async {
      await _api.login(email: id, password: password);
      await _afterAuth(note: 'Signed in · cloud data synced');
    });
  }

  Future<void> _createAccount() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (name.length < 2 || !email.contains('@') || password.length < 6) {
      setState(() {
        _error = true;
        _message = 'Enter your name, email, and a password (min 6 characters)';
      });
      return;
    }
    await _run(() async {
      await _api.signUp(
        name: name,
        email: email,
        password: password,
        organizationName: _orgCtrl.text.trim().isEmpty
            ? null
            : _orgCtrl.text.trim(),
      );
      await _afterAuth(note: 'Account created · 7-day full trial started');
    });
  }

  Future<void> _google() async {
    await _run(() async {
      try {
        final idToken = await GoogleSignInService().getIdToken();
        final data = await _api.loginWithGoogle(idToken: idToken);
        final created = data['created'] == true;
        await _afterAuth(
          note: created
              ? 'Google account created · trial started'
              : 'Signed in with Google · synced',
        );
      } on StateError catch (e) {
        if (e.message.contains('cancelled')) {
          setState(() {
            _error = false;
            _message = 'Google sign-in cancelled';
          });
          return;
        }
        rethrow;
      }
    });
  }

  Future<void> _useRecent(RecentAccount account) async {
    _emailCtrl.text = account.email;
    setState(() {
      _mode = _AuthMode.signIn;
      _message = null;
      _error = false;
    });

    final security = ref.read(securityServiceProvider);
    final hasPin = await security.hasPin();

    if (account.hasCachedSession && hasPin) {
      final ok = await _askPin(account.email);
      if (ok != true || !mounted) return;
      await _run(() async {
        final restored = await _store.restoreCachedSession(account.email);
        if (!restored) {
          throw FintrackApiException(
            'Session expired — enter your password once',
          );
        }
        await security.setLocked(false);
        await _afterAuth(note: 'Welcome back · ${account.email}');
      });
      return;
    }

    if (account.hasCachedSession && !hasPin) {
      // No PIN on device — restore session directly if cached.
      await _run(() async {
        final restored = await _store.restoreCachedSession(account.email);
        if (!restored) {
          throw FintrackApiException(
            'Session expired — enter your password once',
          );
        }
        await _afterAuth(note: 'Welcome back · ${account.email}');
      });
      return;
    }

    setState(() {
      _message =
          'Email filled in. Enter password (or set PIN after next sign-in for faster unlock).';
    });
  }

  Future<bool?> _askPin(String email) {
    final pin = TextEditingController();
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        String? err;
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.viewInsetsOf(ctx).bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    email,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Enter your PIN to continue',
                    style: TextStyle(color: AppColors.slate),
                  ),
                  const SizedBox(height: 12),
                  FinTextField(
                    controller: pin,
                    label: 'PIN',
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    autofocus: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(AppConstants.pinLength),
                    ],
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(err!, style: const TextStyle(color: AppColors.coral)),
                  ],
                  const SizedBox(height: 16),
                  FinPrimaryButton(
                    label: 'Unlock',
                    expand: true,
                    onPressed: () async {
                      final ok = await ref
                          .read(securityServiceProvider)
                          .verifyPin(pin.text);
                      if (!ok) {
                        setModal(() => err = 'Wrong PIN');
                        return;
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Use password instead'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF07111F), Color(0xFF12203A), Color(0xFF0B1730)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              const BrandLogo(onDark: true, height: 44),
              const SizedBox(height: 18),
              Text(
                _mode == _AuthMode.create ? 'Create account' : 'Sign in',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 28,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _mode == _AuthMode.create
                    ? 'Start free — sync stays with your account if you reinstall.'
                    : 'Your data follows this account. Use Google, email, or username.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              if (_recents.isNotEmpty) ...[
                const Text(
                  'Recent on this device',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                ..._recents.map(_recentTile),
                const SizedBox(height: 18),
              ],
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<_AuthMode>(
                      segments: const [
                        ButtonSegment(
                          value: _AuthMode.signIn,
                          label: Text('Sign in'),
                        ),
                        ButtonSegment(
                          value: _AuthMode.create,
                          label: Text('Create'),
                        ),
                      ],
                      selected: {_mode},
                      onSelectionChanged: (s) =>
                          setState(() => _mode = s.first),
                    ),
                    const SizedBox(height: 14),
                    if (_mode == _AuthMode.create) ...[
                      FinTextField(
                        controller: _nameCtrl,
                        label: 'Your name',
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 10),
                      FinTextField(
                        controller: _orgCtrl,
                        label: 'Account / family name (optional)',
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 10),
                    ],
                    FinTextField(
                      controller: _emailCtrl,
                      label: _mode == _AuthMode.create
                          ? 'Email'
                          : 'Email or username',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 10),
                    FinTextField(
                      controller: _passwordCtrl,
                      label: 'Password',
                      obscureText: _obscure,
                      textInputAction: TextInputAction.done,
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _message!,
                        style: TextStyle(
                          color: _error ? AppColors.coral : AppColors.teal,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FinPrimaryButton(
                      label: _busy
                          ? 'Please wait…'
                          : _mode == _AuthMode.create
                              ? 'Create account'
                              : 'Sign in',
                      expand: true,
                      onPressed: _busy
                          ? null
                          : (_mode == _AuthMode.create
                              ? _createAccount
                              : _signIn),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _google,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                      label: const Text('Continue with Google'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.allowSkip)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => context.go(AppRoutes.home),
                  child: Text(
                    'Continue offline (data stays on this phone only)',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recentTile(RecentAccount a) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: _busy ? null : () => _useRecent(a),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.teal.withValues(alpha: 0.25),
                  child: Text(
                    a.displayName.isNotEmpty
                        ? a.displayName[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        a.email,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  a.hasCachedSession ? 'PIN' : 'Password',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
