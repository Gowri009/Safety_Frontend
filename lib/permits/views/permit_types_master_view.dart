import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../dashboards/widgets/company_admin_drawer.dart';
import '../../auth/login/login_screen.dart';
import '../../services/api_service.dart';
import '../models/permit_type_model.dart';
import '../../services/app_toast.dart';

class PermitTypesMasterView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final ValueChanged<String>? onItemSelected;

  const PermitTypesMasterView({
    super.key,
    this.user,
    this.onBack,
    this.onItemSelected,
  });

  @override
  State<PermitTypesMasterView> createState() => _PermitTypesMasterViewState();
}

class _PermitTypesMasterViewState extends State<PermitTypesMasterView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _selectedRiskFilter = 'All'; // 'All', 'Very High', 'High', 'Medium'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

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
              style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontWeight: FontWeight.w600),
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

  @override
  void initState() {
    super.initState();
    ApiService.permitTypesNotifier.addListener(_onDataChanged);
    ApiService.fetchPermitTypes();
  }

  @override
  void dispose() {
    ApiService.permitTypesNotifier.removeListener(_onDataChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  List<PermitTypeModel> get _filteredList {
    var list = ApiService.permitTypes;

    if (_selectedRiskFilter != 'All') {
      list = list.where((t) => t.riskLevel.toLowerCase() == _selectedRiskFilter.toLowerCase()).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase().trim();
      list = list.where((t) {
        return t.title.toLowerCase().contains(q) || t.subtitle.toLowerCase().contains(q);
      }).toList();
    }

    return list;
  }

  void _openAddEditSheet([PermitTypeModel? existing]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddEditPermitTypeModal(
        existing: existing,
        onSave: (model) {
          if (existing == null) {
            ApiService.addPermitType(model);
            AppToast.show(context, message: '${model.title} added to Permit Types', type: ToastType.success);
          } else {
            ApiService.updatePermitType(model);
            AppToast.show(context, message: '${model.title} updated', type: ToastType.success);
          }
        },
      ),
    );
  }

  void _confirmDelete(PermitTypeModel model) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Permit Type?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        content: Text(
          'Are you sure you want to remove "${model.title}" from Permit Types master?',
          style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: GoogleFonts.outfit(color: const Color(0xFF64748B), fontWeight: FontWeight.w600)),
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
              ApiService.deletePermitType(model.id);
              AppToast.show(context, message: '${model.title} removed', type: ToastType.success);
            },
            child: Text('Delete', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final types = _filteredList;
    final totalCount = ApiService.permitTypes.length;

    return Scaffold(
      key: _scaffoldKey,
      drawer: CompanyAdminDrawer(
        user: widget.user,
        activeItem: 'Permit Types',
        onItemSelected: widget.onItemSelected,
        onLogout: () => _showLogoutDialog(context),
      ),
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Top Navy Header with [≡] iSafety
          _buildTopHeader(totalCount),

          // Search and Risk Filters
          _buildFilters(),

          // Body List
          Expanded(
            child: types.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: types.length,
                    itemBuilder: (context, index) {
                      return _buildPermitTypeCard(types[index]);
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _buildStickyBottomBar(),
    );
  }

  Widget _buildTopHeader(int totalCount) {
    return Container(
      color: const Color(0xFF09112A),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Row 1: [≡] iSafety logo
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        try {
                          _scaffoldKey.currentState?.openDrawer();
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

              // Divider line below iSafety (matching all pages)
              Container(
                height: 1.2,
                width: double.infinity,
                color: const Color(0xFF334155),
              ),

              const SizedBox(height: 14),

              // Row 2: (<) Back button, Permit Types, Count badge
              Row(
                children: [
                  // Back button
                  GestureDetector(
                    onTap: () {
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF334155),
                          width: 1,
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
                  const SizedBox(width: 14),

                  // Title & Subtitle
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Permit Types',
                          style: GoogleFonts.outfit(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Master categories & hazard controls',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: const Color(0xFF94A3B8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Count badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: Text(
                      '$totalCount Types',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF38BDF8),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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

  Widget _buildFilters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        children: [
          // Search TextField
          Container(
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Search permit types...',
                hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF94A3B8)),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF94A3B8)),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Risk Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('All'),
                _buildFilterChip('Very High'),
                _buildFilterChip('High'),
                _buildFilterChip('Medium'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = _selectedRiskFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (selected) {
          if (selected) setState(() => _selectedRiskFilter = label);
        },
        selectedColor: const Color(0xFF09112A),
        backgroundColor: const Color(0xFFF1F5F9),
        labelStyle: GoogleFonts.outfit(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          color: isSelected ? Colors.white : const Color(0xFF64748B),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
          ),
        ),
      ),
    );
  }

  Widget _buildPermitTypeCard(PermitTypeModel type) {
    // Professional risk badge styling
    Color riskBg = const Color(0xFFEFF6FF);
    Color riskText = const Color(0xFF2563EB);
    Color riskBorder = const Color(0xFFBFDBFE);
    Color accentColor = const Color(0xFF2563EB);

    final riskLower = type.riskLevel.toLowerCase();
    if (riskLower == 'very high') {
      riskBg = const Color(0xFFFEF2F2);
      riskText = const Color(0xFFDC2626);
      riskBorder = const Color(0xFFFECACA);
      accentColor = const Color(0xFFDC2626);
    } else if (riskLower == 'high') {
      riskBg = const Color(0xFFFFFBEB);
      riskText = const Color(0xFFD97706);
      riskBorder = const Color(0xFFFDE68A);
      accentColor = const Color(0xFFD97706);
    } else if (riskLower == 'medium') {
      riskBg = const Color(0xFFF0FDF4);
      riskText = const Color(0xFF16A34A);
      riskBorder = const Color(0xFFBBF7D0);
      accentColor = const Color(0xFF16A34A);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF09112A).withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sleek vertical accent indicator
              Container(
                width: 4.5,
                color: accentColor,
              ),

              // Content Details (No Icon, clean enterprise layout)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              type.title,
                              style: GoogleFonts.outfit(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Professional Risk Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: riskBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: riskBorder, width: 0.8),
                            ),
                            child: Text(
                              type.riskLevel,
                              style: GoogleFonts.outfit(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: riskText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (type.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          type.subtitle,
                          style: GoogleFonts.outfit(
                            fontSize: 12.5,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Edit & Delete actions for ALL permit types (no "System" lock)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF64748B)),
                    onPressed: () => _openAddEditSheet(type),
                    tooltip: 'Edit',
                    splashRadius: 20,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                    onPressed: () => _confirmDelete(type),
                    tooltip: 'Delete',
                    splashRadius: 20,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.category_outlined, size: 48, color: Color(0xFFCBD5E1)),
            const SizedBox(height: 12),
            Text(
              'No permit types found',
              style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap below to add a new custom permit type.',
              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyBottomBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF09112A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => _openAddEditSheet(),
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(
              'Add Permit Type',
              style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ADD / EDIT PERMIT TYPE MODAL SHEET
// ---------------------------------------------------------------------------
class _AddEditPermitTypeModal extends StatefulWidget {
  final PermitTypeModel? existing;
  final ValueChanged<PermitTypeModel> onSave;

  const _AddEditPermitTypeModal({
    this.existing,
    required this.onSave,
  });

  @override
  State<_AddEditPermitTypeModal> createState() => _AddEditPermitTypeModalState();
}

class _AddEditPermitTypeModalState extends State<_AddEditPermitTypeModal> {
  late final TextEditingController _titleController;
  late final TextEditingController _subtitleController;
  String _selectedRisk = 'High';

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.existing?.title ?? '');
    _subtitleController = TextEditingController(text: widget.existing?.subtitle ?? '');
    if (widget.existing != null) {
      _selectedRisk = widget.existing!.riskLevel;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final title = _titleController.text.trim();
    final subtitle = _subtitleController.text.trim();

    if (title.isEmpty) {
      AppToast.show(context, message: 'Please enter a permit type name', type: ToastType.error);
      return;
    }

    final model = PermitTypeModel(
      id: widget.existing?.id ?? 'pt_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      subtitle: subtitle.isNotEmpty ? subtitle : 'Standard safety controls',
      iconKey: widget.existing?.iconKey ?? 'general',
      colorHex: widget.existing?.colorHex ?? '#2563EB',
      riskLevel: _selectedRisk,
      isSystem: false,
      isActive: true,
    );

    widget.onSave(model);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + keyboardPadding),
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
            const SizedBox(height: 16),

            // Header Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEdit ? 'Edit Permit Type' : 'New Permit Type',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'This permit type will be available during permit creation',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 22, color: Color(0xFFF1F5F9)),

            // Title Field
            Text(
              'Permit Type Name *',
              style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: 'e.g. Excavation & Trenching',
                hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 14),

            // Subtitle / Scope of Work Field
            Text(
              'Scope of Work / Description',
              style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _subtitleController,
              decoration: InputDecoration(
                hintText: 'e.g. Shoring · Trench boxes · Underground utilities',
                hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
            ),
            const SizedBox(height: 14),

            // Risk Level
            Text(
              'Default Risk Level',
              style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700, color: const Color(0xFF334155)),
            ),
            const SizedBox(height: 6),
            Row(
              children: ['Medium', 'High', 'Very High'].map((level) {
                final isSelected = _selectedRisk == level;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(level),
                    selected: isSelected,
                    onSelected: (sel) {
                      if (sel) setState(() => _selectedRisk = level);
                    },
                    selectedColor: const Color(0xFF09112A),
                    backgroundColor: const Color(0xFFF1F5F9),
                    labelStyle: GoogleFonts.outfit(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected ? Colors.white : const Color(0xFF475569),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0)),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09112A),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _handleSubmit,
                child: Text(
                  isEdit ? 'Save Changes' : 'Create Permit Type',
                  style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
