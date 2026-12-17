import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/profile_provider.dart';
import 'profile_body.dart';
import 'package:frontend/core/errors/app_error_view.dart';
import 'package:frontend/core/errors/error_report_dialog.dart';

const Color _accent = Color(0xFFE85D86);

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: profileAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(myProfileProvider),
                  onReport: (err) => showErrorReportDialog(
                    context,
                    appError: err,
                    screenName: 'MyProfileScreen',
                  ),
                ),
                data: (profile) => RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(myProfileProvider);
                    await ref.read(myProfileProvider.future);
                  },
                  child: ProfileBody(profile: profile),
                ),
              ),
            ),
            const Divider(height: 1),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: _accent,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Settings'),
            ),
          ],
        ),
      ),
    );
  }
}