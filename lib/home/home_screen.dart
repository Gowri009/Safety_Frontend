import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth/login/login_screen.dart';
import '../profile/profile_screen.dart';
import '../more_options/more_profile_view.dart';
import 'navbar/home_navbar.dart';

import '../dashboards/admin_dashboard_view.dart';
import '../dashboards/worker_dashboard_view.dart';
import '../dashboards/widgets/company_admin_drawer.dart';
import '../projects/views/projects_view.dart';
import '../users/views/users_view.dart';
import '../roles/views/roles_view.dart';
import '../permits/views/permit_view.dart';
import '../permits/views/permit_types_master_view.dart';
import '../permits/views/ai_permit_generator_view.dart';
import '../subcons/views/subcontractors_view.dart';
import '../more_options/loa/letter_of_appointment_view.dart';
import '../more_options/gate_pass/gate_epass_view.dart';
import '../more_options/toolbox/toolbox_talk_view.dart';
import '../more_options/equipment/plant_and_equipment_view.dart';
import '../more_options/inspections/site_desk_inspection_view.dart';
import '../more_options/near_miss/near_miss_report_view.dart';
import '../certificates/views/user_certificates_view.dart';
import '../more_options/incident/incident_register_view.dart';
import '../more_options/emergency/emergency_stop_view.dart';
import '../more_options/audit/safety_walkaround_audit_view.dart';
import '../more_options/performance/safety_performance_view.dart';
import '../more_options/permit_assessment/permit_assessment_view.dart';
import '../more_options/permit_approval/permit_approvals_view.dart';
import '../more_options/documents/document_types_view.dart';
import '../shifts/views/work_shifts_view.dart';
import '../sites/views/sites_view.dart';
import '../more_options/toolbox/admin/toolbox_meeting_picker_view.dart';
import '../more_options/toolbox/worker/worker_toolbox_meetings_view.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic>? user;
  final int initialIndex;

  const HomeScreen({super.key, this.user, this.initialIndex = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _currentIndex;
  late String _selectedMenuItem;
  int _dashboardRefreshKey = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _selectedMenuItem = _getItemNameForIndex(_currentIndex);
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
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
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

  String _getItemNameForIndex(int index) {
    switch (index) {
      case 0:
        return 'Dashboard';
      case 1:
        return 'Project';
      case 2:
        return 'Users (Own Company & Sub Contractor)';
      case 3:
        return 'Roles & Permissions';
      case 4:
        return 'Permits';
      case 5:
        return 'Sub Contractor';
      case 6:
        return 'More';
      case 7:
        return 'My Profile';
      default:
        return 'Dashboard';
    }
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
      _selectedMenuItem = _getItemNameForIndex(index);
      if (index == 0) {
        _dashboardRefreshKey++;
      }
    });
  }

  void _handleMenuSelection(String item) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    setState(() {
      _selectedMenuItem = item;
      final lower = item.toLowerCase().trim();

      if (lower.contains('site') || lower.contains('location')) {
        _selectedMenuItem = 'Sites & Locations';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SitesView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }

      if (lower.contains('appointment') || lower.contains('loa')) {
        _selectedMenuItem = 'Letter of Appointment (LOA)';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LetterOfAppointmentView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }

      if (lower.contains('document types') || lower == 'document types') {
        _selectedMenuItem = 'Document Types';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DocumentTypesView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }

      if (lower.contains('certificate') || lower == 'user certificates') {
        _selectedMenuItem = 'User Certificates';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => UserCertificatesView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }

      if (lower.contains('work shift') || lower == 'work shift' || lower == 'shifts' || lower.contains('shift timing')) {
        _selectedMenuItem = 'Work Shift';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WorkShiftsView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }

      if (lower == 'permit types' || lower == 'permit type' || lower.contains('permit type')) {
        _selectedMenuItem = 'Permit Types';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PermitTypesMasterView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('assessment') || lower.contains('permit assessment')) {
        _selectedMenuItem = 'Permit Assessment (WSO)';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PermitAssessmentView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('approval') || lower.contains('permit approvals')) {
        _selectedMenuItem = 'Permit Approvals (PM)';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PermitApprovalsView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower == 'permit checklist' ||
          lower.contains('checklist') ||
          lower == 'permits, permit checklist') {
        _selectedMenuItem = 'Permits, Permit Checklist';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AiPermitGeneratorView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('gate') || lower.contains('e-pass') || lower.contains('epass')) {
        _selectedMenuItem = 'Gate E-Pass';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => GateEPassView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower == 'toolbox talk' || (lower.contains('talk') && !lower.contains('walk'))) {
        _selectedMenuItem = 'Toolbox Talk';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ToolboxTalkView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('toolbox meeting') || lower.contains('toolbox') || lower.contains('tbm')) {
        _selectedMenuItem = 'Toolbox Meeting';
        Navigator.of(context).push(
          MaterialPageRoute(
            // Admins first pick an open meeting to continue, or start a new one
            builder: (_) => _isSuperAdmin
                ? ToolboxMeetingPickerView(
                    user: widget.user,
                    onBack: () => Navigator.of(context).pop(),
                    onItemSelected: (selected) => _handleMenuSelection(selected),
                  )
                : WorkerToolboxMeetingsView(
                    user: widget.user,
                    onBack: () => Navigator.of(context).pop(),
                  ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('machinery') || lower.contains('equipment') || lower.contains('plant') || lower.contains('ppe')) {
        final isPpe = lower.contains('non machinery') || lower.contains('ppe');
        _selectedMenuItem = isPpe ? 'Non Machinery - PPE' : 'Machinery - Equipments';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PlantAndEquipmentView(
              user: widget.user,
              initialTabIndex: isPpe ? 3 : 0,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('inspection') || lower.contains('site desk')) {
        _selectedMenuItem = 'Inspections';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SiteDeskInspectionView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('near miss') || lower.contains('near-miss')) {
        _selectedMenuItem = 'Report Near Miss';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NearMissReportView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('incident')) {
        _selectedMenuItem = 'Incident';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => IncidentRegisterView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('emergency')) {
        _selectedMenuItem = 'Emergency Stop';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EmergencyStopView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('audit') || lower.contains('walkaround')) {
        _selectedMenuItem = 'Audit';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SafetyWalkaroundAuditView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower.contains('performance') || lower.contains('safety performance')) {
        _selectedMenuItem = 'Safety Performance';
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SafetyPerformanceView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
              onItemSelected: (selected) => _handleMenuSelection(selected),
            ),
          ),
        ).then((_) {
          if (mounted) {
            setState(() {
              _selectedMenuItem = _getItemNameForIndex(_currentIndex);
            });
          }
        });
        return;
      }


      if (lower == 'dashboard' || lower.contains('settings')) {
        _currentIndex = 0;
        _selectedMenuItem = 'Dashboard';
      } else if (lower.contains('project')) {
        _currentIndex = 1;
        _selectedMenuItem = 'Project';
      } else if (lower.contains('role') || lower.contains('permission')) {
        _currentIndex = 3;
        _selectedMenuItem = 'Roles & Permissions';
      } else if ((lower == 'permits' || lower == 'permit' || lower.contains('permits to work')) && !lower.contains('permit type')) {
        _currentIndex = 4;
        _selectedMenuItem = 'Permits';
      } else if (lower.contains('user')) {
        _currentIndex = 2;
        _selectedMenuItem = 'Users (Own Company & Sub Contractor)';
      } else if (lower.contains('subcon') || lower.contains('sub contractor') || lower.contains('subcontractor')) {
        _currentIndex = 5;
        _selectedMenuItem = 'Sub Contractor';
      } else if (lower.contains('profile')) {
        _currentIndex = 7;
        _selectedMenuItem = 'My Profile';
      } else {
        _currentIndex = 6;
        _selectedMenuItem = item;
      }
    });
  }

  bool get _isSuperAdmin {
    if (widget.user == null) return false;
    final signinRole = (widget.user!['signinRole'] ?? widget.user!['signin_role_name'] ?? '').toString().trim().toLowerCase();
    final role = (widget.user!['role'] ?? widget.user!['roleName'] ?? '').toString().trim().toLowerCase();
    return signinRole.contains('superadmin') ||
        signinRole == 'admin' ||
        role.contains('superadmin') ||
        role.contains('company admin');
  }

  Widget _buildHomeView() {
    if (!_isSuperAdmin) {
      return WorkerDashboardView(
        user: widget.user,
        onProfilePressed: () => _onTabSelected(7),
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
        onOpenToolbox: () => _handleMenuSelection('Toolbox Meeting'),
      );
    }

    return AdminDashboardView(
      key: ValueKey(_dashboardRefreshKey),
      user: widget.user,
      onNavigateTab: _onTabSelected,
      onNavigateToSites: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SitesView(
              user: widget.user,
              onBack: () => Navigator.of(context).pop(),
            ),
          ),
        );
      },
      onNavigateToToolbox: () => _handleMenuSelection('Toolbox Meeting'),
      onProfilePressed: () => _onTabSelected(7),
      onMenuPressed: () {
        _scaffoldKey.currentState?.openDrawer();
      },
    );
  }

  Widget _buildBody() {
    return IndexedStack(
      index: _currentIndex.clamp(0, 7),
      children: [
        _buildHomeView(),
        ProjectsView(
          user: widget.user,
          onBack: () => _onTabSelected(0),
          onNavigateToSites: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SitesView(
                  user: widget.user,
                  onBack: () => Navigator.of(context).pop(),
                ),
              ),
            );
          },
          onMenuPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        UsersView(
          user: widget.user,
          onBack: () => _onTabSelected(0),
          onMenuPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        RolesView(
          user: widget.user,
          onBack: () => _onTabSelected(0),
          onMenuPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        PermitView(
          user: widget.user,
          onBack: () => _onTabSelected(0),
          onMenuPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
          onItemSelected: _handleMenuSelection,
        ),
        SubcontractorsView(
          user: widget.user,
          onBack: () => _onTabSelected(0),
          onMenuPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        MoreProfileView(
          user: widget.user,
          onNavigateTab: _onTabSelected,
          onItemSelected: _handleMenuSelection,
          onBack: () => _onTabSelected(0),
        ),
        SafeArea(
          top: true,
          bottom: false,
          child: ProfileContent(
            user: widget.user,
            onBack: () => _onTabSelected(0),
            onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF09112A),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: _selectedMenuItem,
        onItemSelected: _handleMenuSelection,
        onLogout: () {
          _showLogoutDialog(context);
        },
      ),
      body: _buildBody(),
      bottomNavigationBar: _isSuperAdmin
          ? HomeNavBar(
              currentIndex: _currentIndex,
              isSuperAdmin: _isSuperAdmin,
              onTabSelected: _onTabSelected,
              onToolboxSelected: () => _handleMenuSelection('Toolbox Meeting'),
              onLogout: () {
                _showLogoutDialog(context);
              },
            )
          : null,
    );
  }
}
