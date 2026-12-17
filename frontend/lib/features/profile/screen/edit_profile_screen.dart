import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../data/profile_model.dart';
import '../providers/profile_provider.dart';
import 'package:frontend/core/errors/app_error_handler.dart';
import 'package:frontend/core/errors/error_report_dialog.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, required this.profile});

  final ProfileModel profile;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _bioController;

  String? _selectedStudyLevel;
  String? _selectedFaculty;
  int? _selectedYearOfStudy;

  bool _saving = false;
  bool _uploading = false;
  AppError? _error;
  String? _avatarUrl;

  static const List<String> _studyLevels = [
    'Diploma',
    'Degree',
    'Master',
    'PhD',
    'Graduated',
  ];

  static const List<String> _utmFaculties = [
    'Faculty of Computing (FC)',
    'Faculty of Artificial Intelligence (FAI)',
    'Faculty of Electrical Engineering (FKE)',
    'Faculty of Mechanical Engineering (FKM)',
    'Faculty of Civil Engineering (FKA)',
    'Faculty of Chemical & Energy Engineering (FKT)',
    'Faculty of Built Environment & Surveying (FABU)',
    'Faculty of Science (FS)',
    'Faculty of Management (FM)',
    'Faculty of Social Sciences & Humanities (FSSH)',
    'Malaysia-Japan International Institute of Technology (MJIIT)',
    'Azman Hashim International Business School (AHIBS)',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.fullName);
    _bioController = TextEditingController(text: widget.profile.bio ?? '');
    _avatarUrl = widget.profile.avatarUrl;
    _selectedYearOfStudy = widget.profile.yearOfStudy;

    // Parse existing "StudyLevel • FacultyName" if present
    final rawFaculty = widget.profile.faculty ?? '';
    if (rawFaculty.contains(' • ')) {
      final parts = rawFaculty.split(' • ');
      if (_studyLevels.contains(parts.first)) {
        _selectedStudyLevel = parts.first;
      }
      final matchedFaculty = _utmFaculties.firstWhere(
        (f) => f == parts.sublist(1).join(' • ') || f.startsWith(parts.sublist(1).join(' • ')),
        orElse: () => '',
      );
      if (matchedFaculty.isNotEmpty) {
        _selectedFaculty = matchedFaculty;
      }
    } else if (_utmFaculties.contains(rawFaculty)) {
      _selectedFaculty = rawFaculty;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String _messageFrom(DioException e, String fallback) {
    final data = e.response?.data;
    final message = data is Map ? data['message'] : null;
    return message is String
        ? message
        : message is List
            ? message.join('\n')
            : fallback;
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });

    try {
      final updated =
          await ref.read(profileRepositoryProvider).uploadAvatar(picked);
      ref.invalidate(myProfileProvider);
      if (!mounted) return;
      setState(() => _avatarUrl = updated.avatarUrl);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = AppErrorHandler.parse(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    String? combinedFaculty;
    if (_selectedStudyLevel != null && _selectedFaculty != null) {
      combinedFaculty = '$_selectedStudyLevel • $_selectedFaculty';
      if (combinedFaculty.length > 100) {
        combinedFaculty = combinedFaculty.substring(0, 100);
      }
    }

    final isGraduated = _selectedStudyLevel == 'Graduated';

    try {
      await ref.read(profileRepositoryProvider).updateMyProfile(
            fullName: _nameController.text.trim(),
            faculty: combinedFaculty,
            yearOfStudy: isGraduated ? null : _selectedYearOfStudy,
            clearYearOfStudy: isGraduated,
            bio: _bioController.text.trim(),
          );
      ref.invalidate(myProfileProvider);
      if (!mounted) return;
      context.pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = AppErrorHandler.parse(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: CircleAvatar(
                  radius: 50,
                  backgroundImage:
                      _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
                  child: _uploading
                      ? const CircularProgressIndicator()
                      : _avatarUrl == null
                          ? const Icon(Icons.person, size: 50)
                          : null,
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: _uploading || _saving ? null : _pickAvatar,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Change photo'),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
                maxLength: 100,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name cannot be empty';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedStudyLevel,
                decoration: const InputDecoration(
                  labelText: 'Study Level',
                  prefixIcon: Icon(Icons.workspace_premium_outlined),
                  border: OutlineInputBorder(),
                ),
                items: _studyLevels
                    .map(
                      (level) => DropdownMenuItem(
                        value: level,
                        child: Text(level),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (val) => setState(() {
                          _selectedStudyLevel = val;
                          if (val == 'Graduated') {
                            _selectedYearOfStudy = null;
                          }
                        }),
                validator: (val) => val == null || val.isEmpty
                    ? 'Please select your study level'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedFaculty,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Faculty',
                  prefixIcon: Icon(Icons.school_outlined),
                  border: OutlineInputBorder(),
                ),
                items: _utmFaculties
                    .map(
                      (faculty) => DropdownMenuItem(
                        value: faculty,
                        child: Text(
                          faculty,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _saving
                    ? null
                    : (val) => setState(() => _selectedFaculty = val),
                validator: (val) => val == null || val.isEmpty
                    ? 'Please select your faculty'
                    : null,
              ),
              if (_selectedStudyLevel != 'Graduated') ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  value: _selectedYearOfStudy,
                  decoration: const InputDecoration(
                    labelText: 'Year of Study',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: List.generate(6, (index) {
                    final year = index + 1;
                    return DropdownMenuItem(
                      value: year,
                      child: Text('Year $year'),
                    );
                  }),
                  onChanged: _saving
                      ? null
                      : (val) => setState(() => _selectedYearOfStudy = val),
                  validator: (val) {
                    if (_selectedStudyLevel != 'Graduated' && val == null) {
                      return 'Please select your year of study';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _bioController,
                decoration: const InputDecoration(
                  labelText: 'Bio',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                maxLength: 300,
                maxLines: 4,
              ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          _error!.errorRef != null
                              ? '${_error!.userMessage} (${_error!.errorRef})'
                              : _error!.userMessage,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => showErrorReportDialog(
                          context,
                          appError: _error!,
                          screenName: 'EditProfileScreen',
                        ),
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: const Text('Report'),
                      ),
                    ],
                  ),
                ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving || _uploading ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}