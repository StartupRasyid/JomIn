import 'package:flutter/material.dart';
import 'app_error_handler.dart';

class AppErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  final void Function(AppError appError) onReport;

  const AppErrorView({
    super.key,
    required this.error,
    required this.onReport,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final appError = AppErrorHandler.parse(error);
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              appError.userMessage,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (appError.errorRef != null) ...[
              const SizedBox(height: 6),
              Text(
                'Ref: ${appError.errorRef}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (onRetry != null)
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => onReport(appError),
                  icon: const Icon(Icons.flag_outlined),
                  label: const Text('Report to Admin'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}