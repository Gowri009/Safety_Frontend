import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/subcontractor_model.dart';
import '../../../services/api_service.dart';

class NewSubcontractorBottomSheet extends StatefulWidget {
  final ValueChanged<SubcontractorModel> onSubcontractorCreated;
  final String? token;

  const NewSubcontractorBottomSheet({
    super.key,
    required this.onSubcontractorCreated,
    this.token,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<SubcontractorModel> onSubcontractorCreated,
    String? token,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NewSubcontractorBottomSheet(
        onSubcontractorCreated: onSubcontractorCreated,
        token: token,
      ),
    );
  }

  @override
  State<NewSubcontractorBottomSheet> createState() => _NewSubcontractorBottomSheetState();
}

class _NewSubcontractorBottomSheetState extends State<NewSubcontractorBottomSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _uenController = TextEditingController();
  final TextEditingController _userCodeController = TextEditingController();
  final TextEditingController _tradeController = TextEditingController();

  String _selectedBizSafe = 'Level 3';
  bool _isSubmitting = false;
  String? _errorMessage;

  final List<String> _bizSafeLevels = [
    'Level 2',
    'Level 3',
    'Level 4',
    'STAR',
  ];

  @override
  void initState() {
    super.initState();
    _nameController.addListener(() => setState(() => _errorMessage = null));
    _uenController.addListener(() => setState(() => _errorMessage = null));
    _userCodeController.addListener(() => setState(() => _errorMessage = null));
    _tradeController.addListener(() => setState(() => _errorMessage = null));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _uenController.dispose();
    _userCodeController.dispose();
    _tradeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final companyName = _nameController.text.trim();
    if (companyName.isEmpty) return;

    if (companyName.length < 2) {
      setState(() {
        _errorMessage = "Company name must be at least 2 characters";
      });
      return;
    }

    final trade = _tradeController.text.trim().isNotEmpty
        ? _tradeController.text.trim()
        : 'General';

    final uen = _uenController.text.trim().isNotEmpty
        ? _uenController.text.trim()
        : null;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiService.createSubcontractor(
        companyName: companyName,
        userCode: _userCodeController.text.trim().isNotEmpty ? _userCodeController.text.trim() : null,
        uen: uen,
        trade: trade,
        bizSafeLevel: _selectedBizSafe,
        status: 'Active',
        token: widget.token,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (res['success'] == true && res['data'] is SubcontractorModel) {
        final createdSubcon = res['data'] as SubcontractorModel;
        widget.onSubcontractorCreated(createdSubcon);
        Navigator.of(context).pop();
      } else {
        setState(() {
          _errorMessage = res['message'] ?? 'Failed to create subcontractor';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'An error occurred. Please check connection.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isAllFilled = _nameController.text.trim().isNotEmpty &&
        _tradeController.text.trim().isNotEmpty;

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: 24 + bottomInset,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Title + Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'New subcontractor',
                  style: GoogleFonts.outfit(
                    color: const Color(0xFF0F172A),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF64748B),
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Error banner if any
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.outfit(
                          color: const Color(0xFFB91C1C),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // COMPANY NAME
            _buildFieldLabel('COMPANY NAME'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _nameController,
              hintText: 'e.g. Sunrise Piling Pte Ltd',
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 18),

            // UEN
            _buildFieldLabel('UEN'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _uenController,
              hintText: 'e.g. 201234567K',
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 18),

            // USER CODE (OPTIONAL)
            _buildFieldLabel('USER CODE (OPTIONAL)'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _userCodeController,
              hintText: 'e.g. SC-001',
              textCapitalization: TextCapitalization.characters,
            ),
            const SizedBox(height: 18),

            // TRADE
            _buildFieldLabel('TRADE'),
            const SizedBox(height: 8),
            _buildTextField(
              controller: _tradeController,
              hintText: 'e.g. Piling, M&E, Scaffolding',
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 18),

            // BIZSAFE LEVEL
            _buildFieldLabel('BIZSAFE LEVEL'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _bizSafeLevels.map((level) {
                final isSelected = _selectedBizSafe == level;
                return _buildPill(
                  label: level,
                  isSelected: isSelected,
                  onTap: () => setState(() => _selectedBizSafe = level),
                );
              }).toList(),
            ),
            const SizedBox(height: 28),

            // Add Subcontractor Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: (isAllFilled && !_isSubmitting) ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isAllFilled
                      ? const Color(0xFF09112A)
                      : const Color(0xFFCBD5E1),
                  foregroundColor: isAllFilled
                      ? Colors.white
                      : const Color(0xFF64748B),
                  disabledBackgroundColor: const Color(0xFFCBD5E1),
                  disabledForegroundColor: const Color(0xFF64748B),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'Add subcontractor',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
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

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.outfit(
        color: const Color(0xFF64748B),
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextField(
      controller: controller,
      textCapitalization: textCapitalization,
      style: GoogleFonts.outfit(
        color: const Color(0xFF0F172A),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: GoogleFonts.outfit(
          color: const Color(0xFF94A3B8),
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF09112A), width: 1.4),
        ),
      ),
    );
  }

  Widget _buildPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF09112A) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? const Color(0xFF09112A) : const Color(0xFFE2E8F0),
            width: 1.2,
          ),
          boxShadow: isSelected
              ? [
                  const BoxShadow(
                    color: Color(0x1A09112A),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.outfit(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
