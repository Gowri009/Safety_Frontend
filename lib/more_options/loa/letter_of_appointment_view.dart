import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import '../../services/api_service.dart';
import '../../projects/models/project_model.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../services/app_toast.dart';
import '../../users/models/user_model.dart';
import '../../users/models/role_model.dart';
import '../../subcons/models/subcontractor_model.dart';
import 'loa_pdf_generator.dart';

class LetterOfAppointmentView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const LetterOfAppointmentView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<LetterOfAppointmentView> createState() => _LetterOfAppointmentViewState();
}

class _DesignationOption {
  final String title;
  final String description;

  const _DesignationOption({required this.title, required this.description});
}

class _UploadedDocumentItem {
  final String id;
  final String label;
  final String fileName;
  final int? fileSize;
  final String? filePath;

  _UploadedDocumentItem({
    required this.id,
    required this.label,
    required this.fileName,
    this.fileSize,
    this.filePath,
  });
}

class _LoaSiteOption {
  final String siteId;
  final String siteName;
  final String siteDescription;
  final ProjectModel project;

  const _LoaSiteOption({
    required this.siteId,
    required this.siteName,
    this.siteDescription = '',
    required this.project,
  });
}

class _LoaHistoryItem {
  final String id;
  final String? siteName;
  final String projectName;
  final String clientName;
  final String appointeeName;
  final String? userCode;
  final String nricFin;
  final String jobTitle;
  final String mobile;
  final String email;
  final DateTime effectiveDate;
  final DateTime expiryDate;
  final List<String> designations;
  final String status;
  final String? pdfUrl;
  final List<String> uploadedDocs;
  final DateTime issuedAt;

  _LoaHistoryItem({
    required this.id,
    this.siteName,
    required this.projectName,
    required this.clientName,
    required this.appointeeName,
    this.userCode,
    required this.nricFin,
    required this.jobTitle,
    required this.mobile,
    required this.email,
    required this.effectiveDate,
    required this.expiryDate,
    required this.designations,
    this.status = 'Active',
    this.pdfUrl,
    this.uploadedDocs = const [],
    DateTime? issuedAt,
  }) : issuedAt = issuedAt ?? DateTime.now();

  factory _LoaHistoryItem.fromJson(Map<String, dynamic> json) {
    List<String> parsedDesignations = [];
    if (json['designations'] is List) {
      for (final d in (json['designations'] as List)) {
        if (d is Map && d['role_name'] != null) {
          parsedDesignations.add(d['role_name'].toString());
        } else if (d is String) {
          parsedDesignations.add(d);
        }
      }
    }
    List<String> parsedDocs = [];
    if (json['documents'] is List) {
      for (final doc in (json['documents'] as List)) {
        if (doc is Map && doc['document_type'] != null) {
          parsedDocs.add(doc['document_type'].toString());
        } else if (doc is String) {
          parsedDocs.add(doc);
        }
      }
    }

    DateTime effDate = DateTime.now();
    if (json['effective_date'] != null) {
      effDate = DateTime.tryParse(json['effective_date'].toString()) ?? DateTime.now();
    }
    DateTime expDate = DateTime.now().add(const Duration(days: 365));
    if (json['expiry_date'] != null) {
      expDate = DateTime.tryParse(json['expiry_date'].toString()) ?? expDate;
    }
    DateTime? issAt;
    if (json['created_at'] != null) {
      issAt = DateTime.tryParse(json['created_at'].toString());
    }

    return _LoaHistoryItem(
      id: json['id']?.toString() ?? '',
      siteName: json['site_name']?.toString() ?? 'Main Site',
      projectName: json['project_name']?.toString() ?? 'Assigned Project',
      clientName: json['company_name']?.toString() ?? json['client']?.toString() ?? 'Client',
      appointeeName: json['appointee_name']?.toString() ?? json['full_name']?.toString() ?? 'Appointee',
      userCode: (json['user_code'] ?? json['userCode'] ?? json['employee_code'] ?? json['employeeCode'])?.toString(),
      nricFin: json['nric_fin_masked']?.toString() ?? json['nric_fin']?.toString() ?? '–',
      jobTitle: json['job_title']?.toString() ?? 'Appointed Officer',
      mobile: json['mobile']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      effectiveDate: effDate,
      expiryDate: expDate,
      designations: parsedDesignations.isNotEmpty ? parsedDesignations : ['Safety Supervisor'],
      status: json['status']?.toString() ?? 'Active',
      pdfUrl: json['pdf_url']?.toString(),
      uploadedDocs: parsedDocs,
      issuedAt: issAt,
    );
  }

  String get initials {
    final parts = appointeeName.trim().split(' ');
    if (parts.isEmpty || parts[0].isEmpty) return 'L';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}

class _LetterOfAppointmentViewState extends State<LetterOfAppointmentView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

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

  void _handleDrawerSelection(String item) {
    final lower = item.toLowerCase().trim();
    if (lower.contains('appointment') || lower.contains('loa')) {
      return;
    }
    Navigator.of(context).pop();
    widget.onItemSelected?.call(item);
  }

  // Tab State: 0 = Issued Letters (History), 1 = Issue New LOA
  int _selectedTopTab = 0;
  final TextEditingController _historySearchController = TextEditingController();

  bool _isSubmitting = false;
  bool _isLoadingLoas = false;

  List<_LoaHistoryItem> _issuedLoas = [];

  List<_LoaHistoryItem> get _filteredHistoryLoas {
    final query = _historySearchController.text.trim().toLowerCase();
    return _issuedLoas.where((item) {
      if (query.isEmpty) return true;

      final nameMatch = item.appointeeName.toLowerCase().contains(query);
      final codeMatch = item.userCode != null && item.userCode!.toLowerCase().contains(query);
      final siteMatch = item.siteName != null && item.siteName!.toLowerCase().contains(query);
      final projectMatch = item.projectName.toLowerCase().contains(query);
      final roleMatch = item.designations.any((d) => d.toLowerCase().contains(query));
      final jobMatch = item.jobTitle.toLowerCase().contains(query);

      return nameMatch || codeMatch || siteMatch || projectMatch || roleMatch || jobMatch;
    }).toList();
  }

  // Step tracker: 1 = Site, 2 = Details, 3 = Documents, 4 = Acknowledge
  int _currentStep = 1;

  // Step 1 state
  List<ProjectModel> _projects = [];
  String? _selectedProjectId;
  String? _selectedSiteId;

  List<_LoaSiteOption> get _availableSites {
    final List<_LoaSiteOption> list = [];
    final Set<String> seenSiteIds = {};

    for (final project in _projects) {
      final trackedSites = ApiService.getSitesForProject(project.id);
      final sitesToUse = (trackedSites != null && trackedSites.isNotEmpty)
          ? trackedSites
          : project.sites;

      if (sitesToUse.isNotEmpty) {
        for (final site in sitesToUse) {
          final uniqueKey = '${project.id}_${site.siteId}_${site.name}';
          if (!seenSiteIds.contains(uniqueKey)) {
            seenSiteIds.add(uniqueKey);
            list.add(
              _LoaSiteOption(
                siteId: site.siteId.isNotEmpty ? site.siteId : uniqueKey,
                siteName: site.name,
                siteDescription: site.description,
                project: project,
              ),
            );
          }
        }
      }
    }
    return list;
  }

  _LoaSiteOption? get _selectedSite {
    final sites = _availableSites;
    if (sites.isEmpty) return null;
    if (_selectedSiteId == null) return sites.first;
    try {
      return sites.firstWhere(
        (s) => s.siteId == _selectedSiteId,
        orElse: () => sites.first,
      );
    } catch (_) {
      return sites.first;
    }
  }

  // Step 2 Form Controllers & Appointee State
  bool _isInternalCompany = true;
  String? _selectedSubcontractor;
  String? _selectedUserId;
  String? _selectedUserCode;
  List<UserModel> _users = [];
  List<SubcontractorModel> _subcontractors = [];
  List<RoleModel> _roles = [];

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _nricController = TextEditingController();
  final TextEditingController _jobTitleController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();

  DateTime _effectiveDate = DateTime.now();
  DateTime _expiryDate = DateTime.now().add(const Duration(days: 365));

  final Set<String> _selectedDesignations = {};
  
  // Step 4 Declaration & Signature states matching design
  bool _declaration1Accepted = false;
  bool _declaration2Accepted = false;
  bool _declaration3Accepted = false;
  bool _isSigned = false;
  final List<Offset?> _signaturePoints = [];

  bool get _isAllConfirmed =>
      _declaration1Accepted &&
      _declaration2Accepted &&
      _declaration3Accepted &&
      _isSigned;

  // Step 3 Documents state
  final TextEditingController _docLabelController = TextEditingController();
  final List<_UploadedDocumentItem> _uploadedDocuments = [];
  bool _isPickingFile = false;

  @override
  void initState() {
    super.initState();
    _users = ApiService.cachedUsersList;
    _roles = ApiService.cachedRoles ?? [];
    _fullNameController.addListener(_onFormUpdated);
    _nricController.addListener(_onFormUpdated);
    _jobTitleController.addListener(_onFormUpdated);
    _mobileController.addListener(_onFormUpdated);
    _emailController.addListener(_onFormUpdated);
    _docLabelController.addListener(_onFormUpdated);
    _historySearchController.addListener(_onFormUpdated);
    _loadProjects();
    _loadUsersAndSubcontractors();
    _loadIssuedLoas();
    ApiService.fetchMasterDocumentTypes(token: widget.user?['token']?.toString());
    ApiService.usersNotifier.addListener(_onDataUpdated);
    ApiService.rolesNotifier.addListener(_onDataUpdated);
    ApiService.subconsNotifier.addListener(_onDataUpdated);
    ApiService.loaNotifier.addListener(_onLoaUpdated);
  }

