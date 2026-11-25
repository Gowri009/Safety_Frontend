import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Answers entered in the pre-meeting checklist drawer.
/// Kept by the meeting screen so values stay when the drawer is reopened.
class PreMeetingChecklistData {
  static const mandatoryReminders = [
    "Workers are medically fit to perform today's work. (Medication, Alcohol, MC, etc)",
    'Workers are physically & mentally fit to perform work. Sufficient rest, meals taken, etc.)',
  ];

  static const provisions = [
    'Drinking Water Location:',
    'Rest Area Location:',
    'First Aid Box:',
    'Nearest AED:',
    'Emergency Assembly Point:',
  ];

  /// Question -> 'Y', 'N' or 'NA' (missing = not answered)
  final Map<String, String> answers = {};

  /// Provision label -> text entered
  final Map<String, String> provisionValues = {};
}

/// Opens the checklist as a bottom sheet popping up from the bottom.
/// Returns true when the user taps Continue, null/false when closed.
Future<bool?> showPreMeetingChecklistDrawer(
  BuildContext context, {
  required PreMeetingChecklistData data,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    builder: (ctx) => _PreMeetingChecklistDrawer(data: data),
  );
}

class _PreMeetingChecklistDrawer extends StatefulWidget {
  final PreMeetingChecklistData data;

  const _PreMeetingChecklistDrawer({required this.data});

  @override
  State<_PreMeetingChecklistDrawer> createState() => _PreMeetingChecklistDrawerState();
}

class _PreMeetingChecklistDrawerState extends State<_PreMeetingChecklistDrawer> {
  // Accent colour for section headers, selected options and field markers (app orange)
  static const _accent = Color(0xFFF97316);
  static const _navy = Color(0xFF1E1B4B);

  late final Map<String, TextEditingController> _controllers = {
    for (final label in PreMeetingChecklistData.provisions)
      label: TextEditingController(text: widget.data.provisionValues[label] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _setAnswer(String question, String value) {
    setState(() => widget.data.answers[question] = value);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxHeight = MediaQuery.of(context).size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 12),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pre-Meeting Checklist',
                        style: GoogleFonts.outfit(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),

              // Form
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                  children: [
                    _section(
                      'Mandatory Reminders',
                      [for (final q in PreMeetingChecklistData.mandatoryReminders) _questionRow(q)],
                    ),
                    const SizedBox(height: 18),
                    _section(
                      'Safety & Health Provisions',
                      [for (final p in PreMeetingChecklistData.provisions) _provisionRow(p)],
                      bodyColor: Colors.white,
                    ),
                  ],
                ),
              ),

              // Continue
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _navy,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Continue',
                          style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.arrow_forward_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Green header card like the reference design.
  Widget _section(String title, List<Widget> rows, {Color bodyColor = const Color(0xFFF8F8F8)}) {
    return Container(
      decoration: BoxDecoration(
        color: bodyColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: _accent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Text(
              title,
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 12, 8),
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }

  Widget _questionRow(String question) {
    final selected = widget.data.answers[question];
    final isLast = question == PreMeetingChecklistData.mandatoryReminders.last;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: isLast ? null : const Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              question,
              style: GoogleFonts.outfit(fontSize: 13.5, height: 1.35, color: const Color(0xFF374151)),
            ),
          ),
          const SizedBox(width: 8),
          for (final option in const ['Y', 'N', 'NA'])
            _radioOption(
              label: option,
              selected: selected == option,
              onTap: () => _setAnswer(question, option),
            ),
        ],
      ),
    );
  }

  Widget _radioOption({required String label, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
              size: 17,
              color: selected ? _accent : const Color(0xFF9CA3AF),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? _accent : const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _provisionRow(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF4B5563)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              // No borderRadius here: Flutter only allows it with same-colour borders
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  left: BorderSide(color: _accent, width: 3),
                  top: BorderSide(color: Color(0xFFE5E7EB)),
                  right: BorderSide(color: Color(0xFFE5E7EB)),
                  bottom: BorderSide(color: Color(0xFFE5E7EB)),
                ),
              ),
              child: TextField(
                controller: _controllers[label],
                onChanged: (v) => widget.data.provisionValues[label] = v,
                style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF111827)),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
