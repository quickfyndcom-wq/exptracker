import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/theme_mode_provider.dart';
import '../../../../core/widgets/fin_widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final hide = ref.watch(privacyHideBalancesProvider);
    return FinScaffold(
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FinCard(
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Theme'),
                  subtitle: Text(themeMode.name),
                  trailing: DropdownButton<ThemeMode>(
                    value: themeMode,
                    items: const [
                      DropdownMenuItem(
                        value: ThemeMode.system,
                        child: Text('System'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.light,
                        child: Text('Light'),
                      ),
                      DropdownMenuItem(
                        value: ThemeMode.dark,
                        child: Text('Dark'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null)
                        ref.read(themeModeProvider.notifier).setMode(v);
                    },
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hide balances'),
                  value: hide,
                  onChanged: (v) => ref
                      .read(privacyHideBalancesProvider.notifier)
                      .setHidden(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FinCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Cloud sync'),
              subtitle: const Text('License, login, and pull wallets'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.cloud),
            ),
          ),
          const SizedBox(height: 12),
          const FinCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('AI insights'),
              subtitle: Text(
                'Disabled by default. External AI requires explicit consent.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
