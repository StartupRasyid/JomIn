import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:frontend/core/api_client.dart';
import 'package:frontend/core/token_storage.dart';

import '../../../events/presentation/screens/event_info_form_screen.dart';
import '../../../events/presentation/screens/pick_media_screen.dart';
import '../../../profile/screen/my_profile_screen.dart';
import '../../../profile/providers/profile_provider.dart';
import '../../../profile/screen/save_button.dart';
import '../../../profile/screen/saved_posts_page.dart';
import '../../../comments/screen/comment_button.dart';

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
  bool _showAccountBanner = true;
  Timer? _accountBannerTimer;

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
      _hideAccountBannerSoon();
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
      _hideAccountBannerSoon();
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingAccount = false;
        if (error.response?.statusCode == 401) {
          _hasToken = false;
          _currentUserId = null;
        }
      });
      _hideAccountBannerSoon();
    }
  }

  void _hideAccountBannerSoon() {
    _accountBannerTimer?.cancel();
    _accountBannerTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showAccountBanner = false);
    });
  }

  @override
  void dispose() {
    _accountBannerTimer?.cancel();
    super.dispose();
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

    final canPublish = _role == 'organizer' &&
        _organizationApproved && !_organizationSuspended;
    tabs.add(_HomeTab(
      label: 'Upload',
      icon: Icons.add_box_outlined,
      selectedIcon: Icons.add_box,
      page: canPublish
          ? const PickMediaScreen()
          : _UploadAccessMessage(
              signedIn: _hasToken,
              isStudent: _role == 'student',
              suspended: _organizationSuspended,
            ),
    ));

    if (_hasToken) {
      tabs.addAll(const [
        _HomeTab(label: 'Saved', icon: Icons.bookmark_border,
            selectedIcon: Icons.bookmark, page: SavedPostsPage()),
        _HomeTab(label: 'Profile', icon: Icons.person_outline,
            selectedIcon: Icons.person, page: MyProfileScreen()),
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
        title: Image.asset(
          'assets/images/JomIn_ExpandedLogo.png',
          height: 32,
        ),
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
          if (_showAccountBanner) Container(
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
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 2 || index == 4) _loadAccount();
          if (index == 4) ProviderScope.containerOf(context).invalidate(myProfileProvider);
        },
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

class _UploadAccessMessage extends StatelessWidget {
  const _UploadAccessMessage({
    required this.signedIn,
    required this.isStudent,
    required this.suspended,
  });

  final bool signedIn;
  final bool isStudent;
  final bool suspended;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_box_outlined,
                size: 48, color: colorScheme.primary),
            const SizedBox(height: 16),
            Text('Upload an event',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              !signedIn
                  ? 'Sign in to apply for organisation recognition.'
                  : suspended
                      ? 'Your organisation publishing access is suspended.'
                      : isStudent
                          ? 'To apply, go to Profile → Settings → Apply for organisation recognition.'
                          : 'Your organisation application is awaiting approval.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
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
  final PageController _pageController = PageController();

  @override
  void initState() {
    super.initState();
    _posts = _loadPosts();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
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
          onRefresh: () async {
            final future = _loadPosts();
            setState(() => _posts = future);
            await future;
          },
          child: PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index] as Map<String, dynamic>;
              final registration = post['registration'] as Map<String, dynamic>?;
              final start = DateTime.tryParse(post['startTime'] as String? ?? '');
              final mediaUrl = post['mediaUrl'] as String? ?? '';
              final location = post['location'] as String? ?? '';

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Full-screen poster background
                  Container(
                    color: Colors.black,
                    child: mediaUrl.isNotEmpty
                        ? Image.network(
                            mediaUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child: Icon(Icons.broken_image_outlined,
                                  color: Colors.white54, size: 48),
                            ),
                          )
                        : const Center(
                            child: Icon(Icons.event_outlined,
                                color: Colors.white54, size: 64),
                          ),
                  ),

                  // 2. Bottom gradient scrim (IgnorePointer so taps pass through)
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black54,
                            Colors.black87,
                          ],
                          stops: [0.0, 0.45, 0.72, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // 3. Interactive stickers saved from the editor
                  ...((post['stickers'] as List<dynamic>? ?? const [])
                      .whereType()
                      .where((s) => s['posX'] != null && s['posY'] != null)
                      .map((s) {
                    final posX = (s['posX'] as num).toDouble().clamp(0.05, 0.85);
                    final posY = (s['posY'] as num).toDouble().clamp(0.08, 0.78);
                    final label = s['label'] as String? ?? 'Link';
                    final targetUrl = s['targetUrl'] as String?;
                    final popupContent = s['popupContent'] as String?;
                    return Positioned(
                      left: MediaQuery.of(context).size.width * posX - 40,
                      top: MediaQuery.of(context).size.height * 0.78 * posY,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        elevation: 3,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            if (targetUrl != null && targetUrl.isNotEmpty) {
                              _openRegistration(targetUrl);
                            } else if (popupContent != null &&
                                popupContent.isNotEmpty) {
                              showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(label),
                                  content: Text(popupContent),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: const Text('Close'),
                                    ),
                                  ],
                                ),
                              );
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  targetUrl != null && targetUrl.isNotEmpty
                                      ? Icons.link
                                      : Icons.info_outline,
                                  size: 15,
                                  color: Colors.black87,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  label,
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  })),

                  // 4. Edit / Delete menu for the post owner (top-right)
                  if (widget.currentUserId != null &&
                      widget.currentUserId == post['organizerId'])
                    Positioned(
                      top: 12,
                      right: 12,
                      child: PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, color: Colors.white),
                        onSelected: (value) {
                          if (value == 'edit') _editPost(post);
                          if (value == 'delete') _confirmAndDeletePost(post);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),

                  // 5. Post details overlay at the bottom
                  Positioned(
                    left: 16,
                    right: 76,
                    bottom: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          post['title'] as String? ?? 'Event',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: post['organizerId'] == null
                              ? null
                              : () => context
                                  .push('/profile/${post['organizerId']}'),
                          child: Text(
                            'By ${post['organizerName'] ?? 'JomIn organizer'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline,
                              decorationColor: Colors.white70,
                            ),
                          ),
                        ),
                        if (start != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today,
                                  size: 14, color: Colors.white70),
                              const SizedBox(width: 6),
                              Text(
                                start.toLocal().toString().substring(0, 16),
                                style: const TextStyle(color: Colors.white70),
                              ),
                            ],
                          ),
                        ],
                        if (location.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 14, color: Colors.white70),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          post['description'] as String? ?? '',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => _openRegistration(
                            registration?['targetUrl'] as String?,
                          ),
                          child: const Text('Register'),
                        ),
                      ],
                    ),
                  ),

                  // 6. Right-side action rail
                  Positioned(
                    right: 12,
                    bottom: 24,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.favorite_border,
                            color: Colors.white, size: 28),
                        const SizedBox(height: 4),
                        Text(
                          '${post['likeCount'] ?? 0}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 16),
                        CommentButton(
                          eventId: post['id'] as String,
                          initialCount:
                              (post['commentCount'] as num?)?.toInt() ?? 0,
                        ),
                        const SizedBox(height: 12),
                        Theme(
                          data: Theme.of(context).copyWith(
                            iconTheme:
                                const IconThemeData(color: Colors.white),
                          ),
                          child: SaveButton(eventId: post['id'] as String),
                        ),
                      ],
                    ),
                  ),
                ],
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