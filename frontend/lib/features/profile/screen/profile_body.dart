import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/profile_model.dart';
import 'saved_posts_view.dart';

/// The profile layout, shared by "my profile" (isOwn: true) and the
/// profile of another user (isOwn: false).
class ProfileBody extends StatefulWidget {
  const ProfileBody({super.key, required this.profile, this.isOwn = true});

  final ProfileModel profile;
  final bool isOwn;

  @override
  State<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<ProfileBody> {
  int _tab = 0; // 0 = Overview, 1 = Saved

  ProfileModel get profile => widget.profile;
  bool get isOwn => widget.isOwn;
  bool get _isOrganizer => profile.role == 'organizer';
  bool get _showSaved => isOwn && _tab == 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        // Header: banner with the avatar overlapping it, then name and details
        _ProfileBanner(
          bannerUrl: profile.bannerUrl,
          avatarUrl: profile.avatarUrl,
        ),
        const SizedBox(height: 52),
        Text(
          profile.fullName,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          '${profile.faculty ?? "No faculty"} • Year ${profile.yearOfStudy ?? "-"}',
          style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (_isOrganizer) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Organiser',
                style: textTheme.labelMedium
                    ?.copyWith(color: scheme.onPrimaryContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(profile.bio ?? 'No bio added yet.'),
        if (isOwn) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE85D86),
                side: const BorderSide(color: Color(0xFFE85D86)),
              ),
              onPressed: () => context.push('/edit-profile', extra: profile),
              child: const Text('Edit profile'),
            ),
          ),
          if (profile.role == 'student') ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => context.push('/organization-application'),
                icon: const Icon(Icons.apartment_outlined),
                label: const Text('Apply for organisation recognition'),
              ),
            ),
          ],
        ],

        // Stats: organisers see Posts / Followers. Students see
        // Saved / Liked / Comments, on their own profile only.
        if (_isOrganizer || isOwn) ...[
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: _isOrganizer
                    ? [
                        _Stat(label: 'Posts', value: profile.postCount),
                        _Stat(
                            label: 'Followers', value: profile.followersCount),
                      ]
                    : [
                        _Stat(label: 'Saved', value: profile.savedCount),
                        _Stat(label: 'Liked', value: profile.likedCount),
                        _Stat(label: 'Comments', value: profile.commentCount),
                      ],
              ),
            ),
          ),
        ],

        // Own profile only: switch between Overview and Saved posts.
        if (isOwn) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  label: Text('Overview'),
                  icon: Icon(Icons.person_outline),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text('Saved'),
                  icon: Icon(Icons.bookmark_border),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (selection) =>
                  setState(() => _tab = selection.first),
            ),
          ),
        ],

        if (_showSaved)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: SavedPostsView(),
          ),

        if (!_showSaved) ...[
        _Section(
          title: 'Interests',
          child: profile.interests.isEmpty
              ? const _EmptyText('No interests selected yet.')
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in profile.interests) Chip(label: Text(i.name)),
                  ],
                ),
        ),

        // Private: only on your own profile.
        if (isOwn) ...[
          _Section(
            title: 'Recent activity',
            child: profile.recentActivity.isEmpty
                ? const _EmptyText('No recent activity yet.')
                : Column(
                    children: [
                      for (final a in profile.recentActivity)
                        _ActivityTile(activity: a),
                    ],
                  ),
          ),
          _Section(
            title: 'Latest comments',
            child: profile.latestComments.isEmpty
                ? const _EmptyText('No comments yet.')
                : Column(
                    children: [
                      for (final c in profile.latestComments)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.content),
                                const SizedBox(height: 6),
                                Text(
                                  'on ${c.eventTitle} • ${_timeAgo(c.createdAt)}',
                                  style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],

        // Organisers only: posts grid
        if (_isOrganizer)
          _Section(
            title: 'Posts',
            child: profile.posts.isEmpty
                ? const _EmptyText('No posts yet.')
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 4,
                      mainAxisSpacing: 4,
                    ),
                    itemCount: profile.posts.length,
                    itemBuilder: (context, index) {
                      final post = profile.posts[index];
                      final isVideo = post.mediaType == 'video';

                      if (isVideo || post.mediaUrl.isEmpty) {
                        return Container(
                          color: Colors.grey[800],
                          child: Icon(
                            isVideo ? Icons.play_circle_outline : Icons.image,
                            color: Colors.grey,
                          ),
                        );
                      }

                      return Image.network(
                        post.mediaUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) => Container(
                          color: Colors.grey[800],
                          child: const Icon(Icons.broken_image,
                              color: Colors.grey),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _EmptyText extends StatelessWidget {
  const _EmptyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style:
            TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity});

  final ActivityModel activity;

  @override
  Widget build(BuildContext context) {
    final icon = switch (activity.type) {
      'like' => Icons.favorite,
      'save' => Icons.bookmark,
      _ => Icons.chat_bubble_outline,
    };
    final verb = switch (activity.type) {
      'like' => 'Liked',
      'save' => 'Saved',
      _ => 'Commented on',
    };

    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(
        '$verb "${activity.eventTitle}"',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: activity.type == 'comment' && activity.content != null
          ? Text(activity.content!, maxLines: 2, overflow: TextOverflow.ellipsis)
          : null,
      trailing: Text(
        _timeAgo(activity.createdAt),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}

String _timeAgo(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  final local = time.toLocal();
  return '${local.day}/${local.month}/${local.year}';
}

/// Wide banner image (or a colour gradient when none is set) with the
/// avatar overlapping its bottom-left corner.
class _ProfileBanner extends StatelessWidget {
  const _ProfileBanner({required this.bannerUrl, required this.avatarUrl});

  final String? bannerUrl;
  final String? avatarUrl;

  static const double _height = 140;
  static const double _avatarRadius = 44;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget gradient() => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [scheme.primary, scheme.tertiary],
            ),
          ),
        );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: _height,
            width: double.infinity,
            child: bannerUrl != null
                ? Image.network(
                    bannerUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => gradient(),
                  )
                : gradient(),
          ),
        ),
        Positioned(
          left: 16,
          bottom: -_avatarRadius,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: scheme.surface, width: 4),
            ),
            child: CircleAvatar(
              radius: _avatarRadius,
              backgroundImage:
                  avatarUrl != null ? NetworkImage(avatarUrl!) : null,
              child: avatarUrl == null
                  ? const Icon(Icons.person, size: _avatarRadius)
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}