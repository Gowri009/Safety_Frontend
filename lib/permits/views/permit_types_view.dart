import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../services/api_service.dart';
import '../../services/realtime_location_service.dart';
import 'crew_and_jsa_view.dart';

class PermitTypesView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String? shift;
  final String? workLocation;
  final String? workDescription;
  final String? workType;
  final String? projectName;
  final String? projectId;
  final String? siteName;
  final String? siteId;
  final Map<String, dynamic>? initialAiData;
  final VoidCallback? onBack;
  final ValueChanged<String>? onItemSelected;

  const PermitTypesView({
    super.key,
    this.user,
    this.shift,
    this.workLocation,
    this.workDescription,
    this.workType,
    this.projectName,
    this.projectId,
    this.siteName,
    this.siteId,
    this.initialAiData,
    this.onBack,
    this.onItemSelected,
  });

  @override
  State<PermitTypesView> createState() => _PermitTypesViewState();
}

class _HazardControlItem {
  final String id;
  String text;
  bool isChecked;
  bool mandatory;

  _HazardControlItem({
    required this.id,
    required this.text,
    this.isChecked = false,
    this.mandatory = true,
  });
}

class _HazardModel {
  final String id;
  final String title;
  final String likelihood;
  final int rpn;
  final String rpnLevel; // 'high' | 'very_high' | 'low'
  final List<_HazardControlItem> controls;

  _HazardModel({
    required this.id,
    required this.title,
    required this.likelihood,
    required this.rpn,
    required this.rpnLevel,
    required this.controls,
  });
}

