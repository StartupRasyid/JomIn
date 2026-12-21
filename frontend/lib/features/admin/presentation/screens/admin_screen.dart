import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:frontend/core/api_client.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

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
  String _userRoleFilter = 'all';
  String _userFacultyFilter = 'all';
  String _userVerificationFilter = 'all';
  String _userYearFilter = 'all';
  String _userWarningFilter = 'all';
  String _userBannedFilter = 'all';
  String _organizationReviewFilter = 'all';
  String _organizationSuspensionFilter = 'all';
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

  Future<String?> _reasonDialog(String title, List<String> presets) async {
    final reason = TextEditingController();
    String? selectedPreset;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reason,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Reason (required)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedPreset,
                  decoration: const InputDecoration(
                    labelText: 'Choose a common reason',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final preset in presets)
                      DropdownMenuItem(value: preset, child: Text(preset)),
                    const DropdownMenuItem(
                      value: 'Other / custom reason',
                      child: Text('Other / custom reason'),
                    ),
                  ],
                  onChanged: (value) {
                    setDialogState(() => selectedPreset = value);
                    if (value == null || value == 'Other / custom reason') {
                      reason.clear();
                    } else {
                      reason.text = value;
                      reason.selection = TextSelection.collapsed(
                        offset: reason.text.length,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, reason.text.trim()),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    reason.dispose();
    if (result == null) return null;
    if (result.trim().length < 3) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Enter a reason of at least 3 characters.')),
        );
      }
      return null;
    }
    return result.trim();
  }

  Future<void> _organizationAction(String id, String action) async {
    if (action == 'details') {
      final user =
          _organizations.firstWhere((item) => item['user_id'].toString() == id);
      await _viewApplication(Map<String, dynamic>.from(user as Map));
      return;
    }
    if (action == 'approve') {
      await _action('/admin/organizations/$id/approve');
      return;
    }
    if (action == 'suspend') {
      final reason = await _reasonDialog('Suspend organization', const [
        'Policy violation',
        'Safety concern',
        'Misleading organization information',
        'Repeated community reports',
      ]);
      if (reason != null) {
        await _action('/admin/organizations/$id/suspend',
            data: {'reason': reason});
      }
      return;
    }
    if (action == 'revoke') {
      await _action('/admin/organizations/$id/revoke-suspension');
      return;
    }

    final titles = {
      'rejected': 'Reject organization request',
      'changes_requested': 'Request changes',
      'information_requested': 'Request more information',
    };
    final presets = action == 'rejected'
        ? const [
            'Organization is not eligible',
            'Unable to verify organization identity',
            'Application does not meet platform requirements',
          ]
        : action == 'changes_requested'
            ? const [
                'Organization details are incomplete',
                'Please update the organization description',
                'Please provide clearer supporting documents',
              ]
            : const [
                'Please provide official contact information',
                'Please provide proof of organization identity',
                'Please clarify the organization purpose',
              ];
    final reason = await _reasonDialog(titles[action]!, presets);
    if (reason != null) {
      await _action(
        '/admin/organizations/$id/review',
        data: {'status': action, 'reason': reason},
      );
    }
  }

  Future<void> _viewApplication(Map<String, dynamic> user) async {
    final app = user['organization_application'];
    if (app is! Map) return;
    final id = user['user_id'].toString();
    Future<void> openProof({required bool uploaded}) async {
      try {
        final raw = uploaded
            ? (await dio.get('/admin/organizations/$id/proof')).data['url']
                as String
            : app['proof_url'] as String;
        final uri = Uri.tryParse(raw);
        if (uri == null ||
            !['https', 'http'].contains(uri.scheme) ||
            !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          throw Exception('Could not open proof');
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Could not open proof. Please try again.')));
        }
      }
    }

    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(app['organiser_name']?.toString() ??
                  'Organisation application'),
              content: SingleChildScrollView(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Applicant: ${user['full_name']} · ${user['email']}'),
                  const SizedBox(height: 8),
                  Text('Type: ${app['organisation_type']}'),
                  Text('Affiliation: ${app['affiliation']}'),
                  Text('Representative role: ${app['representative_role']}'),
                  Text('Contact: ${app['contact_email']}'),
                  const SizedBox(height: 12),
                  Text(app['description']?.toString() ?? ''),
                  const SizedBox(height: 12),
                  if (app['has_file'] == true)
                    TextButton.icon(
                        onPressed: () => openProof(uploaded: true),
                        icon: const Icon(Icons.description_outlined),
                        label: const Text('Open uploaded proof')),
                  if (app['proof_url'] != null)
                    TextButton.icon(
                        onPressed: () => openProof(uploaded: false),
                        icon: const Icon(Icons.link),
                        label: const Text('Open proof link')),
                ],
              )),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'))
              ],
            ));
  }

  Future<void> _banUser(String id) async {
    final reason = await _reasonDialog('Ban user', const [
      'Repeated community guideline violations',
      'Spam or abusive behavior',
      'Impersonation or fraudulent activity',
      'Safety concern',
    ]);
    if (reason != null) {
      await _action('/admin/users/$id/ban', data: {'reason': reason});
    }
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
                  tooltip: 'Open navigation menu',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  style: IconButton.styleFrom(
                    foregroundColor: _adminPrimary,
                    backgroundColor: _darkMode
                        ? const Color(0xFF43363D)
                        : const Color(0xFFF6E9EE),
                  ),
                  icon: const Icon(Icons.menu_rounded,
                      color: _adminPrimary, size: 24),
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
                child: SizedBox(
                  height: 54,
                  child: Image.asset(
                    'assets/images/JomIn_ExpandedLogo_white.png',
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                  ),
                ),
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
            setState(() {
              _tab = index;
              if (index == 4) _userBannedFilter = 'all';
              if (index == 1) {
                _organizationReviewFilter = 'all';
                _organizationSuspensionFilter = 'all';
              }
            });
            if (MediaQuery.sizeOf(context).width < 1000) {
              Navigator.of(context).maybePop();
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icons[index], color: Colors.white, size: 18),
              ),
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
        const SizedBox(height: 16),
        _unapprovedOrganizationsPanel(),
      ],
    );
  }

  Widget _unapprovedOrganizationsPanel() {
    final pending = _organizations
        .where((item) => item['organization_approved'] != true)
        .toList();
    return _panel(
      'Unapproved organizations',
      'Review new organization requests and follow-ups.',
      [
        if (pending.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('There are no unapproved organizations.',
                style: TextStyle(color: _muted, fontSize: 12)),
          )
        else
          for (final raw in pending) _pendingOrganizationRow(raw),
      ],
    );
  }

  Widget _pendingOrganizationRow(dynamic raw) {
    final item = Map<String, dynamic>.from(raw);
    final id = item['user_id'].toString();
    final status = item['organization_review_status']?.toString() ?? 'pending';
    final reason = item['organization_review_reason']?.toString();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color:
                  _darkMode ? const Color(0xFF43363D) : const Color(0xFFF6E9EE),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.apartment_outlined,
                color: _adminPrimary, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item['full_name']?.toString() ?? 'Organization',
                    style: TextStyle(
                        color: _ink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(
                  '${item['email'] ?? ''} · ${status.replaceAll('_', ' ')}${reason == null || reason.isEmpty ? '' : ' · $reason'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
          if (item['organization_application'] != null)
            IconButton(
                tooltip: 'View application',
                onPressed: () => _viewApplication(item),
                icon: const Icon(Icons.description_outlined)),
          if (status == 'pending')
            PopupMenuButton<String>(
              tooltip: 'Review organization',
              onSelected: (action) => _organizationAction(id, action),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'approve', child: Text('Approve')),
                PopupMenuItem(
                    value: 'changes_requested', child: Text('Request changes')),
                PopupMenuItem(
                    value: 'information_requested',
                    child: Text('Request more information')),
                PopupMenuItem(value: 'rejected', child: Text('Reject request')),
              ],
            ),
        ],
      ),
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
            Icons.pending_actions_outlined,
            'Pending posts',
            _posts.where((x) => (x['status'] ?? 'pending') == 'pending').length,
            3,
           const Color(0xFFFFB451),
        ),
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
        onTap: () => setState(() {
          _tab = tab;
          if (tab == 4) {
            _userRoleFilter = 'all';
            _userFacultyFilter = 'all';
            _userVerificationFilter = 'all';
            _userYearFilter = 'all';
            _userWarningFilter = 'all';
            _userBannedFilter = 'banned';
            _search.clear();
          }
          if (tab == 1) {
            _organizationReviewFilter = 'unapproved';
            _organizationSuspensionFilter = 'all';
            _search.clear();
          }
        }),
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
    final items = _filteredOrganizations();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      children: [
        _filterToolbar(
          title: 'Organizations',
          count: items.length,
          activeCount: _activeOrganizationFilterCount,
          onPressed: () => _showFiltersDialog(organizations: true),
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Card(
            color: _surface,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('No organizations match these filters.',
                  style: TextStyle(color: _muted)),
            ),
          )
        else
          for (final raw in items)
            _organizationCard(Map<String, dynamic>.from(raw)),
      ],
    );
  }

  List<dynamic> _filteredOrganizations({
    String? reviewFilter,
    String? suspensionFilter,
  }) {
    final selectedReview = reviewFilter ?? _organizationReviewFilter;
    final selectedSuspension =
        suspensionFilter ?? _organizationSuspensionFilter;
    return _matching(_organizations).where((raw) {
      final organization = Map<String, dynamic>.from(raw);
      final approved = organization['organization_approved'] == true;
      final suspended = organization['organization_suspended'] == true;
      final status =
          organization['organization_review_status']?.toString() ?? 'pending';

      if (selectedReview == 'unapproved' && approved) {
        return false;
      }
      if (selectedReview == 'approved' && !approved) {
        return false;
      }
      if (!{'all', 'approved', 'unapproved'}.contains(selectedReview) &&
          status != selectedReview) {
        return false;
      }
      if (selectedSuspension == 'active' && suspended) {
        return false;
      }
      if (selectedSuspension == 'suspended' && !suspended) {
        return false;
      }
      return true;
    }).toList();
  }

  Widget _organizationCard(Map<String, dynamic> x) {
    final id = x['user_id'].toString();
    final approved = x['organization_approved'] == true;
    final suspended = x['organization_suspended'] == true;
    final reviewStatus =
        x['organization_review_status']?.toString() ?? 'pending';
    return Card(
      color: _surface,
      child: ListTile(
        isThreeLine: true,
        onTap: x['organization_application'] != null
            ? () => _viewApplication(x)
            : null,
        leading: CircleAvatar(
          backgroundColor:
              _darkMode ? const Color(0xFF43363D) : const Color(0xFFF6E9EE),
          child: const Icon(Icons.apartment, color: _adminPrimary),
        ),
        title: Text(x['full_name'] ?? 'Organization',
            style: TextStyle(color: _ink)),
        subtitle: Text(
          '${x['email']}\n${reviewStatus.replaceAll('_', ' ')} · ${suspended ? 'Suspended' : 'Active'} · ${x['warning_count'] ?? 0}/3 warnings${x['organization_review_reason'] == null ? '' : '\nReason: ${x['organization_review_reason']}'}${x['organization_suspension_reason'] == null ? '' : '\nSuspension: ${x['organization_suspension_reason']}'}',
          style: TextStyle(color: _muted),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => value == 'warn'
              ? _warn(id, organization: true)
              : _organizationAction(id, value),
          itemBuilder: (_) => [
            if (x['organization_application'] != null)
              const PopupMenuItem(
                  value: 'details', child: Text('View application')),
            if (!approved &&
                (reviewStatus == 'pending' || x['role'] == 'organizer')) ...[
              const PopupMenuItem(value: 'approve', child: Text('Approve')),
              const PopupMenuItem(
                  value: 'changes_requested', child: Text('Request changes')),
              const PopupMenuItem(
                  value: 'information_requested',
                  child: Text('Request more information')),
              const PopupMenuItem(
                  value: 'rejected', child: Text('Reject request')),
            ],
            if (approved && !suspended)
              const PopupMenuItem(
                  value: 'suspend', child: Text('Suspend organization')),
            if (suspended)
              const PopupMenuItem(
                  value: 'revoke', child: Text('Revoke suspension')),
            if (x['role'] == 'organizer')
              const PopupMenuItem(value: 'warn', child: Text('Give warning')),
          ],
        ),
      ),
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
            final id = x['event_id'].toString();
            final status = (x['status']?.toString() ?? 'pending').toLowerCase();
            final rejectionReason = x['rejection_reason']?.toString();

            final Color statusColor = switch (status) {
              'approved' => const Color(0xFF22A884),
              'rejected' => const Color(0xFFE05B62),
              _ => const Color(0xFFEF9B38),
            };

            return Card(
              color: _surface,
              child: ListTile(
                isThreeLine: true,
                leading: CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.14),
                  child: Icon(
                    status == 'approved'
                        ? Icons.check_circle_outline
                        : status == 'rejected'
                            ? Icons.cancel_outlined
                            : Icons.hourglass_top_outlined,
                    color: statusColor,
                  ),
                ),
                title: Text(
                  x['title'] ?? 'Untitled post',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'By ${x['users']?['full_name'] ?? 'Unknown organizer'} • '
                  '${status.toUpperCase()} • '
                  '${x['_count']?['event_likes'] ?? 0} likes'
                  '${rejectionReason == null || rejectionReason.isEmpty ? '' : '\nReason: $rejectionReason'}',
                  style: TextStyle(color: _muted),
                ),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Review post',
                  onSelected: (value) {
                    if (value == 'approve') {
                      _action('/admin/posts/$id/approve', method: 'PATCH');
                    } else if (value == 'reject') {
                      _rejectPostDialog(id);
                    } else if (value == 'delete') {
                      _action(
                        '/admin/posts/$id',
                        method: 'DELETE',
                        confirm: 'Delete this post and its associated data?',
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    if (status != 'approved')
                      const PopupMenuItem(
                        value: 'approve',
                        child: Text('Approve post'),
                      ),
                    if (status != 'rejected')
                      const PopupMenuItem(
                        value: 'reject',
                        child: Text('Reject with reason'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete post'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
  Future<void> _rejectPostDialog(String eventId) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject post'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              hintText: 'Explain what the organizer needs to fix...',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.length < 3) {
                return 'Please enter at least 3 characters.';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE05B62),
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, controller.text.trim());
              }
            },
            child: const Text('Reject & notify'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (reason == null || reason.isEmpty) return;

    await _action(
      '/admin/posts/$eventId/reject',
      method: 'PATCH',
      data: {'reason': reason},
    );
  }
  Widget _usersPage() {
    final users = _filteredUsers();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(14),
      children: [
        _filterToolbar(
          title: 'Users',
          count: users.length,
          activeCount: _activeUserFilterCount,
          onPressed: () => _showFiltersDialog(organizations: false),
        ),
        const SizedBox(height: 12),
        if (users.isEmpty)
          Card(
            color: _surface,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('No users match these filters.',
                  style: TextStyle(color: _muted)),
            ),
          )
        else
          for (final raw in users) _userCard(Map<String, dynamic>.from(raw)),
      ],
    );
  }

  int get _activeUserFilterCount => [
        _userRoleFilter != 'all',
        _userFacultyFilter != 'all',
        _userVerificationFilter != 'all',
        _userYearFilter != 'all',
        _userWarningFilter != 'all',
        _userBannedFilter != 'all',
      ].where((active) => active).length;

  int get _activeOrganizationFilterCount => [
        _organizationReviewFilter != 'all',
        _organizationSuspensionFilter != 'all',
      ].where((active) => active).length;

  Widget _filterToolbar({
    required String title,
    required int count,
    required int activeCount,
    required VoidCallback onPressed,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: _adminCard(),
        child: Row(
          children: [
            Expanded(
              child: Text('$count ${title.toLowerCase()} found',
                  style: TextStyle(
                      color: _ink, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
            if (activeCount > 0) ...[
              Text('$activeCount active',
                  style: TextStyle(color: _muted, fontSize: 11)),
              const SizedBox(width: 5),
            ],
            IconButton(
              tooltip: 'Open filters',
              onPressed: onPressed,
              color: _adminPrimary,
              icon: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.filter_list_rounded),
                if (activeCount > 0) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: _adminPrimary,
                        borderRadius: BorderRadius.circular(10)),
                    child: Text('$activeCount',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ]),
            ),
          ],
        ),
      );

  Map<String, String> get _facultyOptions {
    final options = <String, String>{'all': 'Any faculty'};
    final faculties = _users
        .where((item) => item['role'] == 'student' && item['faculty'] != null)
        .map((item) => item['faculty'].toString())
        .where((faculty) => faculty.trim().isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    for (final faculty in faculties) {
      options[faculty] = faculty;
    }
    return options;
  }

  Future<void> _showFiltersDialog({required bool organizations}) async {
    var role = _userRoleFilter;
    var banned = _userBannedFilter;
    var verification = _userVerificationFilter;
    var faculty = _userFacultyFilter;
    var year = _userYearFilter;
    var warnings = _userWarningFilter;
    var review = _organizationReviewFilter;
    var suspension = _organizationSuspensionFilter;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final resultCount = organizations
              ? _filteredOrganizations(
                      reviewFilter: review, suspensionFilter: suspension)
                  .length
              : _filteredUsers(
                  roleFilter: role,
                  bannedFilter: banned,
                  verificationFilter: verification,
                  facultyFilter: faculty,
                  yearFilter: year,
                  warningFilter: warnings,
                ).length;
          final screen = MediaQuery.sizeOf(context);
          return Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 22),
            backgroundColor: _surface,
            surfaceTintColor: Colors.transparent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            child: SizedBox(
              width: screen.width > 560 ? 520 : screen.width - 36,
              height: screen.height * .84,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                    child: Row(
                      children: [
                        Text('Filters',
                            style: TextStyle(
                                color: _ink,
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setDialogState(() {
                            role = 'all';
                            banned = 'all';
                            verification = 'all';
                            faculty = 'all';
                            year = 'all';
                            warnings = 'all';
                            review = 'all';
                            suspension = 'all';
                          }),
                          child: const Text('Clear'),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Close filters',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: _line),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                      child: organizations
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _filterSection(
                                  'Review status',
                                  _filterChips(
                                    const {
                                      'all': 'All',
                                      'unapproved': 'Unapproved',
                                      'pending': 'Pending',
                                      'changes_requested': 'Changes requested',
                                      'information_requested':
                                          'More information',
                                      'rejected': 'Rejected',
                                      'approved': 'Approved',
                                    },
                                    review,
                                    (value) =>
                                        setDialogState(() => review = value),
                                  ),
                                ),
                                _filterSection(
                                  'Access',
                                  _filterChips(
                                    const {
                                      'all': 'Any status',
                                      'active': 'Active',
                                      'suspended': 'Suspended',
                                    },
                                    suspension,
                                    (value) => setDialogState(
                                        () => suspension = value),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _filterSection(
                                  'User type',
                                  _filterChips(
                                    const {
                                      'all': 'All',
                                      'student': 'Student',
                                      'organizer': 'Organizer',
                                    },
                                    role,
                                    (value) =>
                                        setDialogState(() => role = value),
                                  ),
                                ),
                                _filterSection(
                                  'Account status',
                                  _filterChips(
                                    const {
                                      'all': 'Any',
                                      'active': 'Not banned',
                                      'banned': 'Banned',
                                    },
                                    banned,
                                    (value) =>
                                        setDialogState(() => banned = value),
                                  ),
                                ),
                                _filterSection(
                                  'Verification',
                                  _filterChips(
                                    const {
                                      'all': 'Any',
                                      'verified': 'Verified',
                                      'unverified': 'Unverified',
                                    },
                                    verification,
                                    (value) => setDialogState(
                                        () => verification = value),
                                  ),
                                ),
                                if (role == 'all' || role == 'student')
                                  _filterSection(
                                    'Faculty',
                                    _filterChips(
                                      _facultyOptions,
                                      faculty,
                                      (value) =>
                                          setDialogState(() => faculty = value),
                                    ),
                                  ),
                                if (role == 'all' || role == 'student')
                                  _filterSection(
                                    'Year of study',
                                    _filterChips(
                                      const {
                                        'all': 'Any year',
                                        '1': 'Year 1',
                                        '2': 'Year 2',
                                        '3': 'Year 3',
                                        '4': 'Year 4',
                                        '5': 'Year 5',
                                        'unknown': 'Not set',
                                      },
                                      year,
                                      (value) =>
                                          setDialogState(() => year = value),
                                    ),
                                  ),
                                _filterSection(
                                  'Warnings',
                                  _filterChips(
                                    const {
                                      'all': 'Any count',
                                      '0': '0',
                                      '1': '1',
                                      '2': '2',
                                      '3+': '3',
                                    },
                                    warnings,
                                    (value) =>
                                        setDialogState(() => warnings = value),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  Divider(height: 1, color: _line),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _adminPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () {
                          setState(() {
                            if (organizations) {
                              _organizationReviewFilter = review;
                              _organizationSuspensionFilter = suspension;
                            } else {
                              _userRoleFilter = role;
                              _userBannedFilter = banned;
                              _userVerificationFilter = verification;
                              _userFacultyFilter = faculty;
                              _userYearFilter = year;
                              _userWarningFilter = warnings;
                            }
                          });
                          Navigator.pop(dialogContext);
                        },
                        child: Text('Show $resultCount results'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filterSection(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
            Divider(height: 14, color: _line),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
          ],
        ),
      );

  List<Widget> _filterChips(
    Map<String, String> options,
    String selected,
    ValueChanged<String> onSelected,
  ) =>
      [
        for (final entry in options.entries)
          ChoiceChip(
            showCheckmark: false,
            selected: selected == entry.key,
            onSelected: (_) => onSelected(entry.key),
            avatar: Icon(
              selected == entry.key
                  ? Icons.check_circle
                  : Icons.circle_outlined,
              size: 15,
              color: selected == entry.key ? Colors.white : _muted,
            ),
            label: Text(entry.value),
            labelStyle: TextStyle(
                color: selected == entry.key ? Colors.white : _ink,
                fontSize: 12),
            backgroundColor: _field,
            selectedColor: _adminPrimary,
            side: BorderSide(color: _line),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          ),
      ];

  List<dynamic> _filteredUsers({
    String? roleFilter,
    String? bannedFilter,
    String? verificationFilter,
    String? facultyFilter,
    String? yearFilter,
    String? warningFilter,
  }) {
    final selectedRole = roleFilter ?? _userRoleFilter;
    final selectedBanned = bannedFilter ?? _userBannedFilter;
    final selectedVerification = verificationFilter ?? _userVerificationFilter;
    final selectedFaculty = facultyFilter ?? _userFacultyFilter;
    final selectedYear = yearFilter ?? _userYearFilter;
    final selectedWarnings = warningFilter ?? _userWarningFilter;
    return _matching(_users).where((raw) {
      final user = Map<String, dynamic>.from(raw);
      final role = user['role']?.toString() ?? '';
      final banned = user['is_banned'] == true;
      final verified = user['is_verified'] == true;
      final faculty = user['faculty']?.toString() ?? '';
      final year = user['year_of_study']?.toString();
      final warnings = _number(user['warning_count']);

      if (selectedRole != 'all' && role != selectedRole) return false;
      if (selectedBanned == 'banned' && !banned) return false;
      if (selectedBanned == 'active' && banned) return false;
      if (selectedVerification == 'verified' && !verified) return false;
      if (selectedVerification == 'unverified' && verified) return false;
      if (selectedFaculty != 'all' && faculty != selectedFaculty) {
        return false;
      }
      if (selectedYear == 'unknown' && year != null) return false;
      if (selectedYear != 'all' &&
          selectedYear != 'unknown' &&
          year != selectedYear) {
        return false;
      }
      if (selectedWarnings == '3+' && warnings < 3) return false;
      if (selectedWarnings != 'all' &&
          selectedWarnings != '3+' &&
          warnings != int.tryParse(selectedWarnings)) {
        return false;
      }
      return true;
    }).toList();
  }

  Widget _userCard(Map<String, dynamic> user) {
    final id = user['user_id'].toString();
    final banned = user['is_banned'] == true;
    final student = user['role'] == 'student';
    final verification =
        user['is_verified'] == true ? 'Verified' : 'Unverified';
    final details = <String>[
      user['role']?.toString() ?? 'User',
      verification,
      if (student && user['faculty'] != null) user['faculty'].toString(),
      if (student && user['year_of_study'] != null)
        'Year ${user['year_of_study']}',
      '${user['warning_count'] ?? 0}/3 warnings',
      if (banned) 'Banned · ${user['ban_reason'] ?? 'Reason not recorded'}',
    ];
    return Card(
      color: _surface,
      child: ListTile(
        isThreeLine: true,
        leading: CircleAvatar(
          backgroundColor: banned
              ? (_darkMode ? const Color(0xFF4A3035) : const Color(0xFFFFEEEE))
              : (_darkMode ? const Color(0xFF43363D) : const Color(0xFFF6E9EE)),
          child: Icon(banned ? Icons.block : Icons.person_outline,
              color: banned ? const Color(0xFFE05B62) : _adminPrimary),
        ),
        title: Text(user['full_name'] ?? 'User', style: TextStyle(color: _ink)),
        subtitle: Text('${user['email']}\n${details.join(' · ')}',
            style: TextStyle(color: _muted)),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'ban') _banUser(id);
            if (value == 'unban') _action('/admin/users/$id/unban');
            if (value == 'warn') _warn(id, organization: false);
          },
          itemBuilder: (_) => [
            if (!banned)
              const PopupMenuItem(value: 'ban', child: Text('Ban user')),
            if (banned)
              const PopupMenuItem(value: 'unban', child: Text('Unban user')),
            const PopupMenuItem(value: 'warn', child: Text('Give warning')),
          ],
        ),
      ),
    );
  }

  List<dynamic> _matching(List<dynamic> source) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return source;
    return source
        .where((item) => item.toString().toLowerCase().contains(query))
        .toList();
  }
}
