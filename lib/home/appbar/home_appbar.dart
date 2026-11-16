import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeAppBar extends StatelessWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onNotificationPressed;

  const HomeAppBar({
    super.key,
    this.user,
    this.onMenuPressed,
    this.onNotificationPressed,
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

  String get _role {
    if (user != null) {
      final role = user!['roleName'] ?? user!['role'];
      if (role != null && role.toString().trim().isNotEmpty) {
        return role.toString().trim();
      }
    }
    return 'Company Admin';
  }

  String get _avatarInitials {
    final name = _username.trim();
    final parts = name.split(RegExp(r'[\s_]+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (name.isNotEmpty) {
      return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'U';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 18.0, right: 18.0, top: 12.0, bottom: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          // User Profile Row (Avatar + Name & Company Admin in place of email)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Circular Initials Avatar
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  color: Color(0xFFBE185D),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    _avatarInitials,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Username and Company Admin (Role)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name
                    Text(
                      _username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),

                    // Company Admin (Role in place of email with original color)
                    Text(
                      _role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFFB7185), // Company Admin Rose/Pink Accent
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
