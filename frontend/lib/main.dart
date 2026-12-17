
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';

void main() {
  runApp(
    const ProviderScope(
      child: JomInApp(),
    ),
  );
}

class JomInApp extends ConsumerWidget {
  const JomInApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lightMode = ref.watch(themeControllerProvider);
    return MaterialApp.router(
      title: 'JomIn',
      debugShowCheckedModeBanner: false,

      // JomIn application theme
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: lightMode ? ThemeMode.light : ThemeMode.dark,

      routerConfig: appRouter,
    );
  }
}
