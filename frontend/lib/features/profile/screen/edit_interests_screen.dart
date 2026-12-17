import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api_client.dart';
import '../providers/profile_provider.dart';

/// Change which event categories you are interested in (SS-81).
/// Committee roles from onboarding are left untouched.
class EditInterestsScreen extends ConsumerStatefulWidget {
  const EditInterestsScreen({super.key});

  @override
  ConsumerState<EditInterestsScreen> createState() =>
      _EditInterestsScreenState();
}

class _EditInterestsScreenState extends ConsumerState<EditInterestsScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  List<({String id, String name})> _options = [];
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final res = await dio.get('/interests');
      final data = Map<String, dynamic>.from(res.data as Map);
      final raw = (data['interests'] as List<dynamic>? ?? []);
      final selected = (data['selectedInterestIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString());

      if (!mounted) return;
      setState(() {
        _options = raw
            .map((e) => (id: e['id'].toString(), name: e['name'].toString()))
            .toList();
        _selected
          ..clear()
          ..addAll(selected);
      });
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.response == null
            ? 'Cannot reach the server. Check your connection.'
            : 'Could not load interests. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);

    try {
      await dio.patch(
        '/profile/me/interests',
        data: {'interestIds': _selected.toList()},
      );
      ref.invalidate(myProfileProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Interests updated')),
      );
      context.pop();
    } on DioException catch (e) {
      if (!mounted) return;
      final data = e.response?.data;
      final message = data is Map ? data['message'] : null;
      final text = message is String
          ? message
          : message is List
              ? message.join('\n')
              : 'Could not save. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canSave = _selected.isNotEmpty && !_saving;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit interests')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_loadError!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'What events excite you?',
                                style: theme.textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Pick at least one. This shapes your For You feed.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final option in _options)
                                    FilterChip(
                                      label: Text(option.name),
                                      selected: _selected.contains(option.id),
                                      onSelected: (value) {
                                        setState(() {
                                          if (value) {
                                            _selected.add(option.id);
                                          } else {
                                            _selected.remove(option.id);
                                          }
                                        });
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                            onPressed: canSave ? _save : null,
                            child: _saving
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Text('Save'),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}