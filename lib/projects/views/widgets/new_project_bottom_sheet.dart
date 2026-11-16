import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/project_model.dart';
import '../../../../services/api_service.dart';
import '../../../../services/app_toast.dart';

class NewProjectBottomSheet extends StatefulWidget {
  final ValueChanged<ProjectModel> onProjectCreated;
  final int nextProjectIndex;
  final String? token;
  final ProjectModel? projectToEdit;

  const NewProjectBottomSheet({
    super.key,
    required this.onProjectCreated,
    this.nextProjectIndex = 1,
    this.token,
    this.projectToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ProjectModel> onProjectCreated,
    int nextProjectIndex = 1,
    String? token,
    ProjectModel? projectToEdit,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NewProjectBottomSheet(
        onProjectCreated: onProjectCreated,
        nextProjectIndex: nextProjectIndex,
        token: token,
        projectToEdit: projectToEdit,
      ),
    );
  }

  @override
  State<NewProjectBottomSheet> createState() => _NewProjectBottomSheetState();
}

class _NewProjectBottomSheetState extends State<NewProjectBottomSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _clientController;

  late String _selectedRiskLevel;
  bool _isSubmitting = false;

  bool get isEdit => widget.projectToEdit != null;

  @override
  void initState() {
    super.initState();
    final p = widget.projectToEdit;
    _nameController = TextEditingController(text: p?.name ?? '');
    _codeController = TextEditingController(text: p?.code ?? '');
    _clientController = TextEditingController(text: p?.client ?? '');

    _selectedRiskLevel = (p?.riskLevel ?? 'Medium').toString();
    if (!['High', 'Medium', 'Low', 'easy', 'medium', 'high'].contains(_selectedRiskLevel)) {
      _selectedRiskLevel = 'Medium';
    } else {
      _selectedRiskLevel = _selectedRiskLevel[0].toUpperCase() + _selectedRiskLevel.substring(1).toLowerCase();
      if (_selectedRiskLevel == 'Easy') _selectedRiskLevel = 'Low';
    }

    _nameController.addListener(() => setState(() {}));
    _codeController.addListener(() => setState(() {}));
    _clientController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _clientController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final uniqueSuffix = (DateTime.now().millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    final code = _codeController.text.trim().isNotEmpty
        ? _codeController.text.trim()
        : 'PRJ-$uniqueSuffix';

    final client = _clientController.text.trim().isNotEmpty
        ? _clientController.text.trim()
        : 'Internal Client';

    setState(() => _isSubmitting = true);

    // Call API
    String apiRisk = _selectedRiskLevel == 'Low' ? 'easy' : _selectedRiskLevel.toLowerCase();
    final res = await ApiService.createProject(
      projectName: name,
      projectCode: code,
      client: client,
      riskLevel: apiRisk,
      description: 'Comprehensive safety and risk evaluation project',
      token: widget.token,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    ProjectModel project;
    if (res['success'] == true && res['data'] is ProjectModel) {
      project = res['data'] as ProjectModel;
      AppToast.success(context, 'Project created successfully');
    } else {
      AppToast.error(context, 'Unable to create project. Please try again.');
      project = ProjectModel(
        id: 'proj_${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        code: code,
        client: client,
        riskLevel: _selectedRiskLevel,
        status: 'active',
        sitesCount: 0,
        usersCount: 0,
        sites: [],
        createdAt: DateTime.now(),
      );
    }

    widget.onProjectCreated(project);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isAllFilled = _nameController.text.trim().isNotEmpty &&
        _codeController.text.trim().isNotEmpty &&
        _clientController.text.trim().isNotEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Header: "New project" + (X) Close Circle Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEdit ? 'Edit project' : 'New project',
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

            // PROJECT NAME
            _buildLabel('PROJECT NAME'),
            const SizedBox(height: 6),
            _buildTextField(
              controller: _nameController,
              hint: 'e.g. Woodlands Logistics Hub',
              autofocus: false,
            ),
            const SizedBox(height: 14),

            // PROJECT CODE
            _buildLabel('PROJECT CODE'),
            const SizedBox(height: 6),
            _buildTextField(
              controller: _codeController,
              hint: 'e.g. PRJ-003',
              autofocus: false,
            ),
            const SizedBox(height: 14),

            // CLIENT
            _buildLabel('CLIENT'),
            const SizedBox(height: 6),
            _buildTextField(
              controller: _clientController,
              hint: 'e.g. JTC Corporation',
              autofocus: false,
            ),
            const SizedBox(height: 14),

            // RISK LEVEL
            _buildLabel('RISK LEVEL'),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildRiskOption('High', 'High'),
                const SizedBox(width: 10),
                _buildRiskOption('Medium', 'Medium'),
                const SizedBox(width: 10),
                _buildRiskOption('Low', 'Low'),
              ],
            ),
            const SizedBox(height: 22),

            // Create project button
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: (!isAllFilled || _isSubmitting) ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F172A),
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
                        isEdit ? 'Save project' : 'Create project',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        color: const Color(0xFF475569),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    bool autofocus = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF0F172A)),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          hintText: hint,
          hintStyle: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF94A3B8)),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildRiskOption(String value, String label) {
    final isSelected = _selectedRiskLevel == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedRiskLevel = value),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF09112A) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
              width: 1.1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.outfit(
                color: isSelected ? Colors.white : const Color(0xFF475569),
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
