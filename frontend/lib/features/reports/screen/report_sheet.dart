import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../data/reports_repository.dart';

const _reasons = <String>[
  'Spam or scam',
  'Inappropriate content',
  'Misleading or false information',
  'Other',
];

/// Opens the "Report post" popup (bottom sheet).
Future<void> showReportSheet(BuildContext context, {required String eventId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ReportSheet(eventId: eventId),
  );
}

class ReportSheet extends StatefulWidget {
  const ReportSheet({super.key, required this.eventId});

  final String eventId;

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _details = TextEditingController();
  final _repo = ReportsRepository();
  String? _reason;
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  String? get _fullReason {
    final reason = _reason;
    if (reason == null) return null;
    final details = _details.text.trim();
    // "Other" needs a short explanation. The backend accepts 3 to 500 characters.
    if (reason == 'Other' && details.length < 3) return null;
    final text = details.isEmpty ? reason : '$reason: $details';
    return text.length > 500 ? text.substring(0, 500) : text;
  }

  String _errorText(DioException e) {
    switch (e.response?.statusCode) {
      case 401:
        return 'Please log in to report a post.';
      case 429:
        return 'Too many requests. Please wait a moment.';
      default:
        return 'Could not send your report. Please try again.';
    }
  }

  Future<void> _submit() async {
    final reason = _fullReason;
    if (reason == null || _sending) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    setState(() => _sending = true);
    try {
      await _repo.reportEvent(widget.eventId, reason);
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Thanks. Our admins will review this post.')),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger.showSnackBar(SnackBar(content: Text(_errorText(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Report post', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Why are you reporting this post?',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in _reasons)
                  ChoiceChip(
                    label: Text(r),
                    selected: _reason == r,
                    onSelected: (_) => setState(() => _reason = r),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _details,
              maxLength: 400,
              minLines: 1,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _reason == 'Other'
                    ? 'Tell us more (required)'
                    : 'Details (optional)',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_fullReason == null || _sending) ? null : _submit,
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Submit report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}