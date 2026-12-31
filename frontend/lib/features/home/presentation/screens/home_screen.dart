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
import '../../../reports/screen/report_button.dart';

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
  Timer? _holdTimer;
  final PageController _pageController = PageController();
  final List<Map<String, dynamic>> _posts = [];
  final Set<String> _markedSeenIds = {};

  String? _nextCursor;
  bool _hasMore = true;
  bool _replayingSeen = false;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialFeed();
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<Options?> _authOptions() async {
    final token = await TokenStorage.read();
    if (token == null) return null;
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  Future<void> _loadInitialFeed() async {
    setState(() {
      _isInitialLoading = true;
      _errorMessage = null;
      _nextCursor = null;
      _hasMore = true;
      _replayingSeen = false;
    });

    try {
      final options = await _authOptions();
      final response = await dio.get(
        '/events/feed',
        queryParameters: {'limit': 10},
        options: options,
      );

      final data = response.data as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(items);
        _nextCursor = data['nextCursor'] as String?;
        _hasMore = data['hasMore'] == true;
        _replayingSeen = data['replayingSeen'] == true;
        _isInitialLoading = false;
      });

      // Mark the first visible post as seen (SS-97)
      if (_posts.isNotEmpty) {
        _markPostViewed(_posts.first['id'] as String?);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitialLoading = false;
        _errorMessage = 'Could not load event posts.';
      });
    }
  }

  Future<void> _loadMorePosts() async {
    if (_isLoadingMore) return;

    // If we finished all unseen posts, switch to replaying seen upcoming posts
    if (!_hasMore || _nextCursor == null) {
      if (!_replayingSeen && _posts.isNotEmpty) {
        setState(() {
          _replayingSeen = true;
          _hasMore = true;
          _nextCursor = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Caught up with new events — replaying upcoming events.',
              ),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        return;
      }
    }

    setState(() => _isLoadingMore = true);

    try {
      final options = await _authOptions();
      final response = await dio.get(
        '/events/feed',
        queryParameters: {
          'limit': 10,
          if (_nextCursor != null) 'cursor': _nextCursor,
          'includeSeen': _replayingSeen.toString(),
        },
        options: options,
      );

      final data = response.data as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      if (!mounted) return;
      final existingIds = _posts.map((p) => p['id']).toSet();
      final uniqueNewItems =
          items.where((item) => !existingIds.contains(item['id'])).toList();

      setState(() {
        _posts.addAll(uniqueNewItems);
        _nextCursor = data['nextCursor'] as String?;
        _hasMore = data['hasMore'] == true;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _markPostViewed(String? eventId) async {
    if (eventId == null || _markedSeenIds.contains(eventId)) return;
    final options = await _authOptions();
    if (options == null) return; // Guest users are not tracked

    _markedSeenIds.add(eventId);
    try {
      await dio.post('/events/$eventId/view', options: options);
    } catch (_) {
      _markedSeenIds.remove(eventId);
    }
  }

  void _onPageChanged(int index) {
    if (_posts.isEmpty) return;
    _markPostViewed(_posts[index]['id'] as String?);

    // SS-95: Prefetch next page only if more posts remain on the server
    if (_hasMore && index >= _posts.length - 3) {
      _loadMorePosts();
    }
  }

  void _refreshPosts() {
    _loadInitialFeed();
  }

  void _openAssistant() => context.push('/assistant');

  void _startPostHold(Map<String, dynamic> post) {
    _holdTimer?.cancel();
    _holdTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) {
          final description = (post['description'] as String? ?? '').trim();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('Summarise post'),
                  subtitle: const Text('Get a quick summary of this event'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openAssistant();
                  },
                ),
                const Divider(),
                Text('Description', style: Theme.of(sheetContext).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(description.isEmpty ? 'No description provided.' : description),
              ]),
            ),
          );
        },
      );
    });
  }

  void _endPostHold() => _holdTimer?.cancel();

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
    if (_isInitialLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_errorMessage!),
            TextButton(
              onPressed: _refreshPosts,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (_posts.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadInitialFeed,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 220),
            Center(
              child: Text(
                'No upcoming events right now. Check back soon!',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    final bool canLoopInfinitely = !_hasMore && _posts.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _loadInitialFeed,
      child: PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        onPageChanged: (index) {
          final realIndex = _posts.isEmpty ? 0 : index % _posts.length;
          _onPageChanged(realIndex);
        },
        // null = truly infinite scroll once all upcoming posts are loaded
        itemCount: canLoopInfinitely
            ? null
            : _posts.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (!canLoopInfinitely && index >= _posts.length) {
            return const Center(child: CircularProgressIndicator());
          }

          final post = _posts[index % _posts.length];
          final registration = post['registration'] as Map<String, dynamic>?;
          final start = DateTime.tryParse(post['startTime'] as String? ?? '');
          final mediaUrl = post['mediaUrl'] as String? ?? '';
          final location = post['location'] as String? ?? '';

          return Stack(
            fit: StackFit.expand,
            children: [
              // Full-screen poster background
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

              // Bottom gradient scrim for readable overlay text
              const DecoratedBox(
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

              Positioned.fill(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (_) => _startPostHold(post),
                  onPointerUp: (_) => _endPostHold(),
                  onPointerCancel: (_) => _endPostHold(),
                  child: const SizedBox.expand(),
                ),
              ),
              // Post details overlay at the bottom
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
                          : () =>
                              context.push('/profile/${post['organizerId']}'),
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
                    Row(
                      children: [
                        FilledButton(
                          onPressed: () => _openRegistration(
                            registration?['targetUrl'] as String?,
                          ),
                          child: const Text('Register'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _openAssistant,
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('AI'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Right-side action rail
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
                        iconTheme: const IconThemeData(color: Colors.white),
                      ),
                      child: SaveButton(eventId: post['id'] as String),
                    ),
                    if (post['organizerId'] != widget.currentUserId) ...[
                      const SizedBox(height: 4),
                      ReportButton(eventId: post['id'] as String),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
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
