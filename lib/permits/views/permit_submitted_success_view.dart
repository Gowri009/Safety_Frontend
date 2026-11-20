import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../home/home_screen.dart';

class PermitSubmittedSuccessView extends StatelessWidget {
  final Map<String, dynamic>? user;
  final String permitNumber;
  final String? supervisorName;
  final VoidCallback? onViewPermits;

  const PermitSubmittedSuccessView({
    super.key,
    this.user,
    required this.permitNumber,
    this.supervisorName,
    this.onViewPermits,
  });

  String get _userRole {
    final role = user?['role']?.toString().toUpperCase() ?? 'COMPANY_ADMIN';
    if (role.contains('ADMIN')) return 'Company Admin';
    if (role.contains('SUPERVISOR')) return 'Supervisor';
    if (role.contains('OFFICER') || role.contains('WSO')) return 'Safety Officer';
    if (role.contains('MANAGER')) return 'Project Manager';
    return 'Company Admin';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _navigateToTab(context, 4);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        body: Column(
          children: [
            // Top Dark Header
            _buildTopHeader(context),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Column(
                  children: [
                    // Success Banner Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Big Green Circle Checkmark
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFE8FDF2),
                              border: Border.all(color: const Color(0xFF10B981), width: 3),
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.check_rounded,
                                size: 44,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Heading
                          Text(
                            'Permit Submitted',
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Subtitle with Permit Number
                          RichText(
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                color: const Color(0xFF64748B),
                                height: 1.45,
                              ),
                              children: [
                                TextSpan(
                                  text: permitNumber,
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                TextSpan(
                                  text: ' is now with the assigned ${supervisorName != null && supervisorName!.isNotEmpty ? 'Safety Supervisor ($supervisorName)' : 'Safety Supervisor'}. You can track it from the Permits screen.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // What Happens Next Stepper Card
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'WHAT HAPPENS NEXT',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF64748B),
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Step 1 - In Progress
                                _buildTimelineStep(
                                  stepNumber: '1',
                                  title: 'Supervisor check',
                                  statusText: 'In progress',
                                  isActive: true,
                                ),
                                const SizedBox(height: 12),

                                // Step 2
                                _buildTimelineStep(
                                  stepNumber: '2',
                                  title: 'WSO review',
                                  isActive: false,
                                ),
                                const SizedBox(height: 12),

                                // Step 3
                                _buildTimelineStep(
                                  stepNumber: '3',
                                  title: 'PM final approval',
                                  isActive: false,
                                ),
                                const SizedBox(height: 12),

                                // Step 4
                                _buildTimelineStep(
                                  stepNumber: '4',
                                  title: 'PM issues permit',
                                  isActive: false,
                                ),
                                const SizedBox(height: 12),

                                // Step 5
                                _buildTimelineStep(
                                  stepNumber: '5',
                                  title: 'Start work & close-out',
                                  isActive: false,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // View My Permits Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0B132B),
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _navigateToTab(context, 4),
                        child: Text(
                          'View My Permits',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Navigation
            _buildBottomNav(context),
          ],
        ),
      ),
    );
  }

  void _navigateToTab(BuildContext context, int tabIndex) {
    if (tabIndex == 4 && onViewPermits != null) {
      try {
        onViewPermits!();
        return;
      } catch (_) {
        // Fall back cleanly to direct navigation if external callback fails
      }
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          user: user,
          initialIndex: tabIndex,
        ),
      ),
      (route) => false,
    );
  }

  void _handleClose(BuildContext context) {
    _navigateToTab(context, 4);
  }

  Widget _buildTopHeader(BuildContext context) {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Back Button, iSafety, Role Badge
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _handleClose(context),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'iSafety',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B1A45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBE185D).withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      _userRole,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFF472B6),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title and PTW Number
              Text(
                'Permit Submitted',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                permitNumber,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineStep({
    required String stepNumber,
    required String title,
    String? statusText,
    required bool isActive,
  }) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: GoogleFonts.outfit(
                color: isActive ? Colors.white : const Color(0xFF64748B),
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
              color: isActive ? const Color(0xFF0F172A) : const Color(0xFF475569),
            ),
          ),
        ),
        if (statusText != null)
          Text(
            statusText,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFD97706),
            ),
          ),
      ],
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0), width: 1)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(icon: Icons.home_outlined, label: 'Home', isActive: false, onTap: () => _navigateToTab(context, 0)),
            _buildNavItem(icon: Icons.domain_outlined, label: 'Projects', isActive: false, onTap: () => _navigateToTab(context, 1)),
            _buildNavItem(icon: Icons.person_outline, label: 'Users', isActive: false, onTap: () => _navigateToTab(context, 2)),
            _buildNavItem(icon: Icons.groups_outlined, label: 'Subcons', isActive: false, onTap: () => _navigateToTab(context, 5)),
            _buildNavItem(icon: Icons.grid_view_rounded, label: 'More', isActive: false, onTap: () => _navigateToTab(context, 6)),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required bool isActive,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 22,
              color: isActive ? const Color(0xFFDB2777) : const Color(0xFF64748B),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? const Color(0xFFDB2777) : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
