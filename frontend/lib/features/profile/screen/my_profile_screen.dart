import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/profile_provider.dart';
import 'package:go_router/go_router.dart';

class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(myProfileProvider);

    return Scaffold(
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('Error: $error')),
        data: (profile) {
          final isOrganizer = profile.role == 'organizer';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundImage: profile.avatarUrl != null
                      ? NetworkImage(profile.avatarUrl!)
                      : null,
                  child: profile.avatarUrl == null
                      ? const Icon(Icons.person, size: 50)
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  profile.fullName,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold),
                ),
                Text(
                  '${profile.faculty ?? "No Faculty"} • Year ${profile.yearOfStudy ?? "-"}',
                  style: const TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                Text(
                  profile.bio ?? 'No bio added yet.',
                  textAlign: TextAlign.center,
                ),
                                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () =>
                      context.push('/edit-profile', extra: profile),
                  child: const Text('Edit profile'),
                ),
                const SizedBox(height: 24),
                                if (isOrganizer)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildStatColumn('Posts', profile.postCount.toString()),
                      _buildStatColumn(
                          'Followers', profile.followersCount.toString()),
                    ],
                  ),
                if (isOrganizer) ...[
                  const Divider(height: 32),
                  if (profile.posts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No posts yet.',
                          style: TextStyle(color: Colors.grey)),
                    )
                  else
                    GridView.builder(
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
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ],
    );
  }
}