import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/providers.dart';
import '../../../../core/api/cloud_session_store.dart';
import '../../../../core/api/cloud_sync_service.dart';
import '../../../../core/api/fintrack_api_client.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fin_widgets.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  String? _message;
  bool _busy = false;
  bool _signedIn = false;
  String? _email;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final store = CloudSessionStore();
    final signedIn = await store.isConnected;
    final email = await store.email;
    if (!mounted) return;
    setState(() {
      _signedIn = signedIn;
      _email = email;
    });
  }

  Future<void> _backup() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final file = await ref.read(backupServiceProvider).createLocalBackup();
      await Share.shareXFiles([XFile(file.path)], text: 'FinTrack backup');
      setState(() => _message = 'Backup created');
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref
          .read(backupServiceProvider)
          .restoreFromFile(File(result.files.single.path!));
      setState(() => _message = 'Restore completed. Restart the app.');
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _pullCloud() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final api = FintrackApiClient();
      final sync = CloudSyncService(ref.read(appDatabaseProvider), api);
      final result = await sync.pull();
      setState(() {
        _message =
            'Synced ${result.wallets} wallets · ${result.transactions} expenses · '
            '${result.budgets} budgets';
      });
    } on FintrackApiException catch (e) {
      setState(() => _message = e.message);
    } catch (e) {
      setState(() => _message = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Backup & sync',
      subtitle: 'Local file · FinTrack account',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Keep a local JSON backup on this phone, and sign in so data can restore after reinstall from your FinTrack account.',
            style: TextStyle(color: AppColors.slate, height: 1.35),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _backup,
            child: const Text('Create local backup'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _restore,
            child: const Text('Restore from file'),
          ),
          const SizedBox(height: 16),
          FinCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cloud account',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  _signedIn
                      ? 'Signed in as ${_email ?? 'your account'} · www.fintrack.site'
                      : 'Not signed in. Use Profile → Sign in (Google / email). No separate Supabase setup needed.',
                  style: const TextStyle(color: AppColors.slate, height: 1.35),
                ),
                const SizedBox(height: 12),
                if (_signedIn)
                  FilledButton.tonal(
                    onPressed: _busy ? null : _pullCloud,
                    child: const Text('Pull latest from cloud'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: () => context.push(AppRoutes.login),
                    child: const Text('Sign in to sync'),
                  ),
              ],
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(
              _message!,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}
