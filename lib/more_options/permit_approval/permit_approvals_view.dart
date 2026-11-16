import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';

enum ApprovalTab { permits, loa }

class _ApprovalCardItem {
  final String id;
  final String title;
  final String location;
  final String risk;
  final Color riskColor;
  final Color riskBg;
  String status;
  Color statusColor;
  Color statusBg;

  _ApprovalCardItem({
    required this.id,
    required this.title,
    required this.location,
    required this.risk,
    required this.riskColor,
    required this.riskBg,
    required this.status,
    required this.statusColor,
    required this.statusBg,
  });
}

class PermitApprovalsView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const PermitApprovalsView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<PermitApprovalsView> createState() => _PermitApprovalsViewState();
}

class _PermitApprovalsViewState extends State<PermitApprovalsView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  ApprovalTab _selectedTab = ApprovalTab.permits;

  // Empty by default (no dummy data)
  final List<_ApprovalCardItem> _permitCards = [];
  final List<_ApprovalCardItem> _loaCards = [];

  int get _pendingCount {
    final pendingPermits = _permitCards.where((c) => c.status != 'Approved').length;
    final pendingLoa = _loaCards.where((c) => c.status != 'Approved').length;
    return pendingPermits + pendingLoa;
  }

  String get _roleName {
    final role = widget.user?['roleName'] ??
        widget.user?['role'] ??
        widget.user?['SignInRole_Name'] ??
        'Company Admin';
    return role.toString().trim();
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Sign Out',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Text(
          'Are you sure you want to sign out?',
          style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: Text(
              'Sign Out',
              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDrawerSelection(String item) {
    final lower = item.toLowerCase();
    if (lower.contains('approvals') || lower.contains('permit approvals')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  void _openApprovalModal(_ApprovalCardItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    item.id,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: item.riskBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.risk,
                          style: GoogleFonts.outfit(
                            color: item.riskColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: item.statusBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.status,
                          style: GoogleFonts.outfit(
                            color: item.statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.location,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 16),

              // Checklist & Verifications
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildModalRow('Risk Assessment & SWP', 'Verified & Signed ✓'),
                    const Divider(height: 14, color: Color(0xFFE2E8F0)),
                    _buildModalRow('Safety Briefing Log', 'Conducted (15 workers)'),
                    const Divider(height: 14, color: Color(0xFFE2E8F0)),
                    _buildModalRow('Equipment Inspection', 'Tag: PASS (Valid 30d)'),
                    const Divider(height: 14, color: Color(0xFFE2E8F0)),
                    _buildModalRow('PM Sign-Off Authority', widget.user?['FullName'] ?? 'Project Manager'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (item.status != 'Approved') ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFE11D48)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          setState(() {
                            item.status = 'Rejected';
                            item.statusBg = const Color(0xFFFFE4E6);
                            item.statusColor = const Color(0xFFE11D48);
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFE11D48),
                              content: Text('${item.id} rejected.', style: GoogleFonts.outfit()),
                            ),
                          );
                        },
                        child: Text(
                          'Reject',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFE11D48),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          setState(() {
                            item.status = 'Approved';
                            item.statusBg = const Color(0xFFEFF6FF);
                            item.statusColor = const Color(0xFF2563EB);
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFF10B981),
                              content: Text('${item.id} Approved ✓', style: GoogleFonts.outfit()),
                            ),
                          );
                        },
                        child: Text(
                          'Approve Permit',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: Text('Approved & Active', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModalRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: const Color(0xFF0F172A),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Permit Approvals (PM)',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(),

          // Main Scrollable Area
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                // Toggle Switcher: Permits (3) | LOA (2)
                _buildToggleSwitcher(),
                const SizedBox(height: 16),

                // Cards List
                if (_selectedTab == ApprovalTab.permits)
                  if (_permitCards.isEmpty)
                    _buildEmptyState('No permits pending your action.')
                  else
                    ..._permitCards.map((item) => _buildCard(item))
                else
                  if (_loaCards.isEmpty)
                    _buildEmptyState('No LOA pending your action.')
                  else
                    ..._loaCards.map((item) => _buildCard(item)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String msg) {
    return Container(
      height: 300,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(Icons.check_circle_outline_rounded, color: Color(0xFF94A3B8), size: 28),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            msg,
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP NAVY HEADER (MATCHES SCREENSHOT 2)
  // ---------------------------------------------------------------------------
  Widget _buildTopNavyHeader() {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: [≡] iSafety logo + [Company Admin] pill badge
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        _scaffoldKey.currentState?.openDrawer();
                      },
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
                  const SizedBox(width: 10),

                  // Pill Badge: Company Admin
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _roleName,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFFB7185),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 2: (<) Back Button + Title: "Approvals" + Subtitle
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onBack != null) {
                          widget.onBack!();
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.7),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF334155).withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Approvals',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_pendingCount pending your action',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOGGLE SWITCHER: Permits (3) | LOA (2) (MATCHES SCREENSHOT 2)
  // ---------------------------------------------------------------------------
  Widget _buildToggleSwitcher() {
    final pendingPermits = _permitCards.where((c) => c.status != 'Approved').length;
    final pendingLoa = _loaCards.where((c) => c.status != 'Approved').length;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Permits Tab
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTab = ApprovalTab.permits;
                });
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _selectedTab == ApprovalTab.permits
                      ? const Color(0xFF0F172A)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Permits ($pendingPermits)',
                    style: GoogleFonts.outfit(
                      color: _selectedTab == ApprovalTab.permits
                          ? Colors.white
                          : const Color(0xFF64748B),
                      fontSize: 13,
                      fontWeight: _selectedTab == ApprovalTab.permits
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // LOA Tab
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedTab = ApprovalTab.loa;
                });
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _selectedTab == ApprovalTab.loa
                      ? const Color(0xFF0F172A)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'LOA ($pendingLoa)',
                    style: GoogleFonts.outfit(
                      color: _selectedTab == ApprovalTab.loa
                          ? Colors.white
                          : const Color(0xFF64748B),
                      fontSize: 13,
                      fontWeight: _selectedTab == ApprovalTab.loa
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CARD BUILDER (MATCHES SCREENSHOT 2)
  // ---------------------------------------------------------------------------
  Widget _buildCard(_ApprovalCardItem item) {
    return InkWell(
      onTap: () => _openApprovalModal(item),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: PTW ID + Risk Pill + Status Pill
            Row(
              children: [
                Text(
                  item.id,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF94A3B8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),

                // Risk Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: item.riskBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.risk,
                    style: GoogleFonts.outfit(
                      color: item.riskColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Status Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: item.statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.status,
                    style: GoogleFonts.outfit(
                      color: item.statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Row 2: Title
            Text(
              item.title,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),

            // Row 3: Subtitle / Location
            Text(
              item.location,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
