import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class TechnicianDashboardView extends StatelessWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onProfilePressed;
  final VoidCallback? onMenuPressed;
  final ValueChanged<int>? onNavigateTab;

  const TechnicianDashboardView({
    super.key,
    this.user,
    this.onProfilePressed,
    this.onMenuPressed,
    this.onNavigateTab,
  });

  @override
  Widget build(BuildContext context) {
    final username = user?['username'] ?? user?['name'] ?? 'Field Technician';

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
                        'Field Technician Dashboard',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Welcome back, $username',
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
                      color: Color(0xFFF59E0B),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.person, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Body Content
        Expanded(
          child: Container(
            color: const Color(0xFFF4F6F9),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildQuickActionCard(
                  title: 'My Assigned Projects',
                  subtitle: 'Projects and locations assigned to you for work',
                  icon: Icons.domain_rounded,
                  iconColor: const Color(0xFFF59E0B),
                  onTap: () => onNavigateTab?.call(1),
                ),
                const SizedBox(height: 12),
                _buildQuickActionCard(
                  title: 'Toolbox Talk & Safety',
                  subtitle: 'Daily morning safety briefing acknowledgment',
                  icon: Icons.assignment_turned_in_outlined,
                  iconColor: const Color(0xFF10B981),
                  onTap: () {},
                ),
                const SizedBox(height: 12),
                _buildQuickActionCard(
                  title: 'Report Incident / Near Miss',
                  subtitle: 'Immediately log safety hazards on site',
                  icon: Icons.warning_amber_rounded,
                  iconColor: const Color(0xFFE11D48),
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}
