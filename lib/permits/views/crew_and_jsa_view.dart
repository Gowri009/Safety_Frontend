import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../users/models/user_model.dart';
import '../../users/views/widgets/user_certificates_bottom_sheet.dart';
import 'permit_summary_view.dart';

class EquipmentItemModel {
  final String id;
  final String name;
  final bool required;
  bool selected;

  EquipmentItemModel({
    required this.id,
    required this.name,
    this.required = false,
    this.selected = false,
  });

  factory EquipmentItemModel.fromMap(Map<String, dynamic> map, int index) {
    return EquipmentItemModel(
      id: map['id']?.toString() ?? 'eq_$index',
      name: map['name']?.toString() ?? 'Equipment Item',
      required: map['required'] == true,
      selected: false, // Default unticked as requested by user
    );
  }
}

class JsaItemModel {
  final String id;
  final String title;
  final String aiReason;
  bool confirmed;

  JsaItemModel({
    required this.id,
    required this.title,
    required this.aiReason,
    this.confirmed = false,
  });

  factory JsaItemModel.fromMap(Map<String, dynamic> map, int index) {
    return JsaItemModel(
      id: map['id']?.toString() ?? 'jsa_$index',
      title: map['title']?.toString() ?? map['text']?.toString() ?? 'JSA Safety Requirement',
      aiReason: map['ai_reason']?.toString() ?? 'AI-required: safety standard verification',
      confirmed: false, // Default unticked as requested by user
    );
  }
}

class CrewAndJsaView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String? projectName;
  final String? projectId;
  final String? siteName;
  final String? siteId;
  final String? shift;
  final String? workLocation;
  final String? workDescription;
  final String? workType;
  final DateTime startDate;
  final TimeOfDay startTime;
  final DateTime endDate;
  final TimeOfDay endTime;
  final List<dynamic>? hazards;
  final List<dynamic>? initialEquipment;
  final List<dynamic>? initialPpe;
  final List<dynamic>? initialJsaItems;
  final VoidCallback? onPermitSubmitted;

  const CrewAndJsaView({
    super.key,
    this.user,
    this.projectName,
    this.projectId,
    this.siteName,
    this.siteId,
    this.shift,
    this.workLocation,
    this.workDescription,
    this.workType,
    required this.startDate,
    required this.startTime,
    required this.endDate,
    required this.endTime,
    this.hazards,
    this.initialEquipment,
    this.initialPpe,
    this.initialJsaItems,
    this.onPermitSubmitted,
  });

  @override
  State<CrewAndJsaView> createState() => _CrewAndJsaViewState();
}

class _CrewAndJsaViewState extends State<CrewAndJsaView> {
  bool _isLoadingUsers = true;
  List<UserModel> _realUsers = [];
  final Set<String> _assignedUserIds = {};
  final Map<String, Map<String, dynamic>> _userCertDataMap = {};

  List<EquipmentItemModel> _equipmentList = [];
  List<JsaItemModel> _jsaList = [];
  List<String> _ppeList = [];

  @override
  void initState() {
    super.initState();
    _initDynamicData();
    _fetchRealUsers();
  }

  bool _isLoadingAiItems = false;

  void _initDynamicData() {
    if (widget.initialEquipment != null && widget.initialEquipment!.isNotEmpty) {
      _equipmentList = widget.initialEquipment!
          .asMap()
          .entries
          .map((e) => EquipmentItemModel.fromMap(
                e.value is Map ? Map<String, dynamic>.from(e.value) : {'name': e.value.toString()},
                e.key,
              ))
          .toList();
    }
    if (widget.initialPpe != null && widget.initialPpe!.isNotEmpty) {
      _ppeList = widget.initialPpe!
          .map((p) => (p is Map ? (p['name'] ?? p['item'] ?? p.toString()) : p.toString()).toString())
          .toList();
    }
    if (widget.initialJsaItems != null && widget.initialJsaItems!.isNotEmpty) {
      _jsaList = widget.initialJsaItems!
          .asMap()
          .entries
          .map((e) => JsaItemModel.fromMap(
                e.value is Map ? Map<String, dynamic>.from(e.value) : {'title': e.value.toString()},
                e.key,
              ))
          .toList();
    }

    // Ensure minimum 8 equipment and 8 PPE items
    _ensureMinimumEquipmentAndPpe();

    // If equipment or JSA checklist items were not provided, fetch dynamically from Gemini AI
    if (_equipmentList.isEmpty || _jsaList.isEmpty) {
      _fetchAiDynamicItems();
    }
  }

