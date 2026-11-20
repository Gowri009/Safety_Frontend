import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WorkerDashboardView extends StatelessWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onProfilePressed;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onOpenToolbox;

  const WorkerDashboardView({
    super.key,
    this.user,
    this.onProfilePressed,
    this.onMenuPressed,
    this.onOpenToolbox,
  });

  String get _username {
    final name = user?['username'] ?? user?['name'];
    if (name != null && name.toString().trim().isNotEmpty) {
      return name.toString().trim();
    }
    final email = user?['email'];
    if (email != null && email.toString().contains('@')) {
      return email.toString().split('@')[0];
    }
    return 'Worker';
  }

  String get _roleName {
    final role = user?['roleName'] ?? user?['role'] ?? user?['signinRole'];
    if (role != null && role.toString().trim().isNotEmpty) {
      return role.toString().trim();
    }
    return 'Field Worker';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Navy Header
        Container(
          color: const Color(0xFF09112A),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                IconButton(
                  onPressed: onMenuPressed,
                  icon: const Icon(Icons.menu_rounded, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_roleName Dashboard',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Welcome back, $_username',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF94A3B8),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onProfilePressed,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE11D48),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _username.isNotEmpty ? _username[0].toUpperCase() : 'U',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Body Content (Empty - Worker accesses features from drawer menu)
        Expanded(
          child: Container(
            color: const Color(0xFFF4F6F9),
            width: double.infinity,
          ),
        ),
      ],
    );
  }
}
