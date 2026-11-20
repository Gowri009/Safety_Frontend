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
  final Set<String> _selectedPpe = {};
  final TextEditingController _addPpeController = TextEditingController();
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
      _fetchAiChecklist();
    }
  }

  @override
  void dispose() {
    RealtimeLocationService.instance.currentLocationNotifier.removeListener(_onRealtimeLocationUpdated);
    RealtimeLocationService.instance.isFetchingNotifier.removeListener(_onRealtimeLocationUpdated);
    _locationController.dispose();
    _addPpeController.dispose();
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

  String get _effectiveDescription {
    if (widget.workDescription != null && widget.workDescription!.trim().isNotEmpty) {
      return widget.workDescription!.trim();
    }
    if (_workType.isNotEmpty) {
      final match = ApiService.permitTypes.where(
        (t) => t.title.toLowerCase().trim() == _workType.toLowerCase().trim(),
      );
      if (match.isNotEmpty && match.first.subtitle.trim().isNotEmpty) {
        return match.first.subtitle.trim();
      }
      return '$_workType operations and safety controls';
    }
    return 'Permit operations and safety controls';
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

  String get _workType {
    if (widget.workType != null && widget.workType!.trim().isNotEmpty) {
      return widget.workType!.trim();
    }
    final aiType = widget.initialAiData?['work_type']?.toString();
    if (aiType != null && aiType.trim().isNotEmpty) {
      return aiType.trim();
    }
    return '';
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
        _selectedPpe.addAll(ppe);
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
    final effectiveDesc = widget.workDescription ??
        (_workType.isNotEmpty
            ? '$_workType operations and safety controls'
            : 'Permit operations and safety controls');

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
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd-$mm-${d.year}';
  }

  String _formatTime(TimeOfDay t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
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
          initialPpe: _selectedPpe.isNotEmpty ? _selectedPpe.toList() : _ppeList,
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
                  _isRefreshingAi ? 'Analyzing with AI Model...' : 'AI Analysis Complete',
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
                    _workType.isNotEmpty ? _workType : 'Permit Type',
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
  // 6. WORK PERIOD CARD (Exact 2x2 Grid Matching User Screenshot)
  // ----------------------------------------------------
  Widget _buildWorkPeriodCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'WORK PERIOD',
            style: GoogleFonts.outfit(
              color: const Color(0xFF475569),
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),

          // Row 1: Start Date & Start Time
          Row(
            children: [
              Expanded(
                child: _buildWorkPeriodField(
                  label: 'Start Date',
                  value: _formatDate(_startDate),
                  icon: Icons.calendar_today_outlined,
                  onTap: () => _pickDate(isStart: true),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildWorkPeriodField(
                  label: 'Start Time',
                  value: _formatTime(_startTime),
                  icon: Icons.access_time_rounded,
                  onTap: () => _pickTime(isStart: true),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Row 2: End Date & End Time
          Row(
            children: [
              Expanded(
                child: _buildWorkPeriodField(
                  label: 'End Date',
                  value: _formatDate(_endDate),
                  icon: Icons.calendar_today_outlined,
                  onTap: () => _pickDate(isStart: false),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildWorkPeriodField(
                  label: 'End Time',
                  value: _formatTime(_endTime),
                  icon: Icons.access_time_rounded,
                  onTap: () => _pickTime(isStart: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkPeriodField({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFF59E0B),
                  width: 1.3,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Icon(
                    icon,
                    size: 13.5,
                    color: const Color(0xFF334155),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }


  // ----------------------------------------------------
  // 7. REQUIRED PPE CARD (Direct Tap to Select + Inline Add)
  // ----------------------------------------------------
  void _handleAddCustomPpe(String val) {
    final trimmed = val.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      if (!_ppeList.contains(trimmed)) {
        _ppeList.add(trimmed);
      }
      _selectedPpe.add(trimmed);
      _addPpeController.clear();
    });
  }

  Widget _buildPpeCard() {
    // If _selectedPpe is empty initially, auto-select all current PPE items
    if (_selectedPpe.isEmpty && _ppeList.isNotEmpty) {
      _selectedPpe.addAll(_ppeList);
    }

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
          // Header Row with Title + Count Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.shield_outlined, color: Color(0xFF2563EB), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'REQUIRED PPE',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Text(
                      '${_selectedPpe.length} Selected',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF1D4ED8),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                'Tap to select/unselect',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Chips Wrap with direct tap-to-select
          if (_ppeList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No PPE items yet. Use the input box below to add required PPE.',
                style: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _ppeList.map((ppe) {
                final isSelected = _selectedPpe.contains(ppe);
                return InkWell(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedPpe.remove(ppe);
                      } else {
                        _selectedPpe.add(ppe);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1),
                        width: isSelected ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          size: 15,
                          color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF94A3B8),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ppe,
                          style: GoogleFonts.outfit(
                            color: isSelected ? const Color(0xFF1D4ED8) : const Color(0xFF64748B),
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 14),

          // Simple Input Box to add new PPE item directly
          Container(
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.only(left: 10, right: 4),
            child: Row(
              children: [
                const Icon(Icons.add_moderator_outlined, size: 18, color: Color(0xFF64748B)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _addPpeController,
                    decoration: InputDecoration(
                      hintText: 'Type PPE name & add...',
                      hintStyle: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF94A3B8)),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                    onSubmitted: (val) => _handleAddCustomPpe(val),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: () => _handleAddCustomPpe(_addPpeController.text),
                  child: Text('Add', style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ],
            ),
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

