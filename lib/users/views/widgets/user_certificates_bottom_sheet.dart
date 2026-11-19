import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';

class UserCertificatesBottomSheet extends StatefulWidget {
  final String userId;
  final String userName;
  final String? userRole;
  final String? token;
  final VoidCallback? onCertificatesUpdated;

  const UserCertificatesBottomSheet({
    super.key,
    required this.userId,
    required this.userName,
    this.userRole,
    this.token,
    this.onCertificatesUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required String userId,
    required String userName,
    String? userRole,
    String? token,
    VoidCallback? onCertificatesUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => UserCertificatesBottomSheet(
        userId: userId,
        userName: userName,
        userRole: userRole,
        token: token,
        onCertificatesUpdated: onCertificatesUpdated,
      ),
    );
  }

  @override
  State<UserCertificatesBottomSheet> createState() => _UserCertificatesBottomSheetState();
}

class _UserCertificatesBottomSheetState extends State<UserCertificatesBottomSheet> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _userCerts = [];

  bool _isAddingNew = false;
  bool _isSubmitting = false;

  // Manual Certificate Fields (Pure manual typing only)
  final TextEditingController _certNameController = TextEditingController();
  final TextEditingController _issuingBodyController = TextEditingController();
  final TextEditingController _gradeLevelController = TextEditingController();
  final TextEditingController _certNoController = TextEditingController();

  DateTime? _selectedIssueDate = DateTime.now();
  DateTime _selectedExpiryDate = DateTime.now().add(const Duration(days: 365 * 2));
  bool _isLifetime = false;

  // Uploaded Document
  PlatformFile? _pickedFile;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _certNameController.dispose();
    _issuingBodyController.dispose();
    _gradeLevelController.dispose();
    _certNoController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final certs = await ApiService.fetchUserCertificates(widget.userId, token: widget.token);
      if (mounted) {
        setState(() {
          _userCerts = certs;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickDocument() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      );
      if (files.isNotEmpty) {
        setState(() {
          _pickedFile = files.first;
        });
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, 'Unable to pick file: $e');
      }
    }
  }

  Future<void> _pickIssueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedIssueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 30)),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 320,
              maxHeight: 450,
            ),
            child: Theme(
              data: Theme.of(context).copyWith(
                dialogTheme: DialogThemeData(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                colorScheme: const ColorScheme.light(
                  primary: Color(0xFF0284C7),
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Color(0xFF0F172A),
                ),
              ),
              child: Transform.scale(
                scale: 0.85,
                child: child!,
              ),
            ),
          ),
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedIssueDate = picked);
    }
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedExpiryDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 15)),
      builder: (context, child) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 320,
              maxHeight: 450,
            ),
            child: Theme(
              data: Theme.of(context).copyWith(
                dialogTheme: DialogThemeData(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                colorScheme: const ColorScheme.light(
                  primary: Color(0xFF0284C7),
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Color(0xFF0F172A),
                ),
              ),
              child: Transform.scale(
                scale: 0.85,
                child: child!,
              ),
            ),
          ),
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedExpiryDate = picked);
    }
  }

  Future<void> _handleSaveCertificate() async {
    final certName = _certNameController.text.trim();
    if (certName.isEmpty) {
      AppToast.error(context, 'Please enter certificate name.');
      return;
    }

    final issuingBody = _issuingBodyController.text.trim();
    final gradeLevel = _gradeLevelController.text.trim();

    setState(() => _isSubmitting = true);

    // Auto register or find certificate in master
    final created = await ApiService.createMasterCertificate(
      name: certName,
      category: 'General',
      issuingBody: issuingBody.isNotEmpty ? issuingBody : null,
      token: widget.token,
    );

    String? targetCertId;
    if (created['success'] == true && created['data'] != null) {
      targetCertId = created['data']['id'];
    } else {
      setState(() => _isSubmitting = false);
      if (!mounted) return;
      AppToast.error(context, created['error'] ?? 'Failed to save certificate.');
      return;
    }

    final issueStr = _selectedIssueDate != null
        ? '${_selectedIssueDate!.year}-${_selectedIssueDate!.month.toString().padLeft(2, '0')}-${_selectedIssueDate!.day.toString().padLeft(2, '0')}'
        : null;

    final expiryStr = !_isLifetime
        ? '${_selectedExpiryDate.year}-${_selectedExpiryDate.month.toString().padLeft(2, '0')}-${_selectedExpiryDate.day.toString().padLeft(2, '0')}'
        : null;

    final result = await ApiService.addUserCertificate(
      widget.userId,
      certificateId: targetCertId!,
      certificateNumber: _certNoController.text.trim().isNotEmpty ? _certNoController.text.trim() : null,
      issuingBody: issuingBody.isNotEmpty ? issuingBody : null,
      gradeLevel: gradeLevel.isNotEmpty ? gradeLevel : null,
      isLifetime: _isLifetime,
      issueDate: issueStr,
      expiryDate: expiryStr,
      documentUrl: _pickedFile?.name,
      token: widget.token,
    );

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (result['success'] == true) {
        AppToast.show(
          context,
          title: 'Success',
          message: 'Certificate saved successfully!',
          type: ToastType.success,
        );
        _certNameController.clear();
        _issuingBodyController.clear();
        _gradeLevelController.clear();
        _certNoController.clear();
        setState(() {
          _isAddingNew = false;
          _isLifetime = false;
          _pickedFile = null;
        });
        widget.onCertificatesUpdated?.call();
        _loadData();
      } else {
        AppToast.error(context, result['error'] ?? 'Failed to save certificate.');
      }
    }
  }

  Future<void> _handleDeleteCertificate(String certId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove Certificate?', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
        content: const Text('Are you sure you want to remove this certificate from the worker?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ok = await ApiService.deleteUserCertificate(certId, token: widget.token);
      if (ok) {
        if (!mounted) return;
        AppToast.show(context, message: 'Certificate removed.', type: ToastType.info);
        widget.onCertificatesUpdated?.call();
        _loadData();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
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

                // Header Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.userName,
                            style: GoogleFonts.outfit(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            widget.userRole != null && widget.userRole!.isNotEmpty
                                ? '${widget.userRole} · Certificates & Qualifications'
                                : 'Worker Certificates & Qualifications',
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 20),

                // Content
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(
                      child: CircularProgressIndicator(color: Color(0xFFF59E0B)),
                    ),
                  )
                else if (!_isAddingNew) ...[
                  // Action Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'CERTIFICATES (${_userCerts.length})',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF64748B),
                          letterSpacing: 0.6,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _isAddingNew = true;
                            _certNameController.clear();
                            _issuingBodyController.clear();
                            _gradeLevelController.clear();
                            _certNoController.clear();
                            _isLifetime = false;
                            _selectedIssueDate = DateTime.now();
                            _selectedExpiryDate = DateTime.now().add(const Duration(days: 365 * 2));
                            _pickedFile = null;
                          });
                        },
                        icon: const Icon(Icons.add_circle_outline, size: 16, color: Color(0xFFF59E0B)),
                        label: Text(
                          'Add Certificate',
                          style: GoogleFonts.outfit(
                            color: const Color(0xFFD97706),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Certificates List
                  if (_userCerts.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.workspace_premium_outlined, size: 36, color: Color(0xFF94A3B8)),
                          const SizedBox(height: 8),
                          Text(
                            'No certificates added yet',
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _isAddingNew = true;
                                _certNameController.clear();
                                _issuingBodyController.clear();
                                _gradeLevelController.clear();
                                _certNoController.clear();
                                _isLifetime = false;
                                _selectedIssueDate = DateTime.now();
                                _selectedExpiryDate = DateTime.now().add(const Duration(days: 365 * 2));
                                _pickedFile = null;
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF59E0B),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                            child: Text(
                              '+ Add First Certificate',
                              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 330),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _userCerts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final c = _userCerts[i];
                          final isLifetime = c['is_lifetime'] == true || c['expiry_date'] == null;
                          final isExpired = !isLifetime && c['is_expired'] == true;
                          final issuing = c['issuing_body']?.toString();
                          final grade = c['grade_level']?.toString();
                          final certNo = c['certificate_number']?.toString();

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isExpired
                                        ? const Color(0xFFFEE2E2)
                                        : (isLifetime ? const Color(0xFFEFF6FF) : const Color(0xFFD1FAE5)),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.workspace_premium_outlined,
                                    size: 18,
                                    color: isExpired
                                        ? const Color(0xFFDC2626)
                                        : (isLifetime ? const Color(0xFF2563EB) : const Color(0xFF059669)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c['certificate_name'] ?? 'Certificate',
                                        style: GoogleFonts.outfit(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                          color: const Color(0xFF0F172A),
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 3),

                                      // Badges Wrap (Issuing, Grade, Number)
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 4,
                                        children: [
                                          if (issuing != null && issuing.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFE0F2FE),
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: const Color(0xFFBAE6FD)),
                                              ),
                                              child: Text(
                                                issuing,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFF0284C7),
                                                ),
                                              ),
                                            ),
                                          if (grade != null && grade.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFEF3C7),
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: const Color(0xFFFDE68A)),
                                              ),
                                              child: Text(
                                                grade,
                                                style: GoogleFonts.outfit(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFFD97706),
                                                ),
                                              ),
                                            ),
                                          if (certNo != null && certNo.isNotEmpty)
                                            Text(
                                              '#$certNo',
                                              style: GoogleFonts.outfit(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: const Color(0xFF64748B),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),

                                      // Dates Wrap (No overflow)
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 2,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          if (isLifetime)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDCFCE7),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'Lifetime Validity',
                                                style: GoogleFonts.outfit(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFF15803D),
                                                ),
                                              ),
                                            )
                                          else
                                            Text(
                                              'Expires: ${c['expiry_date'] ?? 'N/A'}',
                                              style: GoogleFonts.outfit(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: isExpired ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                              ),
                                            ),
                                          if (c['issue_date'] != null)
                                            Text(
                                              '· Issued: ${c['issue_date']}',
                                              style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF94A3B8)),
                                            ),
                                        ],
                                      ),
                                      if (c['document_url'] != null && c['document_url'].toString().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.attach_file, size: 11, color: Color(0xFF059669)),
                                            const SizedBox(width: 2),
                                            Expanded(
                                              child: Text(
                                                c['document_url'].toString(),
                                                style: GoogleFonts.outfit(
                                                  fontSize: 10.5,
                                                  color: const Color(0xFF059669),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Color(0xFF94A3B8), size: 20),
                                  onPressed: () => _handleDeleteCertificate(c['user_certificate_id']),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ] else ...[
                  // ADD NEW CERTIFICATE (Pure manual typing only)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'ADD NEW CERTIFICATE',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF64748B),
                          letterSpacing: 0.6,
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _isAddingNew = false),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // 1. Certificate Name (Manual Typing)
                  Text(
                    'Certificate Name *',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    controller: _certNameController,
                    style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'e.g. WSQ Supervise Work in Confined Space',
                      hintStyle: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.workspace_premium_outlined, size: 18, color: Color(0xFFD97706)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5)),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 2. Issuing Body / Authority (Manual Typing Only - No Built-in Chips)
                  Text(
                    'Issuing Body / Authority',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    controller: _issuingBodyController,
                    style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'e.g. MOM, BCA, WSQ, EMA, SCAL',
                      hintStyle: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.account_balance_outlined, size: 18, color: Color(0xFF0284C7)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5)),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 3. Certificate Level / Grade (Manual Typing Only - No Built-in Chips)
                  Text(
                    'Certificate Level / Grade',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    controller: _gradeLevelController,
                    style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'e.g. Level 3, Tradesman, Assessor',
                      hintStyle: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.star_outline_rounded, size: 18, color: Color(0xFFD97706)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5)),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 4. Certificate / License Number
                  Text(
                    'Certificate / License Number',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 5),
                  TextField(
                    controller: _certNoController,
                    style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'e.g. CERT-2024-8891',
                      hintStyle: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8)),
                      prefixIcon: const Icon(Icons.badge_outlined, size: 18, color: Color(0xFF64748B)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF0284C7), width: 1.5)),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 5. Issue Date & Expiry Date Row
                  Row(
                    children: [
                      // Issue Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Issue Date',
                              style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                            ),
                            const SizedBox(height: 5),
                            InkWell(
                              onTap: _pickIssueDate,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF0284C7)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _selectedIssueDate == null
                                            ? 'Select Date'
                                            : '${_selectedIssueDate!.day.toString().padLeft(2, '0')}-${_selectedIssueDate!.month.toString().padLeft(2, '0')}-${_selectedIssueDate!.year}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Expiry Date
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Expiry Date',
                              style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                            ),
                            const SizedBox(height: 5),
                            InkWell(
                              onTap: _isLifetime ? null : _pickExpiryDate,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                height: 38,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: _isLifetime ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFCBD5E1)),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _isLifetime ? Icons.all_inclusive_rounded : Icons.event_available_outlined,
                                      size: 14,
                                      color: _isLifetime ? const Color(0xFF059669) : const Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _isLifetime
                                            ? 'Lifetime'
                                            : '${_selectedExpiryDate.day.toString().padLeft(2, '0')}-${_selectedExpiryDate.month.toString().padLeft(2, '0')}-${_selectedExpiryDate.year}',
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _isLifetime ? const Color(0xFF059669) : const Color(0xFF0F172A),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 6. Lifetime / No Expiry Checkbox (No examples, clean)
                  InkWell(
                    onTap: () => setState(() => _isLifetime = !_isLifetime),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: Checkbox(
                              value: _isLifetime,
                              activeColor: const Color(0xFF059669),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                              onChanged: (val) => setState(() => _isLifetime = val ?? false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Lifetime / No Expiry',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _isLifetime ? const Color(0xFF059669) : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 7. Upload Certificate Document
                  Text(
                    'Upload Certificate Document',
                    style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
                  ),
                  const SizedBox(height: 6),
                  if (_pickedFile == null)
                    InkWell(
                      onTap: _pickDocument,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.cloud_upload_outlined, size: 18, color: Color(0xFF2563EB)),
                            const SizedBox(width: 8),
                            Text(
                              'Attach PDF or Image (PNG, JPG)',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF2563EB),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFA7F3D0)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _pickedFile!.extension == 'pdf'
                                ? Icons.picture_as_pdf_outlined
                                : Icons.image_outlined,
                            size: 18,
                            color: const Color(0xFF059669),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _pickedFile!.name,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF065F46),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${_pickedFile!.extension?.toUpperCase() ?? 'DOCUMENT'} attached',
                                  style: GoogleFonts.outfit(fontSize: 10, color: const Color(0xFF047857), fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 16, color: Color(0xFFDC2626)),
                            onPressed: () => setState(() => _pickedFile = null),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 18),

                  // 8. Save Button
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _handleSaveCertificate,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        elevation: 0,
                      ),
                      child: _isSubmitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(
                              'Save Certificate',
                              style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
