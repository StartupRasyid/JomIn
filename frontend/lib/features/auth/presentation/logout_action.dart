import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/token_storage.dart';
import '../../profile/providers/profile_provider.dart';
import '../../profile/providers/saved_provider.dart';

/// Asks for confirmation, then clears the session and returns to /login.
/// Call this from any screen (profile now, a settings page later).
Future<void> confirmLogout(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Log out?'),
      content: const Text('You will need to sign in again to access your account.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Log out'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  // Grab the container now: the screen will be gone after we navigate.
  final container = ProviderScope.containerOf(context);

  await TokenStorage.clear();
  if (!context.mounted) return;
  context.go('/login');

  // Drop cached user data so the next person to log in on this device
  // doesn't briefly see the previous user's profile.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    container.invalidate(myProfileProvider);
    container.invalidate(savedEventsProvider);
  });
}