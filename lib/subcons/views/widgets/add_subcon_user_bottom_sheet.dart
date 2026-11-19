import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../users/models/user_model.dart';
import '../../../projects/models/project_model.dart';
import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';

class AddSubconUserBottomSheet extends StatefulWidget {
  final String companyName;
  final String? token;
  final ValueChanged<UserModel> onUserCreated;

  const AddSubconUserBottomSheet({
    super.key,
    required this.companyName,
    this.token,
    required this.onUserCreated,
  });

  static Future<void> show(
    BuildContext context, {
    required String companyName,
    String? token,
    required ValueChanged<UserModel> onUserCreated,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AddSubconUserBottomSheet(
        companyName: companyName,
        token: token,
        onUserCreated: onUserCreated,
      ),
    );
  }

  @override
  State<AddSubconUserBottomSheet> createState() => _AddSubconUserBottomSheetState();
}

class _AddSubconUserBottomSheetState extends State<AddSubconUserBottomSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _userCodeController = TextEditingController();

  String _selectedRole = 'Field Engineer';
  List<String> _availableRoles = ApiService.getJobRoleNames();

  List<ProjectModel> _projects = [];
  final Set<String> _selectedProjectIds = {};

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final live = ApiService.getJobRoleNames();
    if (live.isNotEmpty) {
      _availableRoles = live;
      _selectedRole = live.first;
    }
    _nameController.addListener(() => setState(() => _errorMessage = null));
    _emailController.addListener(() => setState(() => _errorMessage = null));
    _userCodeController.addListener(() => setState(() => _errorMessage = null));
    ApiService.rolesNotifier.addListener(_onRolesChanged);
    _loadRolesAndProjects();
  }

  void _onRolesChanged() {
    if (mounted) {
      final live = ApiService.getJobRoleNames();
      if (live.isNotEmpty) {
        setState(() {
          _availableRoles = live;
          if (!_availableRoles.contains(_selectedRole)) {
            _selectedRole = _availableRoles.first;
          }
        });
      }
    }
  }

  @override
  void dispose() {
    ApiService.rolesNotifier.removeListener(_onRolesChanged);
    _nameController.dispose();
    _emailController.dispose();
    _userCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadRolesAndProjects() async {
    try {
      final results = await Future.wait([
        ApiService.fetchRoles(token: widget.token, forceRefresh: true),
        ApiService.fetchProjects(token: widget.token),
      ]);

      if (mounted) {
        final projectsList = results[1] as List<ProjectModel>;
        final live = ApiService.getJobRoleNames();

        setState(() {
          if (live.isNotEmpty) {
            _availableRoles = live;
            if (!_availableRoles.contains(_selectedRole)) {
              _selectedRole = _availableRoles.first;
            }
          }
          _projects = projectsList;
        });
      }
    } catch (_) {}
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    if (name.isEmpty) {
      AppToast.error(
        context,
        'Please enter user name',
        title: 'Name Required',
      );
      return;
    }

    if (name.length < 2) {
      AppToast.error(
        context,
        'Name must be at least 2 characters',
        title: 'Invalid Name',
      );
      return;
    }

    if (email.isEmpty) {
      AppToast.error(
        context,
        'Please enter email address',
        title: 'Email Required',
      );
      return;
    }

    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!emailRegex.hasMatch(email)) {
      AppToast.error(
        context,
        'Please enter a valid email address (e.g. name@example.com)',
        title: 'Invalid Email Address',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.createUser(
        name: name,
        email: email,
        employeeCode: _userCodeController.text.trim().isNotEmpty ? _userCodeController.text.trim() : null,
        employer: widget.companyName,
        role: _selectedRole,
        token: widget.token,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        UserModel user = res['data'] is UserModel
            ? res['data'] as UserModel
            : UserModel(
                id: (res['data'] is Map ? res['data']['user_id'] : '')?.toString() ?? '',
                name: name,
                email: email,
                role: _selectedRole,
                company: widget.companyName,
              );

        // Assign to selected projects if any
        if (_selectedProjectIds.isNotEmpty) {
          try {
            ApiService.assignUserToProjects(
              userId: user.id,
              projectIds: _selectedProjectIds,
            );
          } catch (_) {}
          user = user.copyWith(
            projectsCount: _selectedProjectIds.length,
          );
        }

        try {
          widget.onUserCreated(user);
        } catch (_) {}

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'User "$name" assigned to ${widget.companyName} successfully!',
                      style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF10B981),
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
            ),
          );
          AppToast.success(
            context,
            'User "$name" assigned to ${widget.companyName} successfully!',
          );
        }
      } else {
        setState(() {
          _isSubmitting = false;
        });
        AppToast.error(
          context,
          res['message'] ?? 'Failed to create user',
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
      });
      AppToast.error(
        context,
        'Network error. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 24 + bottomInset,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Title + Close Button matching media_1793270890388_4f017b50.png
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Add user · ${widget.companyName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF64748B),
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Error banner if any
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFB91C1C),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // FULL NAME Section
            _buildFieldLabel('FULL NAME'),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              autocorrect: false,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'e.g. John Doe',
                hintStyle: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF09112A), width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // EMAIL Section
            _buildFieldLabel('EMAIL'),
            const SizedBox(height: 8),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'name@company.com',
                hintStyle: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF09112A), width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // USER CODE (OPTIONAL) Section
            _buildFieldLabel('USER CODE (OPTIONAL)'),
            const SizedBox(height: 8),
            TextField(
              controller: _userCodeController,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'e.g. SC-001',
                hintStyle: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF09112A), width: 1.4),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ROLE Section with Selectable Dropdown
            _buildFieldLabel('ROLE'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _availableRoles.contains(_selectedRole)
                      ? _selectedRole
                      : (_availableRoles.isNotEmpty ? _availableRoles.first : null),
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
                  dropdownColor: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  hint: Text(
                    'Select a role',
                    style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF94A3B8)),
                  ),
                  items: _availableRoles.map((role) {
                    return DropdownMenuItem<String>(
                      value: role,
                      child: Text(
                        role,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedRole = val);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ASSIGN TO PROJECTS Section
            _buildFieldLabel('ASSIGN TO PROJECTS'),
            const SizedBox(height: 10),
            if (_projects.isEmpty) ...[
              // Fallback default sample projects if list is empty
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  'Marina Bay Integrated Tower',
                  'Jurong Chemical Plant Maintenance',
                  'Changi Airport Terminal 5 Fit-Out',
                  'Tuas Mega Port Phase 4',
                  'Sembawang Shipyard Overhaul',
                ].map((pName) {
                  final isSelected = _selectedProjectIds.contains(pName);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedProjectIds.remove(pName);
                        } else {
                          _selectedProjectIds.add(pName);
                        }
                      });
                    },
                    child: _buildProjectPill(pName, isSelected),
                  );
                }).toList(),
              ),
            ] else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _projects.map((proj) {
                  final isSelected = _selectedProjectIds.contains(proj.id);
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        if (isSelected) {
                          _selectedProjectIds.remove(proj.id);
                        } else {
                          _selectedProjectIds.add(proj.id);
                        }
                      });
                    },
                    child: _buildProjectPill(proj.name, isSelected),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 24),

            // Create & assign Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09112A),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                  disabledForegroundColor: const Color(0xFF64748B),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Create & assign',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        color: const Color(0xFF64748B),
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _buildProjectPill(String name, bool isSelected) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFF09112A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Text(
        name,
        style: GoogleFonts.outfit(
          color: isSelected ? Colors.white : const Color(0xFF475569),
          fontSize: 12.5,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
    );
  }
}

