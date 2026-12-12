import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:frontend/core/api_client.dart';
import 'package:go_router/go_router.dart';

const _adminPrimary = Color(0xFF7C2140);
const _lightCanvas = Color(0xFFF2F4F8);
const _darkCanvas = Color(0xFF171316);
const _darkSurface = Color(0xFF251D22);
const _darkLine = Color(0xFF43363D);
const _lightInk = Color(0xFF202833);
const _lightMuted = Color(0xFF77818D);
const _lightLine = Color(0xFFE6EAF0);

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  bool _darkMode = false;
  bool _loading = true;
  String? _error;
  final TextEditingController _search = TextEditingController();
  Map<String, dynamic> _overview = {};
  List<dynamic> _organizations = [], _reports = [], _posts = [], _users = [];

  Color get _canvas => _darkMode ? _darkCanvas : _lightCanvas;
  Color get _surface => _darkMode ? _darkSurface : Colors.white;
  Color get _ink => _darkMode ? Colors.white : _lightInk;
  Color get _muted => _darkMode ? const Color(0xFFBDB3B8) : _lightMuted;
  Color get _line => _darkMode ? _darkLine : _lightLine;
  Color get _field =>
      _darkMode ? const Color(0xFF342A30) : const Color(0xFFF6F7F9);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        dio.get('/admin/overview'),
        dio.get('/admin/organizations'),
        dio.get('/admin/reports'),
        dio.get('/admin/posts'),
        dio.get('/admin/users'),
      ]);
      if (!mounted) return;
      setState(() {
        _overview = Map<String, dynamic>.from(results[0].data);
        _organizations = results[1].data as List<dynamic>;
        _reports = results[2].data as List<dynamic>;
        _posts = results[3].data as List<dynamic>;
        _users = results[4].data as List<dynamic>;
        _loading = false;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        context.go('/home');
        return;
      }
      setState(() {
        _error = e.response?.data is Map
            ? (e.response?.data['message']?.toString() ??
                'Could not load admin data.')
            : 'Could not connect to the admin service.';
        _loading = false;
      });
    }
  }

  Future<void> _action(String path,
      {String method = 'PATCH',
      Map<String, dynamic>? data,
      String? confirm}) async {
    if (confirm != null && !await _confirm(confirm)) return;
    try {
      if (method == 'DELETE') {
        await dio.delete(path);
      } else if (method == 'POST') {
        await dio.post(path, data: data);
      } else {
        await dio.patch(path, data: data);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Admin action completed.')));
      await _load();
    } on DioException catch (e) {
      if (!mounted) return;
      final message = e.response?.data is Map
          ? e.response?.data['message']?.toString()
          : null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message ?? 'Could not complete this action.')));
    }
  }

  Future<bool> _confirm(String message) async =>
      await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                title: const Text('Confirm action'),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Confirm'))
                ],
              )) ??
      false;

  Future<void> _warn(String id, {required bool organization}) async {
    final reason = TextEditingController();
    final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(organization ? 'Warn organization' : 'Warn user'),
              content: TextField(
                  controller: reason,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Reason', border: OutlineInputBorder())),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Issue warning'))
              ],
            ));
    if (accepted == true && reason.text.trim().length >= 3) {
      await _action(
          '/admin/${organization ? 'organizations' : 'users'}/$id/warnings',
          method: 'POST',
          data: {'reason': reason.text.trim()});
    }
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    return AnimatedTheme(
      data: Theme.of(context).copyWith(
        brightness: _darkMode ? Brightness.dark : Brightness.light,
        colorScheme: ColorScheme.fromSeed(
            seedColor: _adminPrimary,
            brightness: _darkMode ? Brightness.dark : Brightness.light,
            surface: _surface),
        scaffoldBackgroundColor: _canvas,
        textTheme: Theme.of(context)
            .textTheme
            .apply(bodyColor: _ink, displayColor: _ink),
      ),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOut,
      child: Scaffold(
        backgroundColor: _canvas,
        drawer: wide ? null : Drawer(child: _sidebar()),
        body: SafeArea(
          child: Row(
            children: [
              if (wide) SizedBox(width: 250, child: _sidebar()),
              Expanded(
                child: Column(
                  children: [
                    _topBar(wide),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: child,
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(_darkMode),
                          child: _mainContent(wide),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(bool wide) => AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
        height: 70,
        padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 12),
        decoration: BoxDecoration(
          color: _surface,
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: Row(
          children: [
            if (!wide)
              Builder(
                builder: (context) => IconButton(
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                ),
              )
            else ...[
              Text('Admin console',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
              const SizedBox(width: 28),
            ],
            if (wide)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(color: _ink, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Search this section',
                        hintStyle: TextStyle(color: _muted),
                        prefixIcon: const Icon(Icons.search, size: 19),
                        filled: true,
                        fillColor: _field,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            IconButton(
                onPressed: _load,
                tooltip: 'Refresh',
                icon: Icon(Icons.refresh_rounded, color: _ink)),
            IconButton(
              onPressed: () => setState(() => _darkMode = !_darkMode),
              tooltip:
                  _darkMode ? 'Switch to light mode' : 'Switch to dark mode',
              icon: Icon(
                  _darkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  color: _ink),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 17,
              backgroundColor:
                  _darkMode ? const Color(0xFF43363D) : const Color(0xFFF6E9EE),
              child: const Icon(Icons.admin_panel_settings_outlined,
                  color: _adminPrimary, size: 19),
            ),
            const SizedBox(width: 8),
          ],
        ),
      );

  Widget _sidebar() => Container(
        color: _adminPrimary,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 16, 22),
                child: Row(children: [
                  CircleAvatar(
                      backgroundColor: Colors.white.withValues(alpha: .22),
                      child: const Text('J',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800))),
                  const SizedBox(width: 12),
                  const Text('JomIn',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .2))),
                  child: const Row(children: [
                    CircleAvatar(
                        backgroundColor: Colors.white,
                        child:
                            Icon(Icons.person_outline, color: _adminPrimary)),
                    SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Administrator',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700)),
                          SizedBox(height: 3),
                          Text('Platform management',
                              style: TextStyle(
                                  color: Color(0xFFF1D9E0), fontSize: 11))
                        ])),
                  ]),
                ),
              ),
              const Padding(
                  padding: EdgeInsets.fromLTRB(23, 28, 16, 8),
                  child: Text('MAIN MENU',
                      style: TextStyle(
                          color: Color(0xFFF1D9E0),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1))),
              for (var i = 0; i < 5; i++) _navItem(i),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                          color: Colors.white.withValues(alpha: .35)),
                      alignment: Alignment.centerLeft),
                  onPressed: () => context.go('/home'),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Back to JomIn'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _navItem(int index) {
    const labels = ['Dashboard', 'Organizations', 'Reports', 'Posts', 'Users'];
    const icons = [
      Icons.grid_view_rounded,
      Icons.apartment_outlined,
      Icons.flag_outlined,
      Icons.campaign_outlined,
      Icons.people_alt_outlined
    ];
    final selected = _tab == index;
    final badge = index == 1
        ? _organizations.where((x) => x['organization_approved'] != true).length
        : index == 2
            ? _reports.length
            : 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
      child: Material(
        color:
            selected ? Colors.white.withValues(alpha: .18) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: () {
            setState(() => _tab = index);
            if (MediaQuery.sizeOf(context).width < 1000) {
              Navigator.of(context).maybePop();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Row(children: [
              Icon(icons[index], color: Colors.white, size: 19),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(labels[index],
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500))),
              if (badge > 0)
                Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                    child: Text('$badge',
                        style: TextStyle(
                            color: _adminPrimary,
                            fontSize: 10,
                            fontWeight: FontWeight.w800)))
              else if (selected)
                const Icon(Icons.chevron_right, color: Colors.white, size: 19),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _mainContent(bool wide) {
    const titles = ['Dashboard', 'Organizations', 'Reports', 'Posts', 'Users'];
    final title = titles[_tab];
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(_error!, style: TextStyle(color: _ink)),
        const SizedBox(height: 12),
        FilledButton(onPressed: _load, child: const Text('Try again'))
      ]));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 34 : 18, 22, wide ? 34 : 18, 12),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: TextStyle(
                          color: _ink,
                          fontSize: wide ? 26 : 22,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                      _tab == 0
                          ? 'Platform activity and moderation overview'
                          : 'Review and manage ${title.toLowerCase()}',
                      style: TextStyle(color: _muted, fontSize: 12))
                ])),
            if (wide && _tab == 0)
              Row(children: [
                Icon(Icons.calendar_month_outlined, size: 17, color: _muted),
                const SizedBox(width: 7),
                Text('Last 30 days',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w600))
              ])
          ]),
        ),
        Expanded(
            child: RefreshIndicator(
                onRefresh: _load,
                child: _tab == 0
                    ? _overviewPage(wide)
                    : _tab == 1
                        ? _organizationsPage()
                        : _tab == 2
                            ? _reportsPage()
                            : _tab == 3
                                ? _postsPage()
                                : _usersPage())),
      ],
    );
  }

  Widget _overviewPage(bool wide) {
    final cards = <Widget>[
      _metric('Total users', _overview['users'], Icons.people_outline,
          const Color(0xFF9A4A67)),
      _metric('Organizations', _overview['organizers'],
          Icons.apartment_outlined, const Color(0xFF22A884)),
      _metric('Post views · 30d', _overview['traffic30d'],
          Icons.visibility_outlined, const Color(0xFFEF9B38)),
      _metric('Open reports', _overview['openReports'], Icons.flag_outlined,
          const Color(0xFFE55C68)),
    ];
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(wide ? 34 : 18, 14, wide ? 34 : 18, 28),
      children: [
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1000 ? 4 : 2;
          final cardWidth =
              (constraints.maxWidth - 14 * (columns - 1)) / columns;
          return Wrap(spacing: 14, runSpacing: 14, children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card)
          ]);
        }),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, constraints) {
          final activity = _activityPanel();
          final moderation = _moderationPanel();
          if (constraints.maxWidth < 850) {
            return Column(
                children: [activity, const SizedBox(height: 14), moderation]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 2, child: activity),
            const SizedBox(width: 14),
            Expanded(child: moderation)
          ]);
        }),
      ],
    );
  }

  Widget _metric(String title, dynamic value, IconData icon, Color accent) =>
      Container(
        height: 132,
        padding: const EdgeInsets.all(16),
        decoration: _adminCard(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, color: accent, size: 19)),
            const Spacer(),
            Icon(Icons.more_horiz, color: _muted)
          ]),
          const Spacer(),
          Text(_formatAdminNumber(value),
              style: TextStyle(
                  color: _ink, fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: _muted, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _activityPanel() {
    final views = _number(_overview['traffic30d']);
    final engagement = _number(_overview['engagement30d']);
    final users = _number(_overview['users']);
    final posts = _number(_overview['posts']);
    final maxValue =
        [views, engagement, users, posts, 1].reduce((a, b) => a > b ? a : b);
    return _panel('Platform activity', 'Recorded totals for the last 30 days', [
      _activityBar('Views', views, maxValue, const Color(0xFF8063E9)),
      _activityBar('Engagement', engagement, maxValue, const Color(0xFF44C89A)),
      _activityBar('Users', users, maxValue, const Color(0xFFB46A83)),
      _activityBar('Posts', posts, maxValue, const Color(0xFFFFB451)),
    ]);
  }

  Widget _activityBar(String label, int value, int maximum, Color color) =>
      Padding(
        padding: const EdgeInsets.only(top: 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child:
                    Text(label, style: TextStyle(color: _ink, fontSize: 12))),
            Text(_formatAdminNumber(value),
                style: TextStyle(
                    color: _ink, fontSize: 12, fontWeight: FontWeight.w700))
          ]),
          const SizedBox(height: 7),
          ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                  value: value / maximum,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFF0F2F5),
                  valueColor: AlwaysStoppedAnimation(color))),
        ]),
      );

  Widget _moderationPanel() =>
      _panel('Moderation queue', 'Items that may need your attention', [
        _queueItem(Icons.flag_outlined, 'Open reports', _reports.length, 2,
            const Color(0xFFE55C68)),
        _queueItem(
            Icons.apartment_outlined,
            'Pending organizations',
            _organizations
                .where((x) => x['organization_approved'] != true)
                .length,
            1,
            const Color(0xFF9A4A67)),
        _queueItem(
            Icons.block_outlined,
            'Banned users',
            _users.where((x) => x['is_banned'] == true).length,
            4,
            const Color(0xFFEF9B38)),
        const SizedBox(height: 12),
        SizedBox(
            width: double.infinity,
            child: OutlinedButton(
                onPressed: () => setState(() => _tab = 2),
                child: const Text('Review reports'))),
      ]);

  Widget _queueItem(
          IconData icon, String label, int count, int tab, Color accent) =>
      InkWell(
        onTap: () => setState(() => _tab = tab),
        child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(children: [
              Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                      color: accent.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(9)),
                  child: Icon(icon, color: accent, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                  child:
                      Text(label, style: TextStyle(color: _ink, fontSize: 11))),
              Text('$count',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w800)),
              Icon(Icons.chevron_right, size: 18, color: _muted)
            ])),
      );

  Widget _panel(String title, String subtitle, List<Widget> children) =>
      Container(
        padding: const EdgeInsets.all(20),
        decoration: _adminCard(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: TextStyle(
                  color: _ink, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: _muted, fontSize: 11)),
          ...children
        ]),
      );

  BoxDecoration _adminCard() => BoxDecoration(
          color: _surface,
          border: Border.all(color: _line),
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [
            BoxShadow(
                color: Color(0x080D1B2A), blurRadius: 12, offset: Offset(0, 3))
          ]);

  int _number(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  String _formatAdminNumber(dynamic value) {
    final text = _number(value).toString();
    return text.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  Widget _empty(String message) => ListView(
      children: [const SizedBox(height: 100), Center(child: Text(message))]);
  Widget _organizationsPage() {
    final items = _matching(_organizations);
    return items.isEmpty
        ? _empty('No organization accounts found.')
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (_, i) {
              final x = Map<String, dynamic>.from(items[i]);
              final id = x['user_id'];
              final approved = x['organization_approved'] == true;
              final suspended = x['organization_suspended'] == true;
              return Card(
                  color: _surface,
                  child: ListTile(
                    isThreeLine: true,
                    leading: CircleAvatar(
                        backgroundColor: _darkMode
                            ? const Color(0xFF43363D)
                            : const Color(0xFFF6E9EE),
                        child: Icon(Icons.apartment, color: _adminPrimary)),
                    title: Text(x['full_name'] ?? 'Organization',
                        style: TextStyle(color: _ink)),
                    subtitle: Text(
                        '${x['email']}\n${approved ? 'Approved' : 'Pending approval'} · ${suspended ? 'Suspended' : 'Active'} · ${x['warning_count'] ?? 0}/3 warnings',
                        style: TextStyle(color: _muted)),
                    trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'approve') {
                            _action('/admin/organizations/$id/approve');
                          }
                          if (v == 'suspend') {
                            _action('/admin/organizations/$id/suspend',
                                confirm: 'Suspend this organization?');
                          }
                          if (v == 'revoke') {
                            _action(
                                '/admin/organizations/$id/revoke-suspension');
                          }
                          if (v == 'warn') {
                            _warn(id.toString(), organization: true);
                          }
                        },
                        itemBuilder: (_) => [
                              if (!approved)
                                const PopupMenuItem(
                                    value: 'approve',
                                    child: Text('Approve organization')),
                              if (!suspended)
                                const PopupMenuItem(
                                    value: 'suspend', child: Text('Suspend')),
                              if (suspended)
                                const PopupMenuItem(
                                    value: 'revoke',
                                    child: Text('Revoke suspension')),
                              const PopupMenuItem(
                                  value: 'warn', child: Text('Give warning'))
                            ]),
                  ));
            },
          );
  }

  Widget _reportsPage() => _matching(_reports).isEmpty
      ? _empty('No open reports.')
      : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _matching(_reports).length,
          itemBuilder: (_, i) {
            final x = Map<String, dynamic>.from(_matching(_reports)[i]);
            return Card(
                color: _surface,
                child: ListTile(
                    isThreeLine: true,
                    leading: CircleAvatar(
                        backgroundColor: _darkMode
                            ? const Color(0xFF43363D)
                            : const Color(0xFFFFF0F0),
                        child: Icon(Icons.flag_outlined,
                            color: Color(0xFFE55C68))),
                    title: Text(
                        x['event']?['title'] ?? 'Reported account or content',
                        style: TextStyle(color: _ink)),
                    subtitle: Text(
                        '${x['reason']}\nReported by ${x['reporter']?['full_name'] ?? 'user'}',
                        style: TextStyle(color: _muted)),
                    trailing: PopupMenuButton<String>(
                        onSelected: (v) => _action(
                            '/admin/reports/${x['report_id']}',
                            data: {'status': v}),
                        itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'resolved', child: Text('Resolve')),
                              PopupMenuItem(
                                  value: 'dismissed', child: Text('Dismiss'))
                            ])));
          });
  Widget _postsPage() => _matching(_posts).isEmpty
      ? _empty('No posts found.')
      : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _matching(_posts).length,
          itemBuilder: (_, i) {
            final x = Map<String, dynamic>.from(_matching(_posts)[i]);
            return Card(
                color: _surface,
                child: ListTile(
                    title: Text(x['title'] ?? 'Untitled post',
                        style: TextStyle(color: _ink)),
                    subtitle: Text(
                        'By ${x['users']?['full_name'] ?? 'Unknown organizer'} · ${x['_count']?['event_likes'] ?? 0} likes',
                        style: TextStyle(color: _muted)),
                    trailing: IconButton(
                        tooltip: 'Delete post',
                        icon: const Icon(Icons.delete_outline,
                            color: Color(0xFFE05B62)),
                        onPressed: () => _action(
                            '/admin/posts/${x['event_id']}',
                            method: 'DELETE',
                            confirm:
                                'Delete this post and its associated data?'))));
          });
  Widget _usersPage() => _matching(_users).isEmpty
      ? _empty('No user accounts found.')
      : ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _matching(_users).length,
          itemBuilder: (_, i) {
            final x = Map<String, dynamic>.from(_matching(_users)[i]);
            final id = x['user_id'];
            final banned = x['is_banned'] == true;
            return Card(
                color: _surface,
                child: ListTile(
                    isThreeLine: true,
                    leading: CircleAvatar(
                        backgroundColor: banned
                            ? (_darkMode
                                ? const Color(0xFF4A3035)
                                : const Color(0xFFFFEEEE))
                            : (_darkMode
                                ? const Color(0xFF43363D)
                                : const Color(0xFFF6E9EE)),
                        child: Icon(banned ? Icons.block : Icons.person_outline,
                            color: banned
                                ? const Color(0xFFE05B62)
                                : _adminPrimary)),
                    title: Text(x['full_name'] ?? 'User',
                        style: TextStyle(color: _ink)),
                    subtitle: Text(
                        '${x['email']}\n${x['role']} · ${x['warning_count'] ?? 0}/3 warnings${banned ? ' · Banned' : ''}',
                        style: TextStyle(color: _muted)),
                    trailing: PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'ban') {
                            _action('/admin/users/$id/ban',
                                confirm: 'Ban this user?');
                          }
                          if (v == 'unban') _action('/admin/users/$id/unban');
                          if (v == 'warn') {
                            _warn(id.toString(), organization: false);
                          }
                        },
                        itemBuilder: (_) => [
                              if (!banned)
                                const PopupMenuItem(
                                    value: 'ban', child: Text('Ban user')),
                              if (banned)
                                const PopupMenuItem(
                                    value: 'unban', child: Text('Unban user')),
                              const PopupMenuItem(
                                  value: 'warn', child: Text('Give warning'))
                            ])));
          });

  List<dynamic> _matching(List<dynamic> source) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return source;
    return source
        .where((item) => item.toString().toLowerCase().contains(query))
        .toList();
  }
}
