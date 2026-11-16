import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../../projects/models/project_model.dart';
import '../../services/api_service.dart';
import '../../services/app_toast.dart';
import 'widgets/new_user_bottom_sheet.dart';

class UsersView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;

  const UsersView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
  });

  @override
  State<UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<UsersView> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all'; // 'all', 'internal', 'subcon'

  List<String> _filters = ['All', ...ApiService.getJobRoleNames()];

  List<UserModel> _users = ApiService.cachedUsersList;
  List<ProjectModel> _projects = ApiService.cachedProjects ?? [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFromApi();
    _searchController.addListener(() => setState(() {}));
    ApiService.usersNotifier.addListener(_onUsersUpdated);
    ApiService.rolesNotifier.addListener(_onUsersUpdated);
    ApiService.projectsNotifier.addListener(_onUsersUpdated);
    ApiService.sitesNotifier.addListener(_onUsersUpdated);
  }

  void _onUsersUpdated() {
    if (mounted) {
      final list = List<UserModel>.from(ApiService.cachedUsersList);
      final seen = <String>{};
      final uniqueList = list
          .where((u) => seen.add(u.id.isNotEmpty ? u.id : (u.email?.toLowerCase() ?? u.name)))
          .map((u) {
            final pCount = ApiService.getAssignedProjectIdsForUser(u.id).length;
            final sCount = ApiService.getAllAssignedSitesForUser(u.id).length;
            return u.copyWith(projectsCount: pCount, sitesCount: sCount);
          })
          .toList();
      setState(() {
        _users = uniqueList;
      });
      _loadFromApi(true);
    }
  }

  @override
  void dispose() {
    ApiService.usersNotifier.removeListener(_onUsersUpdated);
    ApiService.rolesNotifier.removeListener(_onUsersUpdated);
    ApiService.projectsNotifier.removeListener(_onUsersUpdated);
    ApiService.sitesNotifier.removeListener(_onUsersUpdated);
    _searchController.dispose();
    super.dispose();
  }

  String? get _token => widget.user?['token']?.toString();

  /// Fetch users, projects and sites from API
  Future<void> _loadFromApi([bool forceRefresh = false]) async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        ApiService.fetchUsers(
          token: _token,
          forceRefresh: forceRefresh,
        ),
        ApiService.fetchProjects(
          token: _token,
          forceRefresh: forceRefresh,
        ),
        ApiService.fetchRoles(
          token: _token,
          forceRefresh: forceRefresh,
        ),
      ]);

      final remoteUsers = results[0] as List<UserModel>;
      final remoteProjects = results[1] as List<ProjectModel>;

      if (mounted) {
        final visibleUsers = remoteUsers.where((u) => u.isJobUser).toList();

        final dynamicRoles = ApiService.getJobRoleNames();
        _filters = ['All', ...dynamicRoles];
        final seen = <String>{};
        final uniqueUsers = visibleUsers
            .where((u) => seen.add(u.id.isNotEmpty ? u.id : (u.email?.toLowerCase() ?? u.name)))
            .map((u) {
              final pCount = ApiService.getAssignedProjectIdsForUser(u.id).length;
              final sCount = ApiService.getAllAssignedSitesForUser(u.id).length;
              return u.copyWith(projectsCount: pCount, sitesCount: sCount);
            })
            .toList();
        setState(() {
          _users = uniqueUsers;
          _projects = remoteProjects;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<UserModel> get _filteredUsers {
    final query = _searchController.text.trim().toLowerCase();

    return _users.where((user) {
      if (!user.isJobUser) return false;

      if (_selectedFilter == 'internal' && !user.isInternal) return false;
      if (_selectedFilter == 'subcon' && user.isInternal) return false;

      if (query.isEmpty) return true;

      final name = user.name.toLowerCase();
      final email = (user.email ?? '').toLowerCase();
      final username = (user.username ?? '').toLowerCase();
      final company = user.company.toLowerCase();
      final role = user.role.toLowerCase();
      final code = (user.employeeCode ?? '').toLowerCase();

      return name.contains(query) ||
          email.contains(query) ||
          username.contains(query) ||
          company.contains(query) ||
          role.contains(query) ||
          code.contains(query);
    }).toList();
  }

  void _openNewUserSheet() {
    NewUserBottomSheet.show(
      context,
      token: _token,
      availableRoles: ApiService.getJobRoleNames(),
      onRoleCreated: (newRole) {
        setState(() {
          if (!_filters.contains(newRole)) {
            _filters.add(newRole);
          }
        });
      },
      onUserCreated: (newUser) {
        setState(() {
          if (!_filters.contains(newUser.role)) {
            _filters.add(newUser.role);
          }
          _users.removeWhere((u) => u.id == newUser.id || (u.email != null && u.email!.toLowerCase() == newUser.email?.toLowerCase()));
          _users.insert(0, newUser);
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return Column(
      children: [
        // Top Navy Section (Header)
        Container(
          color: const Color(0xFF09112A),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Row 1: [≡] iSafety Header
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

                  // Divider line below iSafety
                  Container(
                    height: 1.2,
                    width: double.infinity,
                    color: const Color(0xFF334155),
                  ),

                  const SizedBox(height: 14),

                  // Row 2: (<) Users & Access   (+)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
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
                                'Users & Access',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              Text(
                                '${_users.where((u) => !u.role.toLowerCase().contains('superadmin') && !u.role.toLowerCase().contains('super admin')).length} users',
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
                        onTap: _openNewUserSheet,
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

        // Main Content Area (Light Slate Background)
        Expanded(
          child: Container(
            color: const Color(0xFFF4F6F9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Field
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 1.2,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x05000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search name or email...',
                        hintStyle: GoogleFonts.outfit(
                          color: const Color(0xFF94A3B8),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: Color(0xFF94A3B8),
                          size: 20,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  color: Color(0xFF94A3B8),
                                  size: 18,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                ),

                // Filter Pills: All, Internal, Subcontractors
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        _buildFilterPill('All', 'all', _users.where((u) => u.isJobUser).length),
                        const SizedBox(width: 8),
                        _buildFilterPill('Internal', 'internal', _users.where((u) => u.isJobUser && u.isInternal).length),
                        const SizedBox(width: 8),
                        _buildFilterPill('Subcontractors', 'subcon', _users.where((u) => u.isJobUser && !u.isInternal).length),
                      ],
                    ),
                  ),
                ),

                // Users List / Loading / Empty
                Expanded(
                  child: _isLoading && _users.isEmpty
                      ? const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF09112A),
                          ),
                        )
                      : filtered.isEmpty
                          ? _buildEmptyState()
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(
                                parent: ClampingScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                              itemCount: filtered.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final user = filtered[index];
                                return _buildUserCard(user);
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPill(String label, String key, int count) {
    final isSelected = _selectedFilter == key;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedFilter = key;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF09112A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF09112A).withValues(alpha: 0.15),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.outfit(
                color: isSelected ? Colors.white : const Color(0xFF475569),
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white.withValues(alpha: 0.22) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: GoogleFonts.outfit(
                  color: isSelected ? Colors.white : const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSearching = _searchController.text.trim().isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.10),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFFBEB),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isSearching ? Icons.person_search_rounded : Icons.people_outline_rounded,
                    color: const Color(0xFFD97706),
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isSearching ? 'No users found' : 'No users yet',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isSearching
                      ? 'No team members matched your search.'
                      : 'Users created or fetched from the API will appear here. Tap the orange + button above to create a user.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF64748B),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUserCard(UserModel user) {
    final isActive = user.isActive;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: isActive ? 1.0 : 0.6,
      child: Container(
        decoration: BoxDecoration(
          color: isActive ? Colors.white : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFE2E8F0),
            width: 1.1,
          ),
          boxShadow: [
            if (isActive)
              const BoxShadow(
                color: Color(0x06000000),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              _showUserDetailModal(user);
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Initials Avatar Circle
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isActive ? user.avatarColor : const Color(0xFF94A3B8),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        user.initials,
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  // Middle & Right: Name, Role, Projects & Sites with Right-Aligned Badge
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row: Name + Right-Aligned Company/Suspended Badge
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                user.name,
                                style: GoogleFonts.outfit(
                                  color: isActive ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Right-Aligned Single Badge
                            if (!isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
                                ),
                                child: Text(
                                  'Suspended',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFFEF4444),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else if (user.isInternal)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFE2E8F0), width: 0.8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.business_rounded,
                                      size: 11,
                                      color: Color(0xFF475569),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Internal',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF475569),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFDE68A), width: 0.8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.handshake_rounded,
                                      size: 11,
                                      color: Color(0xFFB45309),
                                    ),
                                    const SizedBox(width: 4),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 110),
                                      child: Text(
                                        user.company,
                                        style: GoogleFonts.outfit(
                                          color: const Color(0xFFB45309),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.2,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 3),

                        // Role line (Clean typography)
                        Text(
                          user.role,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF2563EB),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 6),

                        // Assignments Row: Projects & Sites
                        Row(
                          children: [
                            const Icon(Icons.folder_outlined, size: 13, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 4),
                            Text(
                              '${user.projectsCount} ${user.projectsCount == 1 ? "project" : "projects"}',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text('•', style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 10)),
                            const SizedBox(width: 8),
                            const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF94A3B8)),
                            const SizedBox(width: 3),
                            Text(
                              '${user.sitesCount} ${user.sitesCount == 1 ? "site" : "sites"}',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showUserDetailModal(UserModel user) async {
    String currentRole = user.role;
    bool isSuspended = !user.isActive;

    try {
      final p = await ApiService.fetchProjects(token: _token);
      if (mounted) {
        setState(() {
          _projects = p;
        });
      }
    } catch (_) {}

    if (!mounted) return;

    // Real dynamic projects and sites from API
    final List<Map<String, dynamic>> projectsList = _projects.map((p) {
      final pSites = p.sites.map((s) => s.name).toList();
      final tracked = ApiService.getSitesForProject(p.id)?.map((s) => s.name).toList() ?? [];
      final projectSiteNames = {...pSites, ...tracked}.toList();

      return {
        'id': p.id,
        'name': p.name,
        'sites': projectSiteNames,
      };
    }).toList();

    // Get previously assigned project IDs for this user
    final Set<String> assignedProjectIds = Set<String>.from(ApiService.getAssignedProjectIdsForUser(user.id));
    final Set<String> assignedSiteNames = Set<String>.from(ApiService.getAllAssignedSitesForUser(user.id));

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final email = (user.email != null && user.email!.isNotEmpty)
              ? user.email!
              : '${user.name.toLowerCase().replaceAll(RegExp(r'\s+'), '.')}@isafety.sg';

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88,
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: User Name + Circular Close Button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      user.name,
                      style: GoogleFonts.outfit(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF1F5F9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  email,
                  style: GoogleFonts.outfit(
                    fontSize: 13.5,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 18),

                if (isSuspended) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded, color: Color(0xFFE11D48), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'User is suspended and frozen. Tap "Activate user" below to restore access and edit.',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF991B1B),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Scrollable Content: Role + Projects & Sites
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ROLE Header
                        Text(
                          'ROLE',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF64748B),
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            color: const Color(0xFF09112A),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1409112A),
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.badge_outlined, color: Colors.white, size: 15),
                              const SizedBox(width: 8),
                              Text(
                                currentRole.isNotEmpty ? currentRole : 'No Role Assigned',
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // PROJECTS & SITES Header
                        Text(
                          'PROJECTS & SITES',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF64748B),
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Dynamic Project Cards List from API
                        if (projectsList.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Center(
                              child: Text(
                                'No projects available in API',
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                            ),
                          )
                        else
                          ...projectsList.map((project) {
                          final pId = project['id'] as String;
                          final pName = project['name'] as String;
                          final sites = (project['sites'] as List<String>?) ?? [];
                          final isAssigned = assignedProjectIds.contains(pId);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isAssigned ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                                width: isAssigned ? 1.5 : 1.1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () {
                                        if (isSuspended) {
                                          AppToast.warning(
                                            context,
                                            'User "${user.name}" is suspended and frozen. Activate user first.',
                                          );
                                          return;
                                        }
                                        setModalState(() {
                                          if (isAssigned) {
                                            assignedProjectIds.remove(pId);
                                            for (final s in sites) {
                                              assignedSiteNames.remove(s);
                                            }
                                          } else {
                                            assignedProjectIds.add(pId);
                                          }
                                        });
                                      },
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: isAssigned ? const Color(0xFF10B981) : Colors.white,
                                          borderRadius: BorderRadius.circular(6),
                                          border: isAssigned
                                              ? null
                                              : Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                                        ),
                                        child: isAssigned
                                            ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () {
                                          if (isSuspended) {
                                            AppToast.warning(
                                              context,
                                              'User "${user.name}" is suspended and frozen. Activate user first.',
                                            );
                                            return;
                                          }
                                          setModalState(() {
                                            if (isAssigned) {
                                              assignedProjectIds.remove(pId);
                                              // Clean up any selected sites of this unassigned project
                                              for (final s in sites) {
                                                assignedSiteNames.remove(s);
                                              }
                                            } else {
                                              assignedProjectIds.add(pId);
                                            }
                                          });
                                        },
                                        child: Text(
                                          pName,
                                          style: GoogleFonts.outfit(
                                            fontSize: 14,
                                            fontWeight: isAssigned ? FontWeight.w700 : FontWeight.w600,
                                            color: isAssigned ? const Color(0xFF0F172A) : const Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (isAssigned && sites.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: sites.map((site) {
                                      final isSiteSel = assignedSiteNames.contains(site);
                                      return GestureDetector(
                                        onTap: () {
                                          if (isSuspended) {
                                            AppToast.warning(
                                              context,
                                              'User "${user.name}" is suspended and frozen. Activate user first.',
                                            );
                                            return;
                                          }
                                          setModalState(() {
                                            if (isSiteSel) {
                                              assignedSiteNames.remove(site);
                                            } else {
                                              assignedSiteNames.add(site);
                                            }
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: isSiteSel ? const Color(0xFF09112A) : Colors.white,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: isSiteSel ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            site,
                                            style: GoogleFonts.outfit(
                                              fontSize: 11.5,
                                              fontWeight: isSiteSel ? FontWeight.w700 : FontWeight.w500,
                                              color: isSiteSel ? Colors.white : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ] else if (isAssigned && sites.isEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'No sites linked to this project yet',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Bottom Buttons: Suspend user + Done
                if (isSuspended) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final nav = Navigator.of(ctx);

                        final updatedUser = user.copyWith(
                          isActive: true,
                        );

                        setState(() {
                          final idx = _users.indexWhere((u) => u.id == user.id);
                          if (idx != -1) _users[idx] = updatedUser;
                        });

                        nav.pop();

                        AppToast.success(
                          context,
                          'User "${user.name}" activated and access restored',
                        );

                        await ApiService.updateUser(
                          id: user.id,
                          isActive: true,
                          token: _token,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'Activate user',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () async {
                              final nav = Navigator.of(ctx);

                              final updatedUser = user.copyWith(
                                isActive: false,
                              );

                              setState(() {
                                final idx = _users.indexWhere((u) => u.id == user.id);
                                if (idx != -1) _users[idx] = updatedUser;
                              });

                              nav.pop();

                              AppToast.info(
                                context,
                                'User "${user.name}" suspended and access frozen',
                              );

                              await ApiService.updateUser(
                                id: user.id,
                                isActive: false,
                                token: _token,
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: Color(0xFFFDA4AF),
                                width: 1.2,
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              backgroundColor: Colors.white,
                            ),
                            child: Text(
                              'Suspend user',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFFE11D48),
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () async {
                              final nav = Navigator.of(ctx);

                              final updatedUser = user.copyWith(
                                role: currentRole,
                                isActive: true,
                                projectsCount: assignedProjectIds.length,
                                sitesCount: assignedSiteNames.length,
                              );

                              setState(() {
                                final idx = _users.indexWhere((u) => u.id == user.id);
                                if (idx != -1) _users[idx] = updatedUser;
                              });

                              nav.pop();

                              // Persist user site selections for each project
                              for (final p in projectsList) {
                                final pId = p['id'] as String;
                                if (assignedProjectIds.contains(pId)) {
                                  final pSites = (p['sites'] as List<String>?) ?? [];
                                  final selSites = assignedSiteNames.where((s) => pSites.contains(s)).toSet();
                                  ApiService.setUserSitesForProject(pId, user.id, selSites);
                                  final pUserIds = ApiService.getAssignedUserIdsForProject(pId);
                                  pUserIds.add(user.id);
                                  ApiService.assignUsersToProject(projectId: pId, userIds: pUserIds);
                                } else {
                                  ApiService.setUserSitesForProject(pId, user.id, {});
                                  final pUserIds = ApiService.getAssignedUserIdsForProject(pId);
                                  pUserIds.remove(user.id);
                                  ApiService.assignUsersToProject(projectId: pId, userIds: pUserIds);
                                }
                              }

                              // Use PUT to update only the role
                              final res = await ApiService.updateUser(
                                id: user.id,
                                role: currentRole,
                                token: _token,
                              );

                              if (res['success'] == true && res['data'] is UserModel) {
                                final serverUser = res['data'] as UserModel;
                                setState(() {
                                  final idx = _users.indexWhere((u) => u.id == user.id);
                                  if (idx != -1) {
                                    _users[idx] = serverUser.copyWith(
                                      projectsCount: assignedProjectIds.length,
                                      sitesCount: assignedSiteNames.length,
                                    );
                                  }
                                });
                              }

                              AppToast.success(
                                null,
                                'Role updated to "$currentRole" for ${user.name}',
                              );
                            },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: const Color(0xFF09112A),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: Text(
                            'Done',
                            style: GoogleFonts.outfit(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF09112A),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
