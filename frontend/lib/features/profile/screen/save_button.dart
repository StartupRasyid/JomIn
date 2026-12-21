import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/profile_provider.dart';
import '../providers/saved_provider.dart';

/// Bookmark icon that saves or unsaves a post for the current user.
class SaveButton extends ConsumerStatefulWidget {
  const SaveButton({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<SaveButton> {
  bool _busy = false;

  Future<void> _toggle(bool isSaved) async {
    setState(() => _busy = true);

    try {
      final repo = ref.read(savedRepositoryProvider);
      if (isSaved) {
        await repo.unsave(widget.eventId);
      } else {
        await repo.save(widget.eventId);
      }
      ref.invalidate(savedEventsProvider);
      ref.invalidate(myProfileProvider); // keeps the Saved count in sync
    } on DioException catch (e) {
      if (!mounted) return;
      final text = e.response?.statusCode == 401
          ? 'Log in to save posts.'
          : 'Could not update saved posts. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaved = ref.watch(savedEventIdsProvider).contains(widget.eventId);

    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: isSaved ? 'Remove from saved' : 'Save',
      onPressed: _busy ? null : () => _toggle(isSaved),
      icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
    );
  }
}