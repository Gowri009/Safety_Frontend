import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';

import '../models/project_model.dart';

import '../../services/api_service.dart';

import '../../services/app_toast.dart';

import 'widgets/new_project_bottom_sheet.dart';

import 'widgets/add_site_modal_sheet.dart';

import 'widgets/assign_site_users_modal_sheet.dart';
import '../../users/views/widgets/new_user_bottom_sheet.dart';

class ProjectsView extends StatefulWidget {

  final Map<String, dynamic>? user;

  final VoidCallback? onBack;

  final VoidCallback? onMenuPressed;

  final VoidCallback? onNavigateToSites;

  const ProjectsView({

    super.key,

    this.user,

    this.onBack,

    this.onMenuPressed,

    this.onNavigateToSites,

  });

  @override

  State<ProjectsView> createState() => _ProjectsViewState();

}

class _ProjectsViewState extends State<ProjectsView> {

  final TextEditingController _searchController = TextEditingController();

  final Set<String> _expandedProjectIds = {};

  List<ProjectModel> _projects = [];

  bool _isLoading = true;

  String? get _token => widget.user?['token']?.toString();

  @override

  void initState() {

    super.initState();

    _loadFromApi();

    ApiService.projectsNotifier.addListener(_onProjectsChanged);

    ApiService.sitesNotifier.addListener(_onProjectsChanged);

    ApiService.usersNotifier.addListener(_onProjectsChanged);

  }

  void _onProjectsChanged() {

    if (mounted) {

      if (ApiService.hasCachedProjects) {

        setState(() {

          _projects = ApiService.cachedProjects!;

        });

      }

      _loadFromApi(true);

    }

  }

  @override

  void dispose() {

    ApiService.projectsNotifier.removeListener(_onProjectsChanged);

    ApiService.sitesNotifier.removeListener(_onProjectsChanged);

    ApiService.usersNotifier.removeListener(_onProjectsChanged);

    _searchController.dispose();

    super.dispose();

  }

  /// Fetch from API (/api/v1/projects/list) and combine with /api/v1/sites/list

  Future<void> _loadFromApi([bool forceRefresh = true]) async {

    if (!mounted) return;

    // 1. Instant display from cache if available (0ms delay!)

    if (_projects.isEmpty && ApiService.hasCachedProjects) {

      setState(() {

        _projects = ApiService.cachedProjects!;

        _isLoading = false;

      });

    } else if (_projects.isEmpty) {

      setState(() => _isLoading = true);

    }

    try {

      // 2. Fetch fresh projects from API (single source of truth)

      final searchVal = _searchController.text.trim();

      final remoteProjects = await ApiService.fetchProjects(

        token: _token,

        search: searchVal,

        forceRefresh: forceRefresh,

      );

      if (!mounted) return;

      final updatedList = remoteProjects.map((p) {

        final trackedSites = ApiService.getSitesForProject(p.id, p.name);

        final assignedUserIds = ApiService.getAssignedUserIdsForProject(p.id);

        final uCount = assignedUserIds.length;

        final sitesToUse = (trackedSites != null && trackedSites.isNotEmpty)

            ? trackedSites

            : (p.sites.isNotEmpty ? p.sites : <ProjectSiteItem>[]);

        return p.copyWith(

          sites: sitesToUse,

          sitesCount: sitesToUse.length,

          usersCount: uCount,

        );

      }).toList();

      setState(() {

        _projects = updatedList;

        _isLoading = false;

      });

    } catch (_) {

      if (mounted) setState(() => _isLoading = false);

    }

  }

  List<ProjectModel> get _filteredProjects {

    final query = _searchController.text.trim().toLowerCase();

    if (query.isEmpty) return _projects;

    return _projects.where((p) {

      final name = p.name.toLowerCase();

      final code = (p.code ?? '').toLowerCase();

      final client = (p.client ?? '').toLowerCase();

      return name.contains(query) || code.contains(query) || client.contains(query);

    }).toList();

  }

  void _openNewProjectSheet() {

    NewProjectBottomSheet.show(

      context,

      nextProjectIndex: _projects.length + 1,

      token: _token,

      onProjectCreated: (newProj) {

        ApiService.clearCache();

        setState(() {

          _projects.insert(0, newProj);

        });

      },

    );

  }

