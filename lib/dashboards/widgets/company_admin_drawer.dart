import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CompanyAdminDrawer extends StatelessWidget {
  final Map<String, dynamic>? user;
  final String activeItem;
  final ValueChanged<String>? onItemSelected;
  final VoidCallback? onLogout;

  const CompanyAdminDrawer({
    super.key,
    this.user,
    this.activeItem = 'Dashboard',
    this.onItemSelected,
    this.onLogout,
  });

  String get _username {
    if (user != null) {
      final name = user!['username'] ?? user!['name'];
      if (name != null && name.toString().trim().isNotEmpty) {
        return name.toString().trim();
      }
      final email = user!['email'];
      if (email != null && email.toString().contains('@')) {
        return email.toString().split('@')[0];
      }
    }
    return 'User';
  }

  bool get _isSuperAdmin {
    if (user == null) return false;
    final signinRole = (user!['signinRole'] ?? user!['signin_role_name'] ?? '').toString().trim().toLowerCase();
    final role = (user!['role'] ?? user!['roleName'] ?? '').toString().trim().toLowerCase();
    return signinRole.contains('superadmin') ||
        signinRole == 'admin' ||
        role.contains('superadmin') ||
        role.contains('company admin');
  }

  String get _roleSubtitle {
    if (_isSuperAdmin) return 'full access';
    final role = user?['roleName'] ?? user?['role'] ?? user?['signinRole'];
    if (role != null && role.toString().trim().isNotEmpty) {
      return role.toString().trim();
    }
    return 'Worker';
  }

  /// Dynamically computes the accessible menu items based on role / backend permissions
  List<String> get _menuItems {
    if (user != null && user!['menus'] is List && (user!['menus'] as List).isNotEmpty) {
      return (user!['menus'] as List).map((e) => e.toString()).toList();
    }
    if (_isSuperAdmin) {
      return const [
        'Dashboard',
        'Project',
        'Site / Location',
        'Sub Contractor',
        'Users (Own Company & Sub Contractor)',
        'Roles & Permissions',
        'Letter of Appointment (LOA)',
        'Document Types',
        'Work Shift',
        'Permits',
        'Permit Types',
        'Toolbox Meeting',
        'My Profile',
      ];
    }
    // Normal User / Worker Role: Only My Profile and Toolbox Meeting (Sign out is rendered below)
    return const [
      'My Profile',
      'Toolbox Meeting',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Drawer(
      width: screenWidth * 0.82,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // Navy Top Header
          Container(
            color: const Color(0xFF09112A),
            width: double.infinity,
            padding: const EdgeInsets.only(left: 20, right: 16, top: 16, bottom: 18),
            child: SafeArea(
              bottom: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Menu',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$_username · $_roleSubtitle',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF94A3B8),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),

                  // Circular Close Button (X)
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1E293B),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Scrollable Menu Items Area
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              physics: const ClampingScrollPhysics(),
              children: [
                _buildSectionHeader(context, 'MAIN MENU'),
                const SizedBox(height: 6),
<<<<<<< HEAD
                ..._menuItems.map((item) => _buildMenuItem(context, item)),
=======
                _buildMenuItem(context, 'Dashboard'),
                _buildMenuItem(context, 'Project'),
                _buildMenuItem(context, 'Site / Location'),
                _buildMenuItem(context, 'Sub Contractor'),
                _buildMenuItem(context, 'Users (Own Company & Sub Contractor)'),
                _buildMenuItem(context, 'Roles & Permissions'),
                _buildMenuItem(context, 'User Certificates'),
                _buildMenuItem(context, 'Letter of Appointment (LOA)'),
                _buildMenuItem(context, 'Document Types'),
                _buildMenuItem(context, 'Work Shift'),
                _buildMenuItem(context, 'Permits'),
                _buildMenuItem(context, 'Permit Types'),
                _buildMenuItem(context, 'Toolbox Meeting'),
                _buildMenuItem(context, 'Report Near Miss'),
                _buildMenuItem(context, 'My Profile'),
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
                _buildSignOutItem(context),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final isMainMenu = title.toUpperCase() == 'MAIN MENU';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: (isMainMenu && _isSuperAdmin)
            ? () {
                Navigator.of(context).pop();
                onItemSelected?.call('Dashboard');
              }
            : null,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.only(left: 8, top: 8, bottom: 6, right: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: isMainMenu ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              if (isMainMenu) ...[
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Color(0xFF94A3B8)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, String title) {
<<<<<<< HEAD
    final bool isActive = activeItem.toLowerCase() == title.toLowerCase() ||
        (title.toLowerCase().contains('toolbox') && activeItem.toLowerCase().contains('toolbox'));
=======
    final String active = activeItem.trim().toLowerCase();
    final String target = title.trim().toLowerCase();
    final bool isActive = active == target ||
        (target == 'toolbox meeting' && (active == 'toolbox meetings' || active == 'toolbox meeting'));
>>>>>>> 21c9cfa62df96e98242c6f62eb09a4e396b9c6d5

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).pop();
            onItemSelected?.call(title);
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isActive ? const Color(0xFFFFF1F2) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              title,
              style: GoogleFonts.outfit(
                color: isActive ? const Color(0xFFE11D48) : const Color(0xFF0F172A),
                fontSize: 13.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignOutItem(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).pop();
            onLogout?.call();
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              'Sign out',
              style: GoogleFonts.outfit(
                color: const Color(0xFFEF4444),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
