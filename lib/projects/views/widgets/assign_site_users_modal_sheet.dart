import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/project_model.dart';
import '../../../users/models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';

class AssignSiteUsersModalSheet extends StatefulWidget {
  final ProjectModel project;
  final ProjectSiteItem site;
  final String? token;
  final VoidCallback onSaved;

  const AssignSiteUsersModalSheet({
    super.key,
    required this.project,
    required this.site,
    this.token,
    required this.onSaved,
  });

  static Future<void> show(
    BuildContext context, {
    required ProjectModel project,
    required ProjectSiteItem site,
    String? token,
    required VoidCallback onSaved,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AssignSiteUsersModalSheet(
        project: project,
        site: site,
        token: token,
        onSaved: onSaved,
      ),
    );
  }

  @override
  State<AssignSiteUsersModalSheet> createState() => _AssignSiteUsersModalSheetState();
}

class _AssignSiteUsersModalSheetState extends State<AssignSiteUsersModalSheet> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  List<UserModel> _allUsers = [];
  final Set<String> _selectedUserIds = {};
  final Set<String> _previouslyAssignedUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    try {
      final list = await ApiService.fetchUsers(token: widget.token);
      final jobUsers = list.where((u) => u.isJobUser).toList();

      final previouslyAssigned = <String>{};
      for (final u in jobUsers) {
        final assignedSites = ApiService.getAssignedSitesForUserInProject(widget.project.id, u.id);
        if (assignedSites.contains(widget.site.name)) {
          previouslyAssigned.add(u.id);
        }
      }

      if (mounted) {
        setState(() {
          _allUsers = jobUsers;
          _selectedUserIds.addAll(previouslyAssigned);
          _previouslyAssignedUserIds.addAll(previouslyAssigned);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<UserModel> get _filteredUsers {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _allUsers;

    return _allUsers.where((u) {
      final name = u.name.toLowerCase();
      final role = u.role.toLowerCase();
      final company = u.company.toLowerCase();
      final email = (u.email ?? '').toLowerCase();
      return name.contains(query) ||
          role.contains(query) ||
          company.contains(query) ||
          email.contains(query);
    }).toList();
  }

  void _toggleUser(String userId) {
    setState(() {
      if (_selectedUserIds.contains(userId)) {
        _selectedUserIds.remove(userId);
      } else {
        _selectedUserIds.add(userId);
      }
    });
  }

  void _save() {
    // 1. Add all newly selected users to site
    final toAdd = _selectedUserIds.difference(_previouslyAssignedUserIds);
    if (toAdd.isNotEmpty) {
      ApiService.assignUsersToSite(
        projectId: widget.project.id,
        siteName: widget.site.name,
        userIds: toAdd,
      );
    }

    // 2. Remove any unselected users from site
    final toRemove = _previouslyAssignedUserIds.difference(_selectedUserIds);
    for (final uId in toRemove) {
      ApiService.unassignUserFromSite(
        projectId: widget.project.id,
        siteName: widget.site.name,
        userId: uId,
      );
    }

    AppToast.success(
      context,
      'Users updated for "${widget.site.name}" (${_selectedUserIds.length} assigned)',
    );

    widget.onSaved();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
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
        children: [
          // Drag Handle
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

          // Header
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
                        'Assign Users to Site',
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.site.name} • ${widget.project.name}',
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
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

          // Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF0F172A)),
                decoration: InputDecoration(
                  hintText: 'Search users by name, role, company...',
                  hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                  prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF94A3B8)),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ),
          ),

          // Count Info
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'SELECT WORKERS / PERSONNEL',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_selectedUserIds.length} selected',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF4F46E5),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          // User List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF09112A),
                      strokeWidth: 2.5,
                    ),
                  )
                : filtered.isEmpty
                    ? Center(
                        child: Text(
                          _searchController.text.isNotEmpty
                              ? 'No users match "${_searchController.text}"'
                              : 'No available users found',
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            color: const Color(0xFF94A3B8),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final u = filtered[index];
                          final isSelected = _selectedUserIds.contains(u.id);
                          final initials = u.name.trim().isNotEmpty
                              ? u.name.trim().split(' ').map((p) => p.isNotEmpty ? p[0] : '').take(2).join().toUpperCase()
                              : 'U';

                          return InkWell(
                            onTap: () => _toggleUser(u.id),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFF0FDF4) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF86EFAC) : const Color(0xFFE2E8F0),
                                  width: isSelected ? 1.4 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  // Checkbox
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: isSelected ? const Color(0xFF10B981) : Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isSelected ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: isSelected
                                        ? const Center(
                                            child: Icon(Icons.check_rounded, color: Colors.white, size: 16),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 12),

                                  // Avatar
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

                                        // Role keela (below name)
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

                                  // Right Up: Company badge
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
                                      constraints: const BoxConstraints(maxWidth: 110),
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
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),

          // Bottom Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF64748B),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF09112A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      'Save Assignments (${_selectedUserIds.length})',
                      style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

