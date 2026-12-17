import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../auth/presentation/logout_action.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.interests_outlined),
              title: const Text('Edit interests'),
              subtitle: const Text('Change the events you want to see'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/settings/interests'),
            ),
            const Divider(height: 1),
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