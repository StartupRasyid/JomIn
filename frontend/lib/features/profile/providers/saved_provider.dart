import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/saved_event_model.dart';
import '../data/saved_repository.dart';

final savedRepositoryProvider = Provider((ref) => SavedRepository());

final savedEventsProvider = FutureProvider<List<SavedEventModel>>((ref) async {
  return ref.watch(savedRepositoryProvider).getSaved();
});

/// Ids of the posts the current user saved, used to fill the bookmarks.
final savedEventIdsProvider = Provider<Set<String>>((ref) {
  final saved = ref.watch(savedEventsProvider).valueOrNull ?? const [];
  return {for (final e in saved) e.eventId};
});