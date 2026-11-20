import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileContent extends StatelessWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;

  const ProfileContent({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
  });

  String get _username {
    final name = (user?['username'] ?? user?['name'] ?? user?['email'] ?? 'User').toString().trim();
    return name.isNotEmpty ? name : 'User';
  }

  String get _email {
    final mail = user?['email']?.toString().trim();
    if (mail != null && mail.isNotEmpty) return mail;
    return 'Not provided';
  }

  String get _role {
    final r = (user?['roleName'] ?? user?['SignInRole_Name'] ?? user?['role'] ?? 'Company Admin').toString().trim();
    return r.isNotEmpty ? r : 'Company Admin';
  }

  String get _avatarInitials {
    final parts = _username.split(RegExp(r'[\s_]+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (_username.isNotEmpty) {
      return _username.substring(0, _username.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'U';
  }

  String _formatKey(String key) {
    final k = key.toLowerCase();
    if (k == 'signinrole_name' || k == 'rolename') return 'Role';
    if (k == 'created_at') return 'Account Created';
    if (k == 'updated_at') return 'Last Updated';

    final withSpaces = key.replaceAll('_', ' ').replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (Match m) => '${m[1]} ${m[2]}',
    );
    return withSpaces.split(' ').map((word) {
      if (word.isEmpty) return '';
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  IconData _getIconForKey(String key) {
    final k = key.toLowerCase();
    if (k.contains('user') || k.contains('name')) return Icons.person_outline_rounded;
    if (k.contains('email')) return Icons.mail_outline_rounded;
    if (k.contains('role')) return Icons.shield_outlined;
    if (k.contains('created') || k.contains('date') || k.contains('time')) return Icons.calendar_today_outlined;
    if (k.contains('updated')) return Icons.update_rounded;
    if (k.contains('status')) return Icons.check_circle_outline_rounded;
    if (k.contains('phone')) return Icons.phone_outlined;
    return Icons.info_outline_rounded;
  }

  Color _getColorForKey(String key) {
    final k = key.toLowerCase();
    if (k.contains('user') || k.contains('name')) return const Color(0xFF3B82F6);
    if (k.contains('email')) return const Color(0xFF10B981);
    if (k.contains('role')) return const Color(0xFFFB7185);
    if (k.contains('created') || k.contains('date')) return const Color(0xFF8B5CF6);
    if (k.contains('updated')) return const Color(0xFF06B6D4);
    return const Color(0xFF64748B);
  }

  bool _isExcludedKey(String key) {
    final k = key.toLowerCase();
    // Strictly exclude passwords, tokens, and all ID fields (User ID, SignIn ID, Role ID, etc.)
    return k.contains('password') ||
        k.contains('token') ||
        k.contains('id') ||
        k.contains('signin') ||
        k.contains('sign_in');
  }

  @override
  Widget build(BuildContext context) {
    // Collect non-ID, non-password real details
    final Map<String, dynamic> displayFields = {};

    if (user != null) {
      if (user!['username'] != null || user!['name'] != null) {
        displayFields['Username'] = user!['username'] ?? user!['name'];
      }
      if (user!['email'] != null) {
        displayFields['Email'] = user!['email'];
      }
      if (user!['roleName'] != null || user!['SignInRole_Name'] != null || user!['role'] != null) {
        displayFields['Role'] = user!['roleName'] ?? user!['SignInRole_Name'] ?? user!['role'];
      }
      user!.forEach((k, v) {
        if (v != null && !_isExcludedKey(k)) {
          final formattedKey = _formatKey(k);
          if (!displayFields.containsKey(formattedKey)) {
            displayFields[formattedKey] = v;
          }
        }
      });
    } else {
      displayFields['Username'] = _username;
      displayFields['Email'] = _email;
      displayFields['Role'] = _role;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            // Forces the column to fill 100% of the visible viewport height, eliminating any black space!
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  // 🔵 Top Hero Dark Navy Profile Section
                  Container(
                    width: double.infinity,
                    color: const Color(0xFF09112A),
                    padding: const EdgeInsets.only(left: 20, right: 20, top: 12, bottom: 24),
                    child: Column(
                      children: [
                        if (onBack != null || onMenuPressed != null) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (onBack != null)
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                                  onPressed: onBack,
                                  tooltip: 'Back',
                                )
                              else
                                const SizedBox(width: 40),
                              Text(
                                'My Profile',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (onMenuPressed != null)
                                IconButton(
                                  icon: const Icon(Icons.menu_rounded, color: Colors.white),
                                  onPressed: onMenuPressed,
                                  tooltip: 'Menu',
                                )
                              else
                                const SizedBox(width: 40),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],

                        // Avatar with Elegant Outer Ring
                        Container(
                          padding: const EdgeInsets.all(3.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFBE185D).withValues(alpha: 0.6),
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x3DBE185D),
                                blurRadius: 16,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Container(
                            width: 74,
                            height: 74,
                            decoration: const BoxDecoration(
                              color: Color(0xFFBE185D),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                _avatarInitials,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Name
                        Text(
                          _username,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),

                        // Email
                        Text(
                          _email,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF8B9CB5),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Role Pill Badge (Preserving signature Rose #FB7185 text)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B1425),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFF831843), width: 1.1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: Color(0xFFFB7185),
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _role,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFFFB7185),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ⚪ Bottom White Content Surface (Fills 100% of remaining height to the navbar!)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Flat Seamless List of Details (No heading, no cards)
                          ...displayFields.entries.toList().asMap().entries.map((entry) {
                            final index = entry.key;
                            final item = entry.value;
                            final isLast = index == displayFields.length - 1;
                            final color = _getColorForKey(item.key);
                            final icon = _getIconForKey(item.key);
                            final label = item.key;
                            final value = item.value.toString();

                            return Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 14.0),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      // Clean Icon Indicator
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(icon, color: color, size: 20),
                                      ),
                                      const SizedBox(width: 14),

                                      // Label & Value
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              label,
                                              style: GoogleFonts.outfit(
                                                color: const Color(0xFF64748B),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              value,
                                              style: GoogleFonts.outfit(
                                                color: const Color(0xFF0F172A),
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!isLast)
                                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                              ],
                            );
                          }),

                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
