import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/api_client.dart';
import 'package:frontend/core/token_storage.dart';

import '../../../events/presentation/screens/event_info_form_screen.dart';
import '../../../events/presentation/screens/pick_media_screen.dart';
import '../../../profile/screen/my_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _hasToken = false;
  bool _isLoadingAccount = true;
  String? _role;
  String? _currentUserId;
  bool _organizationApproved = false;
  bool _organizationSuspended = false;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    final token = await TokenStorage.read();
    if (!mounted) return;
    if (token == null) {
      setState(() {
        _hasToken = false;
        _isLoadingAccount = false;
        _currentUserId = null;
      });
      return;
    }

    setState(() => _hasToken = true);
    try {
      final response = await dio.get('/auth/me');
      if (!mounted) return;
      final data = response.data as Map<String, dynamic>;
      final role = data['role'] as String?;
      final userId = (data['id'] ?? data['user_id'] ?? data['sub']) as String?;
      setState(() {
        _role = role;
        _currentUserId = userId;
        _organizationApproved = data['organizationApproved'] == true;
        _organizationSuspended = data['organizationSuspended'] == true;
        _isLoadingAccount = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingAccount = false;
        if (error.response?.statusCode == 401) {
          _hasToken = false;
          _currentUserId = null;
        }
      });
    }
  }

  List<_HomeTab> get _tabs {
    final tabs = <_HomeTab>[
      _HomeTab(
        label: 'Home',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        page: _EventFeed(currentUserId: _currentUserId),
      ),
      const _HomeTab(
        label: 'Explore',
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore,
        page: Center(child: Text('Explore events')),
      ),
    ];

    if (_role == 'organizer' &&
        _organizationApproved &&
        !_organizationSuspended) {
      tabs.add(
        const _HomeTab(
          label: 'Create',
          icon: Icons.add_box_outlined,
          selectedIcon: Icons.add_box,
          page: PickMediaScreen(),
        ),
      );
    }

    if (_hasToken) {
      tabs.addAll(const [
        _HomeTab(
          label: 'Saved',
          icon: Icons.bookmark_border,
          selectedIcon: Icons.bookmark,
          page: Center(child: Text('Saved events')),
        ),
        _HomeTab(
          label: 'Profile',
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          page: MyProfileScreen(),
        ),
      ]);
    }
    return tabs;
  }

  String get _accountLabel {
    if (_isLoadingAccount) return 'Checking your account…';
    if (!_hasToken) return 'You are browsing as a guest.';
    switch (_role) {
      case 'student':
        return 'Signed in as a student.';
      case 'organizer':
        if (!_organizationApproved) return 'Organization approval is pending.';
        if (_organizationSuspended) return 'Organization access is suspended.';
        return 'Signed in as an organizer.';
      default:
        return 'You are signed in.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final selectedIndex = _selectedIndex.clamp(0, tabs.length - 1).toInt();

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/images/JomIn_ExpandedLogo.png', height: 32),
        actions: [
          if (_role == 'admin')
            IconButton(
              tooltip: 'Admin control panel',
              onPressed: () => context.push('/admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            color: Theme.of(context).colorScheme.surface,
            child: Row(
              children: [
                Icon(
                  _hasToken
                      ? Icons.account_circle_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_accountLabel)),
                if (!_hasToken && !_isLoadingAccount)
                  TextButton(
                    onPressed: () => context.go('/login'),
                    child: const Text('Sign in'),
                  ),
              ],
            ),
          ),
          Expanded(child: tabs[selectedIndex].page),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.selectedIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }
}

class _EventFeed extends StatefulWidget {
  final String? currentUserId;

  const _EventFeed({this.currentUserId});

  @override
  State<_EventFeed> createState() => _EventFeedState();
}

class _EventFeedState extends State<_EventFeed> {
  late Future<List<dynamic>> _posts;

  @override
  void initState() {
    super.initState();
    _posts = _loadPosts();
  }

  Future<List<dynamic>> _loadPosts() async {
    final response = await dio.get('/events');
    return response.data as List<dynamic>;
  }

  void _refreshPosts() {
    setState(() {
      _posts = _loadPosts();
    });
  }

  Future<void> _editPost(Map<String, dynamic> post) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EventInfoFormScreen(existingPost: post),
      ),
    );
    if (updated == true && mounted) {
      _refreshPosts();
    }
  }

  Future<void> _confirmAndDeletePost(Map<String, dynamic> post) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Event Post'),
        content: Text(
          'Are you sure you want to delete "${post['title'] ?? 'this event'}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final token = await TokenStorage.read();
      final headers = <String, dynamic>{
        if (token != null) 'Authorization': 'Bearer $token',
      };

      await dio.delete(
        '/events/${post['id']}',
        options: Options(headers: headers),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event post deleted.')),
      );
      _refreshPosts();
    } on DioException catch (e) {
      if (!mounted) return;
      final serverMsg =
          e.response?.data is Map ? e.response?.data['message'] : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not delete post: ${serverMsg ?? e.message}',
          ),
        ),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: _posts,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load event posts.'),
                TextButton(
                  onPressed: _refreshPosts,
                  child: const Text('Try again'),
                ),
              ],
            ),
          );
        }
        final posts = snapshot.data ?? const [];
        if (posts.isEmpty) {
          return const Center(
            child: Text('No event posts yet. Check back soon.'),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _refreshPosts(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index] as Map<String, dynamic>;
              final registration =
                  post['registration'] as Map<String, dynamic>?;
              final start =
                  DateTime.tryParse(post['startTime'] as String? ?? '');
              final isOwnPost = widget.currentUserId != null &&
                  post['organizerId'] == widget.currentUserId;

              return Card(
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if ((post['mediaUrl'] as String? ?? '').isNotEmpty)
                      Image.network(
                        post['mediaUrl'] as String,
                        height: 190,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  post['title'] as String? ?? 'Event',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              if (isOwnPost)
                                PopupMenuButton<String>(
                                  tooltip: 'Manage post',
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _editPost(post);
                                    } else if (value == 'delete') {
                                      _confirmAndDeletePost(post);
                                    }
                                  },
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_outlined, size: 18),
                                          SizedBox(width: 8),
                                          Text('Edit Post'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Delete Post',
                                            style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                                                    InkWell(
                            onTap: post['organizerId'] == null
                                ? null
                                : () => context
                                    .push('/profile/${post['organizerId']}'),
                            child: Text(
                              'By ${post['organizerName'] ?? 'JomIn organizer'}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (start != null) ...[
                            const SizedBox(height: 6),
                            Text(start.toLocal().toString().substring(0, 16)),
                          ],
                          if ((post['location'] as String? ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(post['location'] as String),
                          ],
                          const SizedBox(height: 10),
                          Text(post['description'] as String? ?? ''),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(Icons.favorite_border, size: 18),
                              const SizedBox(width: 4),
                              Text('${post['likeCount'] ?? 0}'),
                              const SizedBox(width: 16),
                              const Icon(Icons.chat_bubble_outline, size: 18),
                              const SizedBox(width: 4),
                              Text('${post['commentCount'] ?? 0}'),
                              const Spacer(),
                              FilledButton(
                                onPressed: () => _openRegistration(
                                  registration?['targetUrl'] as String?,
                                ),
                                child: const Text('Register'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _HomeTab {
  const _HomeTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}