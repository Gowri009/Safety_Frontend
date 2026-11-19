import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../worker/worker_toolbox_service.dart' show WorkerDateFormat, WorkerMeeting, WorkerToolboxException;
import 'admin_toolbox_meeting_detail_view.dart';
import 'admin_toolbox_service.dart';

/// Admin home for toolbox meetings: every meeting saved on the server,
/// with invite / check-in / sign counts.
class AdminToolboxMeetingsView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final ValueChanged<String>? onItemSelected;

  const AdminToolboxMeetingsView({super.key, this.user, this.onBack, this.onItemSelected});

  @override
  State<AdminToolboxMeetingsView> createState() => _AdminToolboxMeetingsViewState();
}

class _AdminToolboxMeetingsViewState extends State<AdminToolboxMeetingsView> {
  static const _navy = Color(0xFF09112A);
  static const _accent = Color(0xFFE11D48);

  List<AdminMeeting> _meetings = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _meetings.isEmpty;
      _error = null;
    });
    try {
      final meetings = await AdminToolboxService.fetchMeetings();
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

  Future<void> _openMeeting(AdminMeeting meeting) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminToolboxMeetingDetailView(meetingId: meeting.id, initial: meeting),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final today = WorkerMeeting.todayKey();
    final todays = _meetings.where((m) => m.meetingDate == today).toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
    final upcoming = _meetings.where((m) => m.meetingDate.compareTo(today) > 0).toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey));
    final earlier = _meetings.where((m) => m.meetingDate.compareTo(today) < 0).toList()
      ..sort((a, b) => b.sortKey.compareTo(a.sortKey));

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.onBack ?? () => Navigator.of(context).maybePop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Toolbox Meetings', style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800)),
            Text('Saved meetings & invite lists',
                style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8))),
          ],
        ),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _accent))
          : RefreshIndicator(
              color: _accent,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (_error != null)
                    _InfoBox(
                      icon: Icons.cloud_off_rounded,
                      title: 'Could not load meetings',
                      message: _error!,
                    )
                  else if (_meetings.isEmpty)
                    const _InfoBox(
                      icon: Icons.groups_outlined,
                      title: 'No meetings yet',
                      message: 'Toolbox meetings saved on the server will appear here.',
                    )
                  else ...[
                    ..._section('Today', todays),
                    ..._section('Upcoming', upcoming),
                    ..._section('Earlier', earlier),
                  ],
                ],
              ),
            ),
    );
  }

  List<Widget> _section(String title, List<AdminMeeting> items) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(
          '$title (${items.length})',
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF64748B),
            letterSpacing: 0.3,
          ),
        ),
      ),
      ...items.map((m) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _AdminMeetingCard(meeting: m, onTap: () => _openMeeting(m)),
          )),
      const SizedBox(height: 6),
    ];
  }
}

class _AdminMeetingCard extends StatelessWidget {
  final AdminMeeting meeting;
  final VoidCallback onTap;

  const _AdminMeetingCard({required this.meeting, required this.onTap});

  @override
  Widget build(BuildContext context) {
    Widget count(String label, int value, Color color) => Expanded(
          child: Column(
            children: [
              Text('$value',
                  style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
              Text(label, style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF64748B))),
            ],
          ),
        );

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 0.5,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(meeting.title,
                        style: GoogleFonts.outfit(
                            fontSize: 15.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                  if (meeting.isClosed)
                    Text('Closed',
                        style: GoogleFonts.outfit(
                            fontSize: 11.5, fontWeight: FontWeight.w700, color: const Color(0xFF64748B))),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${WorkerDateFormat.date(meeting.meetingDate)} · ${WorkerDateFormat.time(meeting.meetingTime)}'
                '${meeting.locationName.isNotEmpty ? ' · ${meeting.locationName}' : ''}',
                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF475569)),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    count('Invited', meeting.totalAttendees, const Color(0xFF2563EB)),
                    count('Checked in', meeting.checkedInCount, const Color(0xFFF59E0B)),
                    count('Signed', meeting.signedCount, const Color(0xFF10B981)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _InfoBox({required this.icon, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Icon(icon, size: 44, color: const Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF64748B))),
        ],
      ),
    );
  }
}