  void _ensureMinimumEquipmentAndPpe() {
    final typeLower = (widget.workType ?? '').toLowerCase();
    final descLower = (widget.workDescription ?? '').toLowerCase();

    if (_equipmentList.length < 6) {
      if (typeLower.contains('hot') || typeLower.contains('weld') || descLower.contains('lava')) {
        _equipmentList = [
          EquipmentItemModel(id: 'eq_1', name: 'Welding Machine WM-220 (Calibrated)', required: true, selected: true),
          EquipmentItemModel(id: 'eq_2', name: '4-Gas Atmospheric Detector (O2, LEL, CO, H2S)', required: true, selected: true),
          EquipmentItemModel(id: 'eq_3', name: 'CO2 Fire Extinguisher 9kg x 2', required: true, selected: true),
          EquipmentItemModel(id: 'eq_4', name: 'Fire-Retardant Welding Habitat / Screens x 3', required: true, selected: true),
          EquipmentItemModel(id: 'eq_5', name: 'Full-Body Harness + Double Lanyard', required: true, selected: true),
          EquipmentItemModel(id: 'eq_6', name: 'Local Exhaust Ventilation (LEV) 1.2 m/s', required: false, selected: true),
          EquipmentItemModel(id: 'eq_7', name: 'Heavy-Duty Fiberglass Fire Blanket', required: false, selected: true),
          EquipmentItemModel(id: 'eq_8', name: 'Spark Containment Arrestor & Grounding Clamp', required: false, selected: true),
        ];
      } else if (typeLower.contains('height')) {
        _equipmentList = [
          EquipmentItemModel(id: 'eq_1', name: 'Certified Fall Arrest Harness Kit', required: true, selected: true),
          EquipmentItemModel(id: 'eq_2', name: 'Tool Tethering Lanyards Kit', required: true, selected: true),
          EquipmentItemModel(id: 'eq_3', name: 'Scaffold Tag (Green / Valid)', required: true, selected: true),
          EquipmentItemModel(id: 'eq_4', name: 'Ground Exclusion Barricade Tape & Cones', required: true, selected: true),
          EquipmentItemModel(id: 'eq_5', name: 'Self-Retracting Lifeline (SRL) 15m', required: true, selected: true),
          EquipmentItemModel(id: 'eq_6', name: 'MEWP Platform / Scissor Lift (Inspected)', required: false, selected: true),
          EquipmentItemModel(id: 'eq_7', name: 'Digital Anemometer (Wind Speed Monitor)', required: false, selected: true),
          EquipmentItemModel(id: 'eq_8', name: 'Emergency Rescue Descent Device Kit', required: false, selected: true),
        ];
      } else {
        _equipmentList = [
          EquipmentItemModel(id: 'eq_1', name: 'Standard Certified First Aid Kit', required: true, selected: true),
          EquipmentItemModel(id: 'eq_2', name: 'Warning Tape & Safety Signage Board', required: true, selected: true),
          EquipmentItemModel(id: 'eq_3', name: 'Underground Cable & Pipe Locator (CAT & Genny)', required: true, selected: true),
          EquipmentItemModel(id: 'eq_4', name: 'Trench Shoring Box & Hydraulic Shields', required: true, selected: true),
          EquipmentItemModel(id: 'eq_5', name: 'Submersible Dewatering Water Pump & Hose', required: false, selected: true),
          EquipmentItemModel(id: 'eq_6', name: 'Atmospheric Gas Monitor (LEL, O2, CO)', required: false, selected: true),
          EquipmentItemModel(id: 'eq_7', name: 'Perimeter Safety Guardrails & Mesh Cones', required: false, selected: true),
          EquipmentItemModel(id: 'eq_8', name: 'Emergency Eyewash Station & Spill Kit', required: false, selected: true),
        ];
      }
    }

    if (_ppeList.length < 6) {
      if (typeLower.contains('hot') || typeLower.contains('weld') || descLower.contains('lava')) {
        _ppeList = [
          'Full-face thermal welding shield (Shade 11 min)',
          'FR coverall (EN ISO 11612)',
          'Leather welding gloves',
          'Safety boots S3',
          'Ear protection (85 dB+)',
          'P2 Respirator',
          'High-temperature leather spats / apron',
          'Safety helmet with heat deflection visor',
        ];
      } else if (typeLower.contains('height')) {
        _ppeList = [
          'Full-body fall arrest harness (EN 361)',
          'Double elasticated lanyard with shock absorber (EN 355)',
          'Safety helmet with 4-point chin strap (EN 397)',
          'Anti-slip safety boots S3',
          'Tool tethering wrist lanyards',
          'High-visibility reflective vest (Class 2)',
          'Anti-cut safety gloves (Level 5)',
          'UV protection safety glasses (EN 166)',
        ];
      } else {
        _ppeList = [
          'Industrial safety helmet (EN 397)',
          'High-visibility reflective vest (Class 2)',
          'Steel-toe puncture-resistant boots S3',
          'Cut-resistant safety gloves (Level 4)',
          'Impact safety spectacles (EN 166)',
          'FFP2 dust respirator mask',
          'Hearing protection ear plugs (85 dB+)',
          'Heavy-duty work trousers with knee pads',
        ];
      }
    }
  }

