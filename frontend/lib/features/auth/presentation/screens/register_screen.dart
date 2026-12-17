import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:frontend/core/api_client.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _accountFormKey = GlobalKey<FormState>();
  final _bioFormKey = GlobalKey<FormState>();

  // Step 1 controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  // Step 2 controllers & dropdown selections
  final _bioController = TextEditingController();
  String? _selectedStudyLevel;
  String? _selectedFaculty;
  int? _selectedYearOfStudy;

  int _currentStep = 0; // 0 = Account Credentials, 1 = Student Bio Data
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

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
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _goToBioStep() {
    if (!_accountFormKey.currentState!.validate()) return;
    setState(() => _currentStep = 1);
  }

  Future<void> _register() async {
    if (!_bioFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    String? combinedFaculty;
    if (_selectedStudyLevel != null && _selectedFaculty != null) {
      combinedFaculty = '$_selectedStudyLevel • $_selectedFaculty';
      if (combinedFaculty.length > 100) {
        combinedFaculty = combinedFaculty.substring(0, 100);
      }
    }

    try {
      await dio.post('/auth/register', data: {
        'fullName': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'password': _passwordController.text,
        if (combinedFaculty != null) 'faculty': combinedFaculty,
        if (_selectedStudyLevel != 'Graduated' && _selectedYearOfStudy != null)
          'yearOfStudy': _selectedYearOfStudy,
        if (_bioController.text.trim().isNotEmpty)
          'bio': _bioController.text.trim(),
      });

      if (!mounted) return;
      context.go('/verify-email', extra: _emailController.text.trim());
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _errorMessage(DioException e) {
    final status = e.response?.statusCode;
    if (status == 409) return 'An account with this email already exists.';
    if (status == 400) return 'Please check your details and try again.';
    if (status == 429) return 'Too many attempts. Please wait a minute.';
    if (e.response == null) {
      return 'Cannot reach the server. Is the backend running?';
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 28,
              vertical: 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset(
                  'assets/images/JomIn_ExpandedLogo.png',
                  width: 90,
                  height: 90,
                ),
                const SizedBox(height: 16),
                Text(
                  _currentStep == 0 ? 'Create Account' : 'Student Bio Data',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _currentStep == 0
                      ? 'Step 1 of 2 • Set up your JomIn login credentials'
                      : 'Step 2 of 2 • Tell your campus community about yourself',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),

                // Step progress indicator
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: _currentStep == 1
                              ? colorScheme.primary
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                if (_currentStep == 0)
                  _buildAccountStep()
                else
                  _buildBioDataStep(),

                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account?'),
                    TextButton(
                      onPressed: _isLoading ? null : () => context.go('/login'),
                      child: const Text('Login'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountStep() {
    return Form(
      key: _accountFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter your name';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email address',
              prefixIcon: Icon(Icons.email_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter your email address';
              }
              if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value.trim())) {
                return 'Please enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a password';
              }
              if (value.length < 8) {
                return 'Password must be at least 8 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            decoration: InputDecoration(
              labelText: 'Confirm password',
              prefixIcon: const Icon(Icons.lock_outline),
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () {
                  setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  );
                },
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please confirm your password';
              }
              if (value != _passwordController.text) {
                return 'Passwords do not match';
              }
              return null;
            },
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _goToBioStep,
              icon: const Icon(Icons.arrow_forward),
              label: const Text(
                'Next: Student Bio Data',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBioDataStep() {
    return Form(
      key: _bioFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            onChanged: _isLoading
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
          const SizedBox(height: 18),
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
            onChanged: _isLoading
                ? null
                : (val) => setState(() => _selectedFaculty = val),
            validator: (val) =>
                val == null || val.isEmpty ? 'Please select your faculty' : null,
          ),
          if (_selectedStudyLevel != 'Graduated') ...[
            const SizedBox(height: 18),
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
              onChanged: _isLoading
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
          const SizedBox(height: 18),
          TextFormField(
            controller: _bioController,
            maxLines: 3,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Short Bio',
              hintText:
                  'Share your skills, hobbies, or what events you enjoy...',
              alignLabelWithHint: true,
              prefixIcon: Padding(
                padding: EdgeInsets.only(bottom: 42),
                child: Icon(Icons.badge_outlined),
              ),
              border: OutlineInputBorder(),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) {
                return 'Please enter a short student bio';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => setState(() => _currentStep = 0),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Back'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'Create Account',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}