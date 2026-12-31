import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/api_client.dart';

import '../../../comments/screen/comments_sheet.dart';
import '../../../profile/screen/save_button.dart';

/// Opens one post (for example from the Saved tab).
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.eventId});

  final String eventId;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late Future<Map<String, dynamic>> _post;
  int? _commentCount; // set after the comments popup changes it

  @override
  void initState() {
    super.initState();
    _post = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final response = await dio.get('/events/${widget.eventId}');
    return response.data as Map<String, dynamic>;
  }

  void _retry() {
    setState(() => _post = _load());
  }

  Future<void> _openRegistration(String? rawUrl) async {
    final uri = Uri.tryParse(rawUrl ?? '');
    if (uri == null || !{'http', 'https'}.contains(uri.scheme)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration link is not available yet.')),
      );
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the registration form.')),
      );
    }
  }

  String _dateText(String? iso) {
    final time = DateTime.tryParse(iso ?? '');
    if (time == null) return '';
    return time.toLocal().toString().substring(0, 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _post,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || snapshot.data == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load this post.'),
                  TextButton(onPressed: _retry, child: const Text('Try again')),
                ],
              ),
            );
          }
          return _buildPost(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildPost(BuildContext context, Map<String, dynamic> post) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final eventId = post['id'] as String;
    final title = post['title'] as String? ?? '';
    final description = post['description'] as String? ?? '';
    final mediaUrl = post['mediaUrl'] as String? ?? '';
    final isVideo = post['mediaType'] == 'video';
    final location = post['location'] as String? ?? '';
    final start = _dateText(post['startTime'] as String?);
    final category = post['category'] as String?;
    final organizerId = post['organizerId'] as String?;
    final organizerName = post['organizerName'] as String? ?? 'JomIn organizer';
    final registration = post['registration'] as Map<String, dynamic>?;
    final commentCount =
        _commentCount ?? (post['commentCount'] as num?)?.toInt() ?? 0;

    return ListView(
      children: [
        Container(
          color: Colors.black,
          constraints: const BoxConstraints(maxHeight: 420),
          child: (mediaUrl.isEmpty || isVideo)
              ? SizedBox(
                  height: 220,
                  child: Center(
                    child: Icon(
                      isVideo
                          ? Icons.play_circle_outline
                          : Icons.event_outlined,
                      color: Colors.white54,
                      size: 64,
                    ),
                  ),
                )
              : Image.network(
                  mediaUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 220,
                    child: Center(
                      child: Icon(Icons.broken_image_outlined,
                          color: Colors.white54, size: 48),
                    ),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              GestureDetector(
                onTap: organizerId == null
                    ? null
                    : () => context.push('/profile/$organizerId'),
                child: Text(
                  'By $organizerName',
                  style: textTheme.bodyMedium?.copyWith(
                    color: organizerId == null ? null : scheme.primary,
                  ),
                ),
              ),
              if (category != null) ...[
                const SizedBox(height: 8),
                Wrap(children: [Chip(label: Text(category))]),
              ],
              if (start.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.schedule, size: 18),
                    const SizedBox(width: 6),
                    Text(start),
                  ],
                ),
              ],
              if (location.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(location)),
                  ],
                ),
              ],
              if (description.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(description),
              ],
              const SizedBox(height: 16),
              if (registration != null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        _openRegistration(registration['targetUrl'] as String?),
                    child: const Text('Register'),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  SaveButton(eventId: eventId),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => showCommentsSheet(
                      context,
                      eventId: eventId,
                      onTotalChanged: (total) {
                        if (mounted && total != _commentCount) {
                          setState(() => _commentCount = total);
                        }
                      },
                    ),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text('Comments ($commentCount)'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}