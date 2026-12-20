import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:frontend/core/api_client.dart';
import '../providers/profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OrganizationApplicationScreen extends ConsumerStatefulWidget {
  const OrganizationApplicationScreen({super.key});
  @override
  ConsumerState<OrganizationApplicationScreen> createState() =>
      _OrganizationApplicationScreenState();
}

class _OrganizationApplicationScreenState
    extends ConsumerState<OrganizationApplicationScreen> {
  static const types = [
    'Student club or society',
    'University department',
    'Student council',
    'Community group',
    'Company or nonprofit',
    'Other',
  ];
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _affiliation = TextEditingController();
  final _representativeRole = TextEditingController();
  final _email = TextEditingController();
  final _url = TextEditingController();
  String? _type;
  XFile? _file;
  Map<String, dynamic>? _application;
  bool _loading = true, _busy = false, _declared = false, _hasFile = false;
  bool _loadFailed = false;
  bool _proofError = false;
  final _proofSection = GlobalKey();
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
      _error = null;
    });
    try {
      final response = await dio.get('/profile/me/organization-application');
      if (!mounted) return;
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : null;
      setState(() {
        _application = data;
        _name.text = data?['organiser_name'] ?? '';
        _description.text = data?['description'] ?? '';
        _affiliation.text = data?['affiliation'] ?? '';
        _representativeRole.text = data?['representative_role'] ?? '';
        _email.text = data?['contact_email'] ?? '';
        _url.text = data?['proof_url'] ?? '';
        _type = data?['organisation_type'] as String?;
        _hasFile = data?['hasFile'] == true;
        _loading = false;
      });
    } on DioException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
          _error = _message(e);
        });
      }
    }
  }

  String _message(DioException e) {
    final data = e.response?.data;
    return data is Map && data['message'] is String
        ? data['message'] as String
        : 'Could not connect to JomIn. Please try again.';
  }

  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      if (await file.length() > 5 * 1024 * 1024) {
        if (mounted) {
          setState(() => _error = 'Choose an image smaller than 5 MB.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          _file = file;
          _proofError = false;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the image picker.');
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_file == null && !_hasFile && _url.text.trim().isEmpty) {
      setState(() {
        _proofError = true;
        _error = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _proofSection.currentContext != null) {
          Scrollable.ensureVisible(_proofSection.currentContext!,
              duration: const Duration(milliseconds: 300));
        }
      });
      return;
    }
    if (!_declared) {
      setState(() => _error = 'Confirm the declaration to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = FormData.fromMap({
        'organiserName': _name.text.trim(),
        'organisationType': _type,
        'description': _description.text.trim(),
        'affiliation': _affiliation.text.trim(),
        'representativeRole': _representativeRole.text.trim(),
        'contactEmail': _email.text.trim(),
        'proofUrl': _url.text.trim(),
        'declaration': 'true',
        if (_file != null)
          'file': MultipartFile.fromBytes(await _file!.readAsBytes(),
              filename: _file!.name),
      });
      final response =
          await dio.post('/profile/me/organization-application', data: data);
      if (!mounted) return;
      setState(() {
        _application = Map<String, dynamic>.from(response.data as Map);
        _file = null;
        _declared = false;
      });
      ref.invalidate(myProfileProvider);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Application submitted for review.')));
    } on DioException catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _affiliation,
      _representativeRole,
      _email,
      _url
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label,
      {String? hint,
      int max = 150,
      int lines = 1,
      String? Function(String?)? validate,
      ValueChanged<String>? onChanged,
      TextInputType? keyboard}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        onChanged: onChanged,
        maxLength: max,
        maxLines: lines,
        keyboardType: keyboard,
        decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder()),
        validator: validate ??
            (v) => (v?.trim().length ?? 0) < 2
                ? 'Please enter at least 2 characters.'
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _application?['status'] as String?;
    final locked = status == 'pending' || status == 'approved';
    return Scaffold(
      appBar: AppBar(title: const Text('Organisation application')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ]))
              : Center(
                  child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                    Text('Apply to be recognised as an organisation',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    const Text(
                        'JomIn reviews your organisation and supporting evidence before enabling event publishing.'),
                    if (status != null) ...[
                      const SizedBox(height: 16),
                      Card(
                          child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        'Status: ${status.replaceAll('_', ' ')}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium),
                                    if (_application?['review_reason'] != null)
                                      Text(_application!['review_reason']
                                          as String),
                                    if (locked)
                                      const Text(
                                          'Your application is saved. Check here for updates.'),
                                  ]))),
                    ],
                    if (!locked) ...[
                      const SizedBox(height: 24),
                      Form(
                          key: _form,
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _field(_name, 'Organiser / organisation name'),
                                DropdownButtonFormField<String>(
                                  initialValue: _type,
                                  decoration: const InputDecoration(
                                      labelText: 'Type of organisation',
                                      border: OutlineInputBorder()),
                                  items: types
                                      .map((t) => DropdownMenuItem(
                                          value: t, child: Text(t)))
                                      .toList(),
                                  onChanged: (v) => setState(() => _type = v),
                                  validator: (v) => v == null
                                      ? 'Select an organisation type.'
                                      : null,
                                ),
                                const SizedBox(height: 20),
                                _field(_affiliation,
                                    'University or affiliated institution',
                                    hint: 'Name of institution or independent'),
                                _field(_representativeRole,
                                    'Your role in the organisation',
                                    hint: 'e.g. President or event coordinator',
                                    max: 100),
                                _field(_email, 'Official contact email',
                                    max: 255,
                                    keyboard: TextInputType.emailAddress,
                                    validate: (v) => v != null &&
                                            RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                                .hasMatch(v.trim())
                                        ? null
                                        : 'Enter a valid email address.'),
                                _field(
                                    _description, 'Purpose and planned events',
                                    max: 2000,
                                    lines: 4,
                                    hint:
                                        'Describe the group, your role and the events you plan to publish.',
                                    validate: (v) => (v?.trim().length ?? 0) >=
                                            20
                                        ? null
                                        : 'Please provide at least 20 characters.'),
                                Text('Supporting proof',
                                    key: _proofSection,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                const Text(
                                    'Add an official page or upload an image of an event poster, appointment letter or registration proof.'),
                                const SizedBox(height: 12),
                                _field(_url, 'Proof link (optional)',
                                    max: 2000,
                                    onChanged: (_) {
                                      if (_proofError) {
                                        setState(() => _proofError = false);
                                      }
                                    },
                                    keyboard: TextInputType.url,
                                    validate: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return null;
                                      }
                                      final uri = Uri.tryParse(v.trim());
                                      return uri != null &&
                                              ['http', 'https']
                                                  .contains(uri.scheme) &&
                                              uri.host.isNotEmpty
                                          ? null
                                          : 'Enter a valid HTTP or HTTPS link.';
                                    }),
                                OutlinedButton.icon(
                                    onPressed: _pick,
                                    icon: const Icon(Icons.upload_file),
                                    label: Text(_file?.name ??
                                        (_hasFile
                                            ? 'Replace uploaded proof'
                                            : 'Upload proof image (max 5 MB)'))),
                                if (_proofError)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                        'Add a proof image or link to continue.',
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error)),
                                  ),
                                CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    value: _declared,
                                    onChanged: (v) =>
                                        setState(() => _declared = v ?? false),
                                    title: const Text(
                                        'I am authorised to represent this organisation and the information is accurate.')),
                                if (_error != null)
                                  Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: Text(_error!,
                                          style: TextStyle(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error))),
                                FilledButton(
                                    onPressed: _busy ? null : _submit,
                                    child: Text(_busy
                                        ? 'Submitting…'
                                        : 'Submit for review')),
                              ])),
                    ],
                  ]),
                )),
    );
  }
}
