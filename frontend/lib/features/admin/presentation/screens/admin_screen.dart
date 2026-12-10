import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:frontend/core/api_client.dart';
import 'package:go_router/go_router.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _overview = {};
  List<dynamic> _organizations = [], _reports = [], _posts = [], _users = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        dio.get('/admin/overview'), dio.get('/admin/organizations'),
        dio.get('/admin/reports'), dio.get('/admin/posts'), dio.get('/admin/users'),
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
      setState(() { _error = e.response?.data is Map ? (e.response?.data['message']?.toString() ?? 'Could not load admin data.') : 'Could not connect to the admin service.'; _loading = false; });
    }
  }

  Future<void> _action(String path, {String method = 'PATCH', Map<String, dynamic>? data, String? confirm}) async {
    if (confirm != null && !await _confirm(confirm)) return;
    try {
      if (method == 'DELETE') { await dio.delete(path); }
      else if (method == 'POST') { await dio.post(path, data: data); }
      else { await dio.patch(path, data: data); }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Admin action completed.')));
      await _load();
    } on DioException catch (e) {
      if (!mounted) return;
      final message = e.response?.data is Map ? e.response?.data['message']?.toString() : null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message ?? 'Could not complete this action.')));
    }
  }

  Future<bool> _confirm(String message) async => await showDialog<bool>(context: context, builder: (context) => AlertDialog(
    title: const Text('Confirm action'), content: Text(message),
    actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm'))],
  )) ?? false;

  Future<void> _warn(String id, String label) async {
    final reason = TextEditingController();
    final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text('Warn $label'), content: TextField(controller: reason, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder())),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Issue warning'))],
    ));
    if (accepted == true && reason.text.trim().length >= 3) {
      await _action('/admin/${label == 'organization' ? 'organizations' : 'users'}/$id/warnings', method: 'POST', data: {'reason': reason.text.trim()});
    }
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const labels = ['Overview', 'Organizations', 'Reports', 'Posts', 'Users'];
    return Scaffold(
      appBar: AppBar(title: const Text('Admin control panel'), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')), actions: [IconButton(onPressed: _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh))]),
      body: _loading ? const Center(child: CircularProgressIndicator()) : _error != null ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!), const SizedBox(height: 12), FilledButton(onPressed: _load, child: const Text('Try again'))])) : Column(children: [
        SizedBox(height: 56, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [for (var i=0; i<labels.length; i++) Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(labels[i]), selected: _tab==i, onSelected: (_) => setState(() => _tab=i)))])),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: _tab==0 ? _overviewPage() : _tab==1 ? _organizationsPage() : _tab==2 ? _reportsPage() : _tab==3 ? _postsPage() : _usersPage())),
      ]),
    );
  }

  Widget _overviewPage() => ListView(padding: const EdgeInsets.all(16), children: [
    Text('System overview', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 6), Text('Platform activity over the last 30 days', style: Theme.of(context).textTheme.bodyMedium), const SizedBox(height: 18),
    GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 3 : 2, childAspectRatio: 1.55, crossAxisSpacing: 12, mainAxisSpacing: 12, children: [
      _metric('Total users', _overview['users'], Icons.people_outline), _metric('Organizations', _overview['organizers'], Icons.apartment_outlined), _metric('Posts', _overview['posts'], Icons.campaign_outlined), _metric('Open reports', _overview['openReports'], Icons.flag_outlined), _metric('Post views · 30d', _overview['traffic30d'], Icons.visibility_outlined), _metric('Engagement · 30d', _overview['engagement30d'], Icons.insights_outlined),
    ]),
  ]);
  Widget _metric(String title, dynamic value, IconData icon) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Icon(icon, color: Theme.of(context).colorScheme.primary), Text('${value ?? 0}', style: Theme.of(context).textTheme.headlineMedium), Text(title, style: Theme.of(context).textTheme.bodySmall)])));
  Widget _empty(String message) => ListView(children: [const SizedBox(height: 100), Center(child: Text(message))]);
  Widget _organizationsPage() => _organizations.isEmpty ? _empty('No organization accounts yet.') : ListView.builder(padding: const EdgeInsets.all(12), itemCount: _organizations.length, itemBuilder: (_, i) { final x = Map<String,dynamic>.from(_organizations[i]); final id=x['user_id']; final approved=x['organization_approved']==true; final suspended=x['organization_suspended']==true; return Card(child: ListTile(isThreeLine: true, leading: const CircleAvatar(child: Icon(Icons.apartment)), title: Text(x['full_name'] ?? 'Organization'), subtitle: Text('${x['email']}\n${approved ? 'Approved' : 'Pending approval'} · ${suspended ? 'Suspended' : 'Active'} · ${x['warning_count'] ?? 0}/3 warnings'), trailing: PopupMenuButton<String>(onSelected: (v) { if(v=='approve') _action('/admin/organizations/$id/approve'); if(v=='suspend') _action('/admin/organizations/$id/suspend', confirm:'Suspend this organization?'); if(v=='revoke') _action('/admin/organizations/$id/revoke-suspension'); if(v=='warn') _warn(id, 'organization'); }, itemBuilder: (_) => [if(!approved) const PopupMenuItem(value:'approve',child:Text('Approve organization')), if(!suspended) const PopupMenuItem(value:'suspend',child:Text('Suspend')), if(suspended) const PopupMenuItem(value:'revoke',child:Text('Revoke suspension')), const PopupMenuItem(value:'warn',child:Text('Give warning'))]))); });
  Widget _reportsPage() => _reports.isEmpty ? _empty('No open reports.') : ListView.builder(padding: const EdgeInsets.all(12), itemCount:_reports.length, itemBuilder:(_,i){final x=Map<String,dynamic>.from(_reports[i]); return Card(child:ListTile(isThreeLine:true,leading:const Icon(Icons.flag_outlined),title:Text(x['event']?['title'] ?? 'Reported account or content'),subtitle:Text('${x['reason']}\nReported by ${x['reporter']?['full_name'] ?? 'user'}'),trailing:PopupMenuButton<String>(onSelected:(v)=>_action('/admin/reports/${x['report_id']}',data:{'status':v}),itemBuilder:(_)=>const [PopupMenuItem(value:'resolved',child:Text('Resolve')),PopupMenuItem(value:'dismissed',child:Text('Dismiss'))])));});
  Widget _postsPage() => _posts.isEmpty ? _empty('No posts found.') : ListView.builder(padding: const EdgeInsets.all(12), itemCount:_posts.length,itemBuilder:(_,i){final x=Map<String,dynamic>.from(_posts[i]); return Card(child:ListTile(title:Text(x['title'] ?? 'Untitled post'),subtitle:Text('By ${x['users']?['full_name'] ?? 'Unknown organizer'} · ${x['_count']?['event_likes'] ?? 0} likes'),trailing:IconButton(tooltip:'Delete post',icon:const Icon(Icons.delete_outline),onPressed:()=>_action('/admin/posts/${x['event_id']}',method:'DELETE',confirm:'Delete this post and its associated data?'))));});
  Widget _usersPage() => _users.isEmpty ? _empty('No user accounts found.') : ListView.builder(padding: const EdgeInsets.all(12),itemCount:_users.length,itemBuilder:(_,i){final x=Map<String,dynamic>.from(_users[i]); final id=x['user_id']; final banned=x['is_banned']==true;return Card(child:ListTile(isThreeLine:true,leading:CircleAvatar(child:Icon(banned?Icons.block:Icons.person_outline)),title:Text(x['full_name'] ?? 'User'),subtitle:Text('${x['email']}\n${x['role']} · ${x['warning_count'] ?? 0}/3 warnings${banned ? ' · Banned' : ''}'),trailing:PopupMenuButton<String>(onSelected:(v){if(v=='ban')_action('/admin/users/$id/ban',confirm:'Ban this user?');if(v=='unban')_action('/admin/users/$id/unban');if(v=='warn')_warn(id,'user');},itemBuilder:(_)=>[if(!banned)const PopupMenuItem(value:'ban',child:Text('Ban user')),if(banned)const PopupMenuItem(value:'unban',child:Text('Unban user')),const PopupMenuItem(value:'warn',child:Text('Give warning'))])));});
}