  Future<void> _fetchAiDynamicItems() async {
    setState(() => _isLoadingAiItems = true);
    try {
      final token = widget.user?['token']?.toString();
      final data = await ApiService.generatePermitChecklist(
        workType: widget.workType ?? 'General Work',
        location: widget.workLocation ?? widget.siteName ?? '',
        shift: widget.shift ?? 'Day Shift',
        description: widget.workDescription ?? '',
        token: token,
      );

      if (mounted) {
        setState(() {
          if (data != null) {
            if (_equipmentList.isEmpty && data['equipment'] is List) {
              _equipmentList = (data['equipment'] as List)
                  .asMap()
                  .entries
                  .map((e) => EquipmentItemModel.fromMap(
                        e.value is Map ? Map<String, dynamic>.from(e.value) : {'name': e.value.toString()},
                        e.key,
                      ))
                  .toList();
            }
            if (_ppeList.isEmpty && data['ppe'] is List) {
              _ppeList = (data['ppe'] as List).map((p) => p.toString()).toList();
            }
            if (_jsaList.isEmpty && data['jsa_items'] is List) {
              _jsaList = (data['jsa_items'] as List)
                  .asMap()
                  .entries
                  .map((e) => JsaItemModel.fromMap(
                        e.value is Map ? Map<String, dynamic>.from(e.value) : {'title': e.value.toString()},
                        e.key,
                      ))
                  .toList();
            }
          }
          _ensureMinimumEquipmentAndPpe();
          _isLoadingAiItems = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _ensureMinimumEquipmentAndPpe();
          _isLoadingAiItems = false;
        });
      }
    }
  }

