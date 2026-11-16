import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';

class IncidentRegisterView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const IncidentRegisterView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<IncidentRegisterView> createState() => _IncidentRegisterViewState();
}

enum IncidentSeverity { minor, major, critical }

class _IncidentItem {
  final String id;
  final String title;
  final String subtitle;
  final String type;
  final IncidentSeverity severity;
  final bool isReportable;
  final String deadlineText;
  int currentStep; // 0..4 (5 steps)
  bool isExpanded;

  _IncidentItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.type,
    required this.severity,
    required this.isReportable,
    required this.deadlineText,
    this.currentStep = 1,
    this.isExpanded = false,
  });
}

class _IncidentRegisterViewState extends State<IncidentRegisterView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _showingReportForm = false;

  // New report form state
  String _selectedType = 'Injury';
  IncidentSeverity _selectedSeverity = IncidentSeverity.minor;
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _whatHappenedController = TextEditingController();

  final List<String> _incidentTypes = const [
    'Injury',
    'Dangerous occurrence',
    'Property damage',
    'Environmental',
  ];

  final List<String> _steps = const [
    'Notify & make safe',
    'Preserve evidence',
    'Root cause (5-Why)',
    'Corrective actions',
    'Close-out review',
  ];

  late List<_IncidentItem> _incidents;

  @override
  void initState() {
    super.initState();
    _incidents = [
      _IncidentItem(
        id: 'INC-8147',
        title: 'Worker struck by falling spanner, Deck 3',
        subtitle: 'Dangerous occurrence · Deck 3 · Today 08:20',
        type: 'Dangerous occurrence',
        severity: IncidentSeverity.major,
        isReportable: true,
        deadlineText: 'MOM iReport / DOSH notification due within 10 days',
        currentStep: 1, // At step 2: Preserve evidence
        isExpanded: true,
      ),
      _IncidentItem(
        id: 'INC-8146',
        title: 'Hydraulic oil spill near drain, Zone C',
        subtitle: 'Environmental · Zone C · Yesterday',
        type: 'Environmental',
        severity: IncidentSeverity.minor,
        isReportable: false,
        deadlineText: 'Internal investigation required within 7 days',
        currentStep: 2, // At step 3: Root cause
        isExpanded: false,
      ),
      _IncidentItem(
        id: 'INC-8142',
        title: 'Scaffold toe-board dislodged at Level 8',
        subtitle: 'Property damage · Zone A · 3 days ago',
        type: 'Property damage',
        severity: IncidentSeverity.major,
        isReportable: true,
        deadlineText: 'MOM notification dispatched ✓',
        currentStep: 3, // At step 4: Corrective actions
        isExpanded: false,
      ),
    ];
  }

  @override
  void dispose() {
    _locationController.dispose();
    _whatHappenedController.dispose();
    super.dispose();
  }

  int get _openCount => _incidents.where((i) => i.currentStep < 4).length;
  int get _reportableCount => _incidents.where((i) => i.isReportable).length;
  int get _closedCount => 38; // System recorded closed incidents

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
    if (lower.contains('incident')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  void _submitNewIncident() {
    final loc = _locationController.text.trim();
    final desc = _whatHappenedController.text.trim();

    if (loc.isEmpty || desc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please enter location and incident description', style: GoogleFonts.outfit())),
      );
      return;
    }

    final newId = 'INC-${8148 + _incidents.length}';
    final isReportable = _selectedSeverity != IncidentSeverity.minor || _selectedType == 'Injury';

    final newItem = _IncidentItem(
      id: newId,
      title: desc.length > 40 ? '${desc.substring(0, 38)}...' : desc,
      subtitle: '$_selectedType · $loc · Just now',
      type: _selectedType,
      severity: _selectedSeverity,
      isReportable: isReportable,
      deadlineText: isReportable
          ? 'MOM iReport / DOSH notification due within 10 days'
          : 'Internal investigation required within 7 days',
      currentStep: 0,
      isExpanded: true,
    );

    setState(() {
      _incidents.insert(0, newItem);
      _showingReportForm = false;
      _locationController.clear();
      _whatHappenedController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF10B981),
        content: Text('Incident $newId reported and WSO notified ✓', style: GoogleFonts.outfit(color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF1F5F9),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Incident',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(),

          // Main Content
          Expanded(
            child: _showingReportForm ? _buildReportIncidentForm() : _buildRegisterListView(),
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

              // Row 2: (<) Back Button + Title + Right Action (Red + button or Back)
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (_showingReportForm) {
                          setState(() => _showingReportForm = false);
                        } else if (widget.onBack != null) {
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
                          _showingReportForm ? 'Report Incident' : 'Incident Register',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _showingReportForm
                              ? 'Notify supervisors immediately'
                              : 'Report · Investigate · Close out',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Red '+' Button on Register screen (Screenshot 1)
                  if (!_showingReportForm)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          setState(() => _showingReportForm = true);
                        },
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Color(0xFFEF4444),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.add_rounded,
                              color: Colors.white,
                              size: 22,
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
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SCREEN 1: INCIDENT REGISTER LIST VIEW
  // ---------------------------------------------------------------------------
  Widget _buildRegisterListView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // Top 3 Metric Cards: 3 Open | 2 Reportable | 38 Closed
        _buildMetricCardsRow(),
        const SizedBox(height: 16),

        // Incidents List
        ..._incidents.map((incident) => _buildIncidentCard(incident)),
      ],
    );
  }

  Widget _buildMetricCardsRow() {
    return Row(
      children: [
        // 3 Open
        Expanded(
          child: _buildMetricCard(
            count: '$_openCount',
            label: 'Open',
            countColor: const Color(0xFFF59E0B),
          ),
        ),
        const SizedBox(width: 10),

        // 2 Reportable
        Expanded(
          child: _buildMetricCard(
            count: '$_reportableCount',
            label: 'Reportable',
            countColor: const Color(0xFFEF4444),
          ),
        ),
        const SizedBox(width: 10),

        // 38 Closed
        Expanded(
          child: _buildMetricCard(
            count: '$_closedCount',
            label: 'Closed',
            countColor: const Color(0xFF10B981),
          ),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String count,
    required String label,
    required Color countColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Text(
            count,
            style: GoogleFonts.outfit(
              color: countColor,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncidentCard(_IncidentItem incident) {
    Color iconBg;
    Color iconColor;
    if (incident.severity == IncidentSeverity.minor) {
      iconBg = const Color(0xFFECFDF5);
      iconColor = const Color(0xFF059669);
    } else {
      iconBg = const Color(0xFFFFFBEB);
      iconColor = const Color(0xFFD97706);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row (Clickable to toggle expand)
          InkWell(
            onTap: () {
              setState(() {
                incident.isExpanded = !incident.isExpanded;
              });
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Triangle warning icon
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: iconColor,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Badges Row: INC-8147 | Major | Reportable
                        Row(
                          children: [
                            Text(
                              incident.id,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF94A3B8),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),

                            // Severity badge
                            _buildSeverityBadge(incident.severity),

                            // Reportable badge
                            if (incident.isReportable) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE4E6),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Reportable',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFFE11D48),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Title
                        Text(
                          incident.title,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),

                        // Subtitle
                        Text(
                          incident.subtitle,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Icon(
                    incident.isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF94A3B8),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          // Expanded Content (Investigation Steps Workflow & Action Button)
          if (incident.isExpanded) ...[
            const Divider(height: 1, color: Color(0xFFF1F5F9)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Statutory / MOM deadline notification banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time_filled_rounded, color: Color(0xFFE11D48), size: 15),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            incident.deadlineText,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFFE11D48),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 5-Step Workflow
                  ..._steps.asMap().entries.map((entry) {
                    final stepIndex = entry.key;
                    final stepTitle = entry.value;
                    return _buildStepItem(incident, stepIndex, stepTitle);
                  }),
                  const SizedBox(height: 14),

                  // Action Button: Complete "Current Step"
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        setState(() {
                          if (incident.currentStep < _steps.length - 1) {
                            incident.currentStep++;
                          } else {
                            incident.isExpanded = false;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF10B981),
                            content: Text(
                              incident.currentStep < _steps.length
                                  ? 'Advanced to "${_steps[incident.currentStep]}" ✓'
                                  : 'Incident ${incident.id} closed out ✓',
                              style: GoogleFonts.outfit(),
                            ),
                          ),
                        );
                      },
                      child: Text(
                        incident.currentStep < _steps.length
                            ? 'Complete "${_steps[incident.currentStep]}"'
                            : 'Incident Closed',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSeverityBadge(IncidentSeverity severity) {
    Color bg;
    Color text;
    String label;

    switch (severity) {
      case IncidentSeverity.minor:
        bg = const Color(0xFFD1FAE5);
        text = const Color(0xFF059669);
        label = 'Minor';
        break;
      case IncidentSeverity.major:
        bg = const Color(0xFFFEF3C7);
        text = const Color(0xFFD97706);
        label = 'Major';
        break;
      case IncidentSeverity.critical:
        bg = const Color(0xFFFFE4E6);
        text = const Color(0xFFE11D48);
        label = 'Critical';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          color: text,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStepItem(_IncidentItem incident, int stepIndex, String title) {
    final isDone = stepIndex < incident.currentStep;
    final isCurrent = stepIndex == incident.currentStep;

    Widget circleWidget;
    if (isDone) {
      circleWidget = Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xFF10B981),
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Icon(Icons.check_rounded, color: Colors.white, size: 14),
        ),
      );
    } else if (isCurrent) {
      circleWidget = Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xFFF59E0B),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            '${stepIndex + 1}',
            style: GoogleFonts.outfit(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800),
          ),
        ),
      );
    } else {
      circleWidget = Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xFFE2E8F0),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            '${stepIndex + 1}',
            style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          circleWidget,
          const SizedBox(width: 12),
          Text(
            title,
            style: GoogleFonts.outfit(
              color: isCurrent
                  ? const Color(0xFF0F172A)
                  : (isDone ? const Color(0xFF0F172A) : const Color(0xFF94A3B8)),
              fontSize: 13,
              fontWeight: isCurrent ? FontWeight.w800 : (isDone ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SCREEN 2: REPORT INCIDENT FORM (SCREENSHOT 2)
  // ---------------------------------------------------------------------------
  Widget _buildReportIncidentForm() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // INCIDENT TYPE
        _buildFieldLabel('INCIDENT TYPE'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _incidentTypes.map((type) {
            final isSelected = _selectedType == type;
            return InkWell(
              onTap: () => setState(() => _selectedType = type),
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
                  type,
                  style: GoogleFonts.outfit(
                    color: isSelected ? Colors.white : const Color(0xFF334155),
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // SEVERITY
        _buildFieldLabel('SEVERITY'),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildSeveritySelector(IncidentSeverity.minor, 'Minor'),
            const SizedBox(width: 10),
            _buildSeveritySelector(IncidentSeverity.major, 'Major'),
            const SizedBox(width: 10),
            _buildSeveritySelector(IncidentSeverity.critical, 'Critical'),
          ],
        ),
        const SizedBox(height: 18),

        // LOCATION
        _buildFieldLabel('LOCATION'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _locationController,
            style: GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'e.g. Tower 2, Level 12',
              hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 18),

        // WHAT HAPPENED
        _buildFieldLabel('WHAT HAPPENED'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: TextField(
            controller: _whatHappenedController,
            maxLines: 4,
            style: GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'Describe the event, people involved and immediate action taken...',
              hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12.5),
              contentPadding: const EdgeInsets.all(14),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Statutory warning banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1F2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFDA4AF)),
          ),
          child: RichText(
            text: TextSpan(
              style: GoogleFonts.outfit(color: const Color(0xFFE11D48), fontSize: 11.5, height: 1.4),
              children: const [
                TextSpan(
                  text: 'Statutory reporting may apply. ',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(
                  text: 'Singapore: notify MOM via iReport (immediately for fatal / serious, within 10 days for other reportable). Malaysia: notify DOSH. The WSO will be alerted.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Red Submit & alert WSO Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _submitNewIncident,
            child: Text(
              'Submit & alert WSO',
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSeveritySelector(IncidentSeverity severity, String label) {
    final isSelected = _selectedSeverity == severity;

    Color bg;
    Color border;
    Color textColor;

    if (severity == IncidentSeverity.minor) {
      bg = isSelected ? const Color(0xFFECFDF5) : Colors.white;
      border = isSelected ? const Color(0xFF059669) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFF047857) : const Color(0xFF475569);
    } else if (severity == IncidentSeverity.major) {
      bg = isSelected ? const Color(0xFFFFFBEB) : Colors.white;
      border = isSelected ? const Color(0xFFD97706) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFFB45309) : const Color(0xFF475569);
    } else {
      bg = isSelected ? const Color(0xFFFFF1F2) : Colors.white;
      border = isSelected ? const Color(0xFFE11D48) : const Color(0xFFE2E8F0);
      textColor = isSelected ? const Color(0xFFBE123C) : const Color(0xFF475569);
    }

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedSeverity = severity),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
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

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.outfit(
        color: const Color(0xFF64748B),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    );
  }
}
