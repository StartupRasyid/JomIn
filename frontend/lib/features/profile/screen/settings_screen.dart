import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/logout_action.dart';
import '../../../core/theme/theme_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/profile_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final lightMode = ref.watch(themeControllerProvider);
    final isStudent = ref.watch(myProfileProvider).asData?.value.role == 'student';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          children: [
            SwitchListTile(
              secondary: const Icon(Icons.light_mode_outlined),
              title: const Text('Light mode'),
              subtitle: const Text('Use a light appearance throughout the app'),
              value: lightMode,
              onChanged: (value) => ref.read(themeControllerProvider.notifier).setLightMode(value),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.interests_outlined),
              title: const Text('Edit interests'),
              subtitle: const Text('Change the events you want to see'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/settings/interests'),
            ),
            const Divider(height: 1),
            if (isStudent) ...[
              ListTile(
                leading: const Icon(Icons.apartment_outlined),
                title: const Text('Apply for organisation recognition'),
                subtitle: const Text('Apply or check your application status'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/organization-application'),
              ),
              const Divider(height: 1),
            ],
            ListTile(
              leading: Icon(Icons.logout, color: scheme.error),
              title: Text('Log out', style: TextStyle(color: scheme.error)),
              onTap: () => confirmLogout(context),
            ),
          ],
        ),
      ),
    );
  }
}
