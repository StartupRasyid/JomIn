import 'package:flutter/material.dart';

import 'comments_sheet.dart';

/// Chat icon with the comment count. Opens the comments popup when tapped.
class CommentButton extends StatefulWidget {
  const CommentButton({
    super.key,
    required this.eventId,
    required this.initialCount,
  });

  final String eventId;
  final int initialCount;

  @override
  State<CommentButton> createState() => _CommentButtonState();
}

class _CommentButtonState extends State<CommentButton> {
  late int _count = widget.initialCount;

  void _open() {
    showCommentsSheet(
      context,
      eventId: widget.eventId,
      onTotalChanged: (total) {
        if (mounted && total != _count) setState(() => _count = total);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Comments',
          onPressed: _open,
          icon: const Icon(
            Icons.chat_bubble_outline,
            color: Colors.white,
            size: 26,
          ),
        ),
        Text('$_count', style: const TextStyle(color: Colors.white)),
      ],
    );
  }
}