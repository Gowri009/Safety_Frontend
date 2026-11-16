import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';

class SafetyWalkaroundAuditView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const SafetyWalkaroundAuditView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<SafetyWalkaroundAuditView> createState() => _SafetyWalkaroundAuditViewState();
}

enum AuditSeverity { high, medium, low }

class _AuditFinding {
  final String id;
  final String area;
  final String description;
  final AuditSeverity severity;
  final String? photoName;
  final String timestamp;

  _AuditFinding({
    required this.id,
    required this.area,
    required this.description,
    required this.severity,
    this.photoName,
    required this.timestamp,
  });
}

class _SafetyWalkaroundAuditViewState extends State<SafetyWalkaroundAuditView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedAreaIndex = 0;
  final List<String> _inspectionAreas = const [
    'Building 4B – Level 3',
    'Tank Farm C',
    'Main Compound',
    'Electrical Room',
    'Welfare Block',
    'Car Park / Access Road',
  ];

  // New Finding Form
  final TextEditingController _findingController = TextEditingController();
  AuditSeverity _selectedSeverity = AuditSeverity.high;
  String? _attachedPhotoName;

  // Logged Findings List (starts with 0 findings matching screenshot)
  final List<_AuditFinding> _loggedFindings = [];

  @override
  void dispose() {
    _findingController.dispose();
    super.dispose();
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
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDrawerSelection(String item) {
    final lower = item.toLowerCase().trim();
    if (lower.contains('audit') || lower.contains('walkaround')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  void _addFinding() {
    final text = _findingController.text.trim();
    if (text.isEmpty) return;

    final area = _inspectionAreas[_selectedAreaIndex];
    final id = 'FD-${_loggedFindings.length + 1}';

    setState(() {
      _loggedFindings.insert(
        0,
        _AuditFinding(
          id: id,
          area: area,
          description: text,
          severity: _selectedSeverity,
          photoName: _attachedPhotoName,
          timestamp: 'Just now',
        ),
      );
      _findingController.clear();
      _attachedPhotoName = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF10B981),
        content: Text('Finding $id added to audit log ✓', style: GoogleFonts.outfit()),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _submitAuditReport() {
    // If user has typed something in the finding box but hasn't clicked "+ Add Finding",
    // automatically add it as a finding so their input is included in the report.
    if (_findingController.text.trim().isNotEmpty) {
      final text = _findingController.text.trim();
      final area = _inspectionAreas[_selectedAreaIndex];
      final id = 'FD-${_loggedFindings.length + 1}';

      setState(() {
        _loggedFindings.insert(
          0,
          _AuditFinding(
            id: id,
            area: area,
            description: text,
            severity: _selectedSeverity,
            photoName: _attachedPhotoName,
            timestamp: 'Just now',
          ),
        );
        _findingController.clear();
        _attachedPhotoName = null;
      });
    }

    if (_loggedFindings.isEmpty) return;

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
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),

              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xFFD1FAE5),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 34),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Safety Audit Completed',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),

              Text(
                'Audit Ref: AUD-2026-${(DateTime.now().millisecondsSinceEpoch % 900) + 100}',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF2563EB),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Total Findings', '${_loggedFindings.length} logged'),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Audited Area', _inspectionAreas[_selectedAreaIndex]),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Auditor', widget.user?['FullName'] ?? 'Company Admin'),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Sync Status', 'MOM Ledger Synchronized ✓'),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Audit PDF exported to Downloads ✓', style: GoogleFonts.outfit())),
                        );
                      },
                      child: Text(
                        'Download PDF',
                        style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontWeight: FontWeight.w700),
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
                        if (widget.onBack != null) {
                          widget.onBack!();
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      child: Text('Done', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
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

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.outfit(
            color: const Color(0xFF0F172A),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final findingsCount = _loggedFindings.length;
    final canAddFinding = _findingController.text.trim().isNotEmpty;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Audit',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(findingsCount),

          // Main Scrollable Area
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                // INSPECTION AREA Section
                Text(
                  'INSPECTION AREA',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),

                // Area Chips Wrap
                _buildInspectionAreaChips(),
                const SizedBox(height: 18),

                // Log a Finding Card (Screenshot Match)
                _buildLogAFindingCard(canAddFinding),
                const SizedBox(height: 18),

                // Logged Findings List (if any)
                if (_loggedFindings.isNotEmpty) ...[
                  Text(
                    'LOGGED FINDINGS ($findingsCount)',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._loggedFindings.map((finding) => _buildFindingItemCard(finding)),
                  const SizedBox(height: 14),
                ],

                // Submit Audit Button
                _buildBottomSubmitButton(findingsCount, canAddFinding),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP NAVY HEADER
  // ---------------------------------------------------------------------------
  Widget _buildTopNavyHeader(int count) {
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

              // Row 2: (<) Back Button + Title: "Safety Walkaround Audit" + Subtitle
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
                          'Safety Walkaround Audit',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$count findings logged so far',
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
  // INSPECTION AREA CHIPS
  // ---------------------------------------------------------------------------
  Widget _buildInspectionAreaChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _inspectionAreas.asMap().entries.map((entry) {
        final idx = entry.key;
        final name = entry.value;
        final isSelected = _selectedAreaIndex == idx;

        return InkWell(
          onTap: () => setState(() => _selectedAreaIndex = idx),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF0F172A) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Text(
              name,
              style: GoogleFonts.outfit(
                color: isSelected ? Colors.white : const Color(0xFF334155),
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // LOG A FINDING CARD (MATCHES SCREENSHOT)
  // ---------------------------------------------------------------------------
  Widget _buildLogAFindingCard(bool canAdd) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Log a Finding',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),

          // Grey Input Box for Description
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _findingController,
              onChanged: (_) => setState(() {}),
              maxLines: 3,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'Describe the hazard or non-compliance observed...',
                hintStyle: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // SEVERITY Label
          Text(
            'SEVERITY',
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),

          // High | Medium | Low Selector Row
          Row(
            children: [
              _buildSeverityChip(AuditSeverity.high, 'High'),
              const SizedBox(width: 8),
              _buildSeverityChip(AuditSeverity.medium, 'Medium'),
              const SizedBox(width: 8),
              _buildSeverityChip(AuditSeverity.low, 'Low'),
            ],
          ),
          const SizedBox(height: 14),

          // Action Buttons Row: Add Photo | + Add Finding
          Row(
            children: [
              // Add Photo Button
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () {
                    setState(() {
                      _attachedPhotoName = 'finding_${DateTime.now().millisecondsSinceEpoch % 1000}.jpg';
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF10B981),
                        content: Text('Finding photo attached ✓', style: GoogleFonts.outfit()),
                        duration: const Duration(seconds: 1),
                      ),
                    );
                  },
                  icon: Icon(
                    _attachedPhotoName != null ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
                    color: _attachedPhotoName != null ? const Color(0xFF10B981) : const Color(0xFF64748B),
                    size: 16,
                  ),
                  label: Text(
                    _attachedPhotoName != null ? 'Photo Added' : 'Add Photo',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF334155),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // + Add Finding Button
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canAdd ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
                    foregroundColor: canAdd ? Colors.white : const Color(0xFF64748B),
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: canAdd ? _addFinding : null,
                  child: Text(
                    '+ Add Finding',
                    style: GoogleFonts.outfit(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeverityChip(AuditSeverity severity, String label) {
    final isSelected = _selectedSeverity == severity;

    Color bg;
    Color border;
    Color textColor;

    if (severity == AuditSeverity.high) {
      bg = isSelected ? const Color(0xFFFFE4E6) : Colors.white;
      border = isSelected ? const Color(0xFFFDA4AF) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFFE11D48) : const Color(0xFF475569);
    } else if (severity == AuditSeverity.medium) {
      bg = isSelected ? const Color(0xFFFEF3C7) : Colors.white;
      border = isSelected ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFFB45309) : const Color(0xFF475569);
    } else {
      bg = isSelected ? const Color(0xFFD1FAE5) : Colors.white;
      border = isSelected ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFF047857) : const Color(0xFF475569);
    }

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedSeverity = severity),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: isSelected ? 1.5 : 1),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: textColor,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FINDING ITEM CARD
  // ---------------------------------------------------------------------------
  Widget _buildFindingItemCard(_AuditFinding item) {
    Color severityBg;
    Color severityColor;

    switch (item.severity) {
      case AuditSeverity.high:
        severityBg = const Color(0xFFFFE4E6);
        severityColor = const Color(0xFFE11D48);
        break;
      case AuditSeverity.medium:
        severityBg = const Color(0xFFFEF3C7);
        severityColor = const Color(0xFFD97706);
        break;
      case AuditSeverity.low:
        severityBg = const Color(0xFFD1FAE5);
        severityColor = const Color(0xFF059669);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: severityBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.severity.name.toUpperCase(),
                      style: GoogleFonts.outfit(
                        color: severityColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '·  ${item.area}',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              InkWell(
                onTap: () {
                  setState(() {
                    _loggedFindings.remove(item);
                  });
                },
                child: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.description,
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          if (item.photoName != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.image_outlined, size: 14, color: Color(0xFF10B981)),
                const SizedBox(width: 4),
                Text(
                  item.photoName!,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF059669),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BOTTOM SUBMIT BUTTON (MATCHES SCREENSHOT)
  // ---------------------------------------------------------------------------
  Widget _buildBottomSubmitButton(int count, bool hasTypedFinding) {
    final isEnabled = count > 0 || hasTypedFinding;
    final displayCount = count > 0 ? count : (hasTypedFinding ? 1 : 0);

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
          foregroundColor: isEnabled ? Colors.white : const Color(0xFF64748B),
          elevation: isEnabled ? 2 : 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: isEnabled ? _submitAuditReport : null,
        child: Text(
          isEnabled
              ? 'Submit Audit Report ($displayCount ${displayCount == 1 ? 'Finding' : 'Findings'})'
              : 'Add at least one finding to submit',
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
