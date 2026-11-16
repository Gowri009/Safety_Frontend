import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';

class NewUserBottomSheet extends StatefulWidget {
  final ValueChanged<UserModel> onUserCreated;
  final String? token;
  final List<String>? availableRoles;
  final ValueChanged<String>? onRoleCreated;
  final String? initialEmployer;

  const NewUserBottomSheet({
    super.key,
    required this.onUserCreated,
    this.token,
    this.availableRoles,
    this.onRoleCreated,
    this.initialEmployer,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<UserModel> onUserCreated,
    String? token,
    List<String>? availableRoles,
    ValueChanged<String>? onRoleCreated,
    String? initialEmployer,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NewUserBottomSheet(
        onUserCreated: onUserCreated,
        token: token,
        availableRoles: availableRoles,
        onRoleCreated: onRoleCreated,
        initialEmployer: initialEmployer,
      ),
    );
  }

  @override
  State<NewUserBottomSheet> createState() => _NewUserBottomSheetState();
}

class _NewUserBottomSheetState extends State<NewUserBottomSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _userCodeController = TextEditingController();

  String _selectedRole = 'Field Technician';
  String _selectedEmployer = 'Internal';
  bool _isSubmitting = false;

  late List<String> _roles;
  List<String> _employers = ['Internal'];

  @override
  void initState() {
    super.initState();
    final live = ApiService.getJobRoleNames();
    _roles = live.isNotEmpty
        ? live
        : List<String>.from(widget.availableRoles ?? []).where((r) {
            final l = r.trim().toLowerCase();
            return !l.contains('superadmin') && !l.contains('super admin') && l != 'user';
          }).toList();
    if (_roles.isNotEmpty) {
      _selectedRole = _roles.first;
    }
    if (widget.initialEmployer != null && widget.initialEmployer!.trim().isNotEmpty) {
      _selectedEmployer = widget.initialEmployer!.trim();
      if (!_employers.contains(_selectedEmployer)) {
        _employers.add(_selectedEmployer);
      }
    }
    _nameController.addListener(() => setState(() {}));
    _emailController.addListener(() => setState(() {}));
    _userCodeController.addListener(() => setState(() {}));
    ApiService.rolesNotifier.addListener(_onRolesChanged);
    _loadDynamicRoles();
    _loadDynamicEmployers();
  }

  void _onRolesChanged() {
    if (mounted) {
      final live = ApiService.getJobRoleNames();
      if (live.isNotEmpty) {
        setState(() {
          _roles = live;
          if (!_roles.contains(_selectedRole)) {
            _selectedRole = _roles.first;
          }
        });
      }
    }
  }

  Future<void> _loadDynamicRoles() async {
    try {
      final remoteRoles = await ApiService.fetchRoles(token: widget.token, forceRefresh: true);
      if (mounted && remoteRoles.isNotEmpty) {
        final live = ApiService.getJobRoleNames();
        if (live.isNotEmpty) {
          setState(() {
            _roles = live;
            if (!_roles.contains(_selectedRole)) {
              _selectedRole = _roles.first;
            }
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _loadDynamicEmployers() async {
    try {
      final subcons = await ApiService.fetchSubcontractors(token: widget.token);
      if (mounted && subcons.isNotEmpty) {
        setState(() {
          _employers = ['Internal', ...subcons.map((s) => s.companyName)];
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    ApiService.rolesNotifier.removeListener(_onRolesChanged);
    _nameController.dispose();
    _emailController.dispose();
    _userCodeController.dispose();
    super.dispose();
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

    setState(() => _isSubmitting = true);

    final res = await ApiService.createUser(
      name: name,
      email: email,
      employeeCode: _userCodeController.text.trim().isNotEmpty ? _userCodeController.text.trim() : null,
      employer: _selectedEmployer,
      role: _selectedRole,
      token: widget.token,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true && res['data'] is UserModel) {
      final createdUser = res['data'] as UserModel;
      widget.onUserCreated(createdUser);
      Navigator.of(context).pop();
      AppToast.success(
        context,
        res['message'] ?? 'User "$name" created successfully!',
      );
    } else {
      AppToast.error(
        context,
        res['message'] ?? 'Failed to create user',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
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
            // Top Row: Title + Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'New user',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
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
            const SizedBox(height: 20),

            // FULL NAME
            _buildFieldLabel('FULL NAME *'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _nameController,
              hintText: 'e.g. Karthik Raja',
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 16),

            // EMAIL
            _buildFieldLabel('EMAIL *'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _emailController,
              hintText: 'e.g. karthik@example.com',
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 16),

            // USER CODE (OPTIONAL)
            _buildFieldLabel('USER CODE (OPTIONAL)'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _userCodeController,
              hintText: 'e.g. EMP-001 or SC-101',
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 16),

            // ROLE (Dropdown)
            _buildFieldLabel('ROLE *'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _roles.contains(_selectedRole) ? _selectedRole : (_roles.isNotEmpty ? _roles.first : null),
                  isExpanded: true,
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF64748B)),
                  dropdownColor: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  hint: Text(
                    'Select a role',
                    style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF94A3B8)),
                  ),
                  items: _roles.map((role) {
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
            const SizedBox(height: 18),

            // EMPLOYER
            _buildFieldLabel('EMPLOYER'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              children: _employers.map((employer) {
                return _buildPill(
                  label: employer,
                  isSelected: _selectedEmployer == employer,
                  onTap: () => setState(() => _selectedEmployer = employer),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Create User Button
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
                        'Create user',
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      textCapitalization: textCapitalization,
      keyboardType: keyboardType,
      style: GoogleFonts.outfit(
        color: const Color(0xFF0F172A),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hintText,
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
    );
  }

  Widget _buildPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF09112A) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  const BoxShadow(
                    color: Color(0x1A09112A),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
