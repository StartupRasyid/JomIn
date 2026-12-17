import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../api_client.dart';
import '../token_storage.dart';
import 'app_error_handler.dart';

Future<void> showErrorReportDialog(
  BuildContext context, {
  required AppError appError,
  required String screenName,
}) async {
  final noteController = TextEditingController();
  bool isSending = false;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) {
        Future<void> submit() async {
          setDialogState(() => isSending = true);
          try {
            final token = await TokenStorage.read();
            if (token == null || token.isEmpty) {
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please log in to report this issue.'),
                  ),
                );
              }
              return;
            }

            final refPart =
                appError.errorRef != null ? ' | Ref: ${appError.errorRef}' : '';
            final note = noteController.text.trim();
            final notePart = note.isNotEmpty ? ' | Note: $note' : '';
            final rawReason =
                '[App Error$refPart] Screen: $screenName | Msg: ${appError.userMessage}$notePart';

            // Backend CreateReportDto enforces MaxLength(500)
            final reason = rawReason.length > 500
                ? rawReason.substring(0, 500)
                : rawReason;

            await dio.post(
              '/reports',
              data: {'reason': reason},
              options: Options(
                headers: {'Authorization': 'Bearer $token'},
              ),
            );

            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Report sent to admin. Thank you!'),
                ),
              );
            }
          } on DioException {
            setDialogState(() => isSending = false);
            if (dialogContext.mounted) {
              ScaffoldMessenger.of(dialogContext).showSnackBar(
                const SnackBar(
                  content: Text('Could not send report. Please try again.'),
                ),
              );
            }
          }
        }

        return AlertDialog(
          title: const Text('Report Error to Admin'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(appError.userMessage),
              if (appError.errorRef != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Ref: ${appError.errorRef}',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: noteController,
                maxLines: 3,
                maxLength: 250,
                decoration: const InputDecoration(
                  labelText: 'What were you doing? (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  isSending ? null : () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: isSending ? null : submit,
              child: isSending
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Send Report'),
            ),
          ],
        );
      },
    ),
  );

  noteController.dispose();
}