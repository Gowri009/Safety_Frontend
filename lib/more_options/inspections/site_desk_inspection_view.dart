import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../toolbox/toolbox_meeting_view.dart';
import '../../permits/views/ai_permit_generator_view.dart';

class SiteDeskInspectionView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;
  final int initialTabIndex; // 0=Inspect, 1=Actions, 2=Permits

  const SiteDeskInspectionView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
    this.initialTabIndex = 1, // Defaulting to Actions or Inspect
  });

  @override
  State<SiteDeskInspectionView> createState() => _SiteDeskInspectionViewState();
}

enum ActionSeverity { high, medium, low }
enum ActionStatus { open, inProgress, closed }

class _ActionItem {
  final String id;
  final String title;
  final String subtitle;
  final ActionSeverity severity;
  ActionStatus status;
  final String zone;
  final String owner;
  final String dueText;

  _ActionItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.severity,
    required this.status,
    required this.zone,
    required this.owner,
    required this.dueText,
  });
}

class _ChecklistItem {
  final String title;
  bool? isPassed; // null = unanswered, true = Pass, false = Fail

  _ChecklistItem({required this.title});
}

class _SiteDeskInspectionViewState extends State<SiteDeskInspectionView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _selectedTab; // 0=Inspect, 1=Actions, 2=Permits
  int _selectedZoneIndex = 0;

  final List<String> _zones = const [
    'Zone A, Podium',
    'Zone B, Level 3',
    'Zone C, Pump Room',
  ];

  // Checklist items per zone
  late Map<int, List<_ChecklistItem>> _zoneChecklists;

  // Actions list
  late List<_ActionItem> _actions;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex;

    _zoneChecklists = {
      0: [
        _ChecklistItem(title: 'Housekeeping and walkways clear'),
        _ChecklistItem(title: 'Edge protection and guardrails in place'),
        _ChecklistItem(title: 'PPE worn by all workers'),
        _ChecklistItem(title: 'Permits displayed and in date'),
        _ChecklistItem(title: 'Scaffolds tagged and safe'),
        _ChecklistItem(title: 'Electrical leads and DBs safe'),
        _ChecklistItem(title: 'Fire extinguishers and exits clear'),
        _ChecklistItem(title: 'Barricades and signage up'),
      ],
      1: [
        _ChecklistItem(title: 'Housekeeping and walkways clear'),
        _ChecklistItem(title: 'Edge protection and guardrails in place'),
        _ChecklistItem(title: 'PPE worn by all workers'),
        _ChecklistItem(title: 'Permits displayed and in date'),
        _ChecklistItem(title: 'Scaffolds tagged and safe'),
        _ChecklistItem(title: 'Electrical leads and DBs safe'),
        _ChecklistItem(title: 'Fire extinguishers and exits clear'),
        _ChecklistItem(title: 'Barricades and signage up'),
      ],
      2: [
        _ChecklistItem(title: 'Housekeeping and walkways clear'),
        _ChecklistItem(title: 'Edge protection and guardrails in place'),
        _ChecklistItem(title: 'PPE worn by all workers'),
        _ChecklistItem(title: 'Permits displayed and in date'),
        _ChecklistItem(title: 'Scaffolds tagged and safe'),
        _ChecklistItem(title: 'Electrical leads and DBs safe'),
        _ChecklistItem(title: 'Fire extinguishers and exits clear'),
        _ChecklistItem(title: 'Barricades and signage up'),
      ],
    };

    _actions = [
      _ActionItem(
        id: 'CA-814',
        title: 'Missing harness anchor point',
        subtitle: 'Zone B, Level 3 · AI scan · Owner Alex Tan · Due Today 17:00',
        severity: ActionSeverity.high,
        status: ActionStatus.open,
        zone: 'Zone B, Level 3',
        owner: 'Alex Tan',
        dueText: 'Today 17:00',
      ),
      _ActionItem(
        id: 'CA-813',
        title: 'Blocked emergency exit',
        subtitle: 'Zone C, Pump Room · Daily inspection · Owner Raj Kumar · Due Today 12:00',
        severity: ActionSeverity.high,
        status: ActionStatus.inProgress,
        zone: 'Zone C, Pump Room',
        owner: 'Raj Kumar',
        dueText: 'Today 12:00',
      ),
      _ActionItem(
        id: 'CA-811',
        title: 'Housekeeping: loose rebar offcuts',
        subtitle: 'Zone A, Podium · Daily inspection · Owner Hock Seng M&E · Due Tomorrow',
        severity: ActionSeverity.low,
        status: ActionStatus.open,
        zone: 'Zone A, Podium',
        owner: 'Hock Seng M&E',
        dueText: 'Tomorrow',
      ),
    ];
  }

  int get _openActionsCount =>
      _actions.where((a) => a.status != ActionStatus.closed).length;

  List<_ChecklistItem> get _currentChecklist =>
      _zoneChecklists[_selectedZoneIndex] ?? [];

  int get _completedChecklistCount =>
      _currentChecklist.where((item) => item.isPassed != null).length;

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
    if (lower.contains('inspection') || lower.contains('site desk')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  // ---------------------------------------------------------------------------
  // REPORT UNSAFE CONDITION MODAL
  // ---------------------------------------------------------------------------
  void _showReportUnsafeConditionModal() {
    final titleController = TextEditingController();
    ActionSeverity selectedSeverity = ActionSeverity.high;
    String selectedZone = _zones[_selectedZoneIndex];
    String selectedOwner = 'Raj Kumar';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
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
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF1F2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: Color(0xFFE11D48),
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Report Unsafe Condition',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF0F172A),
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(modalCtx).pop(),
                            icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Severity chips
                      Text(
                        'SEVERITY',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildSeverityChip(
                            title: 'High',
                            color: const Color(0xFFE11D48),
                            bgColor: const Color(0xFFFFE4E6),
                            isSelected: selectedSeverity == ActionSeverity.high,
                            onTap: () => setModalState(() => selectedSeverity = ActionSeverity.high),
                          ),
                          const SizedBox(width: 8),
                          _buildSeverityChip(
                            title: 'Medium',
                            color: const Color(0xFFD97706),
                            bgColor: const Color(0xFFFEF3C7),
                            isSelected: selectedSeverity == ActionSeverity.medium,
                            onTap: () => setModalState(() => selectedSeverity = ActionSeverity.medium),
                          ),
                          const SizedBox(width: 8),
                          _buildSeverityChip(
                            title: 'Low',
                            color: const Color(0xFF059669),
                            bgColor: const Color(0xFFD1FAE5),
                            isSelected: selectedSeverity == ActionSeverity.low,
                            onTap: () => setModalState(() => selectedSeverity = ActionSeverity.low),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Title
                      Text(
                        'Hazard / Condition Title',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: titleController,
                        decoration: InputDecoration(
                          hintText: 'e.g. Unguarded opening at lift shaft',
                          hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        style: GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 14),

                      // Zone & Owner
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Zone',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF64748B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: selectedZone,
                                      isExpanded: true,
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF0F172A),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      items: _zones.map((z) => DropdownMenuItem(value: z, child: Text(z))).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setModalState(() => selectedZone = val);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Assignee',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF64748B),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: selectedOwner,
                                      isExpanded: true,
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF0F172A),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      items: const [
                                        DropdownMenuItem(value: 'Raj Kumar', child: Text('Raj Kumar')),
                                        DropdownMenuItem(value: 'Alex Tan', child: Text('Alex Tan')),
                                        DropdownMenuItem(value: 'Hock Seng M&E', child: Text('Hock Seng M&E')),
                                      ],
                                      onChanged: (val) {
                                        if (val != null) {
                                          setModalState(() => selectedOwner = val);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Photo button simulation
                      InkWell(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Site camera attached: photo_hazard.jpg', style: GoogleFonts.outfit()),
                              duration: const Duration(seconds: 1),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.camera_alt_outlined, size: 18, color: Color(0xFF475569)),
                              const SizedBox(width: 8),
                              Text(
                                'Capture / Upload Site Photo',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF334155),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE11D48),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          onPressed: () {
                            final title = titleController.text.trim();
                            if (title.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Please enter condition title', style: GoogleFonts.outfit())),
                              );
                              return;
                            }
                            final nextId = 'CA-${815 + _actions.length}';
                            final newAction = _ActionItem(
                              id: nextId,
                              title: title,
                              subtitle: '$selectedZone · Manual report · Owner $selectedOwner · Due Today 18:00',
                              severity: selectedSeverity,
                              status: ActionStatus.open,
                              zone: selectedZone,
                              owner: selectedOwner,
                              dueText: 'Today 18:00',
                            );

                            setState(() {
                              _actions.insert(0, newAction);
                              _selectedTab = 1; // switch to Actions tab
                            });

                            Navigator.of(modalCtx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: const Color(0xFF10B981),
                                content: Text('Corrective action ticket $nextId logged ✓', style: GoogleFonts.outfit(color: Colors.white)),
                              ),
                            );
                          },
                          child: Text(
                            'Submit Action Ticket',
                            style: GoogleFonts.outfit(fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSeverityChip({
    required String title,
    required Color color,
    required Color bgColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? bgColor : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : const Color(0xFFE2E8F0),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: GoogleFonts.outfit(
                color: isSelected ? color : const Color(0xFF64748B),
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
  // AI HAZARD SCAN SIMULATION DIALOG
  // ---------------------------------------------------------------------------
  void _showAiHazardScanDialog() {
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.document_scanner_rounded, color: Color(0xFF4F46E5), size: 20),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'AI Hazard Scan',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Mock Camera Viewfinder with AI Bounding Box
              Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.videocam_outlined, color: Colors.white54, size: 36),
                          const SizedBox(height: 8),
                          Text(
                            'AI Scanning Zone ${_zones[_selectedZoneIndex]}...',
                            style: GoogleFonts.outfit(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 24,
                      left: 36,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '98.4% Confidence: Unguarded Edge',
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Sensor: LiDaR + Vision active',
                          style: GoogleFonts.outfit(color: const Color(0xFF10B981), fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'AI Analysis detected 1 high-severity safety risk at ${_zones[_selectedZoneIndex]}. Auto-create corrective action?',
                style: GoogleFonts.outfit(color: const Color(0xFF475569), fontSize: 13.5),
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
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text('Dismiss', style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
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
                        final newAction = _ActionItem(
                          id: 'CA-${815 + _actions.length}',
                          title: 'Unguarded edge detected by AI',
                          subtitle: '${_zones[_selectedZoneIndex]} · AI vision scan · Owner Alex Tan · Due Today 17:30',
                          severity: ActionSeverity.high,
                          status: ActionStatus.open,
                          zone: _zones[_selectedZoneIndex],
                          owner: 'Alex Tan',
                          dueText: 'Today 17:30',
                        );
                        setState(() {
                          _actions.insert(0, newAction);
                          _selectedTab = 1;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF10B981),
                            content: Text('AI Hazard converted to Action Ticket ✓', style: GoogleFonts.outfit()),
                          ),
                        );
                      },
                      child: Text('Generate Action', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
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
  // MAIN BUILD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Inspections',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(),

          // Main Body
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                // Top Tab Segment: Inspect | Actions 3 | Permits 1
                _buildTabSegmentBar(),
                const SizedBox(height: 16),

                // Tab Content
                if (_selectedTab == 0) ...[
                  _buildInspectTabContent(),
                ] else if (_selectedTab == 1) ...[
                  _buildActionsTabContent(),
                ] else ...[
                  _buildPermitsTabContent(),
                ],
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

              // Row 2: (<) Back Button + Title: "Site Desk" + Subtitle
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
                          'Site Desk',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '1 inspection today · $_openActionsCount open actions',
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
  // TAB SEGMENTED BAR: Inspect | Actions 3 | Permits 1
  // ---------------------------------------------------------------------------
  Widget _buildTabSegmentBar() {
    final tabs = [
      'Inspect',
      'Actions $_openActionsCount',
      'Permits 1',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: tabs.asMap().entries.map((entry) {
          final idx = entry.key;
          final title = entry.value;
          final isSelected = _selectedTab == idx;

          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTab = idx),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF0F172A) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    title,
                    style: GoogleFonts.outfit(
                      color: isSelected ? Colors.white : const Color(0xFF475569),
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ACTIONS TAB CONTENT (SCREENSHOT 1)
  // ---------------------------------------------------------------------------
  Widget _buildActionsTabContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // + Report unsafe condition banner button
        _buildReportUnsafeConditionBanner(),
        const SizedBox(height: 14),

        // Action cards
        if (_actions.isEmpty)
          _buildEmptyActionsState()
        else
          ..._actions.map((action) => _buildActionCard(action)),
      ],
    );
  }

  Widget _buildReportUnsafeConditionBanner() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _showReportUnsafeConditionModal,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFFDA4AF),
              width: 1.2,
            ),
          ),
          child: Center(
            child: Text(
              '+ Report unsafe condition',
              style: GoogleFonts.outfit(
                color: const Color(0xFFE11D48),
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard(_ActionItem action) {
    Color severityBg;
    Color severityColor;
    switch (action.severity) {
      case ActionSeverity.high:
        severityBg = const Color(0xFFFFE4E6);
        severityColor = const Color(0xFFE11D48);
        break;
      case ActionSeverity.medium:
        severityBg = const Color(0xFFFEF3C7);
        severityColor = const Color(0xFFD97706);
        break;
      case ActionSeverity.low:
        severityBg = const Color(0xFFD1FAE5);
        severityColor = const Color(0xFF059669);
        break;
    }

    Color statusBg;
    Color statusColor;
    String statusTitle;
    switch (action.status) {
      case ActionStatus.open:
        statusBg = const Color(0xFFFEF3C7);
        statusColor = const Color(0xFFB45309);
        statusTitle = 'Open';
        break;
      case ActionStatus.inProgress:
        statusBg = const Color(0xFFE0F2FE);
        statusColor = const Color(0xFF0284C7);
        statusTitle = 'In progress';
        break;
      case ActionStatus.closed:
        statusBg = const Color(0xFFF1F5F9);
        statusColor = const Color(0xFF64748B);
        statusTitle = 'Closed';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: CA-814 | High pill | Open pill
            Row(
              children: [
                Text(
                  action.id,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF94A3B8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),

                // Severity pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: severityBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    action.severity.name.replaceFirst(
                      action.severity.name[0],
                      action.severity.name[0].toUpperCase(),
                    ),
                    style: GoogleFonts.outfit(
                      color: severityColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Status pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusTitle,
                    style: GoogleFonts.outfit(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Title
            Text(
              action.title,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),

            // Subtitle / context
            Text(
              action.subtitle,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),

            // Action Buttons Row: Start | Verify & close | Escalate
            Row(
              children: [
                // Start button (if open)
                if (action.status == ActionStatus.open) ...[
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onPressed: () {
                        setState(() {
                          action.status = ActionStatus.inProgress;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF0284C7),
                            content: Text('${action.id} marked In Progress ✓', style: GoogleFonts.outfit()),
                          ),
                        );
                      },
                      child: Text(
                        'Start',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // Verify & close button
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFA7F3D0)),
                      backgroundColor: const Color(0xFFECFDF5).withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      setState(() {
                        action.status = ActionStatus.closed;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF10B981),
                          content: Text('${action.id} verified & closed ✓', style: GoogleFonts.outfit()),
                        ),
                      );
                    },
                    child: Text(
                      'Verify & close',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF059669),
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Escalate button
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFDE68A)),
                      backgroundColor: const Color(0xFFFFFBEB).withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFFD97706),
                          content: Text('${action.id} escalated to Project Safety Manager ✓', style: GoogleFonts.outfit()),
                        ),
                      );
                    },
                    child: Text(
                      'Escalate',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFD97706),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyActionsState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Icon(Icons.check_circle_outline_rounded, size: 48, color: Color(0xFF10B981)),
          const SizedBox(height: 12),
          Text(
            'All Actions Resolved',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Zero pending corrective actions for this site.',
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // INSPECT TAB CONTENT (SCREENSHOTS 2 & 3)
  // ---------------------------------------------------------------------------
  Widget _buildInspectTabContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ZONE label
        Text(
          'ZONE',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),

        // Zone Pill Chips: Zone A, Podium | Zone B, Level 3 | Zone C, Pump Room
        _buildZoneChipsRow(),
        const SizedBox(height: 14),

        // 8 Checklist Cards
        ..._currentChecklist.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          return _buildChecklistCard(idx, item);
        }),
        const SizedBox(height: 14),

        // Complete inspection (X/8) Big Primary Button
        _buildCompleteInspectionButton(),
        const SizedBox(height: 12),

        // Bottom 2 Quick Action Buttons: AI hazard scan | Toolbox meeting
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: _showAiHazardScanDialog,
                child: Text(
                  'AI hazard scan',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ToolboxMeetingView(
                        user: widget.user,
                        onBack: () => Navigator.of(context).pop(),
                        onItemSelected: widget.onItemSelected,
                      ),
                    ),
                  );
                },
                child: Text(
                  'Toolbox meeting',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildZoneChipsRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: _zones.asMap().entries.map((entry) {
          final idx = entry.key;
          final zone = entry.value;
          final isSelected = _selectedZoneIndex == idx;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => setState(() => _selectedZoneIndex = idx),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF0F172A) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Text(
                  zone,
                  style: GoogleFonts.outfit(
                    color: isSelected ? Colors.white : const Color(0xFF334155),
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildChecklistCard(int index, _ChecklistItem item) {
    final isPass = item.isPassed == true;
    final isFail = item.isPassed == false;

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFail
              ? const Color(0xFFFECDD3)
              : (isPass ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0)),
          width: (isPass || isFail) ? 1.3 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),

            // Pass | Fail Row
            Row(
              children: [
                // Pass Button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        item.isPassed = (item.isPassed == true) ? null : true;
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: isPass ? const Color(0xFF10B981) : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isPass ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Pass',
                          style: GoogleFonts.outfit(
                            color: isPass ? Colors.white : const Color(0xFF64748B),
                            fontSize: 13.5,
                            fontWeight: isPass ? FontWeight.w800 : FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),

                // Fail Button
                Expanded(
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        item.isPassed = (item.isPassed == false) ? null : false;
                      });
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: isFail ? const Color(0xFFEF4444) : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isFail ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Fail',
                          style: GoogleFonts.outfit(
                            color: isFail ? Colors.white : const Color(0xFF64748B),
                            fontSize: 13.5,
                            fontWeight: isFail ? FontWeight.w800 : FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompleteInspectionButton() {
    final total = _currentChecklist.length;
    final done = _completedChecklistCount;
    final isAllDone = done == total;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isAllDone ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
          foregroundColor: isAllDone ? Colors.white : const Color(0xFF64748B),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: () {
          if (!isAllDone) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Please answer all inspection checklist items ($done/$total completed)',
                  style: GoogleFonts.outfit(),
                ),
              ),
            );
            return;
          }

          // Complete inspection
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              title: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 26),
                  const SizedBox(width: 10),
                  Text(
                    'Inspection Signed Off',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                ],
              ),
              content: Text(
                'Daily inspection for ${_zones[_selectedZoneIndex]} has been recorded and synchronized with MOM safety ledger.',
                style: GoogleFonts.outfit(color: const Color(0xFF475569), fontSize: 13.5),
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text('Done', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          );
        },
        child: Text(
          'Complete inspection ($done/$total)',
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PERMITS TAB CONTENT (PERMITS 1)
  // ---------------------------------------------------------------------------
  Widget _buildPermitsTabContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Permit Card
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'PTW-2026-089',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF2563EB),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Active',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF059669),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Expires in 4h',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFD97706),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Text(
                'Hot Work Permit (Welding & Cutting)',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),

              Text(
                'Zone A, Podium · Subcon: Hock Seng M&E · Gas check cleared',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AiPermitGeneratorView(
                          user: widget.user,
                          onBack: () => Navigator.of(context).pop(),
                          onItemSelected: widget.onItemSelected,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    'Open AI Permit Generator',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
