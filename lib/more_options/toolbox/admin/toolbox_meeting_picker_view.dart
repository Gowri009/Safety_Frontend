import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../toolbox_meeting_view.dart';
import '../worker/worker_toolbox_service.dart' show WorkerDateFormat, WorkerMeeting, WorkerToolboxException;
import 'admin_toolbox_service.dart';

/// First screen of Toolbox Meeting for admins.
///
/// Lists meetings that are not completed yet so the admin chooses which one to
/// continue, or starts a new one. When there is no open meeting it goes
/// straight to a new meeting.
class ToolboxMeetingPickerView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final VoidCallback? onBack;
  final ValueChanged<String>? onItemSelected;

  const ToolboxMeetingPickerView({super.key, this.user, this.onBack, this.onItemSelected});

  @override
  State<ToolboxMeetingPickerView> createState() => _ToolboxMeetingPickerViewState();
}

class _ToolboxMeetingPickerViewState extends State<ToolboxMeetingPickerView> {
  static const _navy = Color(0xFF09112A);
  static const _orange = Color(0xFFF97316);

  List<AdminMeeting> _open = const [];
  bool _loading = true;
  String? _error;
  bool _firstLoad = true;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _open.isEmpty;
      _error = null;
    });
    try {
      final all = await AdminToolboxService.fetchMeetings(limit: 100);
      final open = all.where((m) => !m.isClosed).toList()
        ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
      if (!mounted) return;

      // Nothing to continue on first open: go straight to a new meeting.
      if (_firstLoad && open.isEmpty) {
        _firstLoad = false;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => _wizard(null)),
        );
        return;
      }

      setState(() {
        _firstLoad = false;
        _open = open;
        _loading = false;
      });
    } on WorkerToolboxException catch (e) {
      if (!mounted) return;
      setState(() {
        _firstLoad = false;
        _error = e.message;
        _loading = false;
      });
    }
  }

  /// [meetingId] null = new meeting. The wizard closes itself with its own back button.
  Widget _wizard(String? meetingId) => ToolboxMeetingView(
        user: widget.user,
        meetingId: meetingId,
        onItemSelected: widget.onItemSelected,
      );

  /// Deletes every open meeting shown on this screen (completed ones are kept).
  Future<void> _confirmClearAll() async {
    final count = _open.length;
    if (count == 0 || _clearing) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Clear all open meetings?',
            style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800)),
        content: Text(
          'This permanently deletes $count open meeting${count == 1 ? '' : 's'} and their invited '
          'workers, attendance and signatures. Completed meetings are kept. This cannot be undone.',
          style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: Text('Delete all', style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _clearing = true);
    var deleted = 0;
    for (final m in List<AdminMeeting>.from(_open)) {
      if (await AdminToolboxService.deleteMeeting(m.id)) deleted++;
    }
    if (!mounted) return;
    setState(() => _clearing = false);

    final failed = count - deleted;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: failed == 0 ? const Color(0xFF10B981) : const Color(0xFFEF4444),
        content: Text(
          failed == 0
              ? 'Deleted $deleted open meeting${deleted == 1 ? '' : 's'}.'
              : 'Deleted $deleted, but $failed could not be deleted. Check the server and try again.',
          style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
    await _load();
  }

  Future<void> _openWizard(String? meetingId) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _wizard(meetingId)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final today = WorkerMeeting.todayKey();
    final todays = _open.where((m) => m.meetingDate == today).toList();
    final upcoming = _open.where((m) => m.meetingDate.compareTo(today) > 0).toList();
    final older = _open.where((m) => m.meetingDate.compareTo(today) < 0).toList().reversed.toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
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
            Text('Continue a meeting or start a new one',
                style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF94A3B8))),
          ],
        ),
        actions: [
          if (_open.isNotEmpty)
            _clearing
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: 'Clear all open meetings',
                    onPressed: _confirmClearAll,
                    icon: const Icon(Icons.delete_sweep_rounded),
                  ),
          IconButton(onPressed: _clearing ? null : _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _orange))
          : RefreshIndicator(
              color: _orange,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (_error != null)
                    _message(
                      Icons.cloud_off_rounded,
                      'Could not load meetings',
                      '${_error!}\nYou can still start a new meeting below.',
                    )
                  else if (_open.isEmpty)
                    _message(
                      Icons.event_available_rounded,
                      'No open meetings',
                      'All meetings are completed. Start a new one below.',
                    )
                  else ...[
                    ..._section("Today's meetings", todays),
                    ..._section('Upcoming', upcoming),
                    ..._section('Earlier – not completed', older),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () => _openWizard(null),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E1B4B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded),
              label: Text('Start New Meeting',
                  style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _section(String title, List<AdminMeeting> items) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text('$title (${items.length})',
            style: GoogleFonts.outfit(
                fontSize: 13, fontWeight: FontWeight.w800, color: const Color(0xFF64748B))),
      ),
      ...items.map((m) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _card(m),
          )),
      const SizedBox(height: 4),
    ];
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
    final pending = m.totalAttendees - m.signedCount;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 0.5,
      child: InkWell(
        onTap: () => _openWizard(m.id),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(m.title,
                        style: GoogleFonts.outfit(
                            fontSize: 15.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${WorkerDateFormat.date(m.meetingDate)} · ${WorkerDateFormat.time(m.meetingTime)}'
                '${m.locationName.isNotEmpty ? ' · ${m.locationName}' : ''}',
                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF475569)),
              ),
              if (m.chairpersonName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Conducted by: ${m.chairpersonName}',
                      style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B))),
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
                    _count('Invited', m.totalAttendees, const Color(0xFF2563EB)),
                    _count('Acknowledged', m.signedCount, const Color(0xFF10B981)),
                    _count('Waiting', pending < 0 ? 0 : pending, const Color(0xFFF59E0B)),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Continue',
                      style: GoogleFonts.outfit(fontSize: 13.5, fontWeight: FontWeight.w800, color: _orange)),
                  const Icon(Icons.arrow_forward_rounded, size: 18, color: _orange),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message(IconData icon, String title, String message) {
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
