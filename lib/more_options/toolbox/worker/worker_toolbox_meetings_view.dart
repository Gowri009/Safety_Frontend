import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'worker_toolbox_meeting_detail_view.dart';
import 'worker_toolbox_pdf_helper.dart';
import 'worker_toolbox_service.dart';

/// Worker's own toolbox meetings: Today, Upcoming, Past and Attended.
class WorkerToolboxMeetingsView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;

  const WorkerToolboxMeetingsView({super.key, this.user, this.onBack});

  @override
  State<WorkerToolboxMeetingsView> createState() => _WorkerToolboxMeetingsViewState();
}

class _WorkerToolboxMeetingsViewState extends State<WorkerToolboxMeetingsView>
    with SingleTickerProviderStateMixin {
  static const _navy = Color(0xFF09112A);

  late final WorkerToolboxService _service = WorkerToolboxService(widget.user);
  late final TabController _tabController = TabController(length: 4, vsync: this);

  List<WorkerMeeting> _meetings = const [];
  bool _loading = true;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _load(markSeen: true);
    _pollTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) _load(markSeen: false);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load({bool markSeen = false}) async {
    setState(() {
      _loading = _meetings.isEmpty;
      _error = null;
    });
    try {
      final meetings = await _service.fetchMyMeetings();
      if (!mounted) return;
      setState(() {
        _meetings = meetings;
        _loading = false;
      });
      // Opening the list counts as seeing the new invites ("NEW" badges stay
      // visible on this screen because they were read before marking).
      if (markSeen && meetings.any((m) => m.isNew)) {
        _service.markInvitesSeen().catchError((_) {});
      }
    } on WorkerToolboxException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  List<WorkerMeeting> get _today =>
      _meetings.where((m) => m.isToday).toList()..sort((a, b) => b.sortKey.compareTo(a.sortKey));

  List<WorkerMeeting> get _upcoming =>
      _meetings.where((m) => m.isUpcoming).toList()..sort((a, b) => b.sortKey.compareTo(a.sortKey));

  List<WorkerMeeting> get _past =>
      _meetings.where((m) => m.isPast).toList()..sort((a, b) => b.sortKey.compareTo(a.sortKey));

  List<WorkerMeeting> get _attended =>
      _meetings.where((m) => m.isAttended).toList()..sort((a, b) => b.sortKey.compareTo(a.sortKey));

  Future<void> _openMeeting(WorkerMeeting meeting) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WorkerToolboxMeetingDetailView(
          user: widget.user,
          meetingId: meeting.id,
          initialMeeting: meeting,
        ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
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
            Text('My Toolbox Meetings',
                style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800)),
            Text('Briefings you are invited to',
                style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8))),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: false,
          indicatorColor: const Color(0xFFE11D48),
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: const Color(0xFF94A3B8),
          labelStyle: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700),
          unselectedLabelStyle: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w500),
          tabs: [
            Tab(text: _tabLabel('Today', _today.length)),
            Tab(text: _tabLabel('Upcoming', _upcoming.length)),
            Tab(text: _tabLabel('Past', _past.length)),
            Tab(text: _tabLabel('Attended', _attended.length)),
          ],
        ),
      ),
      body: _buildBody(),
    );
  }

  String _tabLabel(String label, int count) => count > 0 ? '$label ($count)' : label;

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFE11D48)));
    }
    if (_error != null) {
      return _MessageState(
        icon: Icons.cloud_off_rounded,
        title: 'Could not load your meetings',
        message: _error!,
        actionLabel: 'Try again',
        onAction: _load,
      );
    }
    return TabBarView(
      controller: _tabController,
      children: [
        _buildList(_today,
            emptyTitle: 'No meetings today',
            emptyMessage: 'When your supervisor invites you to a toolbox meeting today, it will show here.'),
        _buildList(_upcoming,
            emptyTitle: 'No upcoming meetings',
            emptyMessage: 'Future meetings you are invited to will appear here.'),
        _buildList(_past,
            emptyTitle: 'No past meetings',
            emptyMessage: 'Meetings from earlier days will appear here.'),
        _buildList(_attended,
            header: _buildAttendanceSummary(),
            emptyTitle: 'No attended meetings yet',
            emptyMessage: 'Meetings you check in to and sign will be listed here.'),
      ],
    );
  }

  Widget _buildList(
    List<WorkerMeeting> items, {
    required String emptyTitle,
    required String emptyMessage,
    Widget? header,
  }) {
    return RefreshIndicator(
      color: const Color(0xFFE11D48),
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (header != null) ...[header, const SizedBox(height: 14)],
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: _MessageState(
                icon: Icons.event_available_rounded,
                title: emptyTitle,
                message: emptyMessage,
              ),
            )
          else
            ...items.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MeetingCard(meeting: m, user: widget.user, onTap: () => _openMeeting(m)),
                )),
        ],
      ),
    );
  }

  Widget _buildAttendanceSummary() {
    final attended = _meetings.where((m) => m.isAttended).length;
    final missed = _meetings.where((m) => m.isMissed).length;
    final total = attended + missed;
    final rate = total == 0 ? (attended > 0 ? 100 : 0) : ((attended / total) * 100).round();

    Widget stat(String label, String value, Color color) => Expanded(
          child: Column(
            children: [
              Text(value,
                  style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
              const SizedBox(height: 2),
              Text(label,
                  style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B))),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          stat('Attended', '$attended', const Color(0xFF10B981)),
          stat('Missed', '$missed', const Color(0xFFEF4444)),
          stat('Attendance', '$rate%', const Color(0xFF2563EB)),
        ],
      ),
    );
  }
}

