import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/providers.dart';
import '../../../../core/widgets/fin_widgets.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  String? _message;
  bool _busy = false;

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

  @override
  Widget build(BuildContext context) {
    return FinScaffold(
      title: 'Backup & sync',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Offline-first encrypted local backups. Supabase cloud sync is optional and disabled by default.',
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
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Cloud sync (Supabase)'),
              subtitle: Text(
                'Not configured. Add credentials in supabase/config.example.json to enable.',
              ),
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 16),
            Text(_message!),
          ],
        ],
      ),
    );
  }
}
