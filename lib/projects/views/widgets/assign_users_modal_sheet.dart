import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/project_model.dart';
import '../../../users/models/user_model.dart';
import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';

class AssignUsersModalSheet extends StatefulWidget {
  final ProjectModel project;
  final String? token;
  final ValueChanged<int> onUsersAssigned;

  const AssignUsersModalSheet({
    super.key,
    required this.project,
    this.token,
    required this.onUsersAssigned,
  });

  static Future<void> show(
    BuildContext context, {
    required ProjectModel project,
    String? token,
    required ValueChanged<int> onUsersAssigned,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AssignUsersModalSheet(
        project: project,
        token: token,
        onUsersAssigned: onUsersAssigned,
      ),
    );
  }

  @override
  State<AssignUsersModalSheet> createState() => _AssignUsersModalSheetState();
}

class _AssignUsersModalSheetState extends State<AssignUsersModalSheet> {
  bool _isLoading = true;
  List<UserModel> _users = [];
  final Set<String> _selectedUserIds = {};
  final Map<String, Set<String>> _userSelectedSites = {};
  List<String> _availableSiteNames = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final list = await ApiService.fetchUsers(token: widget.token);

      // Collect sites for this project only
      final pSites = widget.project.sites.map((s) => s.name).toList();
      final trackedSites = ApiService.getSitesForProject(widget.project.id)?.map((s) => s.name).toList() ?? [];
      final combined = {...pSites, ...trackedSites}.toList();

      final previouslyAssigned = ApiService.getAssignedUserIdsForProject(widget.project.id);

      if (mounted) {
        setState(() {
          _users = list.where((u) => u.isJobUser).toList();
          _availableSiteNames = combined;
          _selectedUserIds.addAll(previouslyAssigned);

          // Populate existing site selections for each user
          for (final u in _users) {
            final hasRecord = ApiService.hasUserSitesRecord(widget.project.id, u.id);
            final existingSites = ApiService.getAssignedSitesForUserInProject(widget.project.id, u.id);
            if (hasRecord) {
              _userSelectedSites[u.id] = Set<String>.from(existingSites);
            } else if (_selectedUserIds.contains(u.id) && _availableSiteNames.isNotEmpty) {
              _userSelectedSites[u.id] = {_availableSiteNames.first};
            } else {
              _userSelectedSites[u.id] = {};
            }
          }

          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _toggleUser(String id) {
    setState(() {
      if (_selectedUserIds.contains(id)) {
        _selectedUserIds.remove(id);
      } else {
        _selectedUserIds.add(id);
        if ((_userSelectedSites[id] == null || _userSelectedSites[id]!.isEmpty) && _availableSiteNames.isNotEmpty) {
          _userSelectedSites[id] = {_availableSiteNames.first};
        }
      }
    });
  }

  void _toggleUserSite(String userId, String siteName) {
    setState(() {
      final set = _userSelectedSites.putIfAbsent(userId, () => <String>{});
      if (set.contains(siteName)) {
        set.remove(siteName);
      } else {
        set.add(siteName);
      }
    });
  }

  void _save() {
    final assignedCount = _selectedUserIds.length;

    // Persist per-user site assignments for this project
    for (final u in _users) {
      if (_selectedUserIds.contains(u.id)) {
        final sites = _userSelectedSites[u.id] ?? <String>{};
        ApiService.setUserSitesForProject(widget.project.id, u.id, sites);
      } else {
        ApiService.setUserSitesForProject(widget.project.id, u.id, {});
      }
    }

    // Persist assigned users for this project & sync across app
    ApiService.assignUsersToProject(
      projectId: widget.project.id,
      userIds: _selectedUserIds,
    );

    widget.onUsersAssigned(assignedCount);
    Navigator.of(context).pop();

    AppToast.success(
      context,
      '$assignedCount user${assignedCount == 1 ? '' : 's'} assigned to "${widget.project.name}"',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row: Title with bold project name + round close button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                      letterSpacing: -0.2,
                    ),
                    children: [
                      const TextSpan(text: 'Assign users · '),
                      TextSpan(
                        text: widget.project.name,
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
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
          const SizedBox(height: 16),

          // User Cards List
          Flexible(
            child: _isLoading
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF09112A),
                      ),
                    ),
                  )
                : _users.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFFFBEB),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.people_outline_rounded,
                                  color: Color(0xFFD97706),
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'No users available',
                                style: GoogleFonts.outfit(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Create users first in the Users & Access module.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _users.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final user = _users[index];
                          final isSelected = _selectedUserIds.contains(user.id);
                          final userSites = _userSelectedSites[user.id] ?? <String>{};

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFF10B981) // Green border when selected
                                    : const Color(0xFFE2E8F0),
                                width: isSelected ? 1.5 : 1.1,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x06000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // User Row: Green check box + Name + Role
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      GestureDetector(
                                        onTap: () => _toggleUser(user.id),
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            color: isSelected ? const Color(0xFF10B981) : Colors.white,
                                            borderRadius: BorderRadius.circular(6),
                                            border: isSelected
                                                ? null
                                                : Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                                          ),
                                          child: isSelected
                                              ? const Icon(Icons.check_rounded, color: Colors.white, size: 16)
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () => _toggleUser(user.id),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      user.name,
                                                      style: GoogleFonts.outfit(
                                                        fontSize: 15,
                                                        fontWeight: FontWeight.w700,
                                                        color: const Color(0xFF0F172A),
                                                      ),
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                    decoration: BoxDecoration(
                                                      color: user.isInternal ? const Color(0xFFF1F5F9) : const Color(0xFFFEF3C7),
                                                      borderRadius: BorderRadius.circular(6),
                                                      border: Border.all(
                                                        color: user.isInternal ? const Color(0xFFCBD5E1) : const Color(0xFFFDE68A),
                                                        width: 0.8,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      user.isInternal ? 'Internal' : user.company,
                                                      style: GoogleFonts.outfit(
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.w700,
                                                        color: user.isInternal ? const Color(0xFF475569) : const Color(0xFFB45309),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                user.role,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 12.5,
                                                  color: const Color(0xFF64748B),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Site pills row (shown when user is selected)
                                  if (isSelected && _availableSiteNames.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: _availableSiteNames.map((site) {
                                        final isSiteSel = userSites.contains(site);
                                        return GestureDetector(
                                          onTap: () => _toggleUserSite(user.id, site),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSiteSel ? const Color(0xFF09112A) : Colors.white,
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(
                                                color: isSiteSel
                                                    ? const Color(0xFF09112A)
                                                    : const Color(0xFFE2E8F0),
                                                width: 1.1,
                                              ),
                                            ),
                                            child: Text(
                                              site,
                                              style: GoogleFonts.outfit(
                                                fontSize: 12,
                                                fontWeight: isSiteSel ? FontWeight.w700 : FontWeight.w500,
                                                color: isSiteSel ? Colors.white : const Color(0xFF64748B),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 16),

          // Bottom Action: Single Orange "Done" Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: const Color(0xFF09112A),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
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
        ],
      ),
    );
  }
}
