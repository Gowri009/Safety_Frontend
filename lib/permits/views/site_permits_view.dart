import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../projects/models/project_model.dart';
import '../../services/api_service.dart';
import 'ai_permit_generator_view.dart';

class SitePermitsView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final ProjectModel project;
  final ProjectSiteItem site;
  final ValueChanged<String>? onItemSelected;
  final VoidCallback? onBack;

  const SitePermitsView({
    super.key,
    required this.project,
    required this.site,
    this.user,
    this.onItemSelected,
    this.onBack,
  });

  @override
  State<SitePermitsView> createState() => _SitePermitsViewState();
}

class _SitePermitsViewState extends State<SitePermitsView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<Map<String, dynamic>> _permits = [];
  String? _errorMessage;

  String? get _token => widget.user?['token']?.toString();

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

  bool _isFetchingPermits = false;

  @override
  void initState() {
    super.initState();
    // Instantly show cached permits with ZERO wait
    _permits = ApiService.getSitePermits(
      projectName: widget.project.name,
      siteName: widget.site.name,
      siteId: widget.site.siteId,
    );

    _loadPermits();
    ApiService.permitsNotifier.addListener(_onPermitsChanged);
  }

  @override
  void dispose() {
    ApiService.permitsNotifier.removeListener(_onPermitsChanged);
    super.dispose();
  }

  void _onPermitsChanged() {
    if (!mounted) return;
    _loadPermits();
  }

  Future<void> _loadPermits() async {
    if (!mounted || _isFetchingPermits) return;
    _isFetchingPermits = true;

    try {
      // 1. Fetch remote permits from backend filtered by this site
      final curSiteId = widget.site.siteId.trim();
      final curSiteName = widget.site.name.toLowerCase().trim();

      final allRemote = await ApiService.fetchPermits(
        token: _token,
        siteId: curSiteId.isNotEmpty ? curSiteId : null,
      );

      final remoteList = allRemote.where((p) {
        final sId = (p['site_id'] ?? '').toString().trim();
        final sName = (p['site_name'] ?? p['site'] ?? '').toString().toLowerCase().trim();

        // 1. Strict site ID match if both IDs present
        if (curSiteId.isNotEmpty && sId.isNotEmpty) {
          return sId == curSiteId;
        }

        // 2. If permit belongs to another site ID, reject!
        if (curSiteId.isNotEmpty && sId.isNotEmpty && sId != curSiteId) {
          return false;
        }

        // 3. Exact site name match
        if (curSiteName.isNotEmpty && sName.isNotEmpty) {
          return sName == curSiteName;
        }

        return false;
      }).toList();

      // 2. Fetch locally issued permits strictly for this site
      final localList = ApiService.getSitePermits(
        projectName: widget.project.name,
        siteName: widget.site.name,
        siteId: widget.site.siteId,
      );

      // Merge and deduplicate strictly: API remote permits are primary
      final combined = <Map<String, dynamic>>[];
      final seenIds = <String>{};

      for (final p in remoteList) {
        final id = (p['permit_id'] ?? p['id'] ?? p['_id'] ?? p['permit_number'] ?? '').toString();
        if (id.isNotEmpty) seenIds.add(id);
        combined.add(Map<String, dynamic>.from(p));
      }

      for (final p in localList) {
        final id = (p['permit_id'] ?? p['id'] ?? p['_id'] ?? p['permit_number'] ?? '').toString();
        if (id.isNotEmpty && seenIds.contains(id)) {
          continue; // Already loaded from API
        }
        if (id.isNotEmpty) seenIds.add(id);
        combined.add(Map<String, dynamic>.from(p));
      }

      if (!mounted) return;
      setState(() {
        _permits = combined;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_permits.isEmpty) {
          _errorMessage = 'Failed to load permits for this site.';
        }
      });
    } finally {
      if (mounted) _isFetchingPermits = false;
    }
  }

  void _navigateToCreatePermit() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AiPermitGeneratorView(
          user: widget.user,
          preselectedProject: widget.project.name,
          preselectedProjectId: widget.project.id,
          preselectedSite: widget.site.name,
          preselectedSiteId: widget.site.siteId,
          onItemSelected: widget.onItemSelected,
        ),
      ),
    ).then((_) {
      _loadPermits();
    });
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
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Navy Top Header with [≡] iSafety and Back button, Plus (+) button
          _buildTopHeader(),

          // Body: Loading, Empty state, or Permits list
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
      bottomNavigationBar: _permits.isNotEmpty ? _buildStickyBottomBar() : null,
    );
  }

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

              // Row 2: (<) Site Name, Project Name · Site Permits  (+)
              Row(
                children: [
                  // Back Button
                  GestureDetector(
                    onTap: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF334155),
                          width: 1,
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
                  const SizedBox(width: 14),

                  // Title & Subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.site.name,
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.project.name} · Site Permits',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),

                  // Plus (+) button on top right to add new permit
                  GestureDetector(
                    onTap: _navigateToCreatePermit,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF334155),
                          width: 1,
                        ),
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
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    // If we have permits, show them immediately with 0 delay!
    if (_permits.isNotEmpty) {
      return RefreshIndicator(
        onRefresh: _loadPermits,
        color: const Color(0xFF09112A),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
          itemCount: _permits.length,
          itemBuilder: (context, index) {
            final permit = _permits[index];
            return _buildPermitCard(permit);
          },
        ),
      );
    }

    if (_errorMessage != null && _permits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: Color(0xFFEF4444),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09112A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: _loadPermits,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text('Retry', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      );
    }

    // EMPTY STATE:
    // User requested: "site screen new permit buotton venam no permits nu mattum pthum size kojom kammi pannu"
    if (_permits.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF09112A).withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Compact Document Icon Badge
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFBFDBFE),
                      width: 1.2,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.assignment_outlined,
                      size: 24,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Compact Title
                Text(
                  'No Permits',
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // LIST OF PERMITS (When permits are issued)
    return RefreshIndicator(
      onRefresh: _loadPermits,
      color: const Color(0xFF09112A),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
        itemCount: _permits.length,
        itemBuilder: (context, index) {
          final permit = _permits[index];
          return _buildPermitCard(permit);
        },
      ),
    );
  }

  String get _currentUserName {
    final raw = widget.user?['fullName'] ??
        widget.user?['name'] ??
        widget.user?['username'] ??
        widget.user?['email']?.toString().split('@').first;
    if (raw != null && raw.toString().trim().isNotEmpty) {
      return raw.toString().trim();
    }
    return 'Admin';
  }

  Widget _buildPermitCard(Map<String, dynamic> permit) {
    final permitNumber = (permit['permit_number'] ?? permit['reference'] ?? permit['id'] ?? 'PTW').toString();
    final workType = (permit['work_type'] ?? permit['title'] ?? 'General Work').toString();
    final status = (permit['status'] ?? 'Pending Approval').toString();
    final shift = (permit['shift'] ?? 'Morning Shift').toString();
    final siteName = (permit['site_name'] ?? permit['location'] ?? widget.site.name).toString();
    final projectName = (permit['project_name'] ?? widget.project.name).toString();
    final projectId = (permit['project_id'] ?? widget.project.id).toString();
    String applicant = (permit['applicant_name'] ?? permit['submitted_by'] ?? '').toString().trim();
    if (applicant.isEmpty || applicant.toLowerCase().contains('alex tan') || applicant.toLowerCase().contains('safety officer') || applicant.toLowerCase().contains('authorized')) {
      applicant = _currentUserName;
    }

    // Determine status badge colors
    Color statusBg = const Color(0xFFFEF3C7);
    Color statusText = const Color(0xFFD97706);
    if (status.toLowerCase().contains('approv')) {
      statusBg = const Color(0xFFD1FAE5);
      statusText = const Color(0xFF059669);
    } else if (status.toLowerCase().contains('reject')) {
      statusBg = const Color(0xFFFEE2E2);
      statusText = const Color(0xFFDC2626);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF09112A).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            _showPermitDetailsSheet(permit);
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Permit Code & Status Badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        permitNumber,
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF2563EB),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        status,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Row 2: Work Type
                Text(
                  workType,
                  style: GoogleFonts.outfit(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 6),

                // Row 3: Project & Project ID
                Row(
                  children: [
                    const Icon(Icons.business_rounded, size: 13, color: Color(0xFF64748B)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '$projectName · Project ID: $projectId',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: const Color(0xFF475569),
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Row 4: Site Name
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF2563EB)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Site: $siteName',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: const Color(0xFF2563EB),
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Row 5: Shift
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 13, color: Color(0xFF64748B)),
                    const SizedBox(width: 4),
                    Text(
                      shift,
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16, color: Color(0xFFF1F5F9)),

                // Row 6: Applicant & Details chevron
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person_outline_rounded, size: 14, color: Color(0xFF94A3B8)),
                        const SizedBox(width: 4),
                        Text(
                          'Applicant: $applicant',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF0F172A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Color(0xFF94A3B8),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStickyBottomBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF09112A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _navigateToCreatePermit,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(
              'New Permit',
              style: GoogleFonts.outfit(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showPermitDetailsSheet(Map<String, dynamic> initialPermit) {
    final permitId = (initialPermit['permit_id'] ?? initialPermit['id'] ?? '').toString();
    final permitNumber = (initialPermit['permit_number'] ?? initialPermit['reference'] ?? 'PTW').toString();
    final workType = (initialPermit['work_type'] ?? initialPermit['title'] ?? 'General Work').toString();
    final projectName = (initialPermit['project_name'] ?? widget.project.name ?? 'Safety Project').toString();
    final projectId = (initialPermit['project_id'] ?? widget.project.id ?? '').toString();
    final siteName = (initialPermit['site_name'] ?? widget.site.name ?? 'General Site').toString();
    final location = (initialPermit['location'] ?? '').toString();
    final shift = (initialPermit['shift'] ?? 'Day Shift').toString();
    String submitter = (initialPermit['applicant_name'] ?? initialPermit['submitted_by'] ?? initialPermit['applicant'] ?? '').toString().trim();
    if (submitter.isEmpty || submitter.toLowerCase().contains('alex tan') || submitter.toLowerCase().contains('safety officer') || submitter.toLowerCase().contains('authorized')) {
      submitter = _currentUserName;
    }
    final approver = (initialPermit['approver_name'] ?? '').toString().trim();
    final description = (initialPermit['description'] ?? '').toString();
    final currentStatus = (initialPermit['status'] ?? 'PENDING').toString().toUpperCase();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            Color statusBg = const Color(0xFFFEF3C7);
            Color statusColor = const Color(0xFFD97706);
            if (currentStatus.contains('APPROV')) {
              statusBg = const Color(0xFFD1FAE5);
              statusColor = const Color(0xFF059669);
            } else if (currentStatus.contains('REJECT')) {
              statusBg = const Color(0xFFFEE2E2);
              statusColor = const Color(0xFFDC2626);
            } else if (currentStatus.contains('CLOSE')) {
              statusBg = const Color(0xFFF1F5F9);
              statusColor = const Color(0xFF64748B);
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  permitNumber,
                                  style: GoogleFonts.outfit(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  currentStatus,
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),

                  // Scrollable Details
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        // Work Type
                        Text(
                          workType,
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            description,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Detail Items Table
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              _buildDetailRow('Project', projectName),
                              if (projectId.isNotEmpty) ...[
                                const Divider(height: 16),
                                _buildDetailRow('Project ID', projectId),
                              ],
                              const Divider(height: 16),
                              _buildDetailRow('Site', siteName),
                              const Divider(height: 16),
                              _buildDetailRow('Location', location.isNotEmpty ? location : 'Designated Area'),
                              const Divider(height: 16),
                              _buildDetailRow('Shift', shift),
                              const Divider(height: 16),
                              _buildDetailRow('Applicant', submitter),
                              if (approver.isNotEmpty && approver != 'null' && !approver.toLowerCase().contains('authorized')) ...[
                                const Divider(height: 16),
                                _buildDetailRow('Approver', approver),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Action Buttons Footer
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              // Approve Button
                              if (!currentStatus.contains('APPROV'))
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    onPressed: () async {
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                      await ApiService.updatePermitStatus(
                                        permitId: permitId,
                                        status: 'APPROVED',
                                        approverName: null,
                                        token: _token,
                                      );
                                      if (mounted) _loadPermits();
                                    },
                                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                                    label: Text('Approve', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              if (!currentStatus.contains('APPROV')) const SizedBox(width: 8),

                              // Reject Button
                              if (!currentStatus.contains('REJECT') && !currentStatus.contains('CLOSE'))
                                Expanded(
                                  child: OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      side: const BorderSide(color: Color(0xFFDC2626)),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    onPressed: () async {
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                      await ApiService.updatePermitStatus(
                                        permitId: permitId,
                                        status: 'REJECTED',
                                        token: _token,
                                      );
                                      if (mounted) _loadPermits();
                                    },
                                    icon: const Icon(Icons.cancel_outlined, size: 18),
                                    label: Text('Reject', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              if (!currentStatus.contains('REJECT') && !currentStatus.contains('CLOSE')) const SizedBox(width: 8),

                              // Close Button (if approved)
                              if (currentStatus.contains('APPROV'))
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF475569),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    onPressed: () async {
                                      if (ctx.mounted) Navigator.of(ctx).pop();
                                      await ApiService.updatePermitStatus(
                                        permitId: permitId,
                                        status: 'CLOSED',
                                        token: _token,
                                      );
                                      if (mounted) _loadPermits();
                                    },
                                    icon: const Icon(Icons.lock_clock_outlined, size: 18),
                                    label: Text('Close Permit', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                                  ),
                                ),
                              if (currentStatus.contains('APPROV')) const SizedBox(width: 8),

                              // Delete Button
                              IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFFEE2E2),
                                  foregroundColor: const Color(0xFFDC2626),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                                onPressed: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (dCtx) => AlertDialog(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                      title: Text('Delete Permit?', style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
                                      content: Text('Are you sure you want to permanently delete $permitNumber from Database?', style: GoogleFonts.outfit(fontSize: 14)),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.of(dCtx).pop(false), child: const Text('Cancel')),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626), foregroundColor: Colors.white),
                                          onPressed: () => Navigator.of(dCtx).pop(true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );

                                  if (confirm == true) {
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    await ApiService.deletePermit(permitId: permitId, token: _token);
                                    if (mounted) _loadPermits();
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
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

  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF94A3B8),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }
}
