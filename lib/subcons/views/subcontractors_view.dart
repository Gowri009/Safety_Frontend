import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/subcontractor_model.dart';
import '../../users/models/user_model.dart';
import '../../services/api_service.dart';
import '../../services/app_toast.dart';
import 'widgets/new_subcontractor_bottom_sheet.dart';
import 'widgets/add_subcon_user_bottom_sheet.dart';

class SubcontractorsView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;

  const SubcontractorsView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
  });

  @override
  State<SubcontractorsView> createState() => _SubcontractorsViewState();
}

class _SubcontractorsViewState extends State<SubcontractorsView> {
  final Set<String> _expandedSubconIds = {};

  List<SubcontractorModel> _subcontractors = [];
  List<UserModel> _users = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFromApi();
    ApiService.subconsNotifier.addListener(_onDataUpdated);
    ApiService.usersNotifier.addListener(_onDataUpdated);
  }

  void _onDataUpdated() {
    if (mounted) {
      setState(() {
        _users = List<UserModel>.from(ApiService.cachedUsersList);
      });
      _loadFromApi(true);
    }
  }

  @override
  void dispose() {
    ApiService.subconsNotifier.removeListener(_onDataUpdated);
    ApiService.usersNotifier.removeListener(_onDataUpdated);
    super.dispose();
  }

  /// Fetch subcontractors and users from API
  Future<void> _loadFromApi([bool forceRefresh = false]) async {
    final token = widget.user?['token']?.toString();
    try {
      final results = await Future.wait([
        ApiService.fetchSubcontractors(
          token: token,
          forceRefresh: forceRefresh,
        ),
        ApiService.fetchUsers(
          token: token,
          forceRefresh: forceRefresh,
        ),
      ]);

      if (mounted) {
        final subcons = results[0] as List<SubcontractorModel>;
        final users = results[1] as List<UserModel>;
        setState(() {
          _subcontractors = subcons;
          _users = users;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<UserModel> _getUsersForSubcon(SubcontractorModel subcon) {
    final cName = subcon.companyName.trim().toLowerCase();
    return _users.where((u) {
      if (!u.isJobUser) return false;
      final employer = u.company.trim().toLowerCase();
      return employer == cName ||
          (employer.isNotEmpty && cName.contains(employer)) ||
          (cName.isNotEmpty && employer.contains(cName));
    }).toList();
  }

  void _openNewSubcontractorSheet() {
    final token = widget.user?['token']?.toString();
    NewSubcontractorBottomSheet.show(
      context,
      token: token,
      onSubcontractorCreated: (newSubcon) {
        setState(() {
          _subcontractors.insert(0, newSubcon);
        });

        AppToast.success(
          context,
          'Subcontractor "${newSubcon.companyName}" added successfully!',
        );
      },
    );
  }



  void _openAddUserSheet(SubcontractorModel subcon, [VoidCallback? onDone]) {
    final token = widget.user?['token']?.toString();
    AddSubconUserBottomSheet.show(
      context,
      companyName: subcon.companyName,
      token: token,
      onUserCreated: (newUser) {
        setState(() {
          _users = List<UserModel>.from(_users)..add(newUser);
          final sIdx = _subcontractors.indexWhere((s) => s.id == subcon.id);
          if (sIdx != -1) {
            final count = _getUsersForSubcon(_subcontractors[sIdx]).length;
            _subcontractors[sIdx] = _subcontractors[sIdx].copyWith(usersCount: count);
          }
        });
        onDone?.call();
      },
    );
  }

  Future<void> _toggleSubconStatus(SubcontractorModel subcon) async {
    final token = widget.user?['token']?.toString();
    final newStatus = subcon.status.toLowerCase() == 'active' ? 'Suspended' : 'Active';

    // Optimistic update
    final updatedSubcon = subcon.copyWith(status: newStatus);
    setState(() {
      final idx = _subcontractors.indexWhere((s) => s.id == subcon.id);
      if (idx != -1) {
        _subcontractors[idx] = updatedSubcon;
      }
      if (newStatus == 'Suspended') {
        _expandedSubconIds.remove(subcon.id);
      }
    });

    final res = await ApiService.updateSubcontractor(
      id: subcon.id,
      status: newStatus,
      token: token,
    );

    if (!mounted) return;

    if (res['success'] == true) {
      if (newStatus == 'Active') {
        AppToast.success(context, '${subcon.companyName} marked as Active');
      } else {
        AppToast.info(context, '${subcon.companyName} marked as $newStatus');
      }
    } else {
      // Revert if failed
      setState(() {
        final idx = _subcontractors.indexWhere((s) => s.id == subcon.id);
        if (idx != -1) {
          _subcontractors[idx] = subcon;
        }
      });
      AppToast.error(
        context,
        res['message'] ?? 'Failed to update status',
      );
    }
  }

  void _confirmRemoveUserFromSubcon(
    BuildContext ctx, {
    required UserModel user,
    required SubcontractorModel subcon,
    required VoidCallback onRemoved,
  }) {
    showDialog(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete User',
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
          ),
        ),
        content: Text(
          'Are you sure you want to delete "${user.name}"? This user will be removed from ${subcon.companyName}, projects, sites, and the users list.',
          style: GoogleFonts.outfit(
            fontSize: 13.5,
            color: const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              'Cancel',
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              final userName = user.name;
              final userId = user.id;

              // 1. Optimistic instant removal from UI
              setState(() {
                _users.removeWhere((u) => u.id == userId);
                final sIdx = _subcontractors.indexWhere((s) => s.id == subcon.id);
                if (sIdx != -1) {
                  final remaining = _getUsersForSubcon(_subcontractors[sIdx]).length;
                  _subcontractors[sIdx] = _subcontractors[sIdx].copyWith(usersCount: remaining);
                }
              });

              // 2. Trigger onRemoved callback immediately for smooth UI refresh
              onRemoved();

              // 3. Show instant confirmation toast & snackbar
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Deleted $userName successfully',
                            style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF10B981),
                    duration: const Duration(seconds: 3),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                AppToast.success(context, 'Deleted $userName successfully');
              }

              // 4. Background network delete
              final token = widget.user?['token']?.toString();
              ApiService.deleteUser(id: userId, token: token).then((_) {
                ApiService.onUserDeleted(userId);
              }).catchError((_) {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSubconUsersModal(SubcontractorModel subcon) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final companyUsers = _getUsersForSubcon(subcon);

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                subcon.companyName,
                                style: GoogleFonts.outfit(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${subcon.trade} • ${companyUsers.length} assigned ${companyUsers.length == 1 ? "person" : "personnel"}',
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

                  // Personnel List or Empty State
                  Flexible(
                    child: companyUsers.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF1F5F9),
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
                                    'No users added to this company yet',
                                    style: GoogleFonts.outfit(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF334155),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tap the button above to create a new user for ${subcon.companyName}.',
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
                            itemCount: companyUsers.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final u = companyUsers[index];
                              final initials = u.initials;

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
                                      backgroundColor: u.avatarColor,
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
                                    // User Details: Name, Role (keela), Contact & Projects
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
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

                                          // Role badge keela
                                          Row(
                                            children: [
                                              const Icon(Icons.badge_outlined, size: 12.5, color: Color(0xFF2563EB)),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  u.role.isNotEmpty ? u.role : 'Field Engineer',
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
                                          const SizedBox(height: 3),

                                          // Contact info / Projects
                                          Row(
                                            children: [
                                              if (u.email != null && u.email!.isNotEmpty) ...[
                                                const Icon(Icons.email_outlined, size: 11, color: Color(0xFF64748B)),
                                                const SizedBox(width: 3),
                                                Flexible(
                                                  child: Text(
                                                    u.email!,
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 11,
                                                      color: const Color(0xFF64748B),
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                              ],
                                              const Icon(Icons.business_center_outlined, size: 11, color: Color(0xFF64748B)),
                                              const SizedBox(width: 3),
                                              Text(
                                                '${u.projectsCount} project${u.projectsCount == 1 ? "" : "s"}',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 11,
                                                  color: const Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Remove (✕) Cross Button
                                    InkWell(
                                      onTap: () {
                                        _confirmRemoveUserFromSubcon(
                                          modalCtx,
                                          user: u,
                                          subcon: subcon,
                                          onRemoved: () {
                                            setModalState(() {});
                                            setState(() {});
                                          },
                                        );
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
                            },
                          ),
                  ),

                  // Bottom padding safe area
                  SizedBox(height: 16 + MediaQuery.of(context).padding.bottom),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _toggleExpanded(String id) {
    setState(() {
      if (_expandedSubconIds.contains(id)) {
        _expandedSubconIds.remove(id);
      } else {
        _expandedSubconIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top Navy Section (Header with iSafety)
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

                  // Row 2: (<) Subcontractors   (+)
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
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Subcontractors',
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              Text(
                                '${_subcontractors.length} companies',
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
                      // Amber/Orange Circular Plus Button (+)
                      InkWell(
                        onTap: _openNewSubcontractorSheet,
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
                              color: Color(0xFF0F172A),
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

        // Main Content Area
        Expanded(
          child: Container(
            color: const Color(0xFFF8FAFC),
            child: _isLoading && _subcontractors.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF09112A),
                      strokeWidth: 2.5,
                    ),
                  )
                : _subcontractors.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: ClampingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        itemCount: _subcontractors.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final subcon = _subcontractors[index];
                          final isExpanded = _expandedSubconIds.contains(subcon.id);
                          final companyUsers = _getUsersForSubcon(subcon);
                          return _buildSubcontractorCard(subcon, isExpanded, companyUsers);
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.18),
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
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.business_outlined,
                    color: Color(0xFF64748B),
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No subcontractors yet',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tap the orange + button above to create your first subcontractor.',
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

  Widget _buildSubcontractorCard(
    SubcontractorModel subcon,
    bool isExpanded,
    List<UserModel> companyUsers,
  ) {
    final displayUserCount = companyUsers.length;
    final isActive = subcon.status.toLowerCase() == 'active';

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
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _toggleExpanded(subcon.id),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Badges on left, Chevron on right
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _buildStatusBadge(subcon.status),
                          const SizedBox(width: 8),
                          _buildBizSafeBadge(subcon.bizSafeLevel),
                        ],
                      ),
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: const Color(0xFF94A3B8),
                        size: 22,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Company Name
                  Text(
                    subcon.companyName,
                    style: GoogleFonts.outfit(
                      color: isActive ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Subtitle Badges: Trade, UEN, Users Count Pill Button (clickable, no glow)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Trade Pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.handyman_outlined, size: 12, color: Color(0xFF475569)),
                            const SizedBox(width: 4),
                            Text(
                              subcon.trade,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF334155),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // UEN Tag
                      if (subcon.uen != null && subcon.uen!.trim().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            'UEN ${subcon.uen}',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      // Users Count Pill Button (Opens Modal Sheet!)
                      InkWell(
                        onTap: () => _showSubconUsersModal(subcon),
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
                                size: 13,
                                color: Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 4.5),
                              Text(
                                '$displayUserCount',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF1D4ED8),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Expanded Section: Clean Company Details and Action Buttons
                  if (isExpanded) ...[
                    const SizedBox(height: 14),
                    const Divider(color: Color(0xFFF1F5F9), height: 1),
                    const SizedBox(height: 12),

                    // 3 Action Buttons: [ 👥 Users (X) ]  [ 👤+ Add User ]  [ 🚫 Suspend/Activate ]
                    Row(
                      children: [
                        // Button 1: Users Button (Opens Users modal sheet)
                        Expanded(
                          child: InkWell(
                            onTap: () => _showSubconUsersModal(subcon),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFBFDBFE),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.people_alt_rounded,
                                    size: 15,
                                    color: Color(0xFF2563EB),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Users ($displayUserCount)',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF1D4ED8),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Button 2: Add User Button (Opens Add User Sheet)
                        Expanded(
                          child: InkWell(
                            onTap: isActive
                                ? () => _openAddUserSheet(subcon)
                                : () {
                                    AppToast.warning(
                                      context,
                                      'Company is suspended. Activate to add users.',
                                    );
                                  },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                              decoration: BoxDecoration(
                                color: isActive ? const Color(0xFFECFDF5) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isActive ? const Color(0xFFA7F3D0) : const Color(0xFFCBD5E1),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.person_add_alt_1_rounded,
                                    size: 15,
                                    color: isActive ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Add User',
                                      style: GoogleFonts.outfit(
                                        color: isActive ? const Color(0xFF047857) : const Color(0xFF94A3B8),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Button 3: Suspend / Activate Button
                        Expanded(
                          child: InkWell(
                            onTap: () => _toggleSubconStatus(subcon),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                              decoration: BoxDecoration(
                                color: isActive ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isActive ? const Color(0xFFFECACA) : const Color(0xFFBBF7D0),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isActive ? Icons.block_rounded : Icons.check_circle_outline_rounded,
                                    size: 15,
                                    color: isActive ? const Color(0xFFEF4444) : const Color(0xFF16A34A),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      isActive ? 'Suspend' : 'Activate',
                                      style: GoogleFonts.outfit(
                                        color: isActive ? const Color(0xFFEF4444) : const Color(0xFF16A34A),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final isActive = status.toLowerCase() == 'active';
    final bg = isActive ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final border = isActive ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA);
    final text = isActive ? const Color(0xFF16A34A) : const Color(0xFFEF4444);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.1),
      ),
      child: Text(
        status,
        style: GoogleFonts.outfit(
          color: text,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildBizSafeBadge(String level) {
    final label = level.toLowerCase().contains('bizsafe') ? level : 'bizSAFE $level';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE), width: 1.1),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(
          color: const Color(0xFF2563EB),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
