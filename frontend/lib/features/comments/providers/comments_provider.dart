import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/comment_model.dart';
import '../data/comments_repository.dart';

final commentsRepositoryProvider = Provider((ref) => CommentsRepository());

/// Comments of one post. autoDispose so the list is fetched fresh each time
/// the popup is opened.
final commentsProvider =
    FutureProvider.autoDispose.family<CommentsPage, String>((ref, eventId) {
  return ref.watch(commentsRepositoryProvider).getComments(eventId);
});