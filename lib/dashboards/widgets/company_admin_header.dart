import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/dashboard_stats_model.dart';
import 'stat_metric_card.dart';

class CompanyAdminHeader extends StatelessWidget {
  final Map<String, dynamic>? user;
  final DashboardStatsModel stats;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onProfilePressed;
  final VoidCallback? onProjectsPressed;
  final VoidCallback? onSitesPressed;
  final VoidCallback? onUsersPressed;
  final VoidCallback? onSubconsPressed;

  const CompanyAdminHeader({
    super.key,
    required this.user,
    required this.stats,
    this.onMenuPressed,
    this.onProfilePressed,
    this.onProjectsPressed,
    this.onSitesPressed,
    this.onUsersPressed,
    this.onSubconsPressed,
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
      final role = user!['roleName'] ?? user!['role'] ?? user!['SignInRole_Name'];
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
    return Container(
      color: const Color(0xFF09112A), // Dark navy theme
      padding: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: [Hamburger Icon] iSafety logo + Notification bell on right
          Row(
            children: [
              // Hamburger menu button
              InkWell(
                onTap: onMenuPressed,
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B).withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: const Color(0xFF334155).withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.menu_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              Text(
                'iSafety',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),

              const Spacer(),

              // Notification icon button
              InkWell(
                onTap: () {},
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B).withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: const Color(0xFF334155).withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.notifications_none_rounded,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Divider line below iSafety
          Container(
            height: 1.2,
            width: double.infinity,
            color: const Color(0xFF334155),
          ),

          const SizedBox(height: 14),

          // Row 2: User Profile Row
          InkWell(
            onTap: onProfilePressed,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xFFBE185D),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      _avatarInitials,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                      Text(
                        _role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFFB7185),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Row 3: Four Metric Cards (Projects, Sites, Users, Subcons)
          Row(
            children: [
              StatMetricCard(
                count: stats.projectsCount,
                label: 'Projects',
                countColor: const Color(0xFF10B981),
                onTap: onProjectsPressed,
              ),
              const SizedBox(width: 8),
              StatMetricCard(
                count: stats.sitesCount,
                label: 'Sites',
                countColor: const Color(0xFF3B82F6),
                onTap: onSitesPressed,
              ),
              const SizedBox(width: 8),
              StatMetricCard(
                count: stats.usersCount,
                label: 'Users',
                countColor: const Color(0xFFF97316),
                onTap: onUsersPressed,
              ),
              const SizedBox(width: 8),
              StatMetricCard(
                count: stats.subconsCount,
                label: 'Subcons',
                countColor: const Color(0xFF94A3B8),
                onTap: onSubconsPressed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