  void _openAddSiteSheet(ProjectModel project) {

    AddSiteModalSheet.show(

      context,

      project: project,

      token: _token,

      onSiteAdded: (newSite) {

        ApiService.addSiteToProject(project.id, newSite, projectName: project.name);

        setState(() {

          final idx = _projects.indexWhere((p) => p.id == project.id);

          if (idx != -1) {

            final existingSites = List<ProjectSiteItem>.from(_projects[idx].sites);

            if (!existingSites.any((s) => s.siteId == newSite.siteId || s.name.trim().toLowerCase() == newSite.name.trim().toLowerCase())) {

              existingSites.add(newSite);

            }

            _projects[idx] = _projects[idx].copyWith(

              sites: existingSites,

              sitesCount: existingSites.length,

            );

          }

        });

      },

    );

  }

  void _showSiteUsersModal(ProjectModel project, ProjectSiteItem site) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final assignedUsers = ApiService.getUsersForSiteInProject(project.id, site.name);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFF10B981),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              site.name,
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${project.name} • ${assignedUsers.length} assigned ${assignedUsers.length == 1 ? "user" : "users"}',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

                // Top Action Buttons: [ 👥 Assign Existing ] & [ 👤+ Create New User ]
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      // Button 1: Assign Existing Users (Opens AssignSiteUsersModalSheet)
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            AssignSiteUsersModalSheet.show(
                              context,
                              project: project,
                              site: site,
                              token: _token,
                              onSaved: () {
                                setModalState(() {});
                                setState(() {});
                              },
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.people_alt_rounded, size: 14, color: Color(0xFF2563EB)),
                                const SizedBox(width: 6),
                                Text(
                                  'Assign Existing',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF1D4ED8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Button 2: Create New User & Auto-assign to this site
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            NewUserBottomSheet.show(
                              context,
                              token: _token,
                              onUserCreated: (newUser) {
                                ApiService.assignUsersToSite(
                                  projectId: project.id,
                                  siteName: site.name,
                                  userIds: {newUser.id},
                                );
                                AppToast.success(
                                  context,
                                  'User "${newUser.name}" created & assigned to ${site.name}!',
                                );
                                setModalState(() {});
                                setState(() {});
                              },
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.person_add_alt_1_rounded, size: 14, color: Color(0xFF059669)),
                                const SizedBox(width: 6),
                                Text(
                                  'Create New User',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF047857),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Subheader
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'SITE PERSONNEL (${assignedUsers.length})',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),

                // Users List or Empty State
                Flexible(
                  child: assignedUsers.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.people_outline_rounded,
                                    size: 32,
                                    color: Color(0xFF94A3B8),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No users assigned to this site',
                                  style: GoogleFonts.outfit(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF334155),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Use the buttons above to assign existing users or create a new user.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    color: const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          itemCount: assignedUsers.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final u = assignedUsers[index];
                            final initials = u.name.trim().isNotEmpty
                                ? u.name.trim().split(' ').map((p) => p.isNotEmpty ? p[0] : '').take(2).join().toUpperCase()
                                : 'U';

                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: const Color(0xFF09112A),
                                    child: Text(
                                      initials,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  // Middle: User Name & Role (keela)
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // User Name
                                        Text(
                                          u.name,
                                          style: GoogleFonts.outfit(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: const Color(0xFF0F172A),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),

                                        // Role directly keela (below name)
                                        Row(
                                          children: [
                                            const Icon(Icons.badge_outlined, size: 12.5, color: Color(0xFF2563EB)),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                u.role.isNotEmpty ? u.role : 'Personnel',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: const Color(0xFF2563EB),
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),

                                  // Right: Company badge (right up) + Cross symbol
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Company badge
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: u.isInternal ? const Color(0xFFF1F5F9) : const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: u.isInternal ? const Color(0xFFCBD5E1) : const Color(0xFFFDE68A),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(maxWidth: 105),
                                          child: Text(
                                            u.isInternal ? 'Internal' : u.company,
                                            style: GoogleFonts.outfit(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: u.isInternal ? const Color(0xFF475569) : const Color(0xFFB45309),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),

                                      // Cross symbol to remove user from this site
                                      InkWell(
                                        onTap: () {
                                          ApiService.unassignUserFromSite(
                                            projectId: project.id,
                                            siteName: site.name,
                                            userId: u.id,
                                          );
                                          AppToast.info(context, '${u.name} removed from ${site.name}');
                                          setModalState(() {});
                                          setState(() {});
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF2F2),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
                                          ),
                                          child: const Center(
                                            child: Icon(
                                              Icons.close_rounded,
                                              size: 15,
                                              color: Color(0xFFEF4444),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),

                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }



  Future<void> _removeSiteFromProject(ProjectModel project, ProjectSiteItem site) async {

    final bool? confirm = await showDialog<bool>(

      context: context,

      builder: (ctx) => AlertDialog(

        backgroundColor: Colors.white,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: Text(

          'Delete Site',

          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 17),

        ),

        content: Text(

          'Are you sure you want to delete "${site.name}"?',

          style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13.5),

        ),

        actions: [

          TextButton(

            onPressed: () => Navigator.of(ctx).pop(false),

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

            onPressed: () => Navigator.of(ctx).pop(true),

            child: Text('Delete', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),

          ),

        ],

      ),

    );

    if (confirm != true) return;

    // 1. Remove from local UI state for this project & sync across app (removes user site assignments too!)

    ApiService.removeSiteFromProject(project.id, site.siteId, siteName: site.name);

    setState(() {

      final idx = _projects.indexWhere((p) => p.id == project.id);

      if (idx != -1) {
        final existingSites = List<ProjectSiteItem>.from(_projects[idx].sites)
          ..removeWhere((s) => s.siteId == site.siteId || s.name.trim().toLowerCase() == site.name.trim().toLowerCase());
        final remainingUserIds = ApiService.getAssignedUserIdsForProject(project.id);
        _projects[idx] = _projects[idx].copyWith(
          sites: existingSites,
          sitesCount: existingSites.length,
          usersCount: remainingUserIds.length,
        );
      }

    });

    // 2. Call backend project site removal & delete API
    final res = await ApiService.removeSiteFromProjectApi(
      projectId: project.id,
      siteId: site.siteId,
      siteName: site.name,
      projectName: project.name,
      token: _token,
    );
    try {
      await ApiService.deleteSite(id: site.siteId, token: _token);
    } catch (_) {}

    if (!mounted) return;

    if (res['success'] == true) {
      AppToast.success(context, 'Site removed successfully');
    } else {
      AppToast.error(context, 'Unable to remove site. Please try again.');
    }

  }

  void _toggleExpanded(String id) {

    setState(() {

      if (_expandedProjectIds.contains(id)) {

        _expandedProjectIds.remove(id);

      } else {

        _expandedProjectIds.add(id);

      }

    });

  }

  @override

  Widget build(BuildContext context) {

    final filtered = _filteredProjects;

    return Column(

      children: [

        // Top Navy Section (Header matching exact screenshot)

        Container(

          color: const Color(0xFF09112A),

          child: SafeArea(

            bottom: false,

            child: Padding(

              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),

              child: Column(

                mainAxisSize: MainAxisSize.min,

                children: [

                  // Row 1: [≡] iSafety  [Company Admin pill]

                  Row(

                    children: [

                      Material(

                        color: Colors.transparent,

                        child: InkWell(

                          onTap: () {

                            widget.onMenuPressed?.call();

                            try {

                              Scaffold.of(context).openDrawer();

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

                  // Divider line below iSafety (matching home page)

                  Container(

                    height: 1.2,

                    width: double.infinity,

                    color: const Color(0xFF334155),

                  ),

                  const SizedBox(height: 14),

                  // Row 2: (<) Projects & Sites   (+)

                  Row(

                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                    children: [

                      Row(

                        children: [

                          Material(

                            color: Colors.transparent,

                            child: InkWell(

                              onTap: widget.onBack,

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

                                'Projects & Sites',

                                style: GoogleFonts.outfit(

                                  color: Colors.white,

                                  fontSize: 18,

                                  fontWeight: FontWeight.w800,

                                  letterSpacing: -0.2,

                                ),

                              ),

                              Text(

                                '${_projects.length} projects',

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

                      // Amber/Gold Circular Plus Button (+)

                      InkWell(

                        onTap: _openNewProjectSheet,

                        borderRadius: BorderRadius.circular(20),

                        child: Container(

                          width: 38,

                          height: 38,

                          decoration: const BoxDecoration(

                            color: Color(0xFFF59E0B),

                            shape: BoxShape.circle,

                          ),

                          child: const Center(

                            child: Icon(

                              Icons.add_rounded,

                              color: Colors.black87,

                              size: 24,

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

        ),

        // Bottom Content Section with Light Grey background

        Expanded(

          child: Container(

            width: double.infinity,

            color: const Color(0xFFF8FAFC),

            child: _isLoading && _projects.isEmpty

                ? const Center(

                    child: CircularProgressIndicator(

                      color: Color(0xFF09112A),

                      strokeWidth: 2.5,

                    ),

                  )

                : ListView(

                    physics: const AlwaysScrollableScrollPhysics(

                      parent: ClampingScrollPhysics(),

                    ),

                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),

                    children: [

                        // Search Field inside rounded container

                        Container(

                          height: 44,

                          decoration: BoxDecoration(

                            color: Colors.white,

                            borderRadius: BorderRadius.circular(12),

                            border: Border.all(color: const Color(0xFFE2E8F0)),

                          ),

                          child: TextField(

                            controller: _searchController,

                            style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13.5),

                            onChanged: (val) => setState(() {}),

                            decoration: InputDecoration(

                              isDense: true,

                              contentPadding: const EdgeInsets.symmetric(vertical: 12),

                              hintText: 'Search project, code or client...',

                              hintStyle: GoogleFonts.outfit(

                                color: const Color(0xFF94A3B8),

                                fontSize: 13,

                              ),

                              prefixIcon: const Icon(

                                Icons.search_rounded,

                                color: Color(0xFF94A3B8),

                                size: 20,

                              ),

                              border: InputBorder.none,

                            ),

                          ),

                        ),

                        const SizedBox(height: 14),

                        if (filtered.isEmpty)

                          Padding(

                            padding: const EdgeInsets.only(top: 60),

                            child: Center(

                              child: Column(

                                mainAxisSize: MainAxisSize.min,

                                children: [

                                  Icon(

                                    Icons.folder_open_rounded,

                                    size: 52,

                                    color: const Color(0xFF94A3B8).withValues(alpha: 0.6),

                                  ),

                                  const SizedBox(height: 12),

                                  Text(

                                    'No projects found',

                                    style: GoogleFonts.outfit(

                                      color: const Color(0xFF64748B),

                                      fontSize: 15,

                                      fontWeight: FontWeight.w600,

                                    ),

                                  ),

                                  const SizedBox(height: 6),

                                  Text(

                                    'Tap + to create your first project',

                                    style: GoogleFonts.outfit(

                                      color: const Color(0xFF94A3B8),

                                      fontSize: 13,

                                    ),

                                  ),

                                ],

                              ),

                            ),

                          )

                        else

                          ...filtered.map((project) {

                            final isExpanded = _expandedProjectIds.contains(project.id);

                            return Padding(

                              padding: const EdgeInsets.only(bottom: 12),

                              child: _buildProjectCard(project, isExpanded),

                            );

                          }),

                      ],

                    ),

            ),

          ),

      ],

    );

  }

  Future<void> _showArchiveConfirmDialog(ProjectModel project) async {

    final willArchive = !project.isArchived;

    final confirmed = await showDialog<bool>(

      context: context,

      builder: (ctx) => AlertDialog(

        backgroundColor: Colors.white,

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),

        title: Text(

          willArchive ? 'Archive Project' : 'Restore Project',

          style: GoogleFonts.outfit(

            fontWeight: FontWeight.w700,

            color: const Color(0xFF0F172A),

            fontSize: 17,

          ),

        ),

        content: Text(

          willArchive

              ? 'Are you sure you want to archive "${project.name}"?\n\nThis project will be frozen. You cannot add sites or assign users until it is restored.'

              : 'Do you want to restore "${project.name}"?\n\nThe project will become active and editable again.',

          style: GoogleFonts.outfit(

            fontSize: 13.5,

            color: const Color(0xFF64748B),

            height: 1.4,

          ),

        ),

        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),

        actions: [

          TextButton(

            onPressed: () => Navigator.pop(ctx, false),

            child: Text(

              'Cancel',

              style: GoogleFonts.outfit(

                color: const Color(0xFF64748B),

                fontWeight: FontWeight.w600,

                fontSize: 13,

              ),

            ),

          ),

          ElevatedButton(

            onPressed: () => Navigator.pop(ctx, true),

            style: ElevatedButton.styleFrom(

              backgroundColor: willArchive ? const Color(0xFFEF4444) : const Color(0xFF10B981),

              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),

              elevation: 0,

              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),

            ),

            child: Text(

              willArchive ? 'Archive' : 'Restore',

              style: GoogleFonts.outfit(

                color: Colors.white,

                fontWeight: FontWeight.w700,

                fontSize: 13,

              ),

            ),

          ),

        ],

      ),

    );

    if (confirmed == true) {

      await _executeToggleArchive(project, willArchive);

    }

  }

  Future<void> _executeToggleArchive(ProjectModel project, bool willArchive) async {

    final newStatus = willArchive ? 'ARCHIVED' : 'ACTIVE';

    ApiService.setProjectStatus(project.id, newStatus);

    setState(() {

      final idx = _projects.indexWhere((p) => p.id == project.id);

      if (idx != -1) {

        _projects[idx] = _projects[idx].copyWith(status: newStatus);

      }

      if (willArchive) {

        _expandedProjectIds.remove(project.id);

      }

    });

    ApiService.clearCache();

    if (willArchive) {

      AppToast.info(

        context,

        'Project "${project.name}" archived and frozen',

      );

    } else {

      AppToast.success(

        context,

        'Project "${project.name}" restored and active',

      );

    }

    try {

      await ApiService.updateProject(

        id: project.id,

        status: newStatus,

        token: _token,

      );

    } catch (_) {}

  }

  Widget _buildProjectCard(ProjectModel project, bool isExpanded) {

    final isArchived = project.isArchived;

    final assignedUserIds = ApiService.getAssignedUserIdsForProject(project.id);

    final displayUserCount = assignedUserIds.length;

    final effectiveSites = project.sites.isNotEmpty
        ? project.sites
        : (ApiService.getSitesForProject(project.id, project.name) ?? const <ProjectSiteItem>[]);
    final effectiveSitesCount = effectiveSites.length;
    final clientPart = (project.client != null && project.client!.isNotEmpty) ? '${project.client} · ' : '';
    final subtitleText = '$clientPart$effectiveSitesCount ${effectiveSitesCount == 1 ? "site" : "sites"} · $displayUserCount ${displayUserCount == 1 ? "user" : "users"}';

    return AnimatedOpacity(

      duration: const Duration(milliseconds: 200),

      opacity: isArchived ? 0.6 : 1.0,

      child: Container(

        decoration: BoxDecoration(

          color: isArchived ? const Color(0xFFF1F5F9) : Colors.white,

          borderRadius: BorderRadius.circular(16),

          border: Border.all(

            color: const Color(0xFFE2E8F0),

            width: 1.0,

          ),

          boxShadow: [

            if (!isArchived)

              const BoxShadow(

                color: Color(0x06000000),

                blurRadius: 6,

                offset: Offset(0, 2),

              ),

          ],

        ),

        child: Column(

          crossAxisAlignment: CrossAxisAlignment.start,

          children: [

          // Tappable Header: Badges + Chevron + Name + Client

          InkWell(

            onTap: () => _toggleExpanded(project.id),

            borderRadius: BorderRadius.circular(16),

            child: Padding(

              padding: const EdgeInsets.all(16),

              child: Column(

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  // Row: Code Pill + Risk Pill + (Archived Pill) + Up/Down Arrow

                  Row(

                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                    children: [

                      Row(

                        children: [

                          // Project Code Badge

                          Container(

                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),

                            decoration: BoxDecoration(

                              color: const Color(0xFFF1F5F9),

                              borderRadius: BorderRadius.circular(14),

                              border: Border.all(color: const Color(0xFFE2E8F0), width: 0.8),

                            ),

                            child: Text(

                              project.code ?? 'PRJ-001',

                              style: GoogleFonts.outfit(

                                color: const Color(0xFF64748B),

                                fontSize: 11.5,

                                fontWeight: FontWeight.w600,

                              ),

                            ),

                          ),

                          const SizedBox(width: 8),

                          // Risk Badge

                          _buildRiskBadge(project.riskLevel, isMuted: false),

                          // Archived Badge (Only when archived)

                          if (isArchived) ...[

                            const SizedBox(width: 8),

                            Container(

                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),

                              decoration: BoxDecoration(

                                color: const Color(0xFFF1F5F9),

                                borderRadius: BorderRadius.circular(14),

                                border: Border.all(color: const Color(0xFFE2E8F0), width: 0.8),

                              ),

                              child: Text(

                                'Archived',

                                style: GoogleFonts.outfit(

                                  color: const Color(0xFF64748B),

                                  fontSize: 11.5,

                                  fontWeight: FontWeight.w600,

                                ),

                              ),

                            ),

                          ],

                        ],

                      ),

                      Icon(

                        isExpanded

                            ? Icons.keyboard_arrow_up_rounded

                            : Icons.keyboard_arrow_down_rounded,

                        color: const Color(0xFF94A3B8),

                        size: 20,

                      ),

                    ],

                  ),

                  const SizedBox(height: 8),

                  // Project Name

                  Text(

                    project.name,

                    style: GoogleFonts.outfit(

                      color: const Color(0xFF0F172A),

                      fontSize: 15.5,

                      fontWeight: FontWeight.w700,

                      letterSpacing: -0.2,

                    ),

                  ),

                  const SizedBox(height: 3),

                  // Subtitle: Client · X sites · Y users

                  Text(

                    subtitleText,

                    style: GoogleFonts.outfit(

                      color: const Color(0xFF94A3B8),

                      fontSize: 12.5,

                      fontWeight: FontWeight.w500,

                    ),

                  ),

                ],

              ),

            ),

          ),

          // Expanded Content: SITES & LOCATIONS + Site Rows + Action Buttons

          if (isExpanded) ...[

            Padding(

              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),

              child: Column(

                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  const SizedBox(height: 4),

                  Row(

                    mainAxisAlignment: MainAxisAlignment.spaceBetween,

                    children: [

                      // Project Users Count Badge (Readonly count display)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFDBEAFE)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.people_outline_rounded,
                              size: 14,
                              color: Color(0xFF2563EB),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$displayUserCount ${displayUserCount == 1 ? "USER" : "USERS"}',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF2563EB),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                      ),

                      Row(

                        mainAxisSize: MainAxisSize.min,

                        children: [

                          // + Add site button

                          InkWell(

                            onTap: isArchived

                                ? () {

                                    AppToast.warning(

                                      context,

                                      'Project is archived and frozen. Restore to add sites.',

                                    );

                                  }

                                : () => _openAddSiteSheet(project),

                            borderRadius: BorderRadius.circular(8),

                            child: Container(

                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),

                              decoration: BoxDecoration(

                                color: const Color(0xFFF1F5F9),

                                borderRadius: BorderRadius.circular(8),

                                border: Border.all(color: const Color(0xFFE2E8F0)),

                              ),

                              child: Row(

                                mainAxisSize: MainAxisSize.min,

                                children: [

                                  const Icon(Icons.add_rounded, size: 14, color: Color(0xFF0F172A)),

                                  const SizedBox(width: 3),

                                  Text(

                                    'Add site',

                                    style: GoogleFonts.outfit(

                                      color: const Color(0xFF0F172A),

                                      fontSize: 11.5,

                                      fontWeight: FontWeight.w700,

                                    ),

                                  ),

                                ],

                              ),

                            ),

                          ),

                          const SizedBox(width: 8),

                          // Archive / Restore

                          InkWell(

                            onTap: () => _showArchiveConfirmDialog(project),

                            borderRadius: BorderRadius.circular(8),

                            child: Container(

                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),

                              decoration: BoxDecoration(

                                color: isArchived ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),

                                borderRadius: BorderRadius.circular(8),

                                border: Border.all(

                                  color: isArchived ? const Color(0xFFA7F3D0) : const Color(0xFFFECDD3),

                                ),

                              ),

                              child: Text(

                                isArchived ? 'Restore' : 'Archive',

                                style: GoogleFonts.outfit(

                                  color: isArchived ? const Color(0xFF059669) : const Color(0xFFE11D48),

                                  fontSize: 11.5,

                                  fontWeight: FontWeight.w700,

                                ),

                              ),

                            ),

                          ),

                        ],

                      ),

                    ],

                  ),

                  const SizedBox(height: 10),

                  // Sites List

                  if (effectiveSites.isEmpty)

                    Padding(

                      padding: const EdgeInsets.symmetric(vertical: 10),

                      child: Text(

                        isArchived ? 'No sites added to this project.' : 'No sites added yet. Tap "+ Add site" above.',

                        style: GoogleFonts.outfit(

                          fontSize: 12.5,

                          color: const Color(0xFF94A3B8),

                        ),

                      ),

                    )

                  else

                    Column(

                      children: [

                        for (int i = 0; i < effectiveSites.length; i++) ...[

                          _buildSiteRow(project, effectiveSites[i]),

                          if (i < effectiveSites.length - 1)

                            const Divider(color: Color(0xFFF1F5F9), height: 14, thickness: 1),

                        ],

                      ],

                    ),

                ],

              ),

            ),

          ],

        ],

      ),

    ),

  );

}

Widget _buildSiteRow(ProjectModel project, ProjectSiteItem site) {

  final isArchived = project.isArchived;

  final desc = site.description.isNotEmpty ? site.description : 'Main works area';

  final liveUsersCount = ApiService.getUsersCountForSiteInProject(project.id, site.name);

    return Padding(

      padding: const EdgeInsets.symmetric(vertical: 6),

      child: Row(

        crossAxisAlignment: CrossAxisAlignment.center,

        children: [

          // Emerald location pin icon

          const Icon(

            Icons.location_on_outlined,

            color: Color(0xFF10B981),

            size: 20,

          ),

          const SizedBox(width: 10),

          // Name and Subtitle

          Expanded(

            child: Column(

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                Row(

                  children: [

                    Flexible(

                      child: Text(

                        site.name,

                        style: GoogleFonts.outfit(

                          color: const Color(0xFF0F172A),

                          fontSize: 13.5,

                          fontWeight: FontWeight.w700,

                        ),

                        overflow: TextOverflow.ellipsis,

                      ),

                    ),

                    const SizedBox(width: 8),

                    // Vibrant, stylish User Count Badge next to site name
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _showSiteUsersModal(project, site),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFBFDBFE),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.people_alt_rounded,
                                size: 14,
                                color: Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 4.5),
                              Text(
                                '$liveUsersCount',
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF1D4ED8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  ],

                ),

                const SizedBox(height: 2),

                Text(

                  desc,

                  style: GoogleFonts.outfit(

                    color: const Color(0xFF94A3B8),

                    fontSize: 12,

                    fontWeight: FontWeight.w500,

                  ),

                ),

              ],

            ),

          ),

          // Cross symbol to remove site from project
          InkWell(
            onTap: () {
              if (isArchived) {
                AppToast.warning(
                  context,
                  'Project is archived and frozen. Restore to remove sites.',
                );
                return;
              }
              _removeSiteFromProject(project, site);
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
              ),
              child: const Center(
                child: Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: Color(0xFFEF4444),
                ),
              ),
            ),
          ),

        ],

      ),

    );

  }

  Widget _buildRiskBadge(String riskLevel, {bool isMuted = false}) {

    Color bg;

    Color border;

    Color text;

    if (isMuted) {

      bg = const Color(0xFFF1F5F9);

      border = const Color(0xFFE2E8F0);

      text = const Color(0xFF94A3B8);

    } else {

      switch (riskLevel.toLowerCase()) {

        case 'high':

          bg = const Color(0xFFFFF1F2);

          border = const Color(0xFFFECDD3);

          text = const Color(0xFFE11D48);

          break;

        case 'low':

        case 'easy':

          bg = const Color(0xFFF0FDF4);

          border = const Color(0xFFBBF7D0);

          text = const Color(0xFF16A34A);

          break;

        case 'medium':

        default:

          bg = const Color(0xFFFFFBEB);

          border = const Color(0xFFFDE68A);

          text = const Color(0xFFD97706);

          break;

      }

    }

    return Container(

      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),

      decoration: BoxDecoration(

        color: bg,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: border, width: 0.8),

      ),

      child: Text(

        riskLevel,

        style: GoogleFonts.outfit(

          color: text,

          fontSize: 11.5,

          fontWeight: FontWeight.w600,

        ),

      ),

    );

  }
}