class _MeetingCard extends StatelessWidget {
  final WorkerMeeting meeting;
  final Map<String, dynamic>? user;
  final VoidCallback onTap;

  const _MeetingCard({required this.meeting, this.user, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final location = meeting.locationName.isNotEmpty
        ? meeting.locationName
        : (meeting.siteName.isNotEmpty ? meeting.siteName : 'Location not set');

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      meeting.title,
                      style: GoogleFonts.outfit(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  if (meeting.isNew) ...[
                    const _Chip(label: 'NEW', color: Color(0xFFE11D48)),
                    const SizedBox(width: 6),
                  ],
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      WorkerStatusChip(meeting: meeting),
                      // View & Download icons: ONLY shown if worker has signed
                      if (meeting.isAcknowledged || meeting.hasSignature) ...[
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => WorkerToolboxPdfHelper.openPdf(
                                context,
                                meetingId: meeting.id,
                                user: user,
                                downloadOnly: false,
                              ),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF93C5FD), width: 0.8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.visibility_rounded, size: 12, color: Color(0xFF2563EB)),
                                    const SizedBox(width: 3),
                                    Text('View',
                                        style: GoogleFonts.outfit(
                                            fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF2563EB))),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () => WorkerToolboxPdfHelper.openPdf(
                                context,
                                meetingId: meeting.id,
                                user: user,
                                downloadOnly: true,
                              ),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF86EFAC), width: 0.8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.download_rounded, size: 12, color: Color(0xFF16A34A)),
                                    const SizedBox(width: 2),
                                    Text('Download',
                                        style: GoogleFonts.outfit(
                                            fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF16A34A))),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _InfoLine(
                icon: Icons.calendar_today_rounded,
                text: '${WorkerDateFormat.date(meeting.meetingDate)} · ${WorkerDateFormat.time(meeting.meetingTime)}'
                    '${meeting.shift.isNotEmpty ? ' · ${meeting.shift}' : ''}',
              ),
              const SizedBox(height: 6),
              _InfoLine(icon: Icons.place_outlined, text: location),
              if (meeting.chairpersonName.isNotEmpty) ...[
                const SizedBox(height: 6),
                _InfoLine(icon: Icons.person_outline_rounded, text: meeting.chairpersonName),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Coloured status label used on the list and detail screens.
class WorkerStatusChip extends StatelessWidget {
  final WorkerMeeting meeting;

  const WorkerStatusChip({super.key, required this.meeting});

  @override
  Widget build(BuildContext context) {
    if (meeting.isAcknowledged) {
      return const _Chip(label: 'Signed', color: Color(0xFF10B981));
    }
    if (meeting.isPresent) {
      return const _Chip(label: 'Present', color: Color(0xFF10B981));
    }
    if (meeting.isCheckedIn) {
      return const _Chip(label: 'Checked in', color: Color(0xFFF59E0B));
    }
    if (meeting.isAbsent) {
      return const _Chip(label: 'Absent', color: Color(0xFFEF4444));
    }
    if (meeting.isMissed) {
      return const _Chip(label: 'Missed', color: Color(0xFFEF4444));
    }
    if (meeting.isClosed) {
      return const _Chip(label: 'Closed', color: Color(0xFF64748B));
    }
    return const _Chip(label: 'Invited', color: Color(0xFF2563EB));
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF334155)),
          ),
        ),
      ],
    );
  }
}

class _MessageState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _MessageState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: const Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                    fontSize: 16, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF64748B))),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF09112A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(actionLabel!, style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
