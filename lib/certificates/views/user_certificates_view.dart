import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/api_service.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../users/views/widgets/user_certificates_bottom_sheet.dart';

class UserCertificatesView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const UserCertificatesView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<UserCertificatesView> createState() => _UserCertificatesViewState();
}

class _UserCertificatesViewState extends State<UserCertificatesView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  List<Map<String, dynamic>> _allUsersWithCerts = [];
  String _selectedFilter = 'All'; // 'All', 'Certified', 'Missing Certs', 'Expired'
  final Set<String> _expandedUserIds = {};

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final token = widget.user?['token']?.toString();
      final data = await ApiService.fetchUsersWithCertificates(token: token);
      if (mounted) {
        setState(() {
          _allUsersWithCerts = data;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredUsers {
    final query = _searchController.text.trim().toLowerCase();
    return _allUsersWithCerts.where((u) {
      final name = (u['name'] ?? '').toString().toLowerCase();
      final role = (u['role'] ?? '').toString().toLowerCase();
      final company = (u['company'] ?? '').toString().toLowerCase();
      final certs = (u['certificates'] as List?) ?? [];

      final matchesQuery = query.isEmpty ||
          name.contains(query) ||
          role.contains(query) ||
          company.contains(query) ||
          certs.any((c) => (c['name'] ?? '').toString().toLowerCase().contains(query));

      if (!matchesQuery) return false;

      if (_selectedFilter == 'Certified') {
        return certs.isNotEmpty && certs.any((c) => c['is_expired'] != true);
      } else if (_selectedFilter == 'Missing Certs') {
        return certs.isEmpty;
      } else if (_selectedFilter == 'Expired') {
        return certs.any((c) => c['is_expired'] == true);
      }

      return true;
    }).toList();
  }

  void _showAddCertForUser(Map<String, dynamic> u) {
    UserCertificatesBottomSheet.show(
      context,
      userId: u['id'].toString(),
      userName: u['name'].toString(),
      userRole: u['role']?.toString(),
      token: widget.user?['token']?.toString(),
      onCertificatesUpdated: () => _fetchData(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'User Certificates',
        onItemSelected: (item) {
          Navigator.of(context).pop();
          widget.onItemSelected?.call(item);
        },
        onLogout: () {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        },
      ),
      body: Column(
        children: [
          // Navy Top Header (Matching iSafety App Standard)
          Container(
            color: const Color(0xFF09112A),
            width: double.infinity,
            padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 14),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Row 1: Hamburger Menu & iSafety Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                if (widget.onMenuPressed != null) {
                                  widget.onMenuPressed!();
                                } else {
                                  _scaffoldKey.currentState?.openDrawer();
                                }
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
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
                        onPressed: _fetchData,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Divider Line below iSafety
                  Container(
                    height: 1.2,
                    width: double.infinity,
                    color: const Color(0xFF334155),
                  ),
                  const SizedBox(height: 14),

                  // Row 2: (<) Back Button, User Certificates Title, Subtitle
                  Row(
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            if (widget.onBack != null) {
                              widget.onBack!();
                            } else if (Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                          },
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: Color(0xFF1E293B),
                              shape: BoxShape.circle,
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
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'User Certificates',
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          Text(
                            '${_allUsersWithCerts.length} workers registered',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF94A3B8),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Top Search & Filter Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            color: Colors.white,
            child: Column(
              children: [
                // Search Input
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search by worker name, trade, or cert...',
                    hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B), size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18, color: Color(0xFF94A3B8)),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['All', 'Certified', 'Missing Certs', 'Expired'].map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(filter),
                          labelStyle: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected ? Colors.white : const Color(0xFF475569),
                          ),
                          backgroundColor: const Color(0xFFF1F5F9),
                          selectedColor: const Color(0xFF0F172A),
                          showCheckmark: false,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: isSelected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
                            ),
                          ),
                          onSelected: (_) => setState(() => _selectedFilter = filter),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Workers List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFF59E0B)),
                  )
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.workspace_premium_outlined, size: 48, color: Color(0xFF94A3B8)),
                            const SizedBox(height: 12),
                            Text(
                              'No matching workers found',
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF475569),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try adjusting your search or filter criteria',
                              style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF94A3B8)),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final u = filtered[i];
                          final certs = (u['certificates'] as List?) ?? [];
                          final activeCerts = certs.filter((c) => c['is_expired'] != true).toList();
                          final expiredCerts = certs.filter((c) => c['is_expired'] == true).toList();

                          return _buildWorkerCertCard(
                            worker: u,
                            certs: certs,
                            activeCount: activeCerts.length,
                            expiredCount: expiredCerts.length,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkerCertCard({
    required Map<String, dynamic> worker,
    required List<dynamic> certs,
    required int activeCount,
    required int expiredCount,
  }) {
    final workerId = (worker['id'] ?? '').toString();
    final isExpanded = _expandedUserIds.contains(workerId);
    final name = (worker['name'] ?? 'Worker').toString().trim();
    final role = (worker['role'] ?? 'Specialist Worker').toString().trim();
    final company = (worker['company'] ?? 'Internal').toString().trim();

    final initials = name.isNotEmpty
        ? (name.contains(' ')
            ? name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0]).join().toUpperCase()
            : name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase())
        : 'WK';

    Color badgeBg;
    Color badgeText;
    String badgeLabel;

    if (expiredCount > 0) {
      badgeBg = const Color(0xFFFEE2E2);
      badgeText = const Color(0xFFDC2626);
      badgeLabel = '$expiredCount Expired';
    } else if (activeCount > 0) {
      badgeBg = const Color(0xFFD1FAE5);
      badgeText = const Color(0xFF059669);
      badgeLabel = '$activeCount Active';
    } else {
      badgeBg = const Color(0xFFFEF3C7);
      badgeText = const Color(0xFFD97706);
      badgeLabel = 'No Certs';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpanded ? const Color(0xFF0284C7).withValues(alpha: 0.35) : const Color(0xFFE2E8F0),
          width: isExpanded ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (certs.isEmpty) {
              _showAddCertForUser(worker);
            } else {
              setState(() {
                if (isExpanded) {
                  _expandedUserIds.remove(workerId);
                } else {
                  _expandedUserIds.add(workerId);
                }
              });
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Avatar, Name/Role, Status Badge, Expand/Collapse Arrow
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0F172A),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: GoogleFonts.outfit(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: GoogleFonts.outfit(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$role · $company',
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        badgeLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: badgeText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      certs.isEmpty
                          ? Icons.add_circle_outline
                          : (isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded),
                      color: certs.isEmpty ? const Color(0xFFF59E0B) : const Color(0xFF64748B),
                      size: certs.isEmpty ? 18 : 22,
                    ),
                  ],
                ),

                // EXPANDED SECTION (Shown ONLY when user is clicked)
                if (isExpanded && certs.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 10),

                  // Header of expanded section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'CERTIFICATES (${certs.length})',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF64748B),
                          letterSpacing: 0.5,
                        ),
                      ),
                      InkWell(
                        onTap: () => _showAddCertForUser(worker),
                        child: Row(
                          children: [
                            const Icon(Icons.add, size: 14, color: Color(0xFF0284C7)),
                            const SizedBox(width: 2),
                            Text(
                              'Add New',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0284C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Certificates Detailed Cards
                  ...certs.map((c) {
                    final isLifetime = c['is_lifetime'] == true || c['expiry_date'] == null;
                    final isExpired = !isLifetime && c['is_expired'] == true;
                    final issuing = c['issuing_body']?.toString();
                    final grade = c['grade_level']?.toString();
                    final certNo = c['certificate_number']?.toString();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.workspace_premium_outlined,
                                size: 14,
                                color: isExpired
                                    ? const Color(0xFFDC2626)
                                    : (isLifetime ? const Color(0xFF2563EB) : const Color(0xFF059669)),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  c['name'] ?? 'Certificate',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // Badges Wrap (Issuing, Grade, Number)
                          Wrap(
                            spacing: 5,
                            runSpacing: 3,
                            children: [
                              if (issuing != null && issuing.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2FE),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFFBAE6FD)),
                                  ),
                                  child: Text(
                                    issuing,
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0284C7),
                                    ),
                                  ),
                                ),
                              if (grade != null && grade.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFFFDE68A)),
                                  ),
                                  child: Text(
                                    grade,
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                              if (certNo != null && certNo.isNotEmpty)
                                Text(
                                  '#$certNo',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),

                          // Dates Wrap
                          Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isLifetime)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'Lifetime Validity',
                                    style: GoogleFonts.outfit(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF15803D),
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  'Expires: ${c['expiry_date'] ?? 'N/A'}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: isExpired ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                  ),
                                ),
                              if (c['issue_date'] != null)
                                Text(
                                  '· Issued: ${c['issue_date']}',
                                  style: GoogleFonts.outfit(fontSize: 10, color: const Color(0xFF94A3B8)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension _ListFilter<T> on List<T> {
  List<T> filter(bool Function(T) test) => where(test).toList();
}
