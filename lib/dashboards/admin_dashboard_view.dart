import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'models/dashboard_stats_model.dart';
import '../services/api_service.dart';
import '../services/app_toast.dart';
import 'widgets/company_admin_header.dart';
import '../more_options/toolbox/admin/toolbox_meeting_picker_view.dart';

class AdminDashboardView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onProfilePressed;
  final VoidCallback? onMenuPressed;
  final ValueChanged<int>? onNavigateTab;
  final VoidCallback? onNavigateToSites;
  final VoidCallback? onNavigateToToolbox;

  const AdminDashboardView({
    super.key,
    this.user,
    this.onProfilePressed,
    this.onMenuPressed,
    this.onNavigateTab,
    this.onNavigateToSites,
    this.onNavigateToToolbox,
  });

  @override
  State<AdminDashboardView> createState() => _AdminDashboardViewState();
}

class _AdminDashboardViewState extends State<AdminDashboardView> {
  // Live dynamic counts populated from backend API
  DashboardStatsModel _stats = const DashboardStatsModel(
    projectsCount: 0,
    sitesCount: 0,
    usersCount: 0,
    subconsCount: 0,
  );

  @override
  void initState() {
    super.initState();
    _loadData();
    ApiService.dataChangeNotifier.addListener(_onDataChanged);
  }

  void _onDataChanged() {
    if (mounted) {
      _loadData(true);
    }
  }

  @override
  void dispose() {
    ApiService.dataChangeNotifier.removeListener(_onDataChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadData(true);
  }

  Future<void> _loadData([bool forceRefresh = false]) async {
    final token = widget.user?['token']?.toString();
    try {
      final fetchedStats = await ApiService.fetchDashboardStats(
        token: token,
        forceRefresh: forceRefresh,
      );

      if (mounted) {
        setState(() {
          _stats = fetchedStats;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top Navy Section (AppBar + Split Line + User Profile + 4 Stat Cards)
        Container(
          color: const Color(0xFF09112A),
          child: SafeArea(
            bottom: false,
            child: CompanyAdminHeader(
              user: widget.user,
              stats: _stats,
              onMenuPressed: widget.onMenuPressed,
              onProfilePressed: widget.onProfilePressed,
              onProjectsPressed: () => widget.onNavigateTab?.call(1),
              onSitesPressed: () {
                if (widget.onNavigateToSites != null) {
                  widget.onNavigateToSites!();
                } else {
                  widget.onNavigateTab?.call(1);
                }
              },
              onUsersPressed: () => widget.onNavigateTab?.call(2),
              onSubconsPressed: () => widget.onNavigateTab?.call(5),
            ),
          ),
        ),

        // Bottom White Content Section (Administration 6 Fields)
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                children: [
                  _buildAdministrationSection(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAdministrationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Administration',
          style: GoogleFonts.outfit(
            color: const Color(0xFF0F172A),
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _buildAdminActionCard(
              label: 'Projects',
              icon: Icons.domain_outlined,
              iconColor: const Color(0xFF2563EB), // Blue
              onTap: () {
                widget.onNavigateTab?.call(1);
              },
            ),
            _buildAdminActionCard(
              label: 'Sites & Locations',
              icon: Icons.location_on_outlined,
              iconColor: const Color(0xFF059669), // Green
              onTap: () {
                if (widget.onNavigateToSites != null) {
                  widget.onNavigateToSites!();
                } else {
                  widget.onNavigateTab?.call(1);
                }
              },
            ),
            _buildAdminActionCard(
              label: 'Users & Access',
              icon: Icons.person_outline_rounded,
              iconColor: const Color(0xFFD97706), // Orange
              onTap: () {
                widget.onNavigateTab?.call(2);
              },
            ),
            _buildAdminActionCard(
              label: 'Subcontractors',
              icon: Icons.people_outline_rounded,
              iconColor: const Color(0xFF7C3AED), // Purple
              onTap: () {
                widget.onNavigateTab?.call(5);
              },
            ),
            _buildAdminActionCard(
              label: 'Competency',
              icon: Icons.workspace_premium_outlined, // Ribbon medal badge
              iconColor: const Color(0xFF059669), // Green/Teal
              onTap: () {
                AppToast.info(context, 'Competency module');
              },
            ),
            _buildAdminActionCard(
              label: 'Safety Analytics',
              icon: Icons.bar_chart_rounded, // 3-bar chart
              iconColor: const Color(0xFF7C3AED), // Purple
              onTap: () {
                AppToast.info(context, 'Safety Analytics module');
              },
            ),
            _buildAdminActionCard(
              label: 'Toolbox Meeting',
              icon: Icons.groups_outlined,
              iconColor: const Color(0xFF006837), // Safety Green
              onTap: () {
                if (widget.onNavigateToToolbox != null) {
                  widget.onNavigateToToolbox!();
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ToolboxMeetingPickerView(
                        user: widget.user,
                        onBack: () => Navigator.of(context).pop(),
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAdminActionCard({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x06000000),
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
