import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../admin/admin_toolbox_meeting_detail_view.dart';
import '../admin/admin_toolbox_service.dart';
import '../worker/worker_toolbox_service.dart' show WorkerDateFormat, WorkerToolboxException;

/// "Conducted" tab of the toolbox meeting wizard: every completed meeting
/// saved on the server, with its details and attendance. Tap one to open the
/// full invite list and the record / PDF.
class ConductedMeetingsTab extends StatefulWidget {
  const ConductedMeetingsTab({super.key});

  @override
  State<ConductedMeetingsTab> createState() => _ConductedMeetingsTabState();
}

class _ConductedMeetingsTabState extends State<ConductedMeetingsTab> {
  static const _accent = Color(0xFFF97316);

  List<AdminMeeting> _meetings = const [];
  bool _loading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _meetings.isEmpty;
      _error = null;
    });
    try {
      final meetings = [...await AdminToolboxService.fetchMeetings(status: 'COMPLETED')]
        ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
      if (!mounted) return;
      setState(() {
        _meetings = meetings;
        _loading = false;
      });
    } on WorkerToolboxException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  List<AdminMeeting> get _filtered {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _meetings;
    return _meetings.where((m) {
      return m.title.toLowerCase().contains(q) ||
          m.locationName.toLowerCase().contains(q) ||
          m.chairpersonName.toLowerCase().contains(q) ||
          m.meetingDate.contains(q);
    }).toList();
  }

  Future<void> _open(AdminMeeting meeting) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminToolboxMeetingDetailView(meetingId: meeting.id, initial: meeting),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }

    final items = _filtered;
    final totalPresent = _meetings.fold<int>(0, (sum, m) => sum + m.presentCount);
    final totalSigned = _meetings.fold<int>(0, (sum, m) => sum + m.signedCount);

    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Header + summary
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history_edu_rounded, color: _accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Conducted Meeting Details',
                          style: GoogleFonts.outfit(
                              fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                    ),
                    IconButton(
                      onPressed: _load,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.refresh_rounded, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _summary('Meetings', _meetings.length, const Color(0xFF2563EB)),
                    _summary('Present', totalPresent, const Color(0xFFF59E0B)),
                    _summary('Signed', totalSigned, const Color(0xFF10B981)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  style: GoogleFonts.outfit(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search by title, location, chairperson or date',
                    hintStyle: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF94A3B8)),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_error != null)
            _message(Icons.cloud_off_rounded, 'Could not load conducted meetings', _error!)
          else if (_meetings.isEmpty)
            _message(Icons.event_note_rounded, 'No conducted meetings yet',
                'Meetings appear here after you tap "Complete Meeting" on the Sign step.')
          else if (items.isEmpty)
            _message(Icons.search_off_rounded, 'No matches', 'Try a different search.')
          else
            ...items.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _card(m),
                )),
        ],
      ),
    );
  }

  Widget _summary(String label, int value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _message(IconData icon, String title, String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(
        children: [
          Icon(icon, size: 42, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 10),
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 15.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 4),
          Text(message,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, size: 14, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF334155))),
          ),
        ],
      ),
    );
  }

  Widget _count(String label, int value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF64748B))),
        ],
      ),
    );
  }

  Widget _card(AdminMeeting m) {
    final topics = m.discussedTopics.isNotEmpty ? m.discussedTopics : m.topics;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 0.5,
      child: InkWell(
        onTap: () => _open(m),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(m.title,
                        style: GoogleFonts.outfit(
                            fontSize: 15.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('Completed',
                        style: GoogleFonts.outfit(
                            fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF10B981))),
                  ),
                ],
              ),
              _infoLine(
                Icons.calendar_today_rounded,
                '${WorkerDateFormat.date(m.meetingDate)} · ${WorkerDateFormat.time(m.meetingTime)}'
                '${m.shift.isNotEmpty ? ' · ${m.shift}' : ''}',
              ),
              _infoLine(Icons.place_outlined, m.locationName.isNotEmpty ? m.locationName : 'Location not set'),
              if (m.chairpersonName.isNotEmpty) _infoLine(Icons.person_outline_rounded, m.chairpersonName),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    _count('Invited', m.totalAttendees, const Color(0xFF2563EB)),
                    _count('Present', m.presentCount, const Color(0xFFF59E0B)),
                    _count('Absent', m.absentCount, const Color(0xFFEF4444)),
                    _count('Signed', m.signedCount, const Color(0xFF10B981)),
                  ],
                ),
              ),
              if (topics.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: topics
                      .take(6)
                      .map((t) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFED7AA)),
                            ),
                            child: Text(t,
                                style: GoogleFonts.outfit(
                                    fontSize: 11.5, fontWeight: FontWeight.w600, color: const Color(0xFF9A3412))),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('View attendance & record',
                      style: GoogleFonts.outfit(
                          fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF2563EB))),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF2563EB)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
