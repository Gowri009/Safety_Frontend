import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import '../../services/realtime_location_service.dart';
import '../../projects/models/project_model.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';

class NearMissReportView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final VoidCallback? onMenuPressed;
  final ValueChanged<String>? onItemSelected;

  const NearMissReportView({
    super.key,
    this.user,
    this.onBack,
    this.onMenuPressed,
    this.onItemSelected,
  });

  @override
  State<NearMissReportView> createState() => _NearMissReportViewState();
}

class _NearMissReportViewState extends State<NearMissReportView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Active View Tab: 0 = Report New, 1 = History & Records
  int _activeTabIndex = 0;

  // ================= Form State =================
  List<ProjectModel> _projects = [];
  bool _isLoadingProjects = false;
  ProjectModel? _selectedProject;
  ProjectSiteItem? _selectedSite;

  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _immediateActionController = TextEditingController();

  // 100% Dynamic Category & Immediate Cause Controllers (No hardcoded lists!)
  final TextEditingController _categoryController = TextEditingController();
  final TextEditingController _causeController = TextEditingController();

  // Cause Type: 'Unsafe Condition' vs 'Unsafe Act'
  String _selectedCauseType = 'Unsafe Condition';

  // Severity (3 Levels Only: Low, Medium, High - Critical Removed)
  String _selectedSeverity = 'Low';
  bool _injurySustained = false; // false = Near-Miss, true = Injury Reported

  // Attached Photo
  File? _photoFile;
  String? _photoName;

  // Submission state
  bool _isSubmitting = false;

  // Real-time GPS Location Fetching
  bool _isFetchingGps = false;

  // Gemini AI Auto-Classification State
  bool _isAiClassifying = false;

  // 3 Severity Levels only (No Critical)
  final List<Map<String, dynamic>> _severities = const [
    {'level': 'Low', 'color': Color(0xFF10B981), 'desc': 'Minor hazard, easily addressed'},
    {'level': 'Medium', 'color': Color(0xFFF59E0B), 'desc': 'Potential minor injury/damage'},
    {'level': 'High', 'color': Color(0xFFEF4444), 'desc': 'Potential serious harm or major risk'},
  ];

  // ================= History State =================
  List<Map<String, dynamic>> _reports = [];
  bool _isLoadingReports = false;
  String _selectedStatusFilter = 'ALL';
  final TextEditingController _searchController = TextEditingController();
  Map<String, dynamic> _stats = {
    'total': 0,
    'breakdown': {'submitted': 0, 'under_review': 0, 'rectified': 0, 'closed': 0}
  };

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    _immediateActionController.dispose();
    _categoryController.dispose();
    _causeController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _loadInitialData() {
    _fetchProjects();
    _fetchReports();
    _fetchStats();
  }

  Future<void> _fetchProjects() async {
    setState(() => _isLoadingProjects = true);
    try {
      final list = await ApiService.fetchProjects(forceRefresh: true);
      if (mounted) {
        setState(() {
          _projects = list.where((p) => !p.isArchived).toList();
          _isLoadingProjects = false;
          if (_projects.isNotEmpty && _selectedProject == null) {
            _selectedProject = _projects.first;
            if (_selectedProject!.sites.isNotEmpty) {
              _selectedSite = _selectedProject!.sites.first;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingProjects = false);
    }
  }

  Future<void> _fetchReports() async {
    setState(() => _isLoadingReports = true);
    try {
      final statusParam = _selectedStatusFilter == 'ALL' ? null : _selectedStatusFilter;
      final searchParam = _searchController.text.trim().isEmpty ? null : _searchController.text.trim();
      final res = await ApiService.fetchNearMissReports(
        status: statusParam,
        search: searchParam,
        token: widget.user?['token']?.toString(),
      );
      if (mounted) {
        setState(() {
          _reports = List<Map<String, dynamic>>.from(res['data'] ?? []);
          _isLoadingReports = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingReports = false);
    }
  }

  Future<void> _fetchStats() async {
    try {
      final res = await ApiService.fetchNearMissStats(token: widget.user?['token']?.toString());
      if (res['success'] == true && mounted) {
        setState(() {
          _stats = Map<String, dynamic>.from(res['data'] ?? {});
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

  String get _effectiveCategory => _categoryController.text.trim();
  String get _effectiveCause => _causeController.text.trim();

  bool get _isFormValid {
    final hasCategory = _effectiveCategory.isNotEmpty;
    final hasCause = _effectiveCause.isNotEmpty;
    final hasLocation = _locationController.text.trim().isNotEmpty;
    final hasDesc = _descriptionController.text.trim().isNotEmpty;
    return hasCategory && hasCause && hasLocation && hasDesc;
  }

  void _showPhotoSourceBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attach Hazard Photo',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      'AI will automatically scan photo and autofill details',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 20),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const Divider(height: 20, color: Color(0xFFE2E8F0)),

            // Option 1: Live Real-Time Camera
            InkWell(
              onTap: () {
                Navigator.of(ctx).pop();
                _pickPhotoFromSource(ImageSource.camera);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF2563EB), size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Take Photo (Real-Time Camera)',
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Open camera and capture spot evidence immediately',
                            style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF94A3B8), size: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Option 2: Choose from Gallery / Storage
            InkWell(
              onTap: () {
                Navigator.of(ctx).pop();
                _pickPhotoFromSource(ImageSource.gallery);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F3FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.photo_library_rounded, color: Color(0xFF7C3AED), size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose from Gallery / Files',
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            'Select an existing stored photo from your device',
                            style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF94A3B8), size: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickPhotoFromSource(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (picked != null) {
        final file = File(picked.path);
        final fileName = picked.name;

        setState(() {
          _photoFile = file;
          _photoName = fileName;
        });

        // Automatically trigger Gemini Multimodal Vision AI Analysis on the photo!
        _runGeminiVisionAi(file);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick photo: $e', style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  Future<void> _runGeminiVisionAi(File file) async {
    setState(() {
      _isAiClassifying = true;
    });

    try {
      final bytes = await file.readAsBytes();
      final base64Image = base64Encode(bytes);
      final pathLower = file.path.toLowerCase();
      final mime = pathLower.endsWith('.png')
          ? 'image/png'
          : (pathLower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');

      final res = await ApiService.aiClassifyNearMiss(
        text: _descriptionController.text.trim(),
        imageBase64: base64Image,
        mimeType: mime,
        token: widget.user?['token']?.toString(),
      );

      if (res['success'] == true && res['data'] is Map<String, dynamic> && mounted) {
        final data = res['data'] as Map<String, dynamic>;

        final aiDescription = (data['description'] ?? '').toString().trim();
        var aiCategory = (data['category'] ?? '').toString().trim();
        if (aiCategory.isEmpty || aiCategory.toUpperCase() == 'N/A' || aiCategory.toUpperCase() == 'NONE') {
          aiCategory = 'Site Safety Hazard';
        }
        final aiCauseType = (data['cause_type'] ?? '').toString().trim();
        var aiImmediateCause = (data['immediate_cause'] ?? '').toString().trim();
        if (aiImmediateCause.isEmpty || aiImmediateCause.toUpperCase() == 'N/A' || aiImmediateCause.toUpperCase() == 'NONE') {
          aiImmediateCause = 'Potential hazard identified during inspection';
        }
        final aiSeverity = (data['severity'] ?? '').toString().trim();
        final aiSuggestedAction = (data['suggested_action'] ?? '').toString().trim();

        setState(() {
          // Always update fields with the newly analyzed photo details!
          if (aiDescription.isNotEmpty) {
            _descriptionController.text = aiDescription;
          }
          _categoryController.text = aiCategory;
          if (aiCauseType.toLowerCase().contains('act')) {
            _selectedCauseType = 'Unsafe Act';
          } else {
            _selectedCauseType = 'Unsafe Condition';
          }
          _causeController.text = aiImmediateCause;
          final sevClean = aiSeverity.toLowerCase();
          if (sevClean.contains('high') || sevClean.contains('critical')) {
            _selectedSeverity = 'High';
          } else if (sevClean.contains('med')) {
            _selectedSeverity = 'Medium';
          } else {
            _selectedSeverity = 'Low';
          }
          if (aiSuggestedAction.isNotEmpty) {
            _immediateActionController.text = aiSuggestedAction;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.amber, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI: Photo analyzed & all form fields auto-filled!',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF0F172A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (mounted) {
        final err = res['error']?.toString() ?? 'Unable to complete AI analysis. Please retry.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err, style: GoogleFonts.outfit()),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      debugPrint('Photo AI Analysis error: $e');
    } finally {
      if (mounted) {
        setState(() => _isAiClassifying = false);
      }
    }
  }

  void _removePhoto() {
    setState(() {
      _photoFile = null;
      _photoName = null;
      _descriptionController.clear();
      _categoryController.clear();
      _causeController.clear();
      _immediateActionController.clear();
      _selectedCauseType = 'Unsafe Condition';
      _selectedSeverity = 'Low';
      _injurySustained = false;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Photo and auto-filled details cleared.', style: GoogleFonts.outfit()),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Real-time GPS Location Handler: Locks live coordinates & reverse geocodes
  Future<void> _fetchCurrentGpsLocation() async {
    if (_isFetchingGps) return;
    setState(() => _isFetchingGps = true);

    try {
      final locData = await RealtimeLocationService.instance.acquireRealtimeLocation(
        openSettingsIfDisabled: true,
      );

      if (!mounted) return;

      if (locData != null) {
        String newLoc = '';
        if (locData.address.isNotEmpty) {
          newLoc = '${locData.address} (${locData.formattedCoordinates})';
        } else {
          newLoc = locData.formattedCoordinates;
        }

        setState(() {
          _locationController.text = newLoc;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.location_on_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'GPS Detected: ${locData.locality.isNotEmpty ? locData.locality : locData.shortDisplay}',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to detect GPS. Please check location permissions and GPS switch.',
              style: GoogleFonts.outfit(fontSize: 12),
            ),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error acquiring GPS: $e',
              style: GoogleFonts.outfit(fontSize: 12),
            ),
            backgroundColor: const Color(0xFFDC2626),
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isFetchingGps = false);
      }
    }
  }

  /// 100% Google Gemini AI Auto-Classification Handler (Dynamic & Intelligent)
  Future<void> _runGeminiAiClassification() async {
    final text = _descriptionController.text.trim();
    if (text.length < 5 && _photoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please enter a description or attach a photo to auto-classify.', style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
      return;
    }

    setState(() {
      _isAiClassifying = true;
    });

    try {
      String? base64Image;
      String? mime;
      if (_photoFile != null) {
        final bytes = await _photoFile!.readAsBytes();
        base64Image = base64Encode(bytes);
        final pathLower = _photoFile!.path.toLowerCase();
        mime = pathLower.endsWith('.png') ? 'image/png' : 'image/jpeg';
      }

      final res = await ApiService.aiClassifyNearMiss(
        text: text,
        imageBase64: base64Image,
        mimeType: mime,
        token: widget.user?['token']?.toString(),
      );

      if (res['success'] == true && res['data'] is Map<String, dynamic> && mounted) {
        final data = res['data'] as Map<String, dynamic>;

        final aiDescription = (data['description'] ?? '').toString();
        var aiCategory = (data['category'] ?? '').toString().trim();
        if (aiCategory.isEmpty || aiCategory.toUpperCase() == 'N/A' || aiCategory.toUpperCase() == 'NONE') {
          aiCategory = 'Site Safety Hazard';
        }
        final aiCauseType = (data['cause_type'] ?? '').toString();
        var aiImmediateCause = (data['immediate_cause'] ?? '').toString().trim();
        if (aiImmediateCause.isEmpty || aiImmediateCause.toUpperCase() == 'N/A' || aiImmediateCause.toUpperCase() == 'NONE') {
          aiImmediateCause = 'Potential hazard identified during inspection';
        }
        final aiSeverity = (data['severity'] ?? '').toString();
        final aiSuggestedAction = (data['suggested_action'] ?? '').toString();

        setState(() {
          if (aiDescription.isNotEmpty) {
            _descriptionController.text = aiDescription;
          }
          // 1. Dynamic category directly filled from AI
          _categoryController.text = aiCategory;

          // 2. Cause Type directly from AI
          if (aiCauseType.toLowerCase().contains('act')) {
            _selectedCauseType = 'Unsafe Act';
          } else {
            _selectedCauseType = 'Unsafe Condition';
          }

          // 3. Dynamic root cause directly from AI
          _causeController.text = aiImmediateCause;

          // 4. Severity (Low, Medium, High only)
          final sevClean = aiSeverity.toLowerCase();
          if (sevClean.contains('high') || sevClean.contains('critical')) {
            _selectedSeverity = 'High';
          } else if (sevClean.contains('med')) {
            _selectedSeverity = 'Medium';
          } else {
            _selectedSeverity = 'Low';
          }

          // 5. Populate suggested action
          if (aiSuggestedAction.isNotEmpty) {
            _immediateActionController.text = aiSuggestedAction;
          }
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.amber, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI Auto-Classification: Category, Cause & Severity auto-selected!',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF0F172A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (mounted) {
        final err = res['error']?.toString() ?? 'Unable to classify. Please enter more details.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err, style: GoogleFonts.outfit()),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('AI classification error: $e', style: GoogleFonts.outfit()),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isAiClassifying = false);
    }
  }

  Future<void> _submitReport() async {
    if (!_isFormValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please fill all mandatory fields marked with *', style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final fileSize = _photoFile != null && _photoFile!.existsSync() ? _photoFile!.lengthSync() : 0;
    final photoName = _photoName ?? (_photoFile != null ? _photoFile!.path.split(Platform.pathSeparator).last : 'evidence_photo.jpg');
    final photoPath = _photoFile?.path ?? '';

    final payload = <String, dynamic>{
      'project_id': _selectedProject?.id,
      'site_id': _selectedSite?.siteId,
      'location_detail': _locationController.text.trim(),
      'category': _effectiveCategory,
      'cause_type': _selectedCauseType,
      'immediate_cause': _effectiveCause,
      'description': _descriptionController.text.trim(),
      'severity': _selectedSeverity,
      'injury_sustained': _injurySustained,
      'immediate_action_taken': _immediateActionController.text.trim(),
      'photos': _photoFile != null
          ? [
              {
                'name': photoName,
                'size': fileSize,
                'path': photoPath,
              }
            ]
          : [],
    };

    final res = await ApiService.submitNearMissReport(payload, token: widget.user?['token']?.toString());

    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      final createdData = res['data'] is Map<String, dynamic> ? res['data'] as Map<String, dynamic> : null;
      final reportNumber = createdData?['report_number'] ?? 'NMR-SUBMITTED';

      // Refresh records and stats
      _fetchReports();
      _fetchStats();

      // Show Confirmation Dialog
      if (!mounted) return;
      _showSuccessDialog(reportNumber, createdData);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error'] ?? 'Failed to submit report', style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFFEF4444),
        ),
      );
    }
  }

  void _resetForm() {
    setState(() {
      _categoryController.clear();
      _causeController.clear();
      _locationController.clear();
      _descriptionController.clear();
      _immediateActionController.clear();
      _selectedCauseType = 'Unsafe Condition';
      _injurySustained = false;
      _selectedSeverity = 'Low';
      _photoFile = null;
      _photoName = null;
    });
  }

  void _showSuccessDialog(String reportNumber, Map<String, dynamic>? data) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: Color(0xFFECFDF5),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 36),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Report Logged Successfully',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ticket $reportNumber has been registered into the EHS database.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  color: const Color(0xFF64748B),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Report Number', reportNumber),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Category', _effectiveCategory),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Severity', _selectedSeverity),
                    const Divider(height: 16, color: Color(0xFFE2E8F0)),
                    _buildSummaryRow('Project', _selectedProject?.name ?? 'General Project'),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _resetForm();
                      },
                      child: Text(
                        'Report Another',
                        style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF09112A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _resetForm();
                        setState(() => _activeTabIndex = 1);
                      },
                      child: Text(
                        'View Tickets',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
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

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDrawerSelection(String item) {
    Navigator.of(context).pop();
    if (widget.onItemSelected != null) {
      widget.onItemSelected!(item);
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Logout', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
        content: Text('Are you sure you want to sign out?', style: GoogleFonts.outfit()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: GoogleFonts.outfit(color: const Color(0xFF64748B))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: Text('Logout', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Report Near Miss',
        onItemSelected: _handleDrawerSelection,
        onLogout: () => _showLogoutDialog(context),
      ),
      body: Column(
        children: [
          // Top Navy Header
          _buildTopNavyHeader(),

          // Mode Tabs: [ Report Near Miss ] vs [ Reported History & Tickets ]
          _buildSegmentedTabHeader(),

          // Body Views
          Expanded(
            child: _activeTabIndex == 0 ? _buildReportFormView() : _buildHistoryTicketsView(),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP NAVY HEADER
  // ---------------------------------------------------------------------------
  Widget _buildTopNavyHeader() {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: Drawer icon + iSafety + Role badge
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
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFF43F5E).withValues(alpha: 0.5),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _roleName,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFFFB7185),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Row 2: Back button + Title + Live Sync Badge
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        if (widget.onBack != null) {
                          widget.onBack!();
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.7),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF334155).withValues(alpha: 0.5),
                            width: 1,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Near-Miss Reporting',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Report zero-harm hazards to prevent major site incidents',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF10B981).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Color(0xFF10B981),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Live WSH',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF34D399),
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
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SEGMENTED TAB HEADER
  // ---------------------------------------------------------------------------
  Widget _buildSegmentedTabHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            // Tab 0: Report New
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _activeTabIndex = 0),
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _activeTabIndex == 0 ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: _activeTabIndex == 0
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_alert_rounded,
                        size: 16,
                        color: _activeTabIndex == 0 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Report Near-Miss',
                        style: GoogleFonts.outfit(
                          color: _activeTabIndex == 0 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                          fontWeight: _activeTabIndex == 0 ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Tab 1: History / Tickets
            Expanded(
              child: InkWell(
                onTap: () {
                  setState(() => _activeTabIndex = 1);
                  _fetchReports();
                  _fetchStats();
                },
                borderRadius: BorderRadius.circular(10),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: _activeTabIndex == 1 ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: _activeTabIndex == 1
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.history_rounded,
                        size: 16,
                        color: _activeTabIndex == 1 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'History & Records',
                        style: GoogleFonts.outfit(
                          color: _activeTabIndex == 1 ? const Color(0xFF0F172A) : const Color(0xFF64748B),
                          fontWeight: _activeTabIndex == 1 ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13,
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
    );
  }

  // ===========================================================================
  // TAB 1: REPORT FORM VIEW (3 compact, dynamic, sleek cards)
  // ===========================================================================
  Widget _buildReportFormView() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        // CARD 1: EVIDENCE & WHAT HAPPENED (PHOTO FIRST + DESCRIPTION + GEMINI AI)
        _buildCard1EvidenceAndDescription(),
        const SizedBox(height: 16),

        // CARD 2: HAZARD & CAUSE CLASSIFICATION (100% DYNAMIC - ZERO HARDCODING)
        _buildCard2HazardAndSeverity(),
        const SizedBox(height: 16),

        // CARD 3: PROJECT, LOCATION & ACTION TAKEN
        _buildCard3LocationAndAction(),
        const SizedBox(height: 24),

        // Submit Button
        _buildSubmitButton(),
      ],
    );
  }



  // ---------------------------------------------------------------------------
  // CARD 1: EVIDENCE & WHAT HAPPENED (PHOTO FIRST + DESCRIPTION + GEMINI AI)
  // ---------------------------------------------------------------------------
  Widget _buildCard1EvidenceAndDescription() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Header
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF09112A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text('1', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PHOTO EVIDENCE & INCIDENT',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      'Capture site photo and describe what almost occurred',
                      style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Photo Attachment Picker (Photo-First)
          _buildPhotoAttachmentWidget(),
          const SizedBox(height: 14),

          // Description Field Label + AI Assistant Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'WHAT HAPPENED? *',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              InkWell(
                onTap: _isAiClassifying ? null : _runGeminiAiClassification,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isAiClassifying) ...[
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 1.8, color: Colors.white),
                        ),
                        const SizedBox(width: 5),
                      ] else ...[
                        const Icon(Icons.auto_awesome, color: Colors.white, size: 12),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        _isAiClassifying ? 'Analyzing...' : 'AI Auto-Classify',
                        style: GoogleFonts.outfit(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Description Input
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _descriptionController,
              onChanged: (_) => setState(() {}),
              maxLines: 3,
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: 'e.g. Scaffolding pipe loose on level 4, almost dropped onto ground workers...',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
                contentPadding: const EdgeInsets.all(12),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PHOTO ATTACHMENT WIDGET (Supports Live Camera, Gallery & Gemini Vision AI)
  // ---------------------------------------------------------------------------
  Widget _buildPhotoAttachmentWidget() {
    if (_photoFile != null) {
      final bytes = _photoFile!.existsSync() ? _photoFile!.lengthSync() : 0;
      final sizeKb = (bytes / 1024).toStringAsFixed(1);
      final fileName = _photoName ?? _photoFile!.path.split(Platform.pathSeparator).last;

      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF10B981), width: 1.5),
        ),
        child: Column(
          children: [
            Row(
              children: [
                if (_photoFile != null && _photoFile!.existsSync())
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      _photoFile!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.image_rounded, color: Color(0xFF059669), size: 24),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '$sizeKb KB · Evidence photo attached',
                        style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF059669), fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _showPhotoSourceBottomSheet,
                  tooltip: 'Change Photo',
                  icon: const Icon(Icons.cached_rounded, color: Color(0xFF2563EB), size: 20),
                ),
                IconButton(
                  onPressed: _removePhoto,
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B), size: 20),
                ),
              ],
            ),
            if (_isAiClassifying) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFDDD6FE)),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 1.8, color: Color(0xFF7C3AED)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Scanning photo & auto-filling form details...',
                        style: GoogleFonts.outfit(color: const Color(0xFF5B21B6), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    return InkWell(
      onTap: _showPhotoSourceBottomSheet,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFCBD5E1), style: BorderStyle.solid),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF2563EB), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Attach Evidence Photo',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F3FF),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xFFDDD6FE)),
                        ),
                        child: Text(
                          'AI Scan',
                          style: GoogleFonts.outfit(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Real-time camera or gallery · Instant AI auto-fill',
                    style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF94A3B8), size: 13),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CARD 2: HAZARD CLASSIFICATION & SEVERITY METER (100% DYNAMIC - ZERO HARDCODED LISTS)
  // ---------------------------------------------------------------------------
  Widget _buildCard2HazardAndSeverity() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Header
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF09112A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text('2', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'HAZARD & CAUSE CLASSIFICATION',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      'Auto-classified by AI or enter custom hazard details',
                      style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. Hazard Category (Dynamic Field / Pre-filled by AI)
          Text(
            'HAZARD CATEGORY *',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _categoryController,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B), size: 20),
                hintText: 'e.g. Work at Height, Fire & Ignition, Chemical Leak...',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Trigger Classification Selector (Unsafe Condition vs Unsafe Act)
          Text(
            'TRIGGER CLASSIFICATION *',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          _buildCauseTypeSelector(),
          const SizedBox(height: 14),

          // 3. Immediate Root Cause (Dynamic Field / Pre-filled by AI)
          Text(
            'IMMEDIATE ROOT CAUSE *',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _causeController,
              minLines: 2,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w600, height: 1.35),
              decoration: InputDecoration(
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(bottom: 24),
                  child: Icon(Icons.psychology_outlined, color: Color(0xFF2563EB), size: 20),
                ),
                hintText: 'e.g. Improper storage of gas cylinder, no safety harness...',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Severity Risk Meter (3 Levels Only: Low, Medium, High)
          Text(
            'POTENTIAL SEVERITY RISK *',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          _buildVisualSeverityBar(),
          const SizedBox(height: 14),

          // 5. Injury Sustained Toggle
          Text(
            'INJURY SUSTAINED?',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          _buildInjuryToggleRow(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // CAUSE TYPE SELECTOR (Unsafe Condition vs Unsafe Act)
  // ---------------------------------------------------------------------------
  Widget _buildCauseTypeSelector() {
    final isCondition = _selectedCauseType == 'Unsafe Condition';

    return Row(
      children: [
        // 1. Unsafe Condition Card
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _selectedCauseType = 'Unsafe Condition'),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                color: isCondition ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isCondition ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                  width: isCondition ? 1.8 : 1,
                ),
                boxShadow: isCondition
                    ? [
                        BoxShadow(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: isCondition ? const Color(0xFFDBEAFE) : const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          Icons.build_circle_outlined,
                          size: 16,
                          color: isCondition ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                        ),
                      ),
                      if (isCondition)
                        const Icon(Icons.check_circle_rounded, color: Color(0xFF2563EB), size: 16),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Unsafe Condition',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: isCondition ? FontWeight.w800 : FontWeight.w600,
                      color: isCondition ? const Color(0xFF1E3A8A) : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Physical hazard / equipment',
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      color: isCondition ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),

        // 2. Unsafe Act Card
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _selectedCauseType = 'Unsafe Act'),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              decoration: BoxDecoration(
                color: !isCondition ? const Color(0xFFFFF1F2) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: !isCondition ? const Color(0xFFE11D48) : const Color(0xFFE2E8F0),
                  width: !isCondition ? 1.8 : 1,
                ),
                boxShadow: !isCondition
                    ? [
                        BoxShadow(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: !isCondition ? const Color(0xFFFFE4E6) : const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          Icons.person_off_outlined,
                          size: 16,
                          color: !isCondition ? const Color(0xFFE11D48) : const Color(0xFF64748B),
                        ),
                      ),
                      if (!isCondition)
                        const Icon(Icons.check_circle_rounded, color: Color(0xFFE11D48), size: 16),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Unsafe Act',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: !isCondition ? FontWeight.w800 : FontWeight.w600,
                      color: !isCondition ? const Color(0xFF9F1239) : const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Human error / practice',
                    style: GoogleFonts.outfit(
                      fontSize: 10.5,
                      color: !isCondition ? const Color(0xFFE11D48) : const Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // VISUAL SEVERITY BAR (3 Levels Only: Low, Medium, High)
  // ---------------------------------------------------------------------------
  Widget _buildVisualSeverityBar() {
    return Row(
      children: _severities.map((item) {
        final label = item['level'] as String;
        final color = item['color'] as Color;
        final isSelected = _selectedSeverity == label;

        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              onTap: () => setState(() => _selectedSeverity = label),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected ? color : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? color : const Color(0xFFCBD5E1),
                    width: isSelected ? 1.5 : 1,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    label,
                    style: GoogleFonts.outfit(
                      color: isSelected ? Colors.white : const Color(0xFF475569),
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // INJURY TOGGLE ROW
  // ---------------------------------------------------------------------------
  Widget _buildInjuryToggleRow() {
    return Row(
      children: [
        // No Injury (Near-Miss)
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _injurySustained = false),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: !_injurySustained ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: !_injurySustained ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
                  width: !_injurySustained ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 15,
                          color: !_injurySustained ? const Color(0xFF059669) : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'No Injury',
                          style: GoogleFonts.outfit(
                            color: !_injurySustained ? const Color(0xFF065F46) : const Color(0xFF64748B),
                            fontSize: 12.5,
                            fontWeight: !_injurySustained ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '(Near-Miss)',
                      style: GoogleFonts.outfit(
                        color: !_injurySustained ? const Color(0xFF059669) : const Color(0xFF94A3B8),
                        fontSize: 10.5,
                        fontWeight: !_injurySustained ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Yes - Injury Reported
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _injurySustained = true),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: _injurySustained ? const Color(0xFFFFF1F2) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _injurySustained ? const Color(0xFFE11D48) : const Color(0xFFE2E8F0),
                  width: _injurySustained ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.medical_services_outlined,
                          size: 15,
                          color: _injurySustained ? const Color(0xFFE11D48) : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Injury Occurred',
                          style: GoogleFonts.outfit(
                            color: _injurySustained ? const Color(0xFFBE123C) : const Color(0xFF64748B),
                            fontSize: 12.5,
                            fontWeight: _injurySustained ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '(First-Aid / Harm)',
                      style: GoogleFonts.outfit(
                        color: _injurySustained ? const Color(0xFFE11D48) : const Color(0xFF94A3B8),
                        fontSize: 10.5,
                        fontWeight: _injurySustained ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // PROJECT & SITE BOTTOM SHEET PICKERS
  // ---------------------------------------------------------------------------
  void _showProjectPickerModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select Project',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              Flexible(
                child: _projects.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: _isLoadingProjects
                            ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)))
                            : Text('No projects available', style: GoogleFonts.outfit(color: const Color(0xFF64748B))),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        itemCount: _projects.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final proj = _projects[index];
                          final isSelected = _selectedProject?.id == proj.id;
                          return InkWell(
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() {
                                _selectedProject = proj;
                                if (proj.sites.isNotEmpty) {
                                  _selectedSite = proj.sites.first;
                                } else {
                                  _selectedSite = null;
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.business_rounded,
                                    size: 18,
                                    color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      proj.name,
                                      style: GoogleFonts.outfit(
                                        fontSize: 13.5,
                                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                        color: isSelected ? const Color(0xFF1E3A8A) : const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  if (isSelected)
                                    const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF2563EB)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  void _showSitePickerModal(List<ProjectSiteItem> availableSites) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 6),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select Site / Works Area',
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              Flexible(
                child: availableSites.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('No sites configured for this project', style: GoogleFonts.outfit(color: const Color(0xFF64748B))),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        itemCount: availableSites.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final site = availableSites[index];
                          final isSelected = _selectedSite?.siteId == site.siteId;
                          return InkWell(
                            onTap: () {
                              Navigator.of(ctx).pop();
                              setState(() => _selectedSite = site);
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 18,
                                    color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          site.name,
                                          style: GoogleFonts.outfit(
                                            fontSize: 13.5,
                                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                            color: isSelected ? const Color(0xFF1E3A8A) : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        if (site.description.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            site.description,
                                            style: GoogleFonts.outfit(
                                              fontSize: 11.5,
                                              color: const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF2563EB)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // CARD 3: PROJECT, LOCATION & ACTION TAKEN
  // ---------------------------------------------------------------------------
  Widget _buildCard3LocationAndAction() {
    final availableSites = _selectedProject?.sites ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Header
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF09112A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Text('3', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LOCATION & ACTION TAKEN',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF0F172A),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      'Tag operational project, precise location, and immediate fix',
                      style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Project Selector Card
          Text(
            'PROJECT ALLOCATION *',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: _showProjectPickerModal,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.business_rounded, size: 18, color: Color(0xFF2563EB)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _selectedProject?.name ?? 'Select Project',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _selectedProject != null ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0xFF64748B)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Cascaded Site Selector Card
          Text(
            'SITE / WORKS AREA',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          if (availableSites.isEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: Color(0xFFD97706), size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No site configured yet; main project area tagged.',
                      style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF92400E)),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            InkWell(
              onTap: () => _showSitePickerModal(availableSites),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 18, color: Color(0xFF2563EB)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedSite != null
                            ? '${_selectedSite!.name}${_selectedSite!.description.isNotEmpty ? ' (${_selectedSite!.description})' : ''}'
                            : 'Select Site',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _selectedSite != null ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0xFF64748B)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Exact Location Detail Field
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'EXACT LOCATION DETAIL *',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              InkWell(
                onTap: _isFetchingGps ? null : _fetchCurrentGpsLocation,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _isFetchingGps ? const Color(0xFFF1F5F9) : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _isFetchingGps ? const Color(0xFFCBD5E1) : const Color(0xFFBFDBFE),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isFetchingGps) ...[
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 1.8, color: Color(0xFF2563EB)),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Locating...',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF2563EB),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ] else ...[
                        const Icon(Icons.my_location_rounded, size: 12, color: Color(0xFF2563EB)),
                        const SizedBox(width: 4),
                        Text(
                          'Auto-Detect GPS',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFF2563EB),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _locationController,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.pin_drop_outlined, color: Color(0xFF64748B), size: 18),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_locationController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF94A3B8)),
                        tooltip: 'Clear location',
                        onPressed: () {
                          setState(() {
                            _locationController.clear();
                          });
                        },
                      ),
                    IconButton(
                      icon: _isFetchingGps
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
                            )
                          : const Icon(Icons.my_location_rounded, color: Color(0xFF2563EB), size: 18),
                      tooltip: 'Detect GPS Location',
                      onPressed: _isFetchingGps ? null : _fetchCurrentGpsLocation,
                    ),
                  ],
                ),
                hintText: 'e.g. Block 4B - Level 3 Stairwell B, East Tower',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Immediate Action Taken
          Text(
            'IMMEDIATE ACTION TAKEN (OPTIONAL)',
            style: GoogleFonts.outfit(
              color: const Color(0xFF0F172A),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _immediateActionController,
              maxLines: 2,
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 13, fontWeight: FontWeight.w500),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.flash_on_outlined, color: Color(0xFFF59E0B), size: 18),
                hintText: 'e.g. Area barricaded, supervisor alerted, tool stopped.',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SUBMIT BUTTON
  // ---------------------------------------------------------------------------
  Widget _buildSubmitButton() {
    final isValid = _isFormValid;

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: isValid ? const Color(0xFF09112A) : const Color(0xFFCBD5E1),
          foregroundColor: isValid ? Colors.white : const Color(0xFF64748B),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        onPressed: isValid && !_isSubmitting ? _submitReport : null,
        child: _isSubmitting
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
              )
            : Text(
                isValid ? 'Submit Near-Miss Report' : 'Complete required fields marked *',
                style: GoogleFonts.outfit(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: HISTORY & TICKETS VIEW
  // ===========================================================================
  Widget _buildHistoryTicketsView() {
    return Column(
      children: [
        // Top Stats Summary Cards
        _buildStatsSummaryRow(),

        // Search & Filter Row
        _buildSearchAndFilterRow(),

        // Records List
        Expanded(
          child: RefreshIndicator(
            color: const Color(0xFF09112A),
            onRefresh: () async {
              await _fetchReports();
              await _fetchStats();
            },
            child: _isLoadingReports
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF09112A)),
                  )
                : _reports.isEmpty
                    ? _buildEmptyReportsView()
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                        itemCount: _reports.length,
                        itemBuilder: (ctx, idx) => _buildReportItemCard(_reports[idx]),
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsSummaryRow() {
    final bd = _stats['breakdown'] is Map<String, dynamic> ? _stats['breakdown'] as Map<String, dynamic> : {};
    final total = _stats['total'] ?? 0;
    final submitted = bd['submitted'] ?? 0;
    final underReview = bd['under_review'] ?? 0;
    final rectified = bd['rectified'] ?? 0;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          _buildStatPill('Total', total.toString(), const Color(0xFF0F172A), const Color(0xFFF1F5F9)),
          const SizedBox(width: 8),
          _buildStatPill('Submitted', submitted.toString(), const Color(0xFFD97706), const Color(0xFFFEF3C7)),
          const SizedBox(width: 8),
          _buildStatPill('Under Review', underReview.toString(), const Color(0xFF2563EB), const Color(0xFFDBEAFE)),
          const SizedBox(width: 8),
          _buildStatPill('Rectified', rectified.toString(), const Color(0xFF059669), const Color(0xFFD1FAE5)),
        ],
      ),
    );
  }

  Widget _buildStatPill(String label, String value, Color textColor, Color bgColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.outfit(color: textColor, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text(
              label,
              style: GoogleFonts.outfit(color: textColor.withValues(alpha: 0.8), fontSize: 10, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilterRow() {
    final filters = ['ALL', 'SUBMITTED', 'UNDER_REVIEW', 'RECTIFIED', 'CLOSED'];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        children: [
          // Search TextField
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextField(
              controller: _searchController,
              onSubmitted: (_) => _fetchReports(),
              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 18),
                hintText: 'Search by ticket #, site, category...',
                hintStyle: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 12.5),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16, color: Color(0xFF94A3B8)),
                        onPressed: () {
                          _searchController.clear();
                          _fetchReports();
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Horizontal Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((f) {
                final isSelected = _selectedStatusFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      f == 'ALL' ? 'All Tickets' : f.replaceAll('_', ' '),
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                        color: isSelected ? Colors.white : const Color(0xFF475569),
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: const Color(0xFF09112A),
                    backgroundColor: const Color(0xFFF1F5F9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    showCheckmark: false,
                    onSelected: (val) {
                      setState(() => _selectedStatusFilter = f);
                      _fetchReports();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyReportsView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: Color(0xFFEFF6FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.assignment_turned_in_outlined, color: Color(0xFF3B82F6), size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              'No Reports Found',
              style: GoogleFonts.outfit(color: const Color(0xFF0F172A), fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'No near-miss incidents match your filter. Log a new report using the tab above.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 12.5),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF09112A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
              onPressed: () => setState(() => _activeTabIndex = 0),
              child: Text('Report First Near-Miss', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportItemCard(Map<String, dynamic> report) {
    final reportNumber = report['report_number'] ?? 'NMR-???';
    final category = report['category'] ?? 'Uncategorized';
    final location = report['location_detail'] ?? 'Site';
    final projectName = report['project_name'] ?? 'General Project';
    final siteName = report['site_name'] ?? 'Active Site';
    final status = (report['status'] ?? 'SUBMITTED').toString().toUpperCase();
    final severity = (report['severity'] ?? 'Low').toString();
    final cause = report['immediate_cause'] ?? '';
    final createdAt = report['created_at'] != null ? DateTime.tryParse(report['created_at'].toString()) : null;

    Color statusColor;
    Color statusBg;
    switch (status) {
      case 'UNDER_REVIEW':
        statusColor = const Color(0xFF2563EB);
        statusBg = const Color(0xFFEFF6FF);
        break;
      case 'RECTIFIED':
        statusColor = const Color(0xFF059669);
        statusBg = const Color(0xFFECFDF5);
        break;
      case 'CLOSED':
        statusColor = const Color(0xFF475569);
        statusBg = const Color(0xFFF1F5F9);
        break;
      case 'SUBMITTED':
      default:
        statusColor = const Color(0xFFD97706);
        statusBg = const Color(0xFFFEF3C7);
        break;
    }

    Color sevColor;
    switch (severity.toLowerCase()) {
      case 'high':
      case 'critical':
        sevColor = const Color(0xFFEF4444);
        break;
      case 'medium':
        sevColor = const Color(0xFFF59E0B);
        break;
      default:
        sevColor = const Color(0xFF10B981);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showReportDetailsModal(report),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Report # + Status Pill
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      reportNumber,
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF09112A),
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        status.replaceAll('_', ' '),
                        style: GoogleFonts.outfit(
                          color: statusColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Project & Site Row
                Row(
                  children: [
                    const Icon(Icons.apartment_rounded, color: Color(0xFF64748B), size: 14),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$projectName · $siteName',
                        style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 11.5, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Category & Severity Badges
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        category,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: sevColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: sevColor),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            severity,
                            style: GoogleFonts.outfit(
                              color: sevColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Location Detail & Cause
                Text(
                  location,
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF334155),
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
                if (cause.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Cause: $cause',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF64748B),
                      fontSize: 11.5,
                    ),
                  ),
                ],
                const SizedBox(height: 10),

                // Footer: Date & Reporter
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      createdAt != null ? '${createdAt.day}/${createdAt.month}/${createdAt.year}' : 'Recent',
                      style: GoogleFonts.outfit(color: const Color(0xFF94A3B8), fontSize: 11),
                    ),
                    Text(
                      'Tap to view details ›',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF2563EB),
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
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

  void _showReportDetailsModal(Map<String, dynamic> report) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),

            // Header Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['report_number'] ?? 'NMR-???',
                        style: GoogleFonts.outfit(
                          color: const Color(0xFF0F172A),
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Near-Miss Full Incident Record',
                        style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                ),
              ],
            ),
            const Divider(height: 20, color: Color(0xFFE2E8F0)),

            // Scrollable Content
            Expanded(
              child: ListView(
                children: [
                  _buildSummaryRow('Status', (report['status'] ?? 'SUBMITTED').toString().toUpperCase()),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Project', report['project_name'] ?? 'General Project'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Site Area', report['site_name'] ?? 'Site'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Exact Location', report['location_detail'] ?? '-'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Hazard Category', report['category'] ?? '-'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Cause Classification', report['cause_type'] ?? '-'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Immediate Trigger', report['immediate_cause'] ?? '-'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Severity Potential', report['severity'] ?? 'Low'),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow(
                    'Injury Sustained?',
                    report['injury_sustained'] == true ? 'Yes – Injury Logged' : 'No Harm (Near-Miss)',
                  ),
                  const Divider(height: 16, color: Color(0xFFF1F5F9)),
                  _buildSummaryRow('Reported By', report['reported_by_name'] ?? 'Site Personnel'),
                  const SizedBox(height: 16),

                  Text(
                    'INCIDENT DESCRIPTION',
                    style: GoogleFonts.outfit(
                      color: const Color(0xFF475569),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      report['description'] ?? 'No description provided.',
                      style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A), height: 1.4),
                    ),
                  ),

                  if ((report['immediate_action_taken'] ?? '').toString().trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'IMMEDIATE ACTION TAKEN',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF475569),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Text(
                        report['immediate_action_taken'],
                        style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF065F46), height: 1.4),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
