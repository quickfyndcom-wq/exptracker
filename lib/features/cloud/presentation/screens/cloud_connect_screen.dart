import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/api_config.dart';
import '../../../../core/api/cloud_session_store.dart';
import '../../../../core/api/cloud_sync_service.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/api/google_sign_in_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/analytics_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fin_widgets.dart';

final _cloudSessionProvider =
    FutureProvider.autoDispose<({bool connected, String? email, String? org})>(
  (ref) async {
    final store = CloudSessionStore();
    return (
      connected: await store.isConnected,
      email: await store.email,
      org: await store.organizationName,
    );
  },
);

/// Connect FinTrack to the SaaS backend (license + login + sync).
class CloudConnectScreen extends ConsumerStatefulWidget {
  const CloudConnectScreen({super.key});

  @override
  ConsumerState<CloudConnectScreen> createState() => _CloudConnectScreenState();
}

class _CloudConnectScreenState extends ConsumerState<CloudConnectScreen> {
  final _licenseCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _api = FintrackApiClient();

  bool _busy = false;
  String? _message;
  bool _error = false;

  @override
  void dispose() {
    _licenseCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
      _error = false;
    });
    try {
      await action();
      ref.invalidate(_cloudSessionProvider);
    } on FintrackApiException catch (e) {
      setState(() {
        _error = true;
        _message = e.message;
      });
    } catch (e) {
      setState(() {
        _error = true;
        _message = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _validateLicense() async {
    final key = _licenseCtrl.text.trim();
    if (key.length < 8) {
      setState(() {
        _error = true;
        _message = 'Enter a valid license key';
      });
      return;
    }
    await _run(() async {
      final deviceId = await FintrackApiClient.deviceId();
      final data = await _api.validateLicense(
        licenseKey: key,
        deviceId: deviceId,
        deviceLabel: 'Android',
      );
      final plan = data['plan'];
      final org = data['organization'];
      setState(() {
        _message =
            'License OK · ${org is Map ? org['name'] : 'Org'} · ${plan is Map ? plan['name'] : 'Plan'}';
      });
    });
  }

  Future<void> _login() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.length < 6) {
      setState(() {
        _error = true;
        _message = 'Enter email and password (min 6 chars)';
      });
      return;
    }
    await _run(() async {
      final data = await _api.login(email: email, password: password);
      await AnalyticsService.instance.logLogin();
      setState(() {
        _message =
            'Signed in as ${data['email'] ?? email}${data['organizationName'] != null ? ' · ${data['organizationName']}' : ''}';
      });
    });
  }

  Future<void> _loginWithGoogle() async {
    await _run(() async {
      try {
        final idToken = await GoogleSignInService().getIdToken();
        final data = await _api.loginWithGoogle(idToken: idToken);
        await AnalyticsService.instance.logLogin();
        final created = data['created'] == true;
        setState(() {
          _message = created
              ? 'Google account created · ${data['email'] ?? ''} · trial license saved'
              : 'Signed in with Google · ${data['email'] ?? ''}${data['organizationName'] != null ? ' · ${data['organizationName']}' : ''}';
        });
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

  Future<void> _sync() async {
    await _run(() async {
      final db = ref.read(appDatabaseProvider);
      final sync = CloudSyncService(db, _api);
      final result = await sync.pull();
      await AnalyticsService.instance.logCloudSync(
        wallets: result.wallets,
        transactions: result.transactions,
      );
      setState(() {
        _message =
            'Synced ${result.wallets} wallets · ${result.transactions} tx · '
            '${result.budgets} budgets · ${result.savings} savings · '
            '${result.income} income · ${result.alerts} due alerts';
      });
    });
  }

  Future<void> _disconnect() async {
    await _run(() async {
      await _api.logout();
      setState(() => _message = 'Disconnected from cloud');
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(_cloudSessionProvider);

    return FinScaffold(
      title: 'Cloud',
      subtitle: 'License · login · sync',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Server',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.slate,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  ApiConfig.baseUrl.replaceFirst(RegExp(r'^https?://'), ''),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                session.when(
                  data: (s) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.connected
                            ? 'Signed in${s.email != null ? ' · ${s.email}' : ''}${s.org != null ? '\n${s.org}' : ''}'
                            : 'Not signed in — website is reachable; sign in to sync.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: s.connected ? AppColors.teal : AppColors.slate,
                            ),
                      ),
                      if (!s.connected) ...[
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: () => context.push(AppRoutes.login),
                          child: const Text('Sign in / Create account'),
                        ),
                      ],
                    ],
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('$e'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'License key',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _licenseCtrl,
                  decoration: const InputDecoration(
                    hintText: 'FT-XXXX-XXXX',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.characters,
                  enabled: !_busy,
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy ? null : _validateLicense,
                  child: const Text('Validate license'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Client login',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _loginWithGoogle,
                  icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                  label: const Text('Continue with Google'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppColors.charcoal,
                    side: BorderSide(
                      color: AppColors.purple.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'OR EMAIL',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.slate,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                  ),
                  enabled: !_busy,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    border: OutlineInputBorder(),
                  ),
                  enabled: !_busy,
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy ? null : _login,
                  child: const Text('Sign in'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.tonal(
                  onPressed: _busy ? null : _sync,
                  child: const Text('Pull wallets & transactions'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _busy ? null : _disconnect,
                  child: const Text('Disconnect'),
                ),
              ],
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(
              _message!,
              style: TextStyle(
                color: _error ? AppColors.coral : AppColors.teal,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
