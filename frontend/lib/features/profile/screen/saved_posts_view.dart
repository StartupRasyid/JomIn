import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/saved_event_model.dart';
import '../providers/saved_provider.dart';
import 'save_button.dart';

/// The "Saved" tab of your own profile.
class SavedPostsView extends ConsumerWidget {
  const SavedPostsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedAsync = ref.watch(savedEventsProvider);

    return savedAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: Column(
            children: [
              const Text('Could not load saved posts.'),
              TextButton(
                onPressed: () => ref.invalidate(savedEventsProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (events) {
        if (events.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No saved posts yet. Tap the bookmark on an event to save it.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          );
        }
        return Column(
          children: [for (final e in events) _SavedCard(event: e)],
        );
      },
    );
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({required this.event});

  final SavedEventModel event;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final start = event.startTime;
    final isVideo = event.mediaType == 'video';

    final details = [
      if (start != null) start.toLocal().toString().substring(0, 16),
      if ((event.location ?? '').isNotEmpty) event.location!,
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/post/${event.eventId}'),
        child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: (isVideo || event.mediaUrl.isEmpty)
                ? Container(
                    color: Colors.grey[800],
                    child: Icon(
                      isVideo ? Icons.play_circle_outline : Icons.image,
                      color: Colors.grey,
                    ),
                  )
                : Image.network(
                    event.mediaUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Container(
                      color: Colors.grey[800],
                      child:
                          const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'By ${event.organizerName}',
                    style: textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      details,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SaveButton(eventId: event.eventId),
        ],
      ),
      ),
    );
  }
}