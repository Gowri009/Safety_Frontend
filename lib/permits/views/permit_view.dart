import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../projects/models/project_model.dart';
import '../../services/api_service.dart';
import '../../services/realtime_location_service.dart';
import 'site_permits_view.dart';

class PermitView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String? initialProjectId;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const PermitView({
    super.key,
    this.user,
    this.initialProjectId,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<PermitView> createState() => _PermitViewState();
}

class _PermitViewState extends State<PermitView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<ProjectModel> _projects = [];
  final Set<String> _expandedProjectIds = {};
  Map<String, int> _permitCountsByProject = {};
  bool _isLoading = true;
  String? _errorMessage;

  String? get _token => widget.user?['token']?.toString();

  void _toggleExpanded(String projectId) {
    setState(() {
      if (_expandedProjectIds.contains(projectId)) {
        _expandedProjectIds.remove(projectId);
      } else {
        _expandedProjectIds.add(projectId);
      }
    });
  }

  Future<void> _requestGpsService() async {
    try {
      RealtimeLocationService.instance.acquireRealtimeLocation();
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialProjectId != null && widget.initialProjectId!.isNotEmpty) {
      _expandedProjectIds.add(widget.initialProjectId!);
    }
    _requestGpsService();
    _loadData();

    // Reactive listening: instantly refresh when projects, sites or assignments change
    ApiService.projectsNotifier.addListener(_onDataChanged);
    ApiService.sitesNotifier.addListener(_onDataChanged);
    ApiService.permitsNotifier.addListener(_onDataChanged);
    ApiService.dataChangeNotifier.addListener(_onDataChanged);
  }

  @override
  void dispose() {
    ApiService.projectsNotifier.removeListener(_onDataChanged);
    ApiService.sitesNotifier.removeListener(_onDataChanged);
    ApiService.permitsNotifier.removeListener(_onDataChanged);
    ApiService.dataChangeNotifier.removeListener(_onDataChanged);
    super.dispose();
  }

  bool _isFetchingData = false;

  void _onDataChanged() {
    if (!mounted) return;
    _loadData(forceRefresh: true);
  }

  Future<void> _loadData({bool forceRefresh = false}) async {
    if (!mounted || _isFetchingData) return;
    _isFetchingData = true;

    // Show cached projects with sites instantly if available to prevent flicker
    if (_projects.isEmpty && ApiService.hasCachedProjects) {
      final cachedWithSites = ApiService.cachedProjects!.where((p) {
        final sites = p.sites.isNotEmpty
            ? p.sites
            : (ApiService.getSitesForProject(p.id, p.name) ?? const <ProjectSiteItem>[]);
        return sites.isNotEmpty;
      }).toList();
      setState(() {
        _projects = cachedWithSites;
        _isLoading = false;
      });
    } else if (_projects.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final results = await Future.wait([
        ApiService.fetchProjects(token: _token, forceRefresh: forceRefresh),
        ApiService.fetchPermits(token: _token),
        ApiService.fetchPermitTypes(token: _token),
      ]);

      if (!mounted) return;

      final remoteProjects = results[0] as List<ProjectModel>;
      final remotePermits = results[1] as List<Map<String, dynamic>>;

      // Only show projects that have sites assigned
      final projectsWithSites = remoteProjects.where((p) {
        final sites = p.sites.isNotEmpty
            ? p.sites
            : (ApiService.getSitesForProject(p.id, p.name) ?? const <ProjectSiteItem>[]);
        return sites.isNotEmpty;
      }).toList();

      // Calculate real permit counts by project strictly from API (with deduplication)
      final counts = <String, int>{};
      final seenPermitIds = <String>{};

      // 1. Primary source: verified permits from API
      for (final p in remotePermits) {
        final id = (p['permit_id'] ?? p['id'] ?? p['permit_number'] ?? '').toString();
        if (id.isNotEmpty) seenPermitIds.add(id);

        final pId = (p['project_id'] ?? '').toString();
        if (pId.isNotEmpty) {
          counts[pId] = (counts[pId] ?? 0) + 1;
        }
      }

      // 2. Add locally issued permits only if not yet in API
      for (final p in ApiService.issuedPermits) {
        final id = (p['permit_id'] ?? p['id'] ?? p['permit_number'] ?? '').toString();
        if (id.isNotEmpty && seenPermitIds.contains(id)) {
          continue; // Already counted from API
        }
        if (id.isNotEmpty) seenPermitIds.add(id);

        final pId = (p['project_id'] ?? '').toString();
        final pName = (p['project_name'] ?? '').toString().toLowerCase().trim();
        for (final proj in projectsWithSites) {
          if ((pId.isNotEmpty && proj.id == pId) || (pName.isNotEmpty && proj.name.toLowerCase().trim() == pName)) {
            counts[proj.id] = (counts[proj.id] ?? 0) + 1;
            break;
          }
        }
      }

      setState(() {
        _projects = projectsWithSites;
        _permitCountsByProject = counts;
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (_projects.isEmpty) {
          _errorMessage = 'Failed to load projects from server. Please pull to refresh.';
        }
      });
    } finally {
      if (mounted) _isFetchingData = false;
    }
  }

  void _handleSiteTap(ProjectModel project, ProjectSiteItem site) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SitePermitsView(
          user: widget.user,
          project: project,
          site: site,
          onItemSelected: widget.onItemSelected,
        ),
      ),
    ).then((_) {
      _loadData();
    });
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
      drawer: widget.onMenuPressed != null
          ? null
          : CompanyAdminDrawer(
              user: widget.user,
              activeItem: 'Permits',
              onItemSelected: widget.onItemSelected,
              onLogout: () => _showLogoutDialog(context),
            ),
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Navy Top Header with iSafety and Permits to Work
          _buildTopNavyHeader(),

          // Main Scrollable Project Site List
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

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
              // Row 1: [≡] iSafety logo
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onMenuPressed != null) {
                          widget.onMenuPressed!();
                        } else {
                          try {
                            _scaffoldKey.currentState?.openDrawer();
                          } catch (_) {}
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

              const SizedBox(height: 12),

              // Divider line below iSafety (matching all pages)
              Container(
                height: 1.2,
                width: double.infinity,
                color: const Color(0xFF334155),
              ),

              const SizedBox(height: 14),

              // Row 2: (<) Back Button, Permits to Work
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      } else {
                        widget.onItemSelected?.call('Dashboard');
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

                  // Title and Subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Permits to Work',
                          style: GoogleFonts.outfit(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Select a project site to continue',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF94A3B8),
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

  Widget _buildBody() {
    if (_isLoading && _projects.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF09112A)),
            ),
            const SizedBox(height: 14),
            Text(
              'Fetching projects & sites from API...',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null && _projects.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09112A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                onPressed: () => _loadData(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  'Retry',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_projects.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.apartment_rounded,
                size: 48,
                color: Color(0xFFCBD5E1),
              ),
              const SizedBox(height: 12),
              Text(
                'No projects with sites found',
                style: GoogleFonts.outfit(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Add sites to a project in the Projects section to view and issue permits.',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _loadData(forceRefresh: true),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text('Refresh', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadData(forceRefresh: true),
      color: const Color(0xFF09112A),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: _projects.length,
        itemBuilder: (context, index) {
          final project = _projects[index];
          return _buildProjectCard(project);
        },
      ),
    );
  }

  Widget _buildProjectCard(ProjectModel project) {
    final codePart = (project.code != null && project.code!.trim().isNotEmpty) ? project.code!.trim() : 'PRJ';
    final clientPart = (project.client != null && project.client!.trim().isNotEmpty) ? project.client!.trim() : 'Active Client';
    final subtitle = '$codePart · $clientPart';
    final permitCount = _permitCountsByProject[project.id] ?? 0;
    final permitLabel = '$permitCount permit${permitCount == 1 ? '' : 's'}';
    final isExpanded = _expandedProjectIds.contains(project.id);
    final effectiveSites = project.sites.isNotEmpty
        ? project.sites
        : (ApiService.getSitesForProject(project.id) ?? const <ProjectSiteItem>[]);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF09112A).withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Project Header Row (Tappable Accordion like Project Screen)
          InkWell(
            onTap: () => _toggleExpanded(project.id),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Amber Building Icon Badge
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.apartment_rounded,
                        color: Color(0xFFD97706),
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Name and Code · Client
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF64748B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Permit count text
                  Text(
                    permitLabel,
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Expand / Collapse Chevron Icon
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF94A3B8),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),

          // Sites List (Visible only when expanded)
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Subtle Divider
                  Container(
                    height: 1,
                    color: const Color(0xFFF1F5F9),
                    margin: const EdgeInsets.only(bottom: 12),
                  ),
                  if (effectiveSites.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No sites assigned to this project yet',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: const Color(0xFF94A3B8),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...effectiveSites.map((site) => _buildSiteTile(project, site)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSiteTile(ProjectModel project, ProjectSiteItem site) {
    final desc = site.description.trim().isNotEmpty ? site.description.trim() : 'Main works area';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE2E8F0).withValues(alpha: 0.8),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _handleSiteTap(project, site),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                // Circular Blue Pin Icon
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFCBD5E1),
                      width: 1,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFF2563EB),
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Site Name & Description
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        site.name,
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        desc,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                // Chevron >
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF64748B),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

