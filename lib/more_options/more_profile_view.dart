import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'loa/letter_of_appointment_view.dart';
import '../permits/views/ai_permit_generator_view.dart';
import 'documents/document_types_view.dart';
import '../sites/views/sites_view.dart';

class _MoreAppMenuItem {
  final String title;
  final String subtitle;
  final String category;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String? badge;
  final Color? badgeBg;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _MoreAppMenuItem({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    this.badge,
    this.badgeBg,
    this.badgeColor,
    required this.onTap,
  });
}

class MoreProfileView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final ValueChanged<int>? onNavigateTab;
  final VoidCallback? onBack;
  final ValueChanged<String>? onItemSelected;

  const MoreProfileView({
    super.key,
    this.user,
    this.onNavigateTab,
    this.onBack,
    this.onItemSelected,
  });

  @override
  State<MoreProfileView> createState() => _MoreProfileViewState();
}

class _MoreProfileViewState extends State<MoreProfileView> {
  int _selectedSegment = 0; // 0 = Certifications, 1 = Activity Log
  bool _isGridView = true; // Grid option as active default
  String _selectedCategory = 'All';

  String get _username {
    final name = (widget.user?['username'] ?? widget.user?['name'] ?? widget.user?['fullName'] ?? 'User').toString().trim();
    return name.isNotEmpty ? name : 'User';
  }

  String get _staffId {
    if (widget.user != null) {
      final candidates = [
        'employee_code',
        'employeeCode',
        'EmployeeCode',
        'emp_code',
        'empCode',
        'EmpCode',
        'staff_id',
        'staffId',
        'staff_code',
        'staffCode',
        'employee_id',
        'employeeId',
        'EmployeeId',
        'code',
      ];
      for (final key in candidates) {
        final val = widget.user![key];
        if (val != null && val.toString().trim().isNotEmpty) {
          return val.toString().trim();
        }
      }
      for (final entry in widget.user!.entries) {
        final k = entry.key.toLowerCase().replaceAll('_', '');
        if ((k.contains('employeecode') ||
                k.contains('empcode') ||
                k.contains('staffid') ||
                k.contains('staffcode')) &&
            entry.value != null &&
            entry.value.toString().trim().isNotEmpty) {
          return entry.value.toString().trim();
        }
      }
    }
    return '-';
  }

  String get _role {
    final r = (widget.user?['roleName'] ?? widget.user?['SignInRole_Name'] ?? widget.user?['role'] ?? 'Company Admin').toString().trim();
    return r.isNotEmpty ? r : 'Company Admin';
  }

  String get _company {
    final c = (widget.user?['company_name'] ?? widget.user?['company'] ?? widget.user?['employer'] ?? '-').toString().trim();
    return c.isNotEmpty ? c : '-';
  }

  String get _nric {
    final n = (widget.user?['nric'] ?? widget.user?['id_number'] ?? '-').toString().trim();
    return n.isNotEmpty ? n : '-';
  }

  String get _department {
    final d = (widget.user?['department'] ?? widget.user?['dept'] ?? '-').toString().trim();
    return d.isNotEmpty ? d : '-';
  }

  String get _singpassStatus {
    if (widget.user?['singpass_status'] != null) {
      return widget.user!['singpass_status'].toString();
    }
    if (widget.user?['singpass_linked'] == true || widget.user?['is_singpass_verified'] == true) {
      return 'Linked & Verified ✓';
    }
    return 'Not Linked';
  }

  String get _siteAccess {
    final access = (widget.user?['site_access'] ?? widget.user?['locations'] ?? '-').toString().trim();
    return access.isNotEmpty ? access : '-';
  }