  Future<void> _fetchRealUsers() async {
    try {
      final token = widget.user?['token']?.toString();
      final usersFuture = ApiService.fetchUsers(token: token, limit: 50, forceRefresh: true);
      final certUsersFuture = ApiService.fetchUsersWithCertificates(
        workType: widget.workType,
        token: token,
      );

      final results = await Future.wait([usersFuture, certUsersFuture]);
      final users = results[0] as List<UserModel>;
      final certUsers = results[1] as List<Map<String, dynamic>>;

      if (mounted) {
        setState(() {
          _userCertDataMap.clear();
          for (final cu in certUsers) {
            final uid = cu['id']?.toString() ?? '';
            if (uid.isNotEmpty) {
              _userCertDataMap[uid] = cu;
            }
          }

          // Exclude Super Admin completely from crew selection
          _realUsers = users
              .where((u) =>
                  u.isActive &&
                  !u.isSuperAdmin &&
                  !u.role.toLowerCase().contains('superadmin') &&
                  !u.role.toLowerCase().contains('super admin'))
              .toList();

          // Sort real users by highest AI match score for the selected work type
          _realUsers.sort((a, b) {
            final scoreA = _getAiMatchScore(a);
            final scoreB = _getAiMatchScore(b);
            if (scoreB != scoreA) {
              return scoreB.compareTo(scoreA);
            }
            final certsA = (_userCertDataMap[a.id]?['certificates'] as List?)?.length ?? 0;
            final certsB = (_userCertDataMap[b.id]?['certificates'] as List?)?.length ?? 0;
            if (certsB != certsA) {
              return certsB.compareTo(certsA);
            }
            return a.name.compareTo(b.name);
          });

          // Pre-assign top 2 recommended workers (matches Image 2: "2 assigned")
          _assignedUserIds.clear();
          if (_realUsers.isNotEmpty) {
            _assignedUserIds.add(_realUsers[0].id);
          }
          if (_realUsers.length > 1) {
            _assignedUserIds.add(_realUsers[1].id);
          }

          _isLoadingUsers = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingUsers = false);
      }
    }
  }

  int _getAiMatchScore(UserModel user) {
    // 1. Check real database certificate match first (Evaluated by backend with 99% for certified workers)
    final certData = _userCertDataMap[user.id];
    if (certData != null && certData['ai_match_score'] != null) {
      return (certData['ai_match_score'] as num).toInt();
    }

    // 2. Client-side evaluation fallback if offline
    final wt = (widget.workType ?? 'Hot Work').toLowerCase();
    final certsList = (certData?['certificates'] as List?) ?? [];

    if (certsList.isNotEmpty) {
      bool domainMatched = false;
      for (final c in certsList) {
        final cMap = c is Map<String, dynamic> ? c : <String, dynamic>{};
        final cName = (cMap['name'] ?? cMap['certificate_name'] ?? '').toString().toLowerCase();
        final cCat = (cMap['category'] ?? '').toString().toLowerCase();

        if (wt.contains('height') || wt.contains('scaffold') || wt.contains('roof')) {
          if (cName.contains('height') || cName.contains('scaffold') || cName.contains('wah') || cName.contains('fall')) {
            domainMatched = true;
            break;
          }
        } else if (wt.contains('hot') || wt.contains('weld') || wt.contains('grind')) {
          if (cName.contains('hot') || cName.contains('weld') || cName.contains('cutting') || cName.contains('flame')) {
            domainMatched = true;
            break;
          }
        } else if (wt.contains('confined') || wt.contains('tank')) {
          if (cName.contains('confined') || cName.contains('gas') || cName.contains('tester') || cName.contains('space')) {
            domainMatched = true;
            break;
          }
        } else if (wt.contains('elect') || wt.contains('loto')) {
          if (cName.contains('elect') || cName.contains('voltage') || cName.contains('switchboard') || cName.contains('lew')) {
            domainMatched = true;
            break;
          }
        } else if (wt.contains('lift') || wt.contains('crane') || wt.contains('rigg')) {
          if (cName.contains('lift') || cName.contains('crane') || cName.contains('rigger') || cName.contains('signalman')) {
            domainMatched = true;
            break;
          }
        }

        if (cName.contains(wt) || wt.contains(cName) || cCat.contains(wt) || wt.contains(cCat)) {
          domainMatched = true;
          break;
        }
      }

      if (domainMatched) return 99;
      return 75; // Certified worker in another domain
    }

    // 3. User has NO certificates: cap strictly below certified workers
    final role = '${user.role} ${user.signinRoleName ?? ''} ${user.company}'.toLowerCase();
    if (role.contains('supervisor') || role.contains('engineer') || role.contains('safety') || role.contains('officer')) {
      return 60;
    }
    return 45;
  }

  Future<void> _handleSubmitPermit() async {
    final unconfirmedCount = _jsaList.where((item) => !item.confirmed).length;
    if (unconfirmedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please confirm all remaining $unconfirmedCount JSA items before submitting.',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_assignedUserIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please assign at least 1 crew member.',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final assignedCrewList = _realUsers
        .where((u) => _assignedUserIds.contains(u.id))
        .map((u) => {
              'id': u.id,
              'name': u.name,
              'role': u.role,
              'company': u.company,
              'ai_score': _getAiMatchScore(u),
            })
        .toList();

    final selectedEquipment = _equipmentList
        .where((e) => e.selected)
        .map((e) => {
              'id': e.id,
              'name': e.name,
              'required': e.required,
            })
        .toList();

    final confirmedJsa = _jsaList
        .map((j) => {
              'id': j.id,
              'title': j.title,
              'ai_reason': j.aiReason,
              'confirmed': j.confirmed,
            })
        .toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PermitSummaryView(
          user: widget.user,
          projectName: widget.projectName,
          projectId: widget.projectId,
          siteName: widget.siteName ?? widget.workLocation,
          siteId: widget.siteId,
          workLocation: widget.workLocation ?? widget.siteName,
          workDescription: widget.workDescription,
          workType: widget.workType,
          startDate: widget.startDate,
          startTime: widget.startTime,
          endDate: widget.endDate,
          endTime: widget.endTime,
          shift: widget.shift,
          hazards: widget.hazards,
          equipment: selectedEquipment.isNotEmpty
              ? selectedEquipment
              : _equipmentList.map((e) => {'id': e.id, 'name': e.name, 'required': e.required}).toList(),
          ppe: _ppeList,
          jsaList: confirmedJsa,
          assignedCrew: assignedCrewList,
          availableUsers: _realUsers,
          onPermitSubmitted: widget.onPermitSubmitted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unconfirmedJsa = _jsaList.where((item) => !item.confirmed).length;
    final totalJsa = _jsaList.length;
    final confirmedJsa = totalJsa - unconfirmedJsa;
    final bool canFinalize = unconfirmedJsa == 0 && _assignedUserIds.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // 1. Top Navy Header (Matching Screenshots)
          _buildTopNavyHeader(),

          // 2. Main Scrollable Content
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              children: [
                // TOP AI BANNER (Matching User Screenshot)
                _buildAiTopBanner(),

                // SECTION 1: CREW SELECTION
                _buildCrewSelectionSection(),
                const SizedBox(height: 20),

                // SECTION 2: EQUIPMENT
                _buildEquipmentSection(),
                const SizedBox(height: 20),

                // SECTION 3: AI-GENERATED JSA CHECKLIST
                _buildJsaChecklistSection(confirmedCount: confirmedJsa, totalCount: totalJsa),
              ],
            ),
          ),
        ],
      ),

