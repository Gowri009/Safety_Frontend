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
      aiReason: map['ai_reason']?.toString() ?? 'Safety standard verification requirement',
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
  String get _effectiveWorkType =>
      (widget.workType != null && widget.workType!.trim().isNotEmpty)
          ? widget.workType!.trim()
          : '';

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

    // If equipment or JSA checklist items were not provided, fetch dynamically from Gemini AI
    if (_equipmentList.isEmpty || _jsaList.isEmpty) {
      _fetchAiDynamicItems();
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
          _isLoadingAiItems = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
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
    // 1. Check real backend AI-evaluated certificate match score
    final certData = _userCertDataMap[user.id];
    if (certData != null && certData['ai_match_score'] != null) {
      return (certData['ai_match_score'] as num).toInt();
    }

    // 2. Score based on certified status
    final certsList = (certData?['certificates'] as List?) ?? [];
    if (certsList.isNotEmpty) {
      return 90;
    }

    // 3. Uncertified user role scoring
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
          workType: _effectiveWorkType.isNotEmpty ? _effectiveWorkType : widget.workType,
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
                      _effectiveWorkType.isNotEmpty
                          ? '$_effectiveWorkType Permit'
                          : 'Work Permit',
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
    final workType = _effectiveWorkType.isNotEmpty ? _effectiveWorkType : 'Permit';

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
                  'Auto-selected $assignedCount crew member${assignedCount == 1 ? '' : 's'}',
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
  // 2. CREW SELECTION SECTION (Option A: Selected Crew + Modal Sheet)
  // ---------------------------------------------------------------------------
  void _showCrewSelectionSheet() {
    String searchQuery = '';
    int selectedCategoryIndex = 0; // 0 = All, 1 = Internal, 2 = Subcon

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final internalCount = _realUsers
              .where((u) => u.isInternal || u.company.toLowerCase() == 'internal')
              .length;
          final subconCount = _realUsers
              .where((u) => !u.isInternal && u.company.toLowerCase() != 'internal')
              .length;

          final filteredUsers = _realUsers.where((u) {
            // Category filter
            if (selectedCategoryIndex == 1) {
              final isInternal = u.isInternal || u.company.toLowerCase() == 'internal';
              if (!isInternal) return false;
            } else if (selectedCategoryIndex == 2) {
              final isSubcon = !u.isInternal && u.company.toLowerCase() != 'internal';
              if (!isSubcon) return false;
            }

            // Search query filter
            if (searchQuery.trim().isEmpty) return true;
            final q = searchQuery.toLowerCase().trim();
            final name = u.name.toLowerCase();
            final role = u.role.toLowerCase();
            final company = u.company.toLowerCase();
            return name.contains(q) || role.contains(q) || company.contains(q);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.84,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    // Header Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.groups_rounded, color: Color(0xFFD97706), size: 20),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Assign Crew Members',
                                  style: GoogleFonts.outfit(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  '${_assignedUserIds.length} of ${_realUsers.length} workers assigned',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Search Bar
                    Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.search, size: 18, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'Search workers by name, role or trade...',
                                hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                                border: InputBorder.none,
                                isDense: true,
                              ),
                              onChanged: (val) {
                                setModalState(() => searchQuery = val);
                              },
                            ),
                          ),
                          if (searchQuery.isNotEmpty)
                            GestureDetector(
                              onTap: () => setModalState(() => searchQuery = ''),
                              child: const Icon(Icons.clear, size: 16, color: Color(0xFF94A3B8)),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Top Filter Tabs: All | Internal | Subcon
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterTab(
                            label: 'All (${_realUsers.length})',
                            isSelected: selectedCategoryIndex == 0,
                            onTap: () => setModalState(() => selectedCategoryIndex = 0),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterTab(
                            label: 'Internal ($internalCount)',
                            isSelected: selectedCategoryIndex == 1,
                            onTap: () => setModalState(() => selectedCategoryIndex = 1),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterTab(
                            label: 'Subcon ($subconCount)',
                            isSelected: selectedCategoryIndex == 2,
                            onTap: () => setModalState(() => selectedCategoryIndex = 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Scrollable List of All Filtered Workers
                    Expanded(
                      child: filteredUsers.isEmpty
                          ? Center(
                              child: Text(
                                'No matching workers found in this filter',
                                style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filteredUsers.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final user = filteredUsers[idx];
                                final isAssigned = _assignedUserIds.contains(user.id);
                                final matchScore = _getAiMatchScore(user);
                                final isInternal = user.isInternal || user.company.toLowerCase() == 'internal';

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
                                  progressColor = const Color(0xFF059669);
                                } else if (matchScore >= 65) {
                                  progressColor = const Color(0xFFD97706);
                                } else {
                                  progressColor = const Color(0xFFEF4444);
                                }

                                return Container(
                                  decoration: BoxDecoration(
                                    color: isAssigned ? const Color(0xFFFFFBEB) : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isAssigned ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                                      width: isAssigned ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        setState(() {
                                          if (isAssigned) {
                                            _assignedUserIds.remove(user.id);
                                          } else {
                                            _assignedUserIds.add(user.id);
                                          }
                                        });
                                        setModalState(() {});
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        child: Row(
                                          children: [
                                            // Initials Avatar
                                            Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: isAssigned ? const Color(0xFFF59E0B) : const Color(0xFFF1F5F9),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  initials,
                                                  style: GoogleFonts.outfit(
                                                    color: isAssigned ? Colors.white : const Color(0xFF0F172A),
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),

                                            // Name, Role & Score
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    user.name,
                                                    style: GoogleFonts.outfit(
                                                      color: const Color(0xFF0F172A),
                                                      fontSize: 13.5,
                                                      fontWeight: FontWeight.w700,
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
                                                            fontSize: 11.5,
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                        decoration: BoxDecoration(
                                                          color: isInternal ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(
                                                            color: isInternal ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A),
                                                          ),
                                                        ),
                                                        child: Text(
                                                          isInternal ? 'Internal' : 'Subcon',
                                                          style: GoogleFonts.outfit(
                                                            fontSize: 9.5,
                                                            fontWeight: FontWeight.w700,
                                                            color: isInternal ? const Color(0xFF059669) : const Color(0xFFD97706),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFFEFF6FF),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          '${((_userCertDataMap[user.id]?['certificates'] as List?)?.length ?? 0)} Certs',
                                                          style: GoogleFonts.outfit(
                                                            color: const Color(0xFF1D4ED8),
                                                            fontSize: 9.5,
                                                            fontWeight: FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: ClipRRect(
                                                          borderRadius: BorderRadius.circular(2),
                                                          child: LinearProgressIndicator(
                                                            value: matchScore / 100.0,
                                                            backgroundColor: const Color(0xFFE2E8F0),
                                                            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                                                            minHeight: 4,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        '$matchScore%',
                                                        style: GoogleFonts.outfit(
                                                          color: progressColor,
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.w800,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 10),

                                            // Circular Checkbox
                                            Container(
                                              width: 22,
                                              height: 22,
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
                              },
                            ),
                    ),

                    const SizedBox(height: 12),

                    // Done Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F172A),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          'Done (${_assignedUserIds.length} Assigned)',
                          style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterTab({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCrewSelectionSection() {
    final assignedUsers = _realUsers.where((u) => _assignedUserIds.contains(u.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header Row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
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
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Text(
                    '${_assignedUserIds.length} Assigned',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFD97706),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (assignedUsers.isNotEmpty)
              InkWell(
                onTap: _showCrewSelectionSheet,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.edit_outlined, size: 14, color: Color(0xFF2563EB)),
                      const SizedBox(width: 4),
                      Text(
                        'Edit Crew',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF2563EB),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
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
        else ...[
          // Prominent Button to Assign / Manage Crew
          InkWell(
            onTap: _showCrewSelectionSheet,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.group_add_rounded, color: Color(0xFFF59E0B), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _assignedUserIds.isEmpty
                              ? 'Assign Crew Members'
                              : 'Manage Assigned Crew (${_assignedUserIds.length})',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap to browse, search & select qualified workers',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white70, size: 14),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Display ONLY the Assigned Users
          if (assignedUsers.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  const Icon(Icons.person_outline_rounded, color: Color(0xFF94A3B8), size: 28),
                  const SizedBox(height: 8),
                  Text(
                    'No crew members assigned yet',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Tap the button above to assign at least 1 qualified worker.',
                    style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            Column(
              children: assignedUsers.map((user) {
                final score = _getAiMatchScore(user);
                return _buildAssignedUserCard(user: user, matchScore: score);
              }).toList(),
            ),
        ],
      ],
    );
  }

  Widget _buildAssignedUserCard({
    required UserModel user,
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
      progressColor = const Color(0xFF059669);
    } else if (matchScore >= 65) {
      progressColor = const Color(0xFFD97706);
    } else {
      progressColor = const Color(0xFFEF4444);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFF59E0B),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            // Initials Avatar
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: Color(0xFFF59E0B),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  initials,
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Name, Role & Match Score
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

                  // Match Score Row with Progress bar
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Match Score',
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
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Remove Button
            InkWell(
              onTap: () {
                setState(() {
                  _assignedUserIds.remove(user.id);
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.close_rounded, size: 13, color: Color(0xFFDC2626)),
                    const SizedBox(width: 3),
                    Text(
                      'Remove',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFDC2626),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
                'Pre-Selected',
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
          'JSA SAFETY CHECKLIST',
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
                      const TextSpan(text: 'JSA safety requirements based on '),
                      TextSpan(
                        text: _effectiveWorkType.isNotEmpty ? _effectiveWorkType : 'Permit',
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