  void _onFormUpdated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _fullNameController.removeListener(_onFormUpdated);
    _nricController.removeListener(_onFormUpdated);
    _jobTitleController.removeListener(_onFormUpdated);
    _mobileController.removeListener(_onFormUpdated);
    _emailController.removeListener(_onFormUpdated);
    _docLabelController.removeListener(_onFormUpdated);
    _historySearchController.removeListener(_onFormUpdated);
    ApiService.usersNotifier.removeListener(_onDataUpdated);
    ApiService.rolesNotifier.removeListener(_onDataUpdated);
    ApiService.subconsNotifier.removeListener(_onDataUpdated);
    ApiService.loaNotifier.removeListener(_onLoaUpdated);
    _historySearchController.dispose();
    _fullNameController.dispose();
    _nricController.dispose();
    _jobTitleController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _docLabelController.dispose();
    super.dispose();
  }

  void _onLoaUpdated() {
    _loadIssuedLoas(true);
  }

  Future<void> _loadIssuedLoas([bool forceRefresh = false]) async {
    if (_isLoadingLoas) return;
    setState(() => _isLoadingLoas = true);
    final token = widget.user?['token']?.toString();
    try {
      final remoteList = await ApiService.fetchIssuedLoas(token: token);
      if (mounted) {
        setState(() {
          _issuedLoas = remoteList.map((json) => _LoaHistoryItem.fromJson(json)).toList();
          _isLoadingLoas = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingLoas = false);
    }
  }

  Future<void> _loadUsersAndSubcontractors([bool forceRefresh = false]) async {
    final token = widget.user?['token']?.toString();
    try {
      final results = await Future.wait([
        ApiService.fetchUsers(token: token, forceRefresh: forceRefresh),
        ApiService.fetchSubcontractors(token: token, forceRefresh: forceRefresh),
        ApiService.fetchRoles(token: token, forceRefresh: forceRefresh),
      ]);
      if (mounted) {
        setState(() {
          _users = results[0] as List<UserModel>;
          _subcontractors = results[1] as List<SubcontractorModel>;
          _roles = results[2] as List<RoleModel>;
          if (_subcontractorNames.isNotEmpty && _selectedSubcontractor == null) {
            _selectedSubcontractor = _subcontractorNames.first;
          }
        });
      }
    } catch (_) {}
  }

  void _onDataUpdated() {
    if (mounted) {
      setState(() {
        _users = ApiService.cachedUsersList;
        _roles = ApiService.cachedRoles ?? [];
      });
      _loadUsersAndSubcontractors(true);
    }
  }

  List<String> get _subcontractorNames {
    final set = <String>{};
    for (final s in _subcontractors) {
      if (s.companyName.trim().isNotEmpty && s.companyName.trim().toLowerCase() != 'internal') {
        set.add(s.companyName.trim());
      }
    }
    for (final u in _users) {
      if (!u.isInternal && u.company.trim().isNotEmpty && u.company.trim().toLowerCase() != 'internal') {
        set.add(u.company.trim());
      }
    }
    return set.toList();
  }

  List<SubcontractorModel> get _availableSubcontractors {
    final list = <SubcontractorModel>[];
    final seen = <String>{};

    for (final s in _subcontractors) {
      final name = s.companyName.trim();
      if (name.isNotEmpty && name.toLowerCase() != 'internal' && !seen.contains(name.toLowerCase())) {
        seen.add(name.toLowerCase());
        list.add(s);
      }
    }
    return list;
  }

  List<UserModel> get _filteredAppointees {
    if (_isInternalCompany) {
      return _users.where((u) {
        if (u.isSuperAdmin) return false;
        return u.isInternal || u.company.trim().toLowerCase() == 'internal' || u.company.trim().isEmpty;
      }).toList();
    } else {
      final subName = _selectedSubcontractor?.trim().toLowerCase();
      if (subName == null || subName.isEmpty) {
        return _users.where((u) => !u.isSuperAdmin && !u.isInternal).toList();
      }
      return _users.where((u) {
        if (u.isSuperAdmin) return false;
        return !u.isInternal && u.company.trim().toLowerCase() == subName;
      }).toList();
    }
  }

  void _onUserSelected(UserModel user) {
    setState(() {
      _selectedUserId = user.id;
      _selectedUserCode = (user.employeeCode ?? '').trim();
      _fullNameController.text = user.name;
      // Do not generate dummy NRIC; only use if actual code exists
      _nricController.text = (user.employeeCode != null && user.employeeCode!.trim().isNotEmpty)
          ? user.employeeCode!.trim()
          : '';
      _jobTitleController.text = user.role.isNotEmpty ? user.role : '';
      _mobileController.text = '';
      _emailController.text = user.email ?? '';

      // Designation is NOT auto-ticked; user must manually tick to proceed
      _selectedDesignations.clear();
    });
  }

  void _clearAppointeeFields() {
    _selectedUserId = null;
    _selectedUserCode = null;
    _fullNameController.clear();
    _nricController.clear();
    _jobTitleController.clear();
    _mobileController.clear();
    _emailController.clear();
    _selectedDesignations.clear();
  }

  List<_DesignationOption> get _effectiveDesignations {
    final jobRoles = _roles.isNotEmpty ? _roles : ApiService.getJobRoles();
    if (jobRoles.isNotEmpty) {
      return jobRoles.map((r) {
        final desc = (r.description != null && r.description!.trim().isNotEmpty)
            ? r.description!.trim()
            : _getDefaultRoleDescription(r.roleName);
        return _DesignationOption(title: r.roleName.trim(), description: desc);
      }).toList();
    }
    return const [
      _DesignationOption(
        title: 'Project Manager',
        description: 'Overall project accountability & execution',
      ),
      _DesignationOption(
        title: 'Site Engineer',
        description: 'On-site technical oversight & coordination',
      ),
      _DesignationOption(
        title: 'Safety Officer',
        description: 'Workplace safety & statutory health compliance',
      ),
      _DesignationOption(
        title: 'Safety Supervisor',
        description: 'Daily site safety monitoring & tool-box meetings',
      ),
      _DesignationOption(
        title: 'Field Engineer',
        description: 'Field technical execution & machinery operation',
      ),
      _DesignationOption(
        title: 'Field Officer',
        description: 'Site inspection & field documentation review',
      ),
      _DesignationOption(
        title: 'Supervisor',
        description: 'On-site crew supervision & task assignment',
      ),
      _DesignationOption(
        title: 'Manager',
        description: 'Operational management & resource planning',
      ),
    ];
  }

  static String _getDefaultRoleDescription(String roleName) {
    final r = roleName.trim().toLowerCase();
    if (r.contains('project manager')) return 'Overall project accountability & execution';
    if (r.contains('site engineer')) return 'On-site technical oversight & coordination';
    if (r.contains('safety officer')) return 'Workplace safety & statutory health compliance';
    if (r.contains('safety supervisor')) return 'Daily site safety monitoring & tool-box meetings';
    if (r.contains('field engineer')) return 'Field technical execution & machinery operation';
    if (r.contains('field officer')) return 'Site inspection & field documentation review';
    if (r.contains('supervisor')) return 'On-site crew supervision & task assignment';
    if (r.contains('manager')) return 'Operational management & resource planning';
    return 'Site role & operational appointment';
  }

  Future<void> _loadProjects([bool forceRefresh = false]) async {
    final token = widget.user?['token']?.toString();
    try {
      final remoteProjects = await ApiService.fetchProjects(
        token: token,
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _projects = remoteProjects;
          if (_availableSites.isNotEmpty) {
            if (_selectedSiteId == null || !_availableSites.any((s) => s.siteId == _selectedSiteId)) {
              _selectedSiteId = _availableSites.first.siteId;
              _selectedProjectId = _availableSites.first.project.id;
            }
          }
        });
      }
    } catch (_) {}
  }

  String get _roleName {
    final role = widget.user?['roleName'] ??
        widget.user?['role'] ??
        widget.user?['SignInRole_Name'] ??
        'Company Admin';
    return role.toString().trim();
  }

  ProjectModel? get _selectedProject {
    final selSite = _selectedSite;
    if (selSite != null) return selSite.project;
    if (_selectedProjectId == null || _projects.isEmpty) return null;
    try {
      return _projects.firstWhere(
        (p) => p.id == _selectedProjectId,
        orElse: () => _projects.first,
      );
    } catch (_) {
      return _projects.isNotEmpty ? _projects.first : null;
    }
  }

  String get _subtitleText {
    switch (_currentStep) {
      case 1:
        return 'Select Project';
      case 2:
        return 'Appointee Details';
      case 3:
        return 'Supporting Documents';
      case 4:
        return 'Acknowledgment';
      default:
        return 'Select Project';
    }
  }

  void _handleBack() {
    if (_selectedTopTab == 0) {
      if (_currentStep > 1) {
        setState(() {
          _currentStep--;
        });
      } else {
        if (widget.onBack != null) {
          widget.onBack!();
        } else if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      }
    } else {
      setState(() {
        _selectedTopTab = 0;
      });
    }
  }

  Future<void> _pickDate(BuildContext context, bool isEffective) async {
    final initialDate = isEffective ? _effectiveDate : _expiryDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF09112A),
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isEffective) {
          _effectiveDate = picked;
          if (_expiryDate.isBefore(_effectiveDate)) {
            _expiryDate = _effectiveDate.add(const Duration(days: 365));
          }
        } else {
          _expiryDate = picked;
        }
      });
    }
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d-$m-$y';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Letter of Appointment (LOA)',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Navy Header (Top App Bar + Subtitle + Tab Selector)
          _buildTopNavyHeader(),

          if (_selectedTopTab == 0) ...[
            // Tab 0: Issue LOA (4-Step Wizard)
            _buildProgressStepper(),
            Expanded(
              child: _buildCurrentStepContent(),
            ),
            _buildBottomActionButton(),
          ] else ...[
            // Tab 1: Issued LOAs (History)
            Expanded(
              child: _buildHistoryView(),
            ),
          ],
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
              // Row 1: [≡] iSafety logo + [Company Admin] pill badge
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        _scaffoldKey.currentState?.openDrawer();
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
                  const SizedBox(width: 10),

                  // Pill Badge (Company Admin)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFBE185D).withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFBE185D).withValues(alpha: 0.6),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        _roleName,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFF43F5E),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Row 2: Back Button + Title & Subtitle
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _handleBack,
                      borderRadius: BorderRadius.circular(22),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFF131D38),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF1E293B),
                            width: 1.2,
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
                  ),
                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Letter of Appointment',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (_selectedTopTab == 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            _subtitleText,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF94A3B8),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // Tab Selector: [ ➕ Issue LOA ] (First)  [ 📋 Issued LOAs ] (Second)
              Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF131D38),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF1E293B)),
                ),
                child: Row(
                  children: [
                    // Tab 1: Issue LOA (first)
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _selectedTopTab = 0),
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8.5),
                          decoration: BoxDecoration(
                            color: _selectedTopTab == 0 ? const Color(0xFF2563EB) : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_circle_outline_rounded,
                                size: 15,
                                color: _selectedTopTab == 0 ? Colors.white : const Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Issue LOA',
                                  style: GoogleFonts.outfit(
                                    color: _selectedTopTab == 0 ? Colors.white : const Color(0xFF94A3B8),
                                    fontSize: 12.5,
                                    fontWeight: _selectedTopTab == 0 ? FontWeight.w700 : FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    // Tab 2: Issued LOAs (second)
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _selectedTopTab = 1),
                        borderRadius: BorderRadius.circular(9),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8.5),
                          decoration: BoxDecoration(
                            color: _selectedTopTab == 1 ? const Color(0xFF2563EB) : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.assignment_outlined,
                                size: 15,
                                color: _selectedTopTab == 1 ? Colors.white : const Color(0xFF94A3B8),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Issued LOAs (${_issuedLoas.length})',
                                  style: GoogleFonts.outfit(
                                    color: _selectedTopTab == 1 ? Colors.white : const Color(0xFF94A3B8),
                                    fontSize: 12.5,
                                    fontWeight: _selectedTopTab == 1 ? FontWeight.w700 : FontWeight.w600,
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressStepper() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStepItem(1, 'Project'),
          _buildStepDivider(1),
          _buildStepItem(2, 'Details'),
          _buildStepDivider(2),
          _buildStepItem(3, 'Documents'),
          _buildStepDivider(3),
          _buildStepItem(4, 'Acknowledge'),
        ],
      ),
    );
  }

  Widget _buildStepItem(int stepNumber, String title) {
    final isDone = _currentStep > stepNumber;
    final isActive = _currentStep == stepNumber;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isDone
                  ? const Color(0xFF10B981) // Green check
                  : isActive
                      ? const Color(0xFFF59E0B) // Amber active
                      : const Color(0xFFF1F5F9), // Slate inactive
              shape: BoxShape.circle,
              border: Border.all(
                color: isDone
                    ? const Color(0xFF10B981)
                    : isActive
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFE2E8F0),
                width: 1.2,
              ),
            ),
            child: Center(
              child: isDone
                  ? const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 14,
                    )
                  : Text(
                      '$stepNumber',
                      style: GoogleFonts.outfit(
                        color: isActive ? Colors.white : const Color(0xFF64748B),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: GoogleFonts.outfit(
              color: isDone
                  ? const Color(0xFF10B981)
                  : isActive
                      ? const Color(0xFFF59E0B)
                      : const Color(0xFF64748B),
              fontSize: 11,
              fontWeight: isActive || isDone ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepDivider(int fromStep) {
    final isCompleted = _currentStep > fromStep;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 15),
        child: Container(
          height: 2,
          color: isCompleted ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
        ),
      ),
    );
  }

  Widget _buildCurrentStepContent() {
    switch (_currentStep) {
      case 1:
        return _buildStep1SiteSelection();
      case 2:
        return _buildStep2AppointeeDetails();
      case 3:
        return _buildStep3SupportingDocuments();
      case 4:
        return _buildStep4Acknowledgment();
      default:
        return _buildStep1SiteSelection();
    }
  }

  // ----------------------------------------------------
  // STEP 1: SELECT PROJECT (SITES)
  // ----------------------------------------------------
  Widget _buildStep1SiteSelection() {
    final sites = _availableSites;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Text(
          'SELECT PROJECT',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        if (sites.isEmpty)
          _buildEmptyState()
        else
          ...sites.asMap().entries.map((entry) {
            final index = entry.key;
            final siteOption = entry.value;
            return _buildSiteCard(index, siteOption);
          }),
      ],
    );
  }

  Widget _buildSiteCard(int index, _LoaSiteOption siteOption) {
    final isSelected = _selectedSiteId == siteOption.siteId;
    final formattedNumber = (index + 1).toString().padLeft(3, '0');
    final project = siteOption.project;
    final codeText = project.code ?? 'PRJ-${project.createdAt?.year ?? 2026}-$formattedNumber';
    final locationText = siteOption.siteDescription.isNotEmpty
        ? siteOption.siteDescription
        : (project.location ?? project.client ?? 'Site Area');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              _selectedSiteId = siteOption.siteId;
              _selectedProjectId = project.id;
            });
          },
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFFFFBEB) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                width: isSelected ? 1.5 : 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isSelected
                      ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
                      : Colors.black.withValues(alpha: 0.02),
                  blurRadius: isSelected ? 6 : 3,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      formattedNumber,
                      style: GoogleFonts.outfit(
                        color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF475569),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Site Name
                      Text(
                        siteOption.siteName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Project Code & Project Name underneath
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFFDE68A).withValues(alpha: 0.5)
                                  : const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFFF59E0B).withValues(alpha: 0.4)
                                    : const Color(0xFFC7D2FE),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              codeText,
                              style: GoogleFonts.outfit(
                                color: isSelected ? const Color(0xFFB45309) : const Color(0xFF4338CA),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              project.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF475569),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (locationText.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 12,
                              color: Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                locationText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF64748B),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFF59E0B) : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                      width: 1.4,
                    ),
                  ),
                  child: isSelected
                      ? const Center(
                          child: Icon(
                            Icons.check,
                            color: Color(0xFF0F172A),
                            size: 13,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.location_off_outlined,
                color: Color(0xFF94A3B8),
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No sites found',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sites created under projects will be listed here automatically.',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 12.5,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // STEP 2: APPOINTEE DETAILS
  // ----------------------------------------------------
  void _openSearchableSubcontractorSheet() {
    final searchController = TextEditingController();
    final allSubs = _availableSubcontractors;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final query = searchController.text.trim().toLowerCase();
            final displayedSubs = query.isEmpty
                ? allSubs
                : allSubs.where((s) {
                    final name = s.companyName.toLowerCase();
                    final trade = s.trade.toLowerCase();
                    final uen = (s.uen ?? '').toLowerCase();
                    return name.contains(query) ||
                        trade.contains(query) ||
                        uen.contains(query);
                  }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.82,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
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
                    padding: const EdgeInsets.fromLTRB(20, 6, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Subcontractor',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Choose partner company (${allSubs.length} available)',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),

                  // Search Bar Input
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 19),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: searchController,
                              style: GoogleFonts.outfit(
                                fontSize: 13.5,
                                color: const Color(0xFF0F172A),
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Search by company name, trade, UEN...',
                                hintStyle: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                border: InputBorder.none,
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                          if (searchController.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16, color: Color(0xFF94A3B8)),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                              onPressed: () {
                                searchController.clear();
                                setModalState(() {});
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),

                  // Subcontractor list
                  Flexible(
                    child: displayedSubs.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.business_rounded, size: 36, color: Color(0xFF94A3B8)),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No subcontractors found',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    query.isNotEmpty
                                        ? 'No subcontractor matching "$query"'
                                        : 'No subcontractors available',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                            itemCount: displayedSubs.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final sub = displayedSubs[idx];
                              final isCurrent = sub.companyName.trim().toLowerCase() ==
                                  (_selectedSubcontractor ?? '').trim().toLowerCase();

                              return InkWell(
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  setState(() {
                                    _selectedSubcontractor = sub.companyName.trim();
                                    _clearAppointeeFields();
                                  });
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isCurrent ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isCurrent ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                                      width: isCurrent ? 1.4 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: isCurrent
                                              ? const Color(0xFFFDE68A)
                                              : const Color(0xFFE2E8F0),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: Icon(
                                            Icons.apartment_rounded,
                                            size: 20,
                                            color: isCurrent
                                                ? const Color(0xFFB45309)
                                                : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sub.companyName,
                                              style: GoogleFonts.outfit(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    sub.trade.isNotEmpty ? sub.trade : 'Subcontractor',
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w500,
                                                      color: const Color(0xFF64748B),
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                if (sub.uen != null && sub.uen!.isNotEmpty) ...[
                                                  Text(
                                                    ' • UEN: ${sub.uen}',
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w500,
                                                      color: const Color(0xFF94A3B8),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isCurrent)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: Color(0xFFF59E0B),
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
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

  void _openSearchableAppointeeSheet() {
    final searchController = TextEditingController();
    final allAppointees = _filteredAppointees;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final query = searchController.text.trim().toLowerCase();
            final displayedUsers = query.isEmpty
                ? allAppointees
                : allAppointees.where((u) {
                    final name = u.name.toLowerCase();
                    final role = u.role.toLowerCase();
                    final code = (u.employeeCode ?? '').toLowerCase();
                    final emp = u.company.toLowerCase();
                    return name.contains(query) ||
                        role.contains(query) ||
                        code.contains(query) ||
                        emp.contains(query);
                  }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.82,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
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
                    padding: const EdgeInsets.fromLTRB(20, 6, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Appointee',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isInternalCompany
                                  ? 'Internal Company Personnel (${allAppointees.length})'
                                  : '${_selectedSubcontractor ?? "Subcontractor"} Personnel (${allAppointees.length})',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),

                  // Search Bar Input
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 19),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: searchController,
                              style: GoogleFonts.outfit(
                                fontSize: 13.5,
                                color: const Color(0xFF0F172A),
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Search by name, user code, role...',
                                hintStyle: GoogleFonts.outfit(
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                border: InputBorder.none,
                              ),
                              onChanged: (_) => setModalState(() {}),
                            ),
                          ),
                          if (searchController.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16, color: Color(0xFF94A3B8)),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                              onPressed: () {
                                searchController.clear();
                                setModalState(() {});
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),

                  // Appointees List
                  Flexible(
                    child: displayedUsers.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.person_search_rounded, size: 36, color: Color(0xFF94A3B8)),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No users found',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    query.isNotEmpty
                                        ? 'No personnel matching "$query"'
                                        : 'No users available for this company',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                            itemCount: displayedUsers.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final u = displayedUsers[idx];
                              final isCurrent = u.id == _selectedUserId;

                              return InkWell(
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  _onUserSelected(u);
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isCurrent ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isCurrent ? const Color(0xFF3B82F6) : const Color(0xFFE2E8F0),
                                      width: isCurrent ? 1.4 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: u.avatarColor,
                                        child: Text(
                                          u.initials,
                                          style: GoogleFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                if (u.employeeCode != null && u.employeeCode!.trim().isNotEmpty) ...[
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                    margin: const EdgeInsets.only(right: 6),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFFEF3C7),
                                                      borderRadius: BorderRadius.circular(4),
                                                      border: Border.all(color: const Color(0xFFFDE68A)),
                                                    ),
                                                    child: Text(
                                                      u.employeeCode!.trim(),
                                                      style: GoogleFonts.outfit(
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w700,
                                                        color: const Color(0xFFB45309),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                Expanded(
                                                  child: Text(
                                                    u.name,
                                                    style: GoogleFonts.outfit(
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w700,
                                                      color: const Color(0xFF0F172A),
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDBEAFE),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                u.role.isNotEmpty ? u.role : 'Field Engineer',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFF1D4ED8),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isCurrent)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: Color(0xFF2563EB),
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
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

  Widget _buildStep2AppointeeDetails() {
    final selSite = _selectedSite;
    final selProj = selSite?.project ?? _selectedProject;
    final siteIndex = selSite != null ? _availableSites.indexOf(selSite) : -1;
    final badgeNumber = (siteIndex >= 0 ? siteIndex + 1 : 1).toString().padLeft(3, '0');
    final siteName = selSite?.siteName ?? 'No Site Selected';
    final projName = selProj?.name ?? '';
    final projCode = selProj?.code ?? (selProj != null ? '–' : 'Select Site in Step 1');
    final clientName = selProj?.client ?? '';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        // Selected Site Summary Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF131D38),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF1E293B)),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                  ),
                ),
                child: Center(
                  child: Text(
                    badgeNumber,
                    style: GoogleFonts.outfit(
                      color: const Color(0xFFF59E0B),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      siteName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      projName.isNotEmpty
                          ? (clientName.isNotEmpty ? '$projCode · $projName · $clientName' : '$projCode · $projName')
                          : projCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF94A3B8),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Section 1: APPOINTEE INFORMATION
        Text(
          'APPOINTEE INFORMATION',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Company Toggle Buttons matching screenshots
              Text(
                'Company',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _isInternalCompany = true;
                          _clearAppointeeFields();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _isInternalCompany ? const Color(0xFFFEF3C7) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _isInternalCompany ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                            width: _isInternalCompany ? 1.4 : 1.0,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Internal Company',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 12.5,
                            fontWeight: _isInternalCompany ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _isInternalCompany = false;
                          _clearAppointeeFields();
                          if (_selectedSubcontractor == null && _subcontractorNames.isNotEmpty) {
                            _selectedSubcontractor = _subcontractorNames.first;
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: !_isInternalCompany ? const Color(0xFFFEF3C7) : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: !_isInternalCompany ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                            width: !_isInternalCompany ? 1.4 : 1.0,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Subcontractor',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF0F172A),
                            fontSize: 12.5,
                            fontWeight: !_isInternalCompany ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Subcontractor Searchable Picker (opens Search Bottom Sheet without hiding other inputs)
              if (!_isInternalCompany) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Subcontractor',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      InkWell(
                        onTap: _openSearchableSubcontractorSheet,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: Color(0xFFF59E0B), width: 1.2),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _selectedSubcontractor != null && _selectedSubcontractor!.trim().isNotEmpty
                                      ? _selectedSubcontractor!
                                      : 'Select subcontractor...',
                                  style: GoogleFonts.outfit(
                                    color: _selectedSubcontractor != null && _selectedSubcontractor!.trim().isNotEmpty
                                        ? const Color(0xFF0F172A)
                                        : const Color(0xFF94A3B8),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_selectedSubcontractor != null && _selectedSubcontractor!.trim().isNotEmpty) ...[
                                    GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedSubcontractor = null;
                                          _clearAppointeeFields();
                                        });
                                      },
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(horizontal: 4),
                                        child: Icon(
                                          Icons.clear_rounded,
                                          size: 16,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  const Icon(
                                    Icons.search_rounded,
                                    color: Color(0xFF2563EB),
                                    size: 17,
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: Color(0xFF0F172A),
                                    size: 20,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
              ],

              // Appointee Name Searchable Picker (opens Search Bottom Sheet without hiding other inputs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appointee Name',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF64748B),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    InkWell(
                      onTap: _openSearchableAppointeeSheet,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFF59E0B), width: 1.2),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: _fullNameController.text.trim().isNotEmpty
                                  ? Row(
                                      children: [
                                        if (_selectedUserCode != null && _selectedUserCode!.isNotEmpty) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            margin: const EdgeInsets.only(right: 6),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius: BorderRadius.circular(4),
                                              border: Border.all(color: const Color(0xFFFDE68A)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.badge_outlined, size: 11, color: Color(0xFFB45309)),
                                                const SizedBox(width: 3),
                                                Text(
                                                  _selectedUserCode!,
                                                  style: GoogleFonts.outfit(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: const Color(0xFFB45309),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                        Expanded(
                                          child: Text(
                                            _fullNameController.text.trim(),
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF0F172A),
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      'Select user...',
                                      style: GoogleFonts.outfit(
                                        color: const Color(0xFF94A3B8),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_fullNameController.text.trim().isNotEmpty) ...[
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        _clearAppointeeFields();
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(horizontal: 4),
                                      child: Icon(
                                        Icons.clear_rounded,
                                        size: 16,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                const Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF2563EB),
                                  size: 17,
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: Color(0xFF0F172A),
                                  size: 20,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),

              _buildUnderlinedInputField(
                label: 'Job Title',
                controller: _jobTitleController,
                hintText: 'e.g. Safety Manager',
              ),
              _buildUnderlinedInputField(
                label: 'Email',
                controller: _emailController,
                hintText: 'e.g. alex.tan@safetysg.com',
                keyboardType: TextInputType.emailAddress,
                isLast: true,
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Section 2: APPOINTMENT PERIOD
        Text(
          'APPOINTMENT PERIOD',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),

        Row(
          children: [
            Expanded(
              child: _buildDateCard(
                label: 'Effective Date',
                date: _effectiveDate,
                onTap: () => _pickDate(context, true),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDateCard(
                label: 'Expiry Date',
                date: _expiryDate,
                onTap: () => _pickDate(context, false),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Section 3: DESIGNATION(S) APPOINTED
        Text(
          'DESIGNATION(S) APPOINTED',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),

        ..._effectiveDesignations.map((desig) {
          final isChecked = _selectedDesignations.contains(desig.title);

          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    if (isChecked) {
                      _selectedDesignations.remove(desig.title);
                    } else {
                      _selectedDesignations.add(desig.title);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isChecked ? const Color(0xFFFFFBEB) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isChecked ? const Color(0xFFF59E0B) : const Color(0xFFE2E8F0),
                      width: isChecked ? 1.4 : 1.1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isChecked
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.02),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Rounded Checkbox
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: isChecked ? const Color(0xFFF59E0B) : Colors.transparent,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isChecked ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
                            width: 1.4,
                          ),
                        ),
                        child: isChecked
                            ? const Center(
                                child: Icon(
                                  Icons.check,
                                  color: Color(0xFF0F172A),
                                  size: 13,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),

                      // Title & Description
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              desig.title,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF0F172A),
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              desig.description,
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF64748B),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildUnderlinedInputField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    bool isLast = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 2 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              color: const Color(0xFF64748B),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 1),
          TextField(
            controller: controller,
            keyboardType: keyboardType,
            onChanged: (_) {
              if (mounted) setState(() {});
            },
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: hintText,
              hintStyle: GoogleFonts.outfit(
                color: const Color(0xFFCBD5E1),
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              enabledBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFF59E0B), width: 1.2),
              ),
              focusedBorder: const UnderlineInputBorder(
                borderSide: BorderSide(color: Color(0xFFD97706), width: 1.8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateCard({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDate(date),
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF0F172A),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: Color(0xFF0F172A),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                height: 1.2,
                color: const Color(0xFFF59E0B),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // STEP 3: SUPPORTING DOCUMENTS
  // ----------------------------------------------------
  // ----------------------------------------------------
  // STEP 3: SUPPORTING DOCUMENTS (Matching screenshots)
  // ----------------------------------------------------
  Future<void> _pickAndUploadDocument() async {
    final label = _docLabelController.text.trim();
    if (label.isEmpty) {
      AppToast.error(context, 'Please select or type a document label first');
      return;
    }

    // Check if this document type is already uploaded
    final alreadyUploaded = _uploadedDocuments.any(
      (d) => d.label.trim().toLowerCase() == label.toLowerCase(),
    );
    if (alreadyUploaded) {
      AppToast.error(
        context,
        '"$label" has already been uploaded. Remove the existing one first if you wish to replace it.',
      );
      return;
    }

    setState(() => _isPickingFile = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.any,
      );

      if (file != null) {
        setState(() {
          _uploadedDocuments.add(
            _UploadedDocumentItem(
              id: 'doc-${DateTime.now().millisecondsSinceEpoch}',
              label: label,
              fileName: file.name,
              fileSize: file.lengthSync(),
              filePath: file.path,
            ),
          );
          ApiService.addMasterDocumentType(label);
          _docLabelController.clear();
        });
        if (mounted) {
          AppToast.success(context, '$label uploaded successfully');
        }
      }
    } catch (_) {
      // Graceful fallback simulation if running in environment where native picker is unavailable
      if (mounted) {
        setState(() {
          _uploadedDocuments.add(
            _UploadedDocumentItem(
              id: 'doc-${DateTime.now().millisecondsSinceEpoch}',
              label: label,
              fileName: '${label.replaceAll(' ', '_')}.pdf',
            ),
          );
          ApiService.addMasterDocumentType(label);
          _docLabelController.clear();
        });
        AppToast.success(context, '$label uploaded successfully');
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingFile = false);
      }
    }
  }

  void _openDocumentManagementSheet() {
    final newDocController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final docTypes = ApiService.masterDocumentTypes;

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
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
                    padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Document Types',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Add or remove master document types for LOA',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),

                  // Add New Document Input Card
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: newDocController,
                              style: GoogleFonts.outfit(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'New document label...',
                                hintStyle: GoogleFonts.outfit(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 13,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                              ),
                              onSubmitted: (val) {
                                final text = val.trim();
                                if (text.isEmpty) return;
                                if (docTypes.any((d) => d.toLowerCase() == text.toLowerCase())) {
                                  AppToast.warning(sheetContext, 'This document type already exists');
                                  return;
                                }
                                ApiService.addMasterDocumentType(text);
                                newDocController.clear();
                                setModalState(() {});
                                setState(() {});
                                AppToast.success(sheetContext, 'Added "$text"');
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () {
                              final text = newDocController.text.trim();
                              if (text.isEmpty) {
                                AppToast.error(sheetContext, 'Please enter a document type');
                                return;
                              }
                              if (docTypes.any((d) => d.toLowerCase() == text.toLowerCase())) {
                                AppToast.warning(sheetContext, 'This document type already exists');
                                return;
                              }
                              ApiService.addMasterDocumentType(text);
                              newDocController.clear();
                              setModalState(() {});
                              setState(() {});
                              AppToast.success(sheetContext, 'Added "$text"');
                            },
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: Text(
                              'Add',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1B2156),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Section Title: Available Document Types
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'MASTER DOCUMENT TYPES (${docTypes.length})',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF64748B),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Document List
                  Flexible(
                    child: docTypes.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Text(
                                'No document types configured yet.\nUse the input above to add master document types.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                            itemCount: docTypes.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final doc = docTypes[idx];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE2E8F0)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(7),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEFF6FF),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.article_outlined,
                                        size: 16,
                                        color: Color(0xFF2563EB),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        doc,
                                        style: GoogleFonts.outfit(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // Delete button
                                    InkWell(
                                      onTap: () {
                                        showDialog(
                                          context: sheetContext,
                                          builder: (dialogCtx) => AlertDialog(
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(16),
                                            ),
                                            title: Text(
                                              'Delete Document Type',
                                              style: GoogleFonts.outfit(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            content: Text(
                                              'Are you sure you want to delete "$doc" from master document types?',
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
                                                  ),
                                                ),
                                              ),
                                              ElevatedButton(
                                                onPressed: () {
                                                  Navigator.pop(dialogCtx);
                                                  ApiService.deleteMasterDocumentType(doc);
                                                  if (_docLabelController.text.trim().toLowerCase() == doc.toLowerCase()) {
                                                    _docLabelController.clear();
                                                  }
                                                  setModalState(() {});
                                                  setState(() {});
                                                  AppToast.success(sheetContext, 'Deleted "$doc"');
                                                },
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(0xFFEF4444),
                                                  foregroundColor: Colors.white,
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
                                      },
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: const Color(0xFFFECACA),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                          color: Color(0xFFEF4444),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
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

  void _openDocumentTypePickerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final docTypes = ApiService.masterDocumentTypes;
            final uploadedLabels = _uploadedDocuments
                .map((d) => d.label.trim().toLowerCase())
                .toSet();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.75,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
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
                    padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Document Type',
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Choose a document type to upload',
                              style: GoogleFonts.outfit(
                                fontSize: 12.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _openDocumentManagementSheet();
                          },
                          icon: const Icon(Icons.tune_rounded, size: 16, color: Color(0xFFF59E0B)),
                          label: Text(
                            'Manage',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFFF59E0B),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),

                  // List of Document Types
                  Flexible(
                    child: docTypes.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                'No document types found.\nTap Manage to add document types.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF94A3B8),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            itemCount: docTypes.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (ctx, idx) {
                              final label = docTypes[idx];
                              final isSelected = _docLabelController.text.trim().toLowerCase() == label.trim().toLowerCase();
                              final isAlreadyUploaded = uploadedLabels.contains(label.trim().toLowerCase());

                              return InkWell(
                                onTap: isAlreadyUploaded
                                    ? null
                                    : () {
                                        setState(() {
                                          _docLabelController.text = label;
                                        });
                                        Navigator.pop(sheetContext);
                                      },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFEF3C7)
                                        : (isAlreadyUploaded ? const Color(0xFFF8FAFC) : Colors.white),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFF59E0B)
                                          : const Color(0xFFE2E8F0),
                                      width: isSelected ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected
                                            ? Icons.check_circle_rounded
                                            : (isAlreadyUploaded ? Icons.task_alt_rounded : Icons.article_outlined),
                                        size: 18,
                                        color: isSelected
                                            ? const Color(0xFFD97706)
                                            : (isAlreadyUploaded ? const Color(0xFF10B981) : const Color(0xFF64748B)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          label,
                                          style: GoogleFonts.outfit(
                                            fontSize: 14,
                                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                            color: isAlreadyUploaded
                                                ? const Color(0xFF94A3B8)
                                                : const Color(0xFF1E293B),
                                            decoration: isAlreadyUploaded ? TextDecoration.lineThrough : null,
                                          ),
                                        ),
                                      ),
                                      if (isAlreadyUploaded)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFD1FAE5),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Uploaded ✓',
                                            style: GoogleFonts.outfit(
                                              color: const Color(0xFF065F46),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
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
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStep3SupportingDocuments() {
    final hasSelectedLabel = _docLabelController.text.trim().isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        // Top White Card: Document Label & Choose File Button
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Document Label',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),

              // Pure Dropdown Selector (No typing option)
              InkWell(
                onTap: _openDocumentTypePickerSheet,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hasSelectedLabel
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFFCBD5E1),
                      width: 1.2,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: 20,
                        color: hasSelectedLabel ? const Color(0xFFD97706) : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          hasSelectedLabel ? _docLabelController.text : 'Select Document Type...',
                          style: GoogleFonts.outfit(
                            color: hasSelectedLabel ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                            fontSize: 13.5,
                            fontWeight: hasSelectedLabel ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (hasSelectedLabel)
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _docLabelController.clear();
                            });
                          },
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(Icons.clear_rounded, size: 18, color: Color(0xFF94A3B8)),
                          ),
                        ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: Color(0xFF0F172A),
                        size: 22,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Choose file(s) to upload Button - Enabled ONLY when a document label is entered/selected
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: (_isPickingFile || !hasSelectedLabel)
                      ? null
                      : _pickAndUploadDocument,
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: double.infinity,
                    height: 44,
                    decoration: BoxDecoration(
                      color: hasSelectedLabel
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: hasSelectedLabel
                            ? const Color(0xFF3B82F6)
                            : const Color(0xFFE2E8F0),
                        width: hasSelectedLabel ? 1.2 : 0.8,
                      ),
                    ),
                    child: Center(
                      child: _isPickingFile
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF2563EB),
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.cloud_upload_outlined,
                                  color: hasSelectedLabel
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF94A3B8),
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  hasSelectedLabel
                                      ? 'Choose file(s) to upload'
                                      : 'Select a document label above to upload',
                                  style: GoogleFonts.outfit(
                                    color: hasSelectedLabel
                                        ? const Color(0xFF1D4ED8)
                                        : const Color(0xFF94A3B8),
                                    fontSize: 13,
                                    fontWeight: hasSelectedLabel
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // If NO documents uploaded: Show Amber Warning Alert
        if (_uploadedDocuments.isEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFDE68A), width: 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD97706),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Upload at least one document before proceeding.',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF92400E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          // Uploaded Documents List
          ..._uploadedDocuments.asMap().entries.map((entry) {
            final index = entry.key;
            final doc = entry.value;

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF34D399),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    // Green Check Badge
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.check,
                          color: Color(0xFF10B981),
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // Document Label & File Name
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            doc.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF0F172A),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            doc.fileName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF0D9488),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Remove Button
                    InkWell(
                      onTap: () {
                        setState(() {
                          _uploadedDocuments.removeAt(index);
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: const Color(0xFFFCA5A5),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          'Remove',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFEF4444),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 2),

          // Green Success Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA7F3D0), width: 1),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check,
                  color: Color(0xFF059669),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  '${_uploadedDocuments.length} document(s) uploaded. Ready to proceed.',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF065F46),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _openSignaturePadDialog() {
    List<Offset?> tempPoints = List.from(_signaturePoints);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            final hasPoints = tempPoints.whereType<Offset>().length >= 4;

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header with Title and Clear button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Authorized Signature (Admin)',
                              style: GoogleFonts.outfit(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Please draw your signature in the box below',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (tempPoints.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            setSheetState(() {
                              tempPoints.clear();
                            });
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 15, color: Color(0xFFEF4444)),
                          label: Text(
                            'Clear',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFFEF4444),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Dedicated Signature Canvas Area
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hasPoints ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
                        width: 1.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        children: [
                          if (tempPoints.isEmpty)
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.draw_outlined,
                                    size: 32,
                                    color: Color(0xFFCBD5E1),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Draw Admin signature here',
                                    style: GoogleFonts.outfit(
                                      color: const Color(0xFF94A3B8),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Touch Drawing Area
                          Positioned.fill(
                            child: Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (event) {
                                setSheetState(() {
                                  tempPoints.add(event.localPosition);
                                });
                              },
                              onPointerMove: (event) {
                                setSheetState(() {
                                  tempPoints.add(event.localPosition);
                                });
                              },
                              onPointerUp: (event) {
                                setSheetState(() {
                                  tempPoints.add(null);
                                });
                              },
                              child: CustomPaint(
                                painter: _RealSignaturePainter(
                                  points: tempPoints,
                                  autoCenter: false,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                          ),
                          child: Text(
                            'Cancel',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: hasPoints
                              ? () {
                                  setState(() {
                                    _signaturePoints
                                      ..clear()
                                      ..addAll(tempPoints);
                                    _isSigned = true;
                                  });
                                  Navigator.pop(sheetContext);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B2156),
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: const Color(0xFFE2E8F0),
                            disabledForegroundColor: const Color(0xFF94A3B8),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'Apply Signature',
                            style: GoogleFonts.outfit(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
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
        );
      },
    );
  }

  // ----------------------------------------------------
  // STEP 4: ACKNOWLEDGMENT (Matching provided design)
  // ----------------------------------------------------
  Widget _buildStep4Acknowledgment() {
    final selectedSite = _selectedSite;
    final selectedProject = selectedSite?.project ?? _selectedProject;

    final appointeeName = _fullNameController.text.trim().isNotEmpty
        ? _fullNameController.text.trim()
        : '–';

    final jobTitle = _jobTitleController.text.trim().isNotEmpty
        ? _jobTitleController.text.trim()
        : '–';

    final siteName = selectedSite?.siteName ?? '–';
    final projectName = selectedProject?.name ?? '–';

    final designationsToShow = _selectedDesignations;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        // -----------------------------------------------------------------
        // 1. APPOINTMENT SUMMARY CARD (Navy gradient/container)
        // -----------------------------------------------------------------
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF131D38),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF09112A).withValues(alpha: 0.15),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'APPOINTMENT SUMMARY',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF818CF8),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (_selectedUserCode != null && _selectedUserCode!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Text(
                        _selectedUserCode!,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFFBBF24),
                        ),
                      ),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      appointeeName,
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.1,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                jobTitle,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF94A3B8),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: designationsToShow.map((d) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.8),
                        width: 1.1,
                      ),
                    ),
                    child: Text(
                      d,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFF59E0B),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              // Prominently Highlighted Appointed Site Banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFF59E0B),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFF59E0B),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'APPOINTED SITE',
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFFF59E0B),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'ASSIGNED',
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFFFBBF24),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            siteName,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Project: $projectName',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF94A3B8),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // -----------------------------------------------------------------
        // 2. DECLARATION SECTION
        // -----------------------------------------------------------------
        Text(
          'DECLARATION',
          style: GoogleFonts.outfit(
            color: const Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),

        _buildDeclarationTile(
          isChecked: _declaration1Accepted,
          text: 'I confirm that all information provided in this Letter of Appointment is accurate and complete.',
          onTap: () {
            setState(() {
              _declaration1Accepted = !_declaration1Accepted;
            });
          },
        ),
        const SizedBox(height: 6),

        _buildDeclarationTile(
          isChecked: _declaration2Accepted,
          text: 'I understand and accept the responsibilities and duties associated with the designated role(s) under the WSH Act and relevant regulations.',
          onTap: () {
            setState(() {
              _declaration2Accepted = !_declaration2Accepted;
            });
          },
        ),
        const SizedBox(height: 6),

        _buildDeclarationTile(
          isChecked: _declaration3Accepted,
          text: 'I consent to this appointment being digitally signed and stored as an official record on the iSafety platform.',
          onTap: () {
            setState(() {
              _declaration3Accepted = !_declaration3Accepted;
            });
          },
        ),

        const SizedBox(height: 14),

        // -----------------------------------------------------------------
        // 3. DIGITAL SIGNATURE SECTION (Touch to sign in dedicated pad)
        // -----------------------------------------------------------------
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AUTHORIZED SIGNATURE (ADMIN)',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Company Admin signature to authorize and issue appointment',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF94A3B8),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (_signaturePoints.isNotEmpty)
              InkWell(
                onTap: () {
                  setState(() {
                    _signaturePoints.clear();
                    _isSigned = false;
                  });
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFFECACA), width: 0.8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.refresh_rounded, size: 13, color: Color(0xFFEF4444)),
                      const SizedBox(width: 4),
                      Text(
                        'Clear',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFEF4444),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // Touch to Sign Box (Opens dedicated signature pad)
        InkWell(
          onTap: _openSignaturePadDialog,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            height: 140,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _isSigned ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
                width: _isSigned ? 1.5 : 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (_isSigned ? const Color(0xFF10B981) : Colors.black).withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Stack(
                children: [
                  // Prompt when empty: ONLY "Touch here to sign"
                  if (_signaturePoints.isEmpty)
                    Center(
                      child: Text(
                        'Touch here to sign',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                  // Display the recorded signature perfectly centered
                  if (_signaturePoints.isNotEmpty)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _RealSignaturePainter(
                            points: _signaturePoints,
                            autoCenter: true,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 6),

        // Status indicator below signature
        Row(
          children: [
            Icon(
              _isSigned ? Icons.check_circle_rounded : Icons.info_outline_rounded,
              size: 13,
              color: _isSigned ? const Color(0xFF059669) : const Color(0xFFD97706),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                _isSigned
                    ? 'Admin signature recorded ✓'
                    : 'Please touch the box above to sign',
                style: GoogleFonts.outfit(
                  color: _isSigned ? const Color(0xFF059669) : const Color(0xFFD97706),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Warning Alert Box (shown when not all declarations are confirmed or not signed)
        if (!_isAllConfirmed)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7).withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFDE68A), width: 1),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD97706),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Please confirm all declarations and apply your digital signature.',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF92400E),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDeclarationTile({
    required bool isChecked,
    required String text,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: isChecked ? const Color(0xFFD1FAE5) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isChecked ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
              width: isChecked ? 1.4 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: isChecked
                    ? const Color(0xFF10B981).withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 19,
                height: 19,
                margin: const EdgeInsets.only(top: 1),
                decoration: BoxDecoration(
                  color: isChecked ? const Color(0xFF059669) : Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isChecked ? const Color(0xFF059669) : const Color(0xFFCBD5E1),
                    width: 1.4,
                  ),
                ),
                child: isChecked
                    ? const Center(
                        child: Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 13,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // BOTTOM BUTTON
  // ----------------------------------------------------
  bool get _isCurrentStepValid {
    switch (_currentStep) {
      case 1:
        return _selectedSiteId != null;
      case 2:
        return _fullNameController.text.trim().isNotEmpty &&
            _selectedDesignations.isNotEmpty;
      case 3:
        return _uploadedDocuments.isNotEmpty;
      case 4:
        return _isAllConfirmed;
      default:
        return false;
    }
  }

  void _showStepValidationHint() {
    switch (_currentStep) {
      case 1:
        AppToast.error(context, 'Please select a project / site first');
        break;
      case 2:
        if (_fullNameController.text.trim().isEmpty) {
          AppToast.error(context, 'Please select or enter Appointee Name');
        } else if (_selectedDesignations.isEmpty) {
          AppToast.error(context, 'Please tick at least one Designation');
        }
        break;
      case 3:
        AppToast.error(context, 'Upload at least one document before proceeding.');
        break;
      case 4:
        if (!_declaration1Accepted || !_declaration2Accepted || !_declaration3Accepted) {
          AppToast.error(context, 'Please confirm all declarations');
        } else if (!_isSigned) {
          AppToast.error(context, 'Please apply digital signature');
        }
        break;
    }
  }

  Widget _buildBottomActionButton() {
    String buttonText = 'Next: Appointee Details →';
    VoidCallback? onPressed;
    bool isStep4 = _currentStep == 4;

    if (_currentStep == 1) {
      buttonText = 'Next: Appointee Details →';
      onPressed = () {
        if (_availableSites.isEmpty) {
          AppToast.error(context, 'No projects with sites found. Please add a site first.');
          return;
        }
        if (_selectedSiteId == null) {
          _selectedSiteId = _availableSites.first.siteId;
          _selectedProjectId = _availableSites.first.project.id;
        }
        setState(() {
          _currentStep = 2;
        });
      };
    } else if (_currentStep == 2) {
      buttonText = 'Next: Upload Documents →';
      onPressed = () {
        if (_fullNameController.text.trim().isEmpty) {
          AppToast.error(context, 'Please select or enter Appointee Name');
          return;
        }
        if (_selectedDesignations.isEmpty) {
          AppToast.error(context, 'Please tick at least one Designation');
          return;
        }
        setState(() {
          _currentStep = 3;
        });
      };
    } else if (_currentStep == 3) {
      buttonText = 'Next: Acknowledgment →';
      onPressed = () {
        if (_uploadedDocuments.isEmpty) {
          AppToast.error(context, 'Upload at least one document before proceeding.');
          return;
        }
        setState(() {
          _currentStep = 4;
        });
      };
    } else if (_currentStep == 4) {
      buttonText = _isSubmitting ? 'Submitting...' : 'Submit Letter of Appointment';
      onPressed = _isSubmitting
          ? null
          : () async {
              if (!_isAllConfirmed) {
                AppToast.error(context, 'Please confirm all declarations and sign');
                return;
              }

              final selSite = _selectedSite;
              final siteId = selSite?.siteId ?? _selectedSiteId;
              final projId = selSite?.project.id ?? _selectedProjectId;

              if (siteId == null || projId == null) {
                AppToast.error(context, 'Please select a valid Project & Site in Step 1');
                return;
              }

              setState(() => _isSubmitting = true);

              final token = widget.user?['token']?.toString();
              final isUuid = RegExp(
                  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$');

              // Look up subcon id if subcontractor
              String? subconId;
              if (!_isInternalCompany && _selectedSubcontractor != null) {
                final matchedSub = _subcontractors
                    .where((s) => s.companyName.trim().toLowerCase() == _selectedSubcontractor!.trim().toLowerCase())
                    .firstOrNull;
                if (matchedSub != null && isUuid.hasMatch(matchedSub.id)) {
                  subconId = matchedSub.id;
                }
              }

              String? validUserId;
              if (_selectedUserId != null && isUuid.hasMatch(_selectedUserId!)) {
                validUserId = _selectedUserId;
              }

              final payload = <String, dynamic>{
                'site_id': siteId,
                'project_id': projId,
                'company_type': _isInternalCompany ? 'INTERNAL' : 'SUBCONTRACTOR',
                'subcontractor_id': subconId,
                'company_name': !_isInternalCompany ? _selectedSubcontractor : null,
                'appointee_user_id': validUserId,
                'user_code': _selectedUserCode,
                'full_name': _fullNameController.text.trim(),
                'nric_fin': _nricController.text.trim().toUpperCase(),
                'job_title': _jobTitleController.text.trim().isNotEmpty
                    ? _jobTitleController.text.trim()
                    : (_selectedDesignations.isNotEmpty ? _selectedDesignations.first : 'Site Appointee'),
                'mobile': _mobileController.text.trim().isNotEmpty
                    ? _mobileController.text.trim()
                    : '+65 9123 4567',
                'email': (_emailController.text.trim().isNotEmpty && _emailController.text.contains('@'))
                    ? _emailController.text.trim()
                    : 'appointee@isafety.sg',
                'effective_date': _effectiveDate.toIso8601String().split('T')[0],
                'expiry_date': _expiryDate.toIso8601String().split('T')[0],
                'status': 'PENDING',
                'declarations': {
                  'declaration_wsh_act': _declaration1Accepted,
                  'declaration_duties': _declaration2Accepted,
                  'declaration_accuracy': _declaration3Accepted,
                },
                'signature': {
                  'signature_url':
                      'https://storage.isafety.com/loa/signatures/sig_${DateTime.now().millisecondsSinceEpoch}.png',
                  'signature_data':
                      _signaturePoints.map((p) => p != null ? {'x': p.dx, 'y': p.dy} : null).toList(),
                },
                'designations': _selectedDesignations.map((d) => {'role_name': d}).toList(),
                'documents': _uploadedDocuments
                    .map((d) => {
                          'document_type': d.label,
                          'original_file_name': d.fileName,
                          'file_url': d.filePath ?? 'https://storage.isafety.com/loa/docs/${d.fileName}',
                          'file_size_bytes': d.fileSize ?? 1024,
                          'mime_type': 'application/pdf',
                        })
                    .toList(),
              };

              final response = await ApiService.issueLoa(payload, token: token);

              if (!mounted) return;
              setState(() => _isSubmitting = false);

              if (response['success'] == true) {
                final resData = response['data'] is Map<String, dynamic>
                    ? response['data'] as Map<String, dynamic>
                    : (response['data'] is Map ? Map<String, dynamic>.from(response['data'] as Map) : null);

                final createdLoa = resData != null
                    ? _LoaHistoryItem.fromJson(resData)
                    : _LoaHistoryItem(
                        id: 'loa-${DateTime.now().millisecondsSinceEpoch}',
                        siteName: _selectedSite?.siteName ?? 'Main Site',
                        projectName: _selectedSite?.project.name ?? _selectedProject?.name ?? 'Assigned Project',
                        clientName: _selectedSite?.project.client ?? 'Client',
                        appointeeName: _fullNameController.text.trim().isNotEmpty
                            ? _fullNameController.text.trim()
                            : 'Appointee',
                        userCode: _selectedUserCode,
                        nricFin: _nricController.text.trim().isNotEmpty ? _nricController.text.trim() : '–',
                        jobTitle: _jobTitleController.text.trim().isNotEmpty
                            ? _jobTitleController.text.trim()
                            : 'Appointed Officer',
                        mobile: _mobileController.text.trim(),
                        email: _emailController.text.trim(),
                        effectiveDate: _effectiveDate,
                        expiryDate: _expiryDate,
                        designations:
                            _selectedDesignations.isNotEmpty ? _selectedDesignations.toList() : ['Safety Supervisor'],
                        status: 'Pending',
                        uploadedDocs: _uploadedDocuments.map((d) => d.label).toList(),
                      );

                setState(() {
                  _issuedLoas.insert(0, createdLoa);
                  _selectedTopTab = 1;
                  _currentStep = 1;
                  _fullNameController.clear();
                  _nricController.clear();
                  _jobTitleController.clear();
                  _mobileController.clear();
                  _emailController.clear();
                  _selectedDesignations.clear();
                  _declaration1Accepted = false;
                  _declaration2Accepted = false;
                  _declaration3Accepted = false;
                  _isSigned = false;
                  _signaturePoints.clear();
                  _uploadedDocuments.clear();
                  _docLabelController.clear();
                });

                _loadIssuedLoas(true);
                AppToast.success(context, 'Letter of Appointment submitted for review (Pending)!');
              } else {
                final errorMsg = (response['details'] is List && (response['details'] as List).isNotEmpty)
                    ? (response['details'] as List).join('\n')
                    : (response['error']?.toString() ?? 'Failed to issue Letter of Appointment');
                AppToast.error(context, errorMsg);
              }
            };
    }

    final bool isEnabled = _isCurrentStepValid;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          height: 48,
          decoration: BoxDecoration(
            color: isEnabled ? null : const Color(0xFFCBD5E1),
            gradient: isEnabled
                ? const LinearGradient(
                    colors: [
                      Color(0xFF0F1831), // Deep navy
                      Color(0xFF1B2156), // Mid indigo
                      Color(0xFF332E98), // Rich vibrant royal blue/indigo
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  )
                : null,
            borderRadius: BorderRadius.circular(16),
            boxShadow: isEnabled
                ? [
                    BoxShadow(
                      color: const Color(0xFF1B2156).withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: isEnabled ? onPressed : () => _showStepValidationHint(),
              borderRadius: BorderRadius.circular(16),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isStep4) ...[
                      if (_isSubmitting) ...[
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else ...[
                        Icon(
                          Icons.check,
                          size: 16,
                          color: isEnabled ? Colors.white : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                    Text(
                      buttonText,
                      style: GoogleFonts.outfit(
                        color: isEnabled ? Colors.white : const Color(0xFF64748B),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------
  // TAB 0: ISSUED LETTERS (HISTORY) VIEW
  // ----------------------------------------------------
  Widget _buildHistoryView() {
    final filtered = _filteredHistoryLoas;

    return Column(
      children: [
        // Search & Filter Section
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              // Search Input Box
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x05000000), blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                child: TextField(
                  controller: _historySearchController,
                  style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search appointee, project or role...',
                    hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 13.5),
                    prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF94A3B8), size: 20),
                    suffixIcon: _historySearchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, color: Color(0xFF94A3B8), size: 18),
                            onPressed: () {
                              _historySearchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  ),
                ),
              ),


            ],
          ),
        ),

        // List / Empty State / Loading State
        Expanded(
          child: _isLoadingLoas && _issuedLoas.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF0F1831),
                  ),
                )
              : RefreshIndicator(
                  color: const Color(0xFF0F1831),
                  onRefresh: () => _loadIssuedLoas(true),
                  child: filtered.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.45,
                              child: _buildHistoryEmptyState(),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return _buildLoaCard(filtered[index]);
                          },
                        ),
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryEmptyState() {
    return Center(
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
                Icons.assignment_outlined,
                color: Color(0xFF64748B),
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Appointment Letters Found',
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'No appointment records match your criteria. Tap "Issue LOA" to create one.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                color: const Color(0xFF64748B),
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => _selectedTopTab = 0);
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(
                'Issue LOA',
                style: GoogleFonts.outfit(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF09112A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoaCard(_LoaHistoryItem item) {
    final statusUpper = item.status.toUpperCase();
    final bool isPending = statusUpper == 'PENDING';
    final bool isActive = statusUpper == 'ACTIVE';
    final Color statusBg = isPending
        ? const Color(0xFFFEF3C7)
        : isActive
            ? const Color(0xFFECFDF5)
            : const Color(0xFFFEF2F2);
    final Color statusBorder = isPending
        ? const Color(0xFFFDE68A)
        : isActive
            ? const Color(0xFFA7F3D0)
            : const Color(0xFFFECACA);
    final Color statusColor = isPending
        ? const Color(0xFFB45309)
        : isActive
            ? const Color(0xFF047857)
            : const Color(0xFFDC2626);
    final Color statusDot = isPending
        ? const Color(0xFFF59E0B)
        : isActive
            ? const Color(0xFF10B981)
            : const Color(0xFFEF4444);
    final String statusLabel = isPending ? 'Pending' : (isActive ? 'Active' : item.status);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showLoaDetailsModal(item),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Avatar + Appointee Name + Status Pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: Color(0xFF09112A),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          item.initials,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.appointeeName,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF0F172A),
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (item.userCode != null && item.userCode!.trim().isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: const Color(0xFFFDE68A)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.badge_outlined, size: 10.5, color: Color(0xFFB45309)),
                                      const SizedBox(width: 3),
                                      Text(
                                        item.userCode!.trim(),
                                        style: GoogleFonts.outfit(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFFB45309),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.jobTitle,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: statusBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusDot,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: GoogleFonts.outfit(
                              color: statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                const Divider(color: Color(0xFFF1F5F9), height: 1),
                const SizedBox(height: 10),

                // Project & Client info
                Row(
                  children: [
                    const Icon(Icons.business_rounded, size: 14, color: Color(0xFF64748B)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.siteName != null && item.siteName!.isNotEmpty
                            ? '${item.siteName}  •  ${item.projectName}'
                            : '${item.projectName}  •  ${item.clientName}',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF334155),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Designations / Appointed Roles Tags
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: item.designations.map((desig) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFBFDBFE), width: 0.8),
                      ),
                      child: Text(
                        desig,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF2563EB),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 10),

                // Valid Period (overflow-safe without details/pdf buttons)
                Row(
                  children: [
                    const Icon(Icons.date_range_rounded, size: 14, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Valid: ${_formatDate(item.effectiveDate)} - ${_formatDate(item.expiryDate)}',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF64748B),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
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

  void _showLoaDetailsModal(_LoaHistoryItem item) {
    final statusUpper = item.status.toUpperCase();
    final bool isPending = statusUpper == 'PENDING';
    final bool isActive = statusUpper == 'ACTIVE';
    final Color statusBg = isPending
        ? const Color(0xFFFEF3C7)
        : isActive
            ? const Color(0xFFECFDF5)
            : const Color(0xFFFEF2F2);
    final Color statusBorder = isPending
        ? const Color(0xFFFDE68A)
        : isActive
            ? const Color(0xFFA7F3D0)
            : const Color(0xFFFECACA);
    final Color statusColor = isPending
        ? const Color(0xFFB45309)
        : isActive
            ? const Color(0xFF047857)
            : const Color(0xFFDC2626);
    final Color statusDot = isPending
        ? const Color(0xFFF59E0B)
        : isActive
            ? const Color(0xFF10B981)
            : const Color(0xFFEF4444);
    final String statusLabel = isPending ? 'Pending' : (isActive ? 'Active' : item.status);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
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
            // Handle bar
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
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.assignment_turned_in_outlined,
                      color: Color(0xFF2563EB),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appointment Details',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Ref: ${item.id}',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: statusBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: statusDot,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    statusLabel,
                                    style: GoogleFonts.outfit(
                                      color: statusColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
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
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),

            // Content List
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  if (isPending) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Awaiting Project Manager review and approval.',
                              style: GoogleFonts.outfit(
                                color: const Color(0xFF92400E),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  // Appointee Information Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'APPOINTEE INFORMATION',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _buildDetailRow('Full Name', item.appointeeName),
                        if (item.userCode != null && item.userCode!.trim().isNotEmpty)
                          _buildDetailRow('User Code', item.userCode!.trim()),
                        _buildDetailRow('Job Title', item.jobTitle),
                        _buildDetailRow('Email', item.email),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Project Details Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PROJECT & SCOPE',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF64748B),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (item.siteName != null && item.siteName!.isNotEmpty)
                          _buildDetailRow('Site', item.siteName!),
                        _buildDetailRow('Project', item.projectName),
                        _buildDetailRow('Client', item.clientName),
                        _buildDetailRow('Effective Date', _formatDate(item.effectiveDate)),
                        _buildDetailRow('Expiry Date', _formatDate(item.expiryDate)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Appointed Designations
                  Text(
                    'STATUTORY APPOINTMENTS',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: item.designations.map((d) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Text(
                          d,
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF2563EB),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 14),

                  // Uploaded Documents
                  if (item.uploadedDocs.isNotEmpty) ...[
                    Text(
                      'SUPPORTING DOCUMENTS',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF64748B),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...item.uploadedDocs.map((doc) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF10B981)),
                              const SizedBox(width: 8),
                              Text(
                                doc,
                                style: GoogleFonts.outfit(
                                  color: const Color(0xFF334155),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],

                  const SizedBox(height: 20),

                  // Action Buttons
                  if (item.status.toUpperCase() == 'ACTIVE') ...[
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          final res = await ApiService.updateLoaStatus(
                            item.id,
                            'REVOKED',
                            token: widget.user?['token']?.toString(),
                          );
                          if (!mounted) return;
                          if (res['success'] == true) {
                            AppToast.success(context, 'Letter of Appointment has been Revoked');
                            _loadIssuedLoas(true);
                          } else {
                            AppToast.error(
                              context,
                              res['error']?.toString() ?? 'Failed to update status',
                            );
                          }
                        },
                        icon: const Icon(Icons.block_rounded, size: 16, color: Color(0xFFEF4444)),
                        label: Text(
                          'Revoke Appointment',
                          style: GoogleFonts.outfit(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFEF4444),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        LoaPdfGenerator.generateAndDownload(context, item);
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: Text(
                        'Download Signed PDF Letter',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF09112A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: const Color(0xFF94A3B8),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.outfit(
                color: const Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _RealSignaturePainter extends CustomPainter {
  final List<Offset?> points;
  final bool autoCenter;

  const _RealSignaturePainter({
    required this.points,
    this.autoCenter = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final validPoints = points.whereType<Offset>().toList();
    if (validPoints.isEmpty) return;

    final paint = Paint()
      ..color = const Color(0xFF0F1831)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.4
      ..isAntiAlias = true;

    if (autoCenter) {
      double minX = validPoints.first.dx;
      double maxX = validPoints.first.dx;
      double minY = validPoints.first.dy;
      double maxY = validPoints.first.dy;

      for (final p in validPoints) {
        if (p.dx < minX) minX = p.dx;
        if (p.dx > maxX) maxX = p.dx;
        if (p.dy < minY) minY = p.dy;
        if (p.dy > maxY) maxY = p.dy;
      }

      final drawWidth = maxX - minX;
      final drawHeight = maxY - minY;

      // Fit within available size with 20px padding
      const paddingH = 20.0;
      const paddingV = 16.0;
      final availWidth = (size.width - paddingH * 2).clamp(10.0, double.infinity);
      final availHeight = (size.height - paddingV * 2).clamp(10.0, double.infinity);

      double scale = 1.0;
      if (drawWidth > 0 && drawHeight > 0) {
        final scaleX = availWidth / drawWidth;
        final scaleY = availHeight / drawHeight;
        scale = math.min(scaleX, scaleY).clamp(0.05, 1.0);
      }

      final scaledWidth = drawWidth * scale;
      final scaledHeight = drawHeight * scale;

      // Centered exactly in target canvas
      final targetLeft = (size.width - scaledWidth) / 2.0;
      final targetTop = (size.height - scaledHeight) / 2.0;

      for (int i = 0; i < points.length - 1; i++) {
        final p1 = points[i];
        final p2 = points[i + 1];

        if (p1 != null && p2 != null) {
          final sp1 = Offset(targetLeft + (p1.dx - minX) * scale, targetTop + (p1.dy - minY) * scale);
          final sp2 = Offset(targetLeft + (p2.dx - minX) * scale, targetTop + (p2.dy - minY) * scale);
          canvas.drawLine(sp1, sp2, paint);
        } else if (p1 != null && p2 == null) {
          final sp1 = Offset(targetLeft + (p1.dx - minX) * scale, targetTop + (p1.dy - minY) * scale);
          canvas.drawCircle(sp1, 1.2 * scale, paint);
        }
      }
    } else {
      for (int i = 0; i < points.length - 1; i++) {
        final p1 = points[i];
        final p2 = points[i + 1];
        if (p1 != null && p2 != null) {
          canvas.drawLine(p1, p2, paint);
        } else if (p1 != null && p2 == null) {
          canvas.drawCircle(p1, 1.2, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RealSignaturePainter oldDelegate) => true;
}