  String get _avatarInitials {
    final name = _username.trim();
    final parts = name.split(RegExp(r'[\s_]+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (name.isNotEmpty) {
      return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'U';
  }

  int _getIntMetric(List<String> keys) {
    if (widget.user == null) return 0;
    for (final k in keys) {
      if (widget.user![k] != null) {
        final val = int.tryParse(widget.user![k].toString());
        if (val != null) return val;
      }
    }
    return 0;
  }

  List<String> get _userSkillTags {
    final tags = widget.user?['skills'] ?? widget.user?['qualifications'] ?? widget.user?['tags'];
    if (tags is List) {
      return tags.map((e) => e.toString()).toList();
    }
    return [];
  }

  List<Map<String, dynamic>> get _certificationsList {
    final certs = widget.user?['certifications'];
    if (certs is List) {
      return certs.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  List<Map<String, dynamic>> get _activityLogsList {
    final logs = widget.user?['activity_logs'] ?? widget.user?['logs'];
    if (logs is List) {
      return logs.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final permits = _getIntMetric(['permits_count', 'permits', 'permitsIssued']);
    final scans = _getIntMetric(['safety_scans_count', 'scans', 'safetyScans']);
    final tbts = _getIntMetric(['tbts_count', 'tbts', 'tbtsConducted']);
    final nearMiss = _getIntMetric(['near_miss_count', 'nearMiss', 'nearMissFiled']);

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Navy Section (Header + Hero + Stats)
            Container(
              color: const Color(0xFF09112A),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Row: Back Button + Title + Settings Icon
                      Row(
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: widget.onBack,
                              borderRadius: BorderRadius.circular(22),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF131D38),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF1E293B),
                                    width: 1.2,
                                  ),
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
                          Expanded(
                            child: Text(
                              'My Profile',
                              style: GoogleFonts.outfit(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Settings module', style: GoogleFonts.outfit()),
                                  duration: const Duration(milliseconds: 900),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.settings_outlined,
                              color: Color(0xFF94A3B8),
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Profile Hero (Initials Avatar + Name + Subtitle + Skill Badges)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFFE879F9), Color(0xFFA21CAF)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                _avatarInitials,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _username,
                                  style: GoogleFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                RichText(
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: _role,
                                        style: GoogleFonts.outfit(
                                          color: const Color(0xFFFB7185),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (_company.isNotEmpty && _company != '-') ...[
                                        TextSpan(
                                          text: ' · $_company',
                                          style: GoogleFonts.outfit(
                                            color: const Color(0xFF94A3B8),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Skill Badges (if present)
                                if (_userSkillTags.isNotEmpty)
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _userSkillTags.map((tag) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF1E293B),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFF334155)),
                                        ),
                                        child: Text(
                                          tag,
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // 4 Stat Metric Cards (Dynamic counts, 0 by default)
                      Row(
                        children: [
                          _buildStatCard(count: permits, label: 'Permits\nIssued'),
                          const SizedBox(width: 8),
                          _buildStatCard(count: scans, label: 'Safety\nScans'),
                          const SizedBox(width: 8),
                          _buildStatCard(count: tbts, label: 'TBTs\nConducted'),
                          const SizedBox(width: 8),
                          _buildStatCard(count: nearMiss, label: 'Near-Miss\nFiled'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Main Content Area
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Information Card
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x06000000),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow('Staff ID', _staffId),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('Active role', _role),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('NRIC', _nric),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('Company', _company),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('Department', _department),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('SingPass', _singpassStatus),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        _buildInfoRow('Site Access', _siteAccess),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // ALL MODULES & TOOLS (GRID OPTION)
                  _buildToolsSection(),
                  const SizedBox(height: 18),

                  // Segmented Tabs: Certifications vs Activity Log
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedSegment = 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedSegment == 0 ? const Color(0xFF09112A) : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  'Certifications',
                                  style: GoogleFonts.outfit(
                                    color: _selectedSegment == 0 ? Colors.white : const Color(0xFF64748B),
                                    fontSize: 13.5,
                                    fontWeight: _selectedSegment == 0 ? FontWeight.w800 : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedSegment = 1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedSegment == 1 ? const Color(0xFF09112A) : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  'Activity Log',
                                  style: GoogleFonts.outfit(
                                    color: _selectedSegment == 1 ? Colors.white : const Color(0xFF64748B),
                                    fontSize: 13.5,
                                    fontWeight: _selectedSegment == 1 ? FontWeight.w800 : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Segment Content
                  _selectedSegment == 0
                      ? _buildCertificationsSection()
                      : _buildActivityLogSection(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard({required int count, required String label}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF142038), // Exact dark navy-blue from screenshot
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF1E2F4F).withValues(alpha: 0.65),
            width: 1.1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: const Color(0xFF7E95B8), // Exact soft slate-blue from screenshot
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    final hasCheck = value.contains('✓');
    final isRole = label.toLowerCase().contains('role');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          Expanded(
            child: hasCheck
                ? RichText(
                    textAlign: TextAlign.right,
                    text: TextSpan(
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                      children: [
                        TextSpan(text: value.replaceAll('✓', '').trim()),
                        const TextSpan(text: ' '),
                        const TextSpan(
                          text: '✓',
                          style: TextStyle(
                            color: Color(0xFF16A34A),
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    value,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.outfit(
                      color: isRole ? const Color(0xFFFB7185) : const Color(0xFF0F172A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
    );
  }


  // ---------------------------------------------------------------------------
  // ALL MODULES & TOOLS - GRID / LIST OPTION
  // ---------------------------------------------------------------------------
  Widget _buildToolsSection() {
    final allItems = _getAllMenuItems();
    final filteredItems = _selectedCategory == 'All'
        ? allItems
        : allItems.where((i) => i.category == _selectedCategory).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Row: Section Title + Count Badge + [ ⊞ Grid | ☰ List ] Switcher
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'ALL MODULES & TOOLS',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${allItems.length}',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),

            // View Mode Toggle (Grid vs List)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  _buildViewToggleBtn(
                    icon: Icons.grid_view_rounded,
                    isSelected: _isGridView,
                    onTap: () => setState(() => _isGridView = true),
                  ),
                  _buildViewToggleBtn(
                    icon: Icons.view_list_rounded,
                    isSelected: !_isGridView,
                    onTap: () => setState(() => _isGridView = false),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Horizontal Category Filter Chips: All | Permits | Safety | Incidents | Admin
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildCategoryChip('All', allItems.length),
              _buildCategoryChip('Permits', allItems.where((i) => i.category == 'Permits').length),
              _buildCategoryChip('Administration', allItems.where((i) => i.category == 'Administration').length),
              _buildCategoryChip('Compliance', allItems.where((i) => i.category == 'Compliance').length),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Content: Grid View OR List View
        if (_isGridView)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredItems.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.94,
            ),
            itemBuilder: (context, index) {
              return _buildGridCard(filteredItems[index]);
            },
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x06000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredItems.length,
              separatorBuilder: (_, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, index) {
                final item = filteredItems[index];
                return _buildToolTile(
                  title: item.title,
                  subtitle: item.subtitle,
                  icon: item.icon,
                  iconColor: item.iconColor,
                  iconBg: item.iconBg,
                  badge: item.badge,
                  badgeBg: item.badgeBg,
                  badgeColor: item.badgeColor,
                  onTap: item.onTap,
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildViewToggleBtn({
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 16,
          color: isSelected ? Colors.white : const Color(0xFF64748B),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, int count) {
    final isSelected = _selectedCategory == label;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: () => setState(() => _selectedCategory = label),
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            '$label ($count)',
            style: GoogleFonts.outfit(
              color: isSelected ? Colors.white : const Color(0xFF64748B),
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGridCard(_MoreAppMenuItem item) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Center Column: Icon + Title
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: item.iconBg,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Center(
                      child: Icon(item.icon, color: item.iconColor, size: 22),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                ],
              ),

              // Optional Top-Right Badge
              if (item.badge != null)
                Positioned(
                  top: -4,
                  right: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: item.badgeBg ?? const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (item.badgeColor ?? const Color(0xFFD97706)).withValues(alpha: 0.3),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      item.badge!,
                      style: GoogleFonts.outfit(
                        color: item.badgeColor ?? const Color(0xFFD97706),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

    List<_MoreAppMenuItem> _getAllMenuItems() {
    return [
      _MoreAppMenuItem(
        title: 'Permits to Work',
        subtitle: 'Select Project & Site to Apply',
        category: 'Permits',
        icon: Icons.assignment_outlined,
        iconColor: const Color(0xFF0284C7),
        iconBg: const Color(0xFFE0F2FE),
        onTap: () => widget.onNavigateTab?.call(4),
      ),
      _MoreAppMenuItem(
        title: 'Permit Checklist',
        subtitle: 'AI Safety Checklists & Hot Work Generator',
        category: 'Permits',
        badge: 'AI',
        badgeBg: const Color(0xFFFEF3C7),
        badgeColor: const Color(0xFFD97706),
        icon: Icons.auto_awesome_rounded,
        iconColor: const Color(0xFFF59E0B),
        iconBg: const Color(0xFFFEF3C7),
        onTap: () {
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
      ),
      _MoreAppMenuItem(
        title: 'Projects',
        subtitle: 'Manage client projects & assignments',
        category: 'Administration',
        icon: Icons.domain_outlined,
        iconColor: const Color(0xFF2563EB),
        iconBg: const Color(0xFFEFF6FF),
        onTap: () => widget.onNavigateTab?.call(1),
      ),
      _MoreAppMenuItem(
        title: 'Sites & Locations',
        subtitle: 'Site zones, boundaries & map locations',
        category: 'Administration',
        icon: Icons.location_on_outlined,
        iconColor: const Color(0xFF0D9488),
        iconBg: const Color(0xFFCCFBF1),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SitesView(
                user: widget.user,
                onBack: () => Navigator.of(context).pop(),
              ),
            ),
          );
        },
      ),
      _MoreAppMenuItem(
        title: 'Users & Access',
        subtitle: 'Create users & site assignments',
        category: 'Administration',
        icon: Icons.person_outline_rounded,
        iconColor: const Color(0xFF059669),
        iconBg: const Color(0xFFECFDF5),
        onTap: () => widget.onNavigateTab?.call(2),
      ),
      _MoreAppMenuItem(
        title: 'Subcontractors',
        subtitle: 'Manage vendor companies & workforces',
        category: 'Administration',
        icon: Icons.people_outline_rounded,
        iconColor: const Color(0xFF7C3AED),
        iconBg: const Color(0xFFF5F3FF),
        onTap: () => widget.onNavigateTab?.call(5),
      ),
      _MoreAppMenuItem(
        title: 'Roles & Rights',
        subtitle: 'Role definitions & permission controls',
        category: 'Administration',
        icon: Icons.admin_panel_settings_outlined,
        iconColor: const Color(0xFF0F172A),
        iconBg: const Color(0xFFF1F5F9),
        onTap: () => widget.onNavigateTab?.call(3),
      ),
      _MoreAppMenuItem(
        title: 'Letter of Appt (LOA)',
        subtitle: 'Appointed safety personnel & sign-offs',
        category: 'Compliance',
        icon: Icons.assignment_ind_outlined,
        iconColor: const Color(0xFF9333EA),
        iconBg: const Color(0xFFFAF5FF),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => LetterOfAppointmentView(
                user: widget.user,
                onBack: () => Navigator.of(context).pop(),
                onItemSelected: widget.onItemSelected,
              ),
            ),
          );
        },
      ),
      _MoreAppMenuItem(
        title: 'Document Types',
        subtitle: 'Safety document categories & templates',
        category: 'Compliance',
        icon: Icons.folder_copy_outlined,
        iconColor: const Color(0xFFD97706),
        iconBg: const Color(0xFFFEF3C7),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => DocumentTypesView(
                user: widget.user,
                onBack: () => Navigator.of(context).pop(),
                onItemSelected: widget.onItemSelected,
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _buildToolTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    String? badge,
    Color? badgeBg,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Icon(icon, color: iconColor, size: 22),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF0F172A),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: badgeBg ?? const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              badge,
                              style: GoogleFonts.outfit(
                                color: badgeColor ?? const Color(0xFFD97706),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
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
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF94A3B8),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCertificationsSection() {
    final certs = _certificationsList;
    if (certs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const Icon(Icons.workspace_premium_outlined, color: Color(0xFF94A3B8), size: 36),
            const SizedBox(height: 8),
            Text(
              'No certifications on record',
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Certifications uploaded or verified by compliance will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: certs.map((cert) {
        final title = cert['title'] ?? 'Certificate';
        final issuer = cert['issuer'] ?? 'Authority';
        final status = cert['status'] ?? 'Valid';
        final exp = cert['expiry'] ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFF059669), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      issuer,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '✓ $status',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF16A34A),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (exp.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            'Exp: $exp',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF94A3B8),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildActivityLogSection() {
    final logs = _activityLogsList;
    if (logs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            const Icon(Icons.history_rounded, color: Color(0xFF94A3B8), size: 36),
            const SizedBox(height: 8),
            Text(
              'No recent activity recorded',
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'System actions and permit updates will appear here once connected.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: logs.map((log) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.circle, color: Color(0xFF2563EB), size: 8),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  log['action']?.toString() ?? 'Action',
                  style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

