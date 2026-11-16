import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/project_model.dart';
import '../../../sites/models/site_model.dart';
import '../../../../services/api_service.dart';
import '../../../../services/app_toast.dart';

class AddSiteModalSheet extends StatefulWidget {
  final ProjectModel project;
  final String? token;
  final ValueChanged<ProjectSiteItem> onSiteAdded;

  const AddSiteModalSheet({
    super.key,
    required this.project,
    this.token,
    required this.onSiteAdded,
  });

  static Future<void> show(
    BuildContext context, {
    required ProjectModel project,
    String? token,
    required ValueChanged<ProjectSiteItem> onSiteAdded,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AddSiteModalSheet(
        project: project,
        token: token,
        onSiteAdded: onSiteAdded,
      ),
    );
  }

  @override
  State<AddSiteModalSheet> createState() => _AddSiteModalSheetState();
}

class _AddSiteModalSheetState extends State<AddSiteModalSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() {}));
    _descController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final desc = _descController.text.trim().isNotEmpty
        ? _descController.text.trim()
        : 'Main works area';

    if (name.isEmpty) return;

    setState(() => _isSubmitting = true);

    // Call createSite API
    final res = await ApiService.createSite(
      name: name,
      description: desc,
      token: widget.token,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    String siteId = 'site_${DateTime.now().millisecondsSinceEpoch}';
    if (res['success'] == true && res['data'] != null) {
      siteId = (res['data'] is SiteModel)
          ? (res['data'] as SiteModel).siteId
          : (res['data']['site_id'] ?? siteId);
      AppToast.success(context, 'Site added to project');
    } else {
      AppToast.error(context, 'Unable to create site. Please try again.');
      return;
    }

    final newSiteItem = ProjectSiteItem(
      siteId: siteId,
      name: name,
      description: desc,
      usersCount: 0,
    );

    widget.onSiteAdded(newSiteItem);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isAllFilled = _nameController.text.trim().isNotEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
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
          // Header with Title & Close Icon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Add site / location',
                style: GoogleFonts.outfit(
                  color: const Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.close_rounded, size: 16, color: Color(0xFF64748B)),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // SITE NAME label
          Text(
            'SITE NAME',
            style: GoogleFonts.outfit(
              color: const Color(0xFF475569),
              fontSize: 11,
              fontWeight: FontWeight.w700,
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
              controller: _nameController,
              autofocus: false,
              style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF0F172A)),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                hintText: 'e.g. Block C Basement',
                hintStyle: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF94A3B8)),
                border: InputBorder.none,
              ),
            ),
          ),

          const SizedBox(height: 14),

          // ZONE / DESCRIPTION label
          Text(
            'ZONE / DESCRIPTION',
            style: GoogleFonts.outfit(
              color: const Color(0xFF475569),
              fontSize: 11,
              fontWeight: FontWeight.w700,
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
              controller: _descController,
              autofocus: false,
              style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF0F172A)),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                hintText: 'e.g. Piling works',
                hintStyle: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF94A3B8)),
                border: InputBorder.none,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // "Add site" Button
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: (!isAllFilled || _isSubmitting) ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E293B),
                disabledBackgroundColor: const Color(0xFFE2E8F0),
                foregroundColor: Colors.white,
                disabledForegroundColor: const Color(0xFF94A3B8),
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      'Add site',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
