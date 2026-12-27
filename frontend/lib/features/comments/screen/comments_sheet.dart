import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/providers/profile_provider.dart';
import '../data/comment_model.dart';
import '../providers/comments_provider.dart';

/// Opens the comments popup (bottom sheet) for a post.
/// [onTotalChanged] is called with the latest comment count.
Future<void> showCommentsSheet(
  BuildContext context, {
  required String eventId,
  required void Function(int total) onTotalChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.75,
      child: CommentsSheet(eventId: eventId, onTotalChanged: onTotalChanged),
    ),
  );
}

class CommentsSheet extends ConsumerStatefulWidget {
  const CommentsSheet({
    super.key,
    required this.eventId,
    required this.onTotalChanged,
  });

  final String eventId;
  final void Function(int total) onTotalChanged;

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _errorText(DioException e, String fallback) {
    switch (e.response?.statusCode) {
      case 401:
        return 'Please log in first.';
      case 403:
        return 'You cannot do that.';
      case 404:
        return 'This post or comment no longer exists.';
      case 429:
        return 'Too many requests. Please wait a moment.';
      default:
        return fallback;
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(commentsRepositoryProvider)
          .addComment(widget.eventId, text);
      _controller.clear();
      ref.invalidate(commentsProvider(widget.eventId));
      ref.invalidate(myProfileProvider); // keeps the profile Comments count
    } on DioException catch (e) {
      if (mounted) _toast(_errorText(e, 'Could not post your comment.'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(CommentModel comment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete comment'),
        content: const Text('Delete this comment? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref
          .read(commentsRepositoryProvider)
          .deleteComment(widget.eventId, comment.id);
      ref.invalidate(commentsProvider(widget.eventId));
      ref.invalidate(myProfileProvider);
    } on DioException catch (e) {
      if (mounted) _toast(_errorText(e, 'Could not delete the comment.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(commentsProvider(widget.eventId));

    ref.listen<AsyncValue<CommentsPage>>(commentsProvider(widget.eventId),
        (_, next) {
      next.whenData((page) => widget.onTotalChanged(page.total));
    });

    return Padding(
      // Lifts the input above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              async.maybeWhen(
                data: (page) => 'Comments (${page.total})',
                orElse: () => 'Comments',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Could not load comments.'),
                    TextButton(
                      onPressed: () =>
                          ref.invalidate(commentsProvider(widget.eventId)),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
              data: (page) {
                if (page.comments.isEmpty) {
                  return const Center(
                    child: Text('No comments yet. Be the first!'),
                  );
                }
                return ListView.builder(
                  itemCount: page.comments.length,
                  itemBuilder: (context, i) {
                    final c = page.comments[i];
                    return _CommentTile(
                      comment: c,
                      onDelete: c.isMine ? () => _delete(c) : null,
                    );
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Add a comment...',
                        counterText: '',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Post comment',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, this.onDelete});

  final CommentModel comment;
  final VoidCallback? onDelete;

  String _timeAgo(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time.toLocal());
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }

  @override
  Widget build(BuildContext context) {
    final avatar = comment.avatarUrl;
    final initial =
        comment.fullName.isNotEmpty ? comment.fullName[0].toUpperCase() : '?';

    return ListTile(
      leading: CircleAvatar(
        backgroundImage: avatar != null ? NetworkImage(avatar) : null,
        child: avatar == null ? Text(initial) : null,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              comment.fullName,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _timeAgo(comment.createdAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      subtitle: Text(comment.content),
      trailing: onDelete == null
          ? null
          : IconButton(
              tooltip: 'Delete comment',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
    );
  }
}