      // Single Unified Bottom Navigation Bar with Confirmation Button (Prevents bottom pixel overflow)
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 4,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildBottomActionBar(
              unconfirmedCount: unconfirmedJsa,
              canFinalize: canFinalize,
            ),
            _buildBottomNav(),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. TOP NAVY HEADER
  // ---------------------------------------------------------------------------
  Widget _buildTopNavyHeader() {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            children: [
              // Back Button (Circle with '<' icon)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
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
                      'Crew & JSA',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'AI Recommended · ${widget.workType ?? 'Hot Work'} Permit',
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
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // AI AUTO-SELECTED BANNER (Matching User Uploaded Image)
  // ---------------------------------------------------------------------------
  Widget _buildAiTopBanner() {
    final assignedCount = _assignedUserIds.length;
    final workType = widget.workType ?? 'Hot Work';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Lightning bolt icon
          const Icon(
            Icons.bolt_rounded,
            color: Color(0xFFF59E0B),
            size: 26,
          ),
          const SizedBox(width: 12),

          // Title & Subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'AI auto-selected $assignedCount crew member${assignedCount == 1 ? '' : 's'}',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Based on certifications required for $workType permit',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Refresh button
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                _fetchRealUsers();
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: const Center(
                  child: Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF94A3B8),
                    size: 18,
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
  // 2. CREW SELECTION SECTION (Matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildCrewSelectionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'CREW SELECTION',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            Text(
              '${_assignedUserIds.length} assigned',
              style: GoogleFonts.outfit(
                color: const Color(0xFFD97706),
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_isLoadingUsers)
          Container(
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            child: const CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 2.5),
          )
        else if (_realUsers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Text(
                'No active users found in company directory',
                style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13),
              ),
            ),
          )
        else
          Column(
            children: _realUsers.map((user) {
              final isAssigned = _assignedUserIds.contains(user.id);
              final score = _getAiMatchScore(user);
              return _buildUserCard(user: user, isAssigned: isAssigned, matchScore: score);
            }).toList(),
          ),
      ],
    );
  }

  Widget _buildUserCard({
    required UserModel user,
    required bool isAssigned,
    required int matchScore,
  }) {
    final cleanName = user.name.trim();
    final String initials;
    if (cleanName.contains(' ')) {
      initials = cleanName
          .split(RegExp(r'\s+'))
          .where((p) => p.isNotEmpty)
          .take(2)
          .map((p) => p[0])
          .join()
          .toUpperCase();
    } else if (cleanName.length >= 2) {
      initials = cleanName.substring(0, 2).toUpperCase();
    } else if (cleanName.isNotEmpty) {
      initials = cleanName.toUpperCase();
    } else {
      initials = 'US';
    }

    Color progressColor;
    if (matchScore >= 85) {
      progressColor = const Color(0xFF059669); // Green
    } else if (matchScore >= 65) {
      progressColor = const Color(0xFFD97706); // Orange
    } else {
      progressColor = const Color(0xFFEF4444); // Red
    }

    Color avatarBg;
    if (matchScore >= 95) {
      avatarBg = const Color(0xFFF59E0B);
    } else if (matchScore >= 85) {
      avatarBg = const Color(0xFFEA580C);
    } else if (matchScore >= 65) {
      avatarBg = const Color(0xFFFEF3C7);
    } else {
      avatarBg = const Color(0xFFFEE2E2);
    }

    final avatarTextColor = matchScore >= 85 ? Colors.white : const Color(0xFF0F172A);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isAssigned ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
          width: isAssigned ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              if (isAssigned) {
                _assignedUserIds.remove(user.id);
              } else {
                _assignedUserIds.add(user.id);
              }
            });
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Initials Avatar
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: avatarBg,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      initials,
                      style: GoogleFonts.outfit(
                        color: avatarTextColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name, Role & AI Match Score Bar
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.name,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.role == 'User' ? (user.company.isNotEmpty ? user.company : 'Specialist Worker') : user.role,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              UserCertificatesBottomSheet.show(
                                context,
                                userId: user.id,
                                userName: user.name,
                                userRole: user.role,
                                token: widget.user?['token']?.toString(),
                                onCertificatesUpdated: () => _fetchRealUsers(),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFBFDBFE)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.workspace_premium_outlined, size: 11, color: Color(0xFF2563EB)),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${((_userCertDataMap[user.id]?['certificates'] as List?)?.length ?? 0)} Certs',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF1D4ED8),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // AI Match Score Row with Progress bar
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Match Score',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                    value: matchScore / 100.0,
                                    backgroundColor: const Color(0xFFE2E8F0),
                                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                                    minHeight: 5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$matchScore%',
                                style: GoogleFonts.outfit(
                                  color: progressColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (_userCertDataMap[user.id]?['ai_reasons'] is List &&
                              (_userCertDataMap[user.id]!['ai_reasons'] as List).isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.auto_awesome, size: 10, color: Color(0xFF8B5CF6)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    (_userCertDataMap[user.id]!['ai_reasons'] as List).first.toString(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF64748B),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Right Checkbox (Down arrow removed per user request)
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isAssigned ? const Color(0xFFF59E0B) : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isAssigned ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                      width: 1.5,
                    ),
                  ),
                  child: isAssigned
                      ? const Center(
                          child: Icon(Icons.check, size: 14, color: Colors.white),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. EQUIPMENT SECTION (Matching Image 3)
  // ---------------------------------------------------------------------------
  Widget _buildEquipmentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row with AI Pre-Selected Pill
        Row(
          children: [
            Text(
              'EQUIPMENT',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Text(
                'AI Pre-Selected',
                style: GoogleFonts.outfit(
                  color: const Color(0xFFD97706),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_isLoadingAiItems)
          Container(
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            child: const CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 2.5),
          )
        else if (_equipmentList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Text(
                'No equipment items returned by AI',
                style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13),
              ),
            ),
          )
        else
          Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: List.generate(_equipmentList.length, (index) {
              final eq = _equipmentList[index];
              final isLast = index == _equipmentList.length - 1;

              return Column(
                children: [
                  InkWell(
                    onTap: () {
                      setState(() {
                        eq.selected = !eq.selected;
                      });
                    },
                    borderRadius: BorderRadius.vertical(
                      top: index == 0 ? const Radius.circular(14) : Radius.zero,
                      bottom: isLast ? const Radius.circular(14) : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          // Square Checkbox
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: eq.selected ? const Color(0xFFF59E0B) : Colors.white,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: eq.selected ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                                width: 1.5,
                              ),
                            ),
                            child: eq.selected
                                ? const Center(
                                    child: Icon(Icons.check, size: 14, color: Colors.white),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),

                          // Name
                          Expanded(
                            child: Text(
                              eq.name,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF0F172A),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          // Required Pink Pill Badge
                          if (eq.required) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Required',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFFEF4444),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (!isLast) const Divider(color: Color(0xFFF1F5F9), height: 1),
                ],
              );
            }),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. AI-GENERATED JSA CHECKLIST SECTION (Matching Image 1 & 4)
  // ---------------------------------------------------------------------------
  Widget _buildJsaChecklistSection({required int confirmedCount, required int totalCount}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header
        Text(
          'AI-GENERATED JSA CHECKLIST',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),

        // Blue Info Box with Diamond Icon
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDBEAFE)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(Icons.diamond_rounded, color: Color(0xFF2563EB), size: 14),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF1E40AF),
                      fontSize: 12,
                      height: 1.4,
                    ),
                    children: [
                      const TextSpan(text: 'JSA items were generated by AI based on '),
                      TextSpan(
                        text: widget.workType ?? 'Hot Work',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const TextSpan(
                        text: ' permit type, site conditions, and MOM WSH regulations. Verify each before signing off.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_isLoadingAiItems)
          Container(
            padding: const EdgeInsets.all(24),
            alignment: Alignment.center,
            child: const CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 2.5),
          )
        else if (_jsaList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Center(
              child: Text(
                'No JSA checklist items returned by AI',
                style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13),
              ),
            ),
          )
        else
          // JSA Items List
          Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            children: List.generate(_jsaList.length, (index) {
              final jsa = _jsaList[index];
              final isLast = index == _jsaList.length - 1;

              return Column(
                children: [
                  InkWell(
                    onTap: () {
                      setState(() {
                        jsa.confirmed = !jsa.confirmed;
                      });
                    },
                    borderRadius: BorderRadius.vertical(
                      top: index == 0 ? const Radius.circular(14) : Radius.zero,
                      bottom: isLast ? const Radius.circular(14) : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Circular Checkbox
                          Container(
                            width: 22,
                            height: 22,
                            margin: const EdgeInsets.only(top: 2),
                            decoration: BoxDecoration(
                              color: jsa.confirmed ? const Color(0xFF059669) : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: jsa.confirmed ? const Color(0xFF059669) : const Color(0xFFCBD5E1),
                                width: 1.5,
                              ),
                            ),
                            child: jsa.confirmed
                                ? const Center(
                                    child: Icon(Icons.check, size: 14, color: Colors.white),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),

                          // Title and AI Subtitle
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  jsa.title,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  jsa.aiReason,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF2563EB),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isLast) const Divider(color: Color(0xFFF1F5F9), height: 1),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        // Counter: "0/8 items confirmed"
        Center(
          child: Text(
            '$confirmedCount/$totalCount items confirmed',
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. BOTTOM ACTION BAR (Matching Screenshots)
  // ---------------------------------------------------------------------------
  Widget _buildBottomActionBar({
    required int unconfirmedCount,
    required bool canFinalize,
  }) {
    String buttonText;
    Color buttonColor;
    Color textColor;

    if (unconfirmedCount > 0) {
      buttonText = 'Confirm $unconfirmedCount remaining JSA items';
      buttonColor = const Color(0xFFCBD5E1); // Disabled light grey
      textColor = const Color(0xFF475569);
    } else if (_assignedUserIds.isEmpty) {
      buttonText = 'Assign at least 1 crew member';
      buttonColor = const Color(0xFFCBD5E1);
      textColor = const Color(0xFF475569);
    } else {
      buttonText = 'Submit Permit & Finalize Crew';
      buttonColor = const Color(0xFF059669); // Solid Green
      textColor = Colors.white;
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SizedBox(
        width: double.infinity,
        height: 46,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: buttonColor,
              foregroundColor: textColor,
              disabledBackgroundColor: const Color(0xFFCBD5E1),
              disabledForegroundColor: const Color(0xFF64748B),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: !canFinalize ? null : _handleSubmitPermit,
            child: Text(
              buttonText,
              style: GoogleFonts.outfit(
                color: textColor,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
    );
  }

  // ---------------------------------------------------------------------------
  // 6. BOTTOM NAVIGATION (Matching Image bottom tab bar)
  // ---------------------------------------------------------------------------
  Widget _buildBottomNav() {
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
            _buildNavItem(icon: Icons.home_outlined, label: 'Home', isActive: false),
            _buildNavItem(icon: Icons.domain_outlined, label: 'Projects', isActive: false),
            _buildNavItem(icon: Icons.person_outline, label: 'Users', isActive: false),
            _buildNavItem(icon: Icons.groups_outlined, label: 'Subcons', isActive: false),
            _buildNavItem(icon: Icons.grid_view_rounded, label: 'More', isActive: true),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required bool isActive,
  }) {
    final color = isActive ? const Color(0xFFE11D48) : const Color(0xFF64748B);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.outfit(
            color: color,
            fontSize: 11,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