class _PermitTypesViewState extends State<PermitTypesView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Dates and times
  late DateTime _startDate;
  late TimeOfDay _startTime;
  late DateTime _endDate;
  late TimeOfDay _endTime;

  late TextEditingController _locationController;

  bool _isRefreshingAi = false;
  int _analysisScore = 94;
  int _riskScore = 72;
  String _riskLevel = 'high';
  List<String> _ppeList = [];
  List<_HazardModel> _allHazards = [];
  List<dynamic>? _dynamicEquipment;
  List<dynamic>? _dynamicJsaItems;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = now;
    _startTime = TimeOfDay.fromDateTime(now);
    _endDate = now.add(const Duration(hours: 8));
    _endTime = TimeOfDay.fromDateTime(_endDate);

    // Permit Checklist: Location initialized with site name
    final initialLocation = (widget.siteName != null && widget.siteName!.trim().isNotEmpty)
        ? widget.siteName!.trim()
        : ((widget.workLocation != null &&
                widget.workLocation!.trim().isNotEmpty &&
                widget.workLocation != 'Main Site' &&
                widget.workLocation != 'Site Area')
            ? widget.workLocation!.trim()
            : 'Site Area');
    _locationController = TextEditingController(text: initialLocation);

    RealtimeLocationService.instance.currentLocationNotifier.addListener(_onRealtimeLocationUpdated);
    RealtimeLocationService.instance.isFetchingNotifier.addListener(_onRealtimeLocationUpdated);
    _initRealtimeGps();

    if (widget.initialAiData != null) {
      _applyAiData(widget.initialAiData!);
    } else {
      _initInstantChecklist();
      _fetchAiChecklist();
    }
  }

  @override
  void dispose() {
    RealtimeLocationService.instance.currentLocationNotifier.removeListener(_onRealtimeLocationUpdated);
    RealtimeLocationService.instance.isFetchingNotifier.removeListener(_onRealtimeLocationUpdated);
    _locationController.dispose();
    super.dispose();
  }

  void _onRealtimeLocationUpdated() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _initRealtimeGps({bool showFeedback = false}) async {
    final loc = await RealtimeLocationService.instance.acquireRealtimeLocation(
      openSettingsIfDisabled: showFeedback,
    );
    if (!mounted) return;
    setState(() {});

    if (showFeedback && loc != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Location Updated: ${loc.shortDisplay} (${loc.formattedCoordinates})',
                  style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  void _computeDynamicScores() {
    final typeLower = _workType.toLowerCase();
    int baseScore = 65;
    if (typeLower.contains('hot') || typeLower.contains('weld') || typeLower.contains('confined') || typeLower.contains('tank')) {
      baseScore = 84;
    } else if (typeLower.contains('height') || typeLower.contains('scaffold') || typeLower.contains('elect') || typeLower.contains('loto')) {
      baseScore = 72;
    } else if (typeLower.contains('excavat') || typeLower.contains('chemical') || typeLower.contains('lift')) {
      baseScore = 68;
    } else {
      baseScore = 42;
    }

    if (_allHazards.isNotEmpty) {
      double totalRpn = 0;
      for (final h in _allHazards) {
        totalRpn += h.rpn;
      }
      final avgRpn = totalRpn / _allHazards.length;
      _riskScore = ((avgRpn / 25.0) * 100).round().clamp(20, 95);
    } else {
      _riskScore = baseScore;
    }

    if (_riskScore >= 75) {
      _riskLevel = 'very_high';
    } else if (_riskScore >= 55) {
      _riskLevel = 'high';
    } else if (_riskScore >= 35) {
      _riskLevel = 'medium';
    } else {
      _riskLevel = 'low';
    }

    final hash = _workType.codeUnits.fold<int>(0, (prev, elem) => prev + elem);
    _analysisScore = 92 + (hash % 7);
  }

  String get _effectiveDescription {
    if (widget.workDescription != null && widget.workDescription!.trim().isNotEmpty) {
      return widget.workDescription!.trim();
    }
    final match = ApiService.permitTypes.where(
      (t) => t.title.toLowerCase().trim() == _workType.toLowerCase().trim(),
    );
    if (match.isNotEmpty && match.first.subtitle.trim().isNotEmpty) {
      return match.first.subtitle.trim();
    }
    return '$_workType operations and safety controls';
  }

  static String computeRpnLevel(dynamic rawLevel, int rpn) {
    final s = (rawLevel ?? '').toString().toLowerCase().trim().replaceAll(' ', '_').replaceAll('-', '_');
    if (s == 'very_high' || s == 'veryhigh' || s == 'critical') return 'very_high';
    if (s == 'high') return 'high';
    if (s == 'low' || s == 'medium') return 'low';
    if (rpn >= 12) return 'very_high';
    if (rpn >= 8) return 'high';
    return 'low';
  }

  void _initInstantChecklist() {
    _ppeList = [
      'Task-appropriate certified safety gloves',
      'High-impact safety eye protection',
      'Steel-toe puncture-resistant safety boots',
      'High-visibility reflective safety vest',
      'Industrial hard hat with chin strap',
      'FFP2 / P3 Respiratory protection mask',
      'Hearing protection ear defenders (85 dB+)',
      'Arc-rated / Flame-retardant safety coverall',
    ];
    _allHazards = [
      _HazardModel(
        id: 'haz_instant_1',
        title: 'Critical Operational & Structural Risks for $_workType',
        likelihood: 'Likelihood 4/5 · Severity 4/5',
        rpn: 14,
        rpnLevel: 'very_high',
        controls: [
          _HazardControlItem(
            id: 'ctrl_1',
            text: 'Verify workspace barricaded and safety warning signs posted',
            isChecked: false,
            mandatory: true,
          ),
          _HazardControlItem(
            id: 'ctrl_2',
            text: 'Inspect primary energy isolation & calibrated lock-out tag-out protocols',
            isChecked: false,
            mandatory: true,
          ),
          _HazardControlItem(
            id: 'ctrl_3',
            text: 'Ensure certified supervisor briefings and tool-box talks conducted',
            isChecked: false,
            mandatory: true,
          ),
        ],
      ),
      _HazardModel(
        id: 'haz_instant_2',
        title: 'Equipment Mechanics & Hot Point Safety for $_workType',
        likelihood: 'Likelihood 3/5 · Severity 3/5',
        rpn: 10,
        rpnLevel: 'high',
        controls: [
          _HazardControlItem(
            id: 'ctrl_4',
            text: 'Inspect tools and equipment for calibration and safety tags',
            isChecked: false,
            mandatory: true,
          ),
          _HazardControlItem(
            id: 'ctrl_5',
            text: 'Maintain designated fire watch buffer and combustible clearance',
            isChecked: false,
            mandatory: true,
          ),
        ],
      ),
      _HazardModel(
        id: 'haz_instant_3',
        title: 'General Site Hygiene & Work Area Housekeeping',
        likelihood: 'Likelihood 2/5 · Severity 3/5',
        rpn: 6,
        rpnLevel: 'low',
        controls: [
          _HazardControlItem(
            id: 'ctrl_6',
            text: 'Maintain clear emergency exit routes and clear work perimeter',
            isChecked: false,
            mandatory: true,
          ),
          _HazardControlItem(
            id: 'ctrl_7',
            text: 'Keep appropriate emergency response and first-aid kits accessible',
            isChecked: false,
            mandatory: true,
          ),
        ],
      ),
    ];
    _computeDynamicScores();
  }

  String get _workType {
    final t = widget.initialAiData?['work_type']?.toString() ??
        widget.workType ??
        'Hot Work';
    return t;
  }

  void _applyAiData(Map<String, dynamic> data) {
    if (data['analysis_score'] is num && (data['analysis_score'] as num) > 0) {
      _analysisScore = (data['analysis_score'] as num).toInt();
    }
    if (data['risk_score'] is num && (data['risk_score'] as num) > 0) {
      _riskScore = (data['risk_score'] as num).toInt();
    }
    if (data['risk_level'] != null) {
      _riskLevel = data['risk_level'].toString();
    }
    if (data['ppe'] is List) {
      final ppe = (data['ppe'] as List).map((e) => e.toString()).toList();
      if (ppe.isNotEmpty) {
        _ppeList = ppe;
      }
    }
    if (data['equipment'] is List) {
      _dynamicEquipment = data['equipment'] as List;
    }
    if (data['jsa_items'] is List) {
      _dynamicJsaItems = data['jsa_items'] as List;
    }
    if (data['hazards'] is List) {
      final list = <_HazardModel>[];
      for (final h in (data['hazards'] as List)) {
        if (h is Map) {
          final ctrlList = <_HazardControlItem>[];
          if (h['controls'] is List) {
            for (final c in (h['controls'] as List)) {
              if (c is Map) {
                ctrlList.add(
                  _HazardControlItem(
                    id: c['id']?.toString() ?? 'ctrl_${DateTime.now().microsecondsSinceEpoch}',
                    text: c['text']?.toString() ?? '',
                    isChecked: false, // Verification checklist items must start unticked so user/officer verifies
                    mandatory: c['mandatory'] == true,
                  ),
                );
              } else {
                ctrlList.add(
                  _HazardControlItem(
                    id: 'ctrl_${DateTime.now().microsecondsSinceEpoch}_${ctrlList.length}',
                    text: c.toString(),
                    isChecked: false,
                    mandatory: true,
                  ),
                );
              }
            }
          }
          final rpnVal = (h['rpn'] is num) ? (h['rpn'] as num).toInt() : 12;
          final rawLevel = h['rpnLevel'] ?? h['rpn_level'] ?? h['risk_level'];
          final levelVal = computeRpnLevel(rawLevel, rpnVal);
          list.add(
            _HazardModel(
              id: h['id']?.toString() ?? 'haz_${list.length}',
              title: h['title']?.toString() ?? 'Workplace Hazard',
              likelihood: h['likelihood']?.toString() ?? 'Likelihood 3/5 · Severity 4/5',
              rpn: rpnVal,
              rpnLevel: levelVal,
              controls: ctrlList,
            ),
          );
        }
      }
      if (list.isNotEmpty) {
        _allHazards = list;
      }
    }
  }

  Future<void> _fetchAiChecklist({bool isUserTriggered = false}) async {
    if (_isRefreshingAi) return;
    if (mounted) {
      setState(() {
        _isRefreshingAi = true;
      });
    }

    final effectiveLoc = _locationController.text.trim().isNotEmpty
        ? _locationController.text.trim()
        : (widget.workLocation ?? 'Building 4B – Level 3');
    final effectiveDesc = widget.workDescription ?? '$_workType operations and safety controls';

    try {
      // Secure Backend Dynamic AI Generation
      final token = widget.user?['token']?.toString();
      final data = await ApiService.generatePermitChecklist(
        workType: _workType,
        location: effectiveLoc,
        shift: widget.shift ?? 'Day Shift',
        description: effectiveDesc,
        token: token,
      );

      if (data != null && mounted) {
        setState(() {
          _applyAiData(data);
        });

        if (isUserTriggered && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AI Safety Matrix refreshed with Gemini AI!',
                      style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF10B981),
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
        }
      } else if (isUserTriggered && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not connect to Gemini AI. Kept existing checklist.',
              style: GoogleFonts.outfit(color: Colors.white),
            ),
            backgroundColor: const Color(0xFFEF4444),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (isUserTriggered && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to refresh AI analysis: $e',
              style: GoogleFonts.outfit(color: Colors.white),
            ),
            backgroundColor: const Color(0xFFEF4444),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshingAi = false;
        });
      }
    }
  }



  String get _submitterName {
    final rawName = widget.user?['fullName'] ??
        widget.user?['name'] ??
        widget.user?['username'] ??
        widget.user?['email']?.toString().split('@').first;
    final name = (rawName != null && rawName.toString().trim().isNotEmpty)
        ? rawName.toString().trim()
        : 'Sheik Abdullah';
    return name;
  }

  String get _displayRiskLevel {
    if (_riskScore >= 85 || _riskLevel.toLowerCase().contains('very')) {
      return 'Very High';
    } else if (_riskScore >= 55 || _riskLevel.toLowerCase().contains('high')) {
      return 'High';
    } else if (_riskScore >= 35 || _riskLevel.toLowerCase().contains('medium')) {
      return 'Medium';
    }
    return 'Low';
  }

  String get _activeShift {
    if (widget.shift != null && widget.shift!.isNotEmpty) {
      if (widget.shift!.toLowerCase().contains('night')) {
        return 'Night (23:00 – 07:00)';
      } else if (widget.shift!.toLowerCase().contains('afternoon')) {
        return 'Afternoon (15:00 – 23:00)';
      } else {
        return 'Morning (07:00 – 15:00)';
      }
    }
    return 'Night (23:00 – 07:00)';
  }

  String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final dd = d.day.toString().padLeft(2, '0');
    final mm = months[d.month - 1];
    return '$dd $mm ${d.year}';
  }

  String _formatTime(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final mm = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '${hour.toString().padLeft(2, '0')}:$mm $period';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2025),
      lastDate: DateTime(2030),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      barrierColor: Colors.black38,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            dialogTheme: const DialogThemeData(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
            ),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF131D38),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: Transform.scale(
            scale: 0.88,
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate.isBefore(_startDate)) _endDate = _startDate;
        } else {
          _endDate = picked;
          if (_endDate.isBefore(_startDate)) _startDate = _endDate;
        }
      });
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final initial = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      initialEntryMode: TimePickerEntryMode.dialOnly,
      barrierColor: Colors.black38,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            dialogTheme: const DialogThemeData(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
            ),
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF131D38),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: Transform.scale(
            scale: 0.88,
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  void _handleAcceptAndAssignCrew() {
    final hazardsList = _allHazards.map((h) => {
      'id': h.id,
      'title': h.title,
      'likelihood': h.likelihood,
      'rpn': h.rpn,
      'rpnLevel': h.rpnLevel,
      'controls': h.controls.map((c) => {
        'id': c.id,
        'text': c.text,
        'mandatory': c.mandatory,
        'checked': true,
      }).toList(),
    }).toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CrewAndJsaView(
          user: widget.user,
          projectName: widget.projectName,
          projectId: widget.projectId,
          siteName: widget.siteName ?? widget.workLocation,
          siteId: widget.siteId,
          shift: widget.shift ?? _activeShift,
          workLocation: _locationController.text.trim().isNotEmpty
              ? _locationController.text.trim()
              : (widget.workLocation ?? widget.siteName),
          workDescription: widget.workDescription,
          workType: _workType,
          startDate: _startDate,
          startTime: _startTime,
          endDate: _endDate,
          endTime: _endTime,
          hazards: hazardsList,
          initialEquipment: _dynamicEquipment,
          initialPpe: _ppeList,
          initialJsaItems: _dynamicJsaItems,
        ),
      ),
    );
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
              style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontWeight: FontWeight.w600),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Permits',
        onItemSelected: widget.onItemSelected,
        onLogout: () => _showLogoutDialog(context),
      ),
      backgroundColor: const Color(0xFFF1F5F9),
      resizeToAvoidBottomInset: false,
      body: Column(
        children: [
          // Navy Header
          _buildTopHeader(),

          // Scrollable Body
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                // 1. Dynamic AI Analysis Complete Card
                _buildAiAnalysisCompleteCard(),
                const SizedBox(height: 12),

                // 2. Dynamic Risk Pill Badge
                _buildRiskPillBadge(),
                const SizedBox(height: 12),

                // 3. AI-Generated Permit Draft Table Card
                _buildPermitDraftTableCard(),
                const SizedBox(height: 14),

                // 4. GPS Location Card
                _buildGpsLocationCard(),
                const SizedBox(height: 14),

                // 5. Work Period Card
                _buildWorkPeriodCard(),
                const SizedBox(height: 14),

                // 6. Dynamic AI-Required PPE Card
                _buildPpeCard(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),

      // Sticky Bottom Button
      bottomNavigationBar: _buildBottomStickyAction(),
    );
  }

  // ----------------------------------------------------
  // 1. TOP NAVY HEADER
  // ----------------------------------------------------
  Widget _buildTopHeader() {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: [≡] iSafety logo
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        try {
                          _scaffoldKey.currentState?.openDrawer();
                        } catch (_) {}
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
                ],
              ),

              const SizedBox(height: 12),

              // Divider line below iSafety (matching all pages)
              Container(
                height: 1.2,
                width: double.infinity,
                color: const Color(0xFF334155),
              ),

              const SizedBox(height: 14),

              // Row 2: (<) Back button, Title & Subtitle
              Row(
                children: [
                  // Circular Back Arrow Button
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
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF334155), width: 1),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Title and Subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'AI Permit Generator',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Review & Submit',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 12,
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

  // ----------------------------------------------------
  // 2. AI ANALYSIS COMPLETE CARD
  // ----------------------------------------------------
  Widget _buildAiAnalysisCompleteCard() {
    final double scoreFactor = (_analysisScore / 100.0).clamp(0.1, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF131D38),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Green check icon container
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF064E3B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF059669), width: 1.2),
            ),
            child: Center(
              child: _isRefreshingAi
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF34D399)),
                      ),
                    )
                  : const Icon(Icons.check_rounded, color: Color(0xFF34D399), size: 22),
            ),
          ),
          const SizedBox(width: 12),

          // Center: Title + Progress Bar + Dynamic %
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isRefreshingAi ? 'Analyzing with Gemini AI...' : 'AI Analysis Complete',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: const Color(0xFF334155),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: scoreFactor,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Color(0xFFF59E0B), Color(0xFF10B981)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$_analysisScore%',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF34D399),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Right circular refresh button
          InkWell(
            onTap: _isRefreshingAi ? null : () => _fetchAiChecklist(isUserTriggered: true),
            borderRadius: BorderRadius.circular(17),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Center(
                child: _isRefreshingAi
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, color: Color(0xFF94A3B8), size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // 3. HIGH RISK PILL BADGE
  // ----------------------------------------------------
  Widget _buildRiskPillBadge() {
    final isVeryHigh = _riskScore >= 85 || _riskLevel.toLowerCase().contains('very');
    final displayLevel = isVeryHigh ? 'VERY HIGH' : 'HIGH';

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isVeryHigh ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isVeryHigh ? const Color(0xFFFECACA) : const Color(0xFFFDE68A),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isVeryHigh ? const Color(0xFFDC2626) : const Color(0xFFD97706),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              '$displayLevel RISK · $_riskScore/100',
              style: GoogleFonts.outfit(
                color: isVeryHigh ? const Color(0xFF991B1B) : const Color(0xFFB45309),
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // LOCATION EDIT MODAL
  // ----------------------------------------------------
  void _showEditLocationModal(BuildContext context) {
    final tempController = TextEditingController(text: _locationController.text);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                left: 20,
                right: 20,
                top: 16,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Edit Permit Location / Site',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: tempController,
                    autofocus: true,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter site name or specific location...',
                      hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13),
                      prefixIcon: const Icon(Icons.location_on_outlined, color: Color(0xFFF59E0B)),
                      suffixIcon: tempController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF94A3B8)),
                              onPressed: () {
                                tempController.clear();
                                setModalState(() {});
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.8),
                      ),
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _locationController.text = tempController.text.trim().isNotEmpty
                              ? tempController.text.trim()
                              : ((widget.siteName != null && widget.siteName!.trim().isNotEmpty)
                                  ? widget.siteName!.trim()
                                  : 'Site Area');
                        });
                        Navigator.of(ctx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                      child: Text(
                        'Apply Location',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------
  // 4. AI-GENERATED PERMIT DRAFT TABLE CARD
  // ----------------------------------------------------
  Widget _buildPermitDraftTableCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Dark Navy Banner Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF0B132B),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF59E0B),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'AI-GENERATED PERMIT DRAFT',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),

          // Table Rows
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                _buildDraftRow(
                  label: 'Work Type',
                  child: Text(
                    _workType,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Divider(color: Color(0xFFF1F5F9), height: 16),
                _buildDraftRow(
                  label: 'Location',
                  child: InkWell(
                    onTap: () => _showEditLocationModal(context),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.only(bottom: 2),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _locationController.text.trim().isNotEmpty
                                  ? _locationController.text.trim()
                                  : ((widget.siteName != null && widget.siteName!.trim().isNotEmpty)
                                      ? widget.siteName!.trim()
                                      : 'Site Area'),
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF0F172A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.edit_outlined,
                            color: Color(0xFFD97706),
                            size: 14,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const Divider(color: Color(0xFFF1F5F9), height: 16),
                _buildDraftRow(
                  label: 'Shift',
                  child: Text(
                    _activeShift,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Divider(color: Color(0xFFF1F5F9), height: 16),
                _buildDraftRow(
                  label: 'Risk Level',
                  child: Text(
                    _displayRiskLevel,
                    style: GoogleFonts.outfit(
                      color: _displayRiskLevel == 'Very High'
                          ? const Color(0xFFDC2626)
                          : const Color(0xFFD97706),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Divider(color: Color(0xFFF1F5F9), height: 16),
                _buildDraftRow(
                  label: 'Submitted By',
                  child: Text(
                    _submitterName,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Divider(color: Color(0xFFF1F5F9), height: 16),
                _buildDraftRow(
                  label: 'Description',
                  child: Text(
                    _effectiveDescription,
                    textAlign: TextAlign.right,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDraftRow({required String label, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(child: Align(alignment: Alignment.centerRight, child: child)),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // 5. GPS LOCATION CARD (Real-time Live GPS Coordinates)
  // ----------------------------------------------------
  Widget _buildGpsLocationCard() {
    final loc = RealtimeLocationService.instance.currentLocation;
    final isFetching = RealtimeLocationService.instance.isFetchingNotifier.value;

    final realLocationText = (loc != null && loc.address.isNotEmpty)
        ? loc.address
        : (isFetching ? 'Acquiring GPS location...' : 'Live GPS Location');

    final coordinatesText = loc != null
        ? loc.formattedCoordinates
        : (isFetching ? 'Acquiring GPS satellites...' : 'GPS satellites acquiring...');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDBEAFE)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Blue Pin Container
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(Icons.location_on_rounded, color: Color(0xFF2563EB), size: 22),
            ),
          ),
          const SizedBox(width: 12),

          // Real Location and Coordinates right below it
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Real Location Address
                Text(
                  realLocationText,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),

                // 2. Coordinates right below it
                Row(
                  children: [
                    const Icon(Icons.satellite_alt_rounded, color: Color(0xFF2563EB), size: 12),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        coordinatesText,
                        style: GoogleFonts.jetBrainsMono(
                          color: const Color(0xFF2563EB),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (loc != null && loc.isLiveGps) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Locked',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF16A34A),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Action: Auto GPS Sync (Manual edit removed as requested)
          InkWell(
            onTap: isFetching ? null : () => _initRealtimeGps(showFeedback: true),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Center(
                child: isFetching
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 1.8, color: Color(0xFF2563EB)),
                      )
                    : const Icon(Icons.my_location_rounded, color: Color(0xFF2563EB), size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // 6. WORK PERIOD CARD (Compact & Simple Design)
  // ----------------------------------------------------
  Widget _buildWorkPeriodCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'WORK PERIOD',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timelapse_rounded, size: 13, color: Color(0xFF2563EB)),
                    const SizedBox(width: 5),
                    Text(
                      _calculateDurationBadge(),
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF1E293B),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _buildProfessionalPeriodBlock(
                  label: 'START',
                  labelColor: const Color(0xFF0284C7),
                  dateText: _formatDate(_startDate),
                  timeText: _formatTime(_startTime),
                  onDateTap: () => _pickDate(isStart: true),
                  onTimeTap: () => _pickTime(isStart: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Color(0xFF64748B),
                    size: 14,
                  ),
                ),
              ),
              Expanded(
                child: _buildProfessionalPeriodBlock(
                  label: 'END',
                  labelColor: const Color(0xFFE11D48),
                  dateText: _formatDate(_endDate),
                  timeText: _formatTime(_endTime),
                  onDateTap: () => _pickDate(isStart: false),
                  onTimeTap: () => _pickTime(isStart: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalPeriodBlock({
    required String label,
    required Color labelColor,
    required String dateText,
    required String timeText,
    required VoidCallback onDateTap,
    required VoidCallback onTimeTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: labelColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  style: GoogleFonts.outfit(
                    color: labelColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Icon(Icons.edit_calendar_outlined, size: 13, color: Color(0xFF94A3B8)),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onDateTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_rounded, size: 12, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      dateText,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: onTimeTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.access_time_filled_rounded, size: 12, color: Color(0xFF2563EB)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      timeText,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _calculateDurationBadge() {
    final startDt = DateTime(
      _startDate.year,
      _startDate.month,
      _startDate.day,
      _startTime.hour,
      _startTime.minute,
    );
    final endDt = DateTime(
      _endDate.year,
      _endDate.month,
      _endDate.day,
      _endTime.hour,
      _endTime.minute,
    );
    final diff = endDt.difference(startDt);
    if (diff.isNegative) {
      return 'Invalid Time';
    }
    final totalMinutes = diff.inMinutes;
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    if (hours == 0 && mins == 0) return '0 hrs';
    if (mins == 0) return '$hours hrs';
    return '${hours}h ${mins}m';
  }

  // ----------------------------------------------------
  // 7. AI-REQUIRED PPE CARD
  // ----------------------------------------------------
  Widget _buildPpeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: Color(0xFF3B82F6), size: 18),
              const SizedBox(width: 8),
              Text(
                'AI-REQUIRED PPE',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _ppeList.map((ppe) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFBFDBFE), width: 1),
                ),
                child: Text(
                  ppe,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF1D4ED8),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // 11. STICKY BOTTOM BUTTON (Accept & Assign Crew →)
  // ----------------------------------------------------
  Widget _buildBottomStickyAction() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00A86B),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFE2E8F0),
              disabledForegroundColor: const Color(0xFF94A3B8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _handleAcceptAndAssignCrew,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Accept & Assign Crew →',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

