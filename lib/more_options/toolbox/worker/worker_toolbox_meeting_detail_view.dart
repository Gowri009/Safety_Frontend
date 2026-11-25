import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../services/app_toast.dart';
import 'signature_pad.dart';
import 'worker_toolbox_meetings_view.dart' show WorkerStatusChip;
import 'worker_toolbox_pdf_helper.dart';
import 'worker_toolbox_service.dart';

/// Meeting details for the invited worker, with GPS check-in and signature.
class WorkerToolboxMeetingDetailView extends StatefulWidget {
  final Map<String, dynamic>? user;
  final String meetingId;
  final WorkerMeeting? initialMeeting;

  const WorkerToolboxMeetingDetailView({
    super.key,
    this.user,
    required this.meetingId,
    this.initialMeeting,
  });

  @override
  State<WorkerToolboxMeetingDetailView> createState() => _WorkerToolboxMeetingDetailViewState();
}

class _WorkerToolboxMeetingDetailViewState extends State<WorkerToolboxMeetingDetailView> {
  static const _navy = Color(0xFF09112A);
  static const _accent = Color(0xFFE11D48);

  late final WorkerToolboxService _service = WorkerToolboxService(widget.user);

  WorkerMeeting? _meeting;
  String? _error;
  bool _busy = false;
  String _busyLabel = '';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _meeting = widget.initialMeeting;
    _load();

    // Auto-poll every 5 seconds so when supervisor marks Present / Absent on the Attendance tab,
    // the worker screen immediately updates and enables the "Sign attendance" button in real-time!
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && _meeting != null && !_meeting!.isAcknowledged && !_meeting!.isClosed) {
        _loadSilently();
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSilently() async {
    try {
      final meeting = await _service.fetchMeeting(widget.meetingId);
      if (!mounted) return;
      setState(() {
        _meeting = meeting;
        _error = null;
      });
    } catch (_) {}
  }

  Future<void> _load() async {
    try {
      final meeting = await _service.fetchMeeting(widget.meetingId);
      if (!mounted) return;
      setState(() {
        _meeting = meeting;
        _error = null;
      });
    } on WorkerToolboxException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  // ---------------------------------------------------------------
  // Check-in
  // ---------------------------------------------------------------

  Future<void> _checkIn() async {
    final meeting = _meeting;
    if (meeting == null || _busy) return;

    // No GPS needed: Acknowledge just records that the worker is attending
    setState(() {
      _busy = true;
      _busyLabel = 'Acknowledging...';
    });
    try {
      final updated = await _service.checkIn(meeting.id);
      if (!mounted) return;
      setState(() => _meeting = updated);
      AppToast.success(
        context,
        'Acknowledged. Wait for the supervisor to mark attendance, then sign.',
        title: 'Acknowledged',
      );
    } on WorkerToolboxException catch (e) {
      if (mounted) AppToast.error(context, e.message, title: 'Acknowledge failed');
    } catch (_) {
      if (mounted) {
        AppToast.error(context, 'Could not acknowledge. Please try again.', title: 'Acknowledge failed');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------
  // Signature
  // ---------------------------------------------------------------

  Future<void> _sign() async {
    final meeting = _meeting;
    if (meeting == null || _busy) return;
    if (meeting.isAbsent) {
      AppToast.error(context, 'You were marked Absent by the supervisor. Signature is not required.', title: 'Signature Not Required');
      return;
    }

    final signature = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _SignatureSheet(meeting: meeting),
    );
    if (signature == null || !mounted) return;

    setState(() {
      _busy = true;
      _busyLabel = 'Saving signature...';
    });
    try {
      final updated = await _service.sign(meeting.id, signature);
      if (!mounted) return;
      setState(() => _meeting = updated);
      AppToast.success(context, 'Your attendance is recorded.', title: 'Signed');
    } on WorkerToolboxException catch (e) {
      if (mounted) AppToast.error(context, e.message, title: 'Could not save signature');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final meeting = _meeting;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Meeting Details',
            style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          if (meeting != null && (meeting.isAcknowledged || meeting.hasSignature)) ...[
            IconButton(
              icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFF59E0B)),
              tooltip: 'View PDF Record',
              onPressed: () => WorkerToolboxPdfHelper.openPdf(
                context,
                meetingId: meeting.id,
                user: widget.user,
                downloadOnly: false,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.download_rounded, color: Color(0xFF10B981)),
              tooltip: 'Download PDF',
              onPressed: () => WorkerToolboxPdfHelper.openPdf(
                context,
                meetingId: meeting.id,
                user: widget.user,
                downloadOnly: true,
              ),
            ),
          ],
        ],
      ),
      body: meeting == null
          ? _buildLoadingOrError()
          : RefreshIndicator(
              color: _accent,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (_error != null) _buildErrorBanner(_error!),
                  _buildHeader(meeting),
                  const SizedBox(height: 12),
                  _buildDetails(meeting),
                  const SizedBox(height: 12),
                  _buildTopics(meeting),
                  const SizedBox(height: 12),
                  _buildAttendance(meeting),
                ],
              ),
            ),
      bottomNavigationBar: meeting == null ? null : _buildActionBar(meeting),
    );
  }

  Widget _buildLoadingOrError() {
    if (_error == null) {
      return const Center(child: CircularProgressIndicator(color: _accent));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF334155))),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() => _error = null);
                _load();
              },
              style: ElevatedButton.styleFrom(backgroundColor: _navy, foregroundColor: Colors.white),
              child: Text('Try again', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Text(message, style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFFB91C1C))),
    );
  }

  Widget _card({required String title, required IconData icon, required Widget child}) {
    return Container(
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
              Icon(icon, size: 18, color: _accent),
              const SizedBox(width: 8),
              Text(title,
                  style: GoogleFonts.outfit(
                      fontSize: 14.5, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _emptyText(String text) => Text(
        text,
        style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)),
      );

  Widget _buildHeader(WorkerMeeting m) {
    return Container(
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(m.title,
                    style: GoogleFonts.outfit(
                        fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
              ),
              const SizedBox(width: 8),
              WorkerStatusChip(meeting: m),
            ],
          ),
          if (m.meetingType.isNotEmpty && m.meetingType != m.title) ...[
            const SizedBox(height: 4),
            Text(m.meetingType,
                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF64748B))),
          ],
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 10),
          SizedBox(
            width: 92,
            child: Text(label,
                style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF64748B))),
          ),
          Expanded(
            child: Text(value,
                style: GoogleFonts.outfit(
                    fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF0F172A))),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails(WorkerMeeting m) {
    final contractorDisplay = m.contractor.isNotEmpty
        ? m.contractor
        : (m.subContractor.isNotEmpty ? m.subContractor : 'Not set');

    return _card(
      title: 'Meeting Info',
      icon: Icons.info_outline_rounded,
      child: Column(
        children: [
          if (m.meetingType.isNotEmpty)
            _detailRow(Icons.campaign_outlined, 'Meeting Type', m.meetingType),
          _detailRow(Icons.calendar_today_rounded, 'Date', WorkerDateFormat.date(m.meetingDate)),
          _detailRow(Icons.schedule_rounded, 'Time', WorkerDateFormat.time(m.meetingTime)),
          if (m.shift.isNotEmpty) _detailRow(Icons.wb_twilight_rounded, 'Shift', m.shift),
          _detailRow(Icons.place_outlined, 'Location',
              m.locationName.isNotEmpty ? m.locationName : 'Not set'),
          if (m.projectName.isNotEmpty) _detailRow(Icons.work_outline_rounded, 'Project', m.projectName),
          if (m.siteName.isNotEmpty) _detailRow(Icons.apartment_rounded, 'Site', m.siteName),
          _detailRow(Icons.business_rounded, 'Contractor', contractorDisplay),
          if (m.subContractor.isNotEmpty && m.subContractor != m.contractor)
            _detailRow(Icons.engineering_outlined, 'Subcontractor', m.subContractor),
          _detailRow(Icons.person_outline_rounded, 'Conducted by',
              m.chairpersonName.isNotEmpty ? m.chairpersonName : 'Not set'),
        ],
      ),
    );
  }

  Widget _buildTopics(WorkerMeeting m) {
    final topicLines = m.topics
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return _card(
      title: 'Briefing & Safety Topics',
      icon: Icons.campaign_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (topicLines.isEmpty)
            _emptyText('No topics added by the supervisor.')
          else
            ...topicLines.map((topic) {
              final points = _getAiTalkingPointsForTopic(topic);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF10B981)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            topic,
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...points.map((p) => Padding(
                          padding: const EdgeInsets.only(left: 24, bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('• ',
                                  style: GoogleFonts.outfit(
                                      fontSize: 13, color: const Color(0xFF64748B), fontWeight: FontWeight.bold)),
                              Expanded(
                                child: Text(
                                  p,
                                  style: GoogleFonts.outfit(
                                    fontSize: 12.5,
                                    color: const Color(0xFF475569),
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _step({
    required int number,
    required String title,
    required String subtitle,
    required bool done,
    required bool active,
  }) {
    final color = done
        ? const Color(0xFF10B981)
        : (active ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Center(
              child: done
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : Text('$number',
                      style: GoogleFonts.outfit(
                          fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: GoogleFonts.outfit(
                        fontSize: 13.5, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF64748B))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendance(WorkerMeeting m) {
    final checkedIn = m.checkedInAt != null || m.isCheckedIn || m.isPresent || m.hasSignature;

    String checkInText;
    if (checkedIn && m.checkedInAt != null) {
      final dist = m.distanceMeters != null ? ' · ${m.distanceMeters!.round()}m from meeting point' : '';
      checkInText = 'Checked in ${WorkerDateFormat.dateTime(m.checkedInAt!)}$dist';
    } else if (checkedIn) {
      checkInText = 'Checked in';
    } else if (m.isToday && !m.isClosed) {
      checkInText = 'Tap "Acknowledge" to confirm you are attending.';
    } else if (m.isUpcoming) {
      checkInText = 'Opens on ${WorkerDateFormat.date(m.meetingDate)}.';
    } else {
      checkInText = 'Not checked in.';
    }

    String signText;
    if (m.hasSignature && m.acknowledgedAt != null) {
      signText = 'Signed ${WorkerDateFormat.dateTime(m.acknowledgedAt!)}';
    } else if (m.hasSignature) {
      signText = 'Signed';
    } else if (m.isAbsent) {
      signText = 'Marked Absent by supervisor. Signature not required.';
    } else if (m.isPresent) {
      signText = 'Marked Present by supervisor. Tap below to review briefing & sign.';
    } else if (checkedIn) {
      signText = 'Waiting for supervisor to conduct briefing & take attendance.';
    } else {
      signText = 'Available after supervisor marks attendance.';
    }

    return _card(
      title: 'My Attendance',
      icon: Icons.fact_check_outlined,
      child: Column(
        children: [
          _step(
            number: 1,
            title: 'Acknowledge meeting attendance',
            subtitle: checkInText,
            done: checkedIn,
            active: !checkedIn && m.isToday && !m.isClosed,
          ),
          _step(
            number: 2,
            title: m.isAbsent ? 'Attendance: Absent' : 'Sign attendance',
            subtitle: signText,
            done: m.hasSignature,
            active: m.isPresent && !m.hasSignature && !m.isClosed,
          ),
          if (!m.isAbsent)
            _step(
              number: 3,
              title: 'End of Day declaration',
              subtitle: _endOfDayText(m),
              done: m.isCheckedOut,
              active: m.canEndDay,
            ),
          if (m.isAbsent)
            _notice('You were marked Absent by the supervisor for this meeting. Signature not required.', const Color(0xFFEF4444))
          else if (m.isMissed)
            _notice('You missed this meeting.', const Color(0xFFEF4444))
          else if (m.isClosed && !m.hasSignature)
            _notice('This meeting has been closed by the supervisor.', const Color(0xFF64748B)),
        ],
      ),
    );
  }

  String _endOfDayText(WorkerMeeting m) {
    if (m.isCheckedOut) {
      final health = m.injuryReported == true
          ? 'Injury / ill-health reported: ${m.injuryDetails}'
          : 'No injury / ill-health';
      return 'Time out ${WorkerDateFormat.dateTime(m.checkedOutAt!)} · $health';
    }
    if (m.canEndDay) {
      return 'When you finish work today, tap "End my day" to record your time out, '
          'any injury / ill-health, and sign.';
    }
    return 'Available after you sign your attendance.';
  }

  Future<void> _endOfDay() async {
    final meeting = _meeting;
    if (meeting == null || _busy) return;

    final result = await showModalBottomSheet<_EndOfDayResult>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EndOfDaySheet(service: _service),
    );
    if (result == null || !mounted) return;

    setState(() {
      _busy = true;
      _busyLabel = 'Saving End of Day...';
    });
    try {
      final updated = await _service.checkOut(
        meeting.id,
        injuryReported: result.injuryReported,
        injuryDetails: result.injuryDetails,
        signaturePng: result.signaturePng,
      );
      if (!mounted) return;
      setState(() => _meeting = updated);
      AppToast.success(
        context,
        result.injuryReported
            ? 'Time out recorded. Your supervisor will see the injury / ill-health report.'
            : 'Time out recorded. Have a safe journey home!',
        title: 'End of Day saved',
      );
    } on WorkerToolboxException catch (e) {
      if (mounted) AppToast.error(context, e.message, title: 'Could not save End of Day');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _notice(String text, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text,
          style: GoogleFonts.outfit(fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget? _buildActionBar(WorkerMeeting m) {
    String label = '';
    VoidCallback? onPressed;
    IconData icon = Icons.check_circle_outline_rounded;

    final checkedIn = m.checkedInAt != null || m.isCheckedIn || m.isPresent || m.hasSignature;

    if (m.canEndDay) {
      // Signed in the morning: End of Day (time out + injury + sign)
      label = 'End my day (Time Out)';
      icon = Icons.logout_rounded;
      onPressed = _endOfDay;
    } else if (m.hasSignature && m.isCheckedOut) {
      // Both Morning & Evening declarations complete: View/Download full signed PDF!
      label = 'View & Download Signed PDF';
      icon = Icons.picture_as_pdf_rounded;
      onPressed = () => WorkerToolboxPdfHelper.openPdf(
        context,
        meetingId: m.id,
        user: widget.user,
        downloadOnly: false,
      );
    } else if (m.hasSignature || m.isClosed || m.isMissed || m.isAbsent) {
      return null;
    } else if (m.isPresent) {
      // Admin marked Present! Signature is enabled
      label = 'Sign attendance';
      icon = Icons.draw_rounded;
      onPressed = _sign;
    } else if (checkedIn) {
      // Acknowledged, waiting for supervisor to mark attendance
      label = 'Waiting for supervisor attendance...';
      icon = Icons.hourglass_top_rounded;
      onPressed = null;
    } else if (m.isToday) {
      label = 'Acknowledge';
      icon = Icons.check_circle_outline_rounded;
      onPressed = _checkIn;
    } else if (m.isUpcoming) {
      label = 'Acknowledgement opens on ${WorkerDateFormat.date(m.meetingDate)}';
      onPressed = null;
    } else {
      return null;
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: _navy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFCBD5E1),
              disabledForegroundColor: const Color(0xFF475569),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                  )
                : Icon(icon, size: 20),
            label: Text(
              _busy ? _busyLabel : label,
              style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet where the worker reviews the briefing and draws their signature.
class _SignatureSheet extends StatefulWidget {
  final WorkerMeeting meeting;

  const _SignatureSheet({required this.meeting});

  @override
  State<_SignatureSheet> createState() => _SignatureSheetState();
}

class _SignatureSheetState extends State<_SignatureSheet> {
  final SignaturePadController _controller = SignaturePadController();
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_controller.isEmpty) {
      AppToast.error(context, 'Please sign inside the box.', title: 'Signature required');
      return;
    }
    setState(() => _exporting = true);
    final data = await _controller.toPngDataUrl();
    if (!mounted) return;
    setState(() => _exporting = false);
    if (data == null) {
      AppToast.error(context, 'Could not read your signature. Please try again.');
      return;
    }
    Navigator.of(context).pop(data);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.meeting;
    final topicLines = m.topics
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.draw_rounded, color: Color(0xFFB45309), size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review Briefing & Sign',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Verified Present by Supervisor',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: const Color(0xFF94A3B8),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Scrollable content area: What was conducted in the meeting
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Meeting Meta Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.title,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.person_pin_rounded, size: 14, color: Color(0xFF64748B)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Conducted by: ${m.chairpersonName.isNotEmpty ? m.chairpersonName : "Site Supervisor"}',
                                    style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B), fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            if (m.locationName.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.place_outlined, size: 14, color: Color(0xFF64748B)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      m.locationName,
                                      style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF94A3B8)),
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
                      const SizedBox(height: 12),

                      // What was conducted in the meeting (Meeting Topics & Briefing)
                      Text(
                        'WHAT WAS COVERED IN THIS BRIEFING',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 8),

                      if (topicLines.isNotEmpty)
                        ...topicLines.map((topic) {
                          final points = _getAiTalkingPointsForTopic(topic);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF10B981)),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        topic,
                                        style: GoogleFonts.outfit(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF1E293B),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ...points.map((p) => Padding(
                                      padding: const EdgeInsets.only(left: 23, bottom: 2),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('• ',
                                              style: GoogleFonts.outfit(
                                                  fontSize: 12,
                                                  color: const Color(0xFF64748B),
                                                  fontWeight: FontWeight.bold)),
                                          Expanded(
                                            child: Text(
                                              p,
                                              style: GoogleFonts.outfit(
                                                fontSize: 12,
                                                color: const Color(0xFF475569),
                                                height: 1.3,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                              ],
                            ),
                          );
                        })
                      else
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Daily Site Safety Rules & Hazard Briefing',
                            style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                          ),
                        ),

                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Text(
                          'By signing below, I confirm that I attended this briefing conducted by ${m.chairpersonName.isNotEmpty ? m.chairpersonName : "the supervisor"}, reviewed all safety topics, and agree to follow all safety measures.',
                          style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF065F46), fontWeight: FontWeight.w500),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Signature Pad Canvas
                      Text('Your Digital Signature', style: GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF475569))),
                      const SizedBox(height: 6),
                      SignaturePad(controller: _controller, height: 160),
                      const SizedBox(height: 4),
                      Text('Sign with your finger inside the box',
                          style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF94A3B8))),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _controller.isEmpty || _exporting ? null : _controller.clear,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text('Clear', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _exporting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(_exporting ? 'Saving...' : 'Confirm & Sign ✓',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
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
}

/// What the worker entered in the End of Day sheet.
class _EndOfDayResult {
  final bool injuryReported;
  final String injuryDetails;
  final String signaturePng;

  const _EndOfDayResult({
    required this.injuryReported,
    required this.injuryDetails,
    required this.signaturePng,
  });
}

/// End of Day Health & Fitness Declaration: injury / ill-health + signature.
/// Time out is recorded by the server when this is submitted.
class _EndOfDaySheet extends StatefulWidget {
  final WorkerToolboxService? service;
  const _EndOfDaySheet({this.service});

  @override
  State<_EndOfDaySheet> createState() => _EndOfDaySheetState();
}

class _EndOfDaySheetState extends State<_EndOfDaySheet> {
  final SignaturePadController _signature = SignaturePadController();
  final TextEditingController _details = TextEditingController();
  bool? _injury; // null = not answered
  bool _saving = false;

  // Voice & AI Translation state
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechInitialized = false;
  bool _isListening = false;
  bool _isTranslating = false;
  String _selectedLangCode = 'ta-IN';
  String _selectedLangName = 'தமிழ் (Tamil)';
  String? _originalSpokenOrTyped;
  String? _detectedLang;
  Timer? _silenceTimer;

  static const List<Map<String, String>> _languages = [
    {'name': 'தமிழ் (Tamil)', 'short': 'தமிழ்', 'code': 'ta-IN'},
    {'name': 'English', 'short': 'English', 'code': 'en-SG'},
    {'name': 'हिंदी (Hindi)', 'short': 'हिंदी', 'code': 'hi-IN'},
    {'name': 'বাংলা (Bengali)', 'short': 'বাংলা', 'code': 'bn-BD'},
    {'name': 'Bahasa Melayu', 'short': 'Melayu', 'code': 'ms-MY'},
    {'name': '中文 (Chinese)', 'short': '中文', 'code': 'zh-CN'},
  ];

  @override
  void initState() {
    super.initState();
    _signature.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _speech.stop();
    _signature.removeListener(_refresh);
    _signature.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      _silenceTimer?.cancel();
      await _speech.stop();
      if (mounted) {
        setState(() => _isListening = false);
      }
      if (_details.text.trim().isNotEmpty) {
        _translateCurrentText();
      }
      return;
    }

    try {
      if (!_speechInitialized) {
        final available = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'listening') {
              setState(() => _isListening = true);
            } else if (status == 'done' || status == 'notListening') {
              setState(() => _isListening = false);
              if (_details.text.trim().isNotEmpty && !_isTranslating) {
                _silenceTimer?.cancel();
                _silenceTimer = Timer(const Duration(milliseconds: 600), () {
                  if (mounted && _details.text.trim().isNotEmpty) {
                    _translateCurrentText();
                  }
                });
              }
            }
          },
          onError: (err) {
            if (!mounted) return;
            setState(() => _isListening = false);
            if (err.errorMsg != 'error_no_match') {
              AppToast.error(context, 'Mic: ${err.errorMsg}');
            }
          },
        );
        _speechInitialized = available;
        if (!available) {
          if (mounted) {
            AppToast.error(context, 'Microphone permission or speech recognition unavailable on device.');
          }
          return;
        }
      }

      setState(() {
        _isListening = true;
      });

      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: _selectedLangCode,
          listenMode: stt.ListenMode.confirmation,
          partialResults: true,
          pauseFor: const Duration(seconds: 3),
          listenFor: const Duration(seconds: 45),
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _details.text = result.recognizedWords;
          });
          _silenceTimer?.cancel();
          _silenceTimer = Timer(const Duration(milliseconds: 1800), () {
            if (mounted && _isListening) {
              _speech.stop();
              setState(() => _isListening = false);
              _translateCurrentText();
            }
          });
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isListening = false);
        AppToast.error(context, 'Failed to start mic: $e');
      }
    }
  }

  Future<void> _translateCurrentText() async {
    final text = _details.text.trim();
    if (text.isEmpty || _isTranslating) return;

    setState(() => _isTranslating = true);
    try {
      final service = widget.service ?? WorkerToolboxService();
      final res = await service.translateInjuryText(text);
      if (res != null && mounted) {
        final translated = res['translated_text']?.toString().trim();
        final detected = res['detected_language']?.toString().trim();
        if (translated != null && translated.isNotEmpty) {
          setState(() {
            _originalSpokenOrTyped = text;
            _detectedLang = (detected != null && detected.isNotEmpty) ? detected : _selectedLangName;
            _details.text = translated;
          });
          AppToast.success(context, 'Translated to English via AI', title: 'Language Refined');
        }
      }
    } catch (e) {
      debugPrint('[EndOfDaySheet] translation error: $e');
    } finally {
      if (mounted) setState(() => _isTranslating = false);
    }
  }

  Future<void> _submit() async {
    if (_injury == null) {
      AppToast.error(context, 'Please answer: any injury or ill-health today?', title: 'Answer required');
      return;
    }
    if (_injury == true && _details.text.trim().isEmpty) {
      AppToast.error(context, 'Please describe the injury or ill-health.', title: 'Details required');
      return;
    }
    if (_signature.isEmpty) {
      AppToast.error(context, 'Please sign inside the box.', title: 'Signature required');
      return;
    }
    setState(() => _saving = true);
    final png = await _signature.toPngDataUrl();
    if (!mounted) return;
    setState(() => _saving = false);
    if (png == null) {
      AppToast.error(context, 'Could not read your signature. Please try again.');
      return;
    }
    Navigator.of(context).pop(
      _EndOfDayResult(
        injuryReported: _injury!,
        injuryDetails: _injury! ? _details.text.trim() : '',
        signaturePng: png,
      ),
    );
  }

  Widget _choice(String label, bool value, Color color) {
    final selected = _injury == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _injury = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? color : const Color(0xFFE2E8F0), width: selected ? 1.6 : 1),
          ),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? color : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = TimeOfDay.now();
    final timeOut = WorkerDateFormat.time(
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
    );
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('End of Day Declaration',
                      style: GoogleFonts.outfit(
                          fontSize: 17, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),

            // Question part scrolls when the keyboard is open; the signature pad stays fixed
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFF64748B)),
                        const SizedBox(width: 6),
                        Text('Time out: $timeOut (recorded when you submit)',
                            style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF334155))),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Any injury or ill-health today?',
                        style: GoogleFonts.outfit(
                            fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _choice('No', false, const Color(0xFF10B981)),
                        const SizedBox(width: 10),
                        _choice('Yes', true, const Color(0xFFEF4444)),
                      ],
                    ),
                    if (_injury == true) ...[
                      const SizedBox(height: 10),
                      // Voice & Language Toolbar
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            // Language Selector
                            Container(
                              height: 30,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedLangCode,
                                  icon: const Icon(Icons.arrow_drop_down_rounded, size: 18, color: Color(0xFF475569)),
                                  isDense: true,
                                  style: GoogleFonts.outfit(
                                      fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
                                  items: _languages.map((l) {
                                    return DropdownMenuItem<String>(
                                      value: l['code'],
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.language_rounded, size: 14, color: Color(0xFF2563EB)),
                                          const SizedBox(width: 5),
                                          Text(l['short']!),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (code) {
                                    if (code == null) return;
                                    final match =
                                        _languages.firstWhere((e) => e['code'] == code, orElse: () => _languages[0]);
                                    setState(() {
                                      _selectedLangCode = code;
                                      _selectedLangName = match['name']!;
                                    });
                                  },
                                ),
                              ),
                            ),
                            const Spacer(),
                            // AI Translate button (for typed text)
                            InkWell(
                              onTap: _isTranslating ? null : _translateCurrentText,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFF818CF8)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_isTranslating)
                                      const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(strokeWidth: 1.8, color: Color(0xFF4F46E5)),
                                      )
                                    else
                                      const Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xFF4F46E5)),
                                    const SizedBox(width: 4),
                                    Text(
                                      _isTranslating ? 'Translating...' : 'Translate',
                                      style: GoogleFonts.outfit(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF4F46E5)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Speak / Mic button
                            InkWell(
                              onTap: _toggleMic,
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: _isListening
                                        ? [const Color(0xFFEF4444), const Color(0xFFDC2626)]
                                        : [const Color(0xFF1E3A8A), const Color(0xFF0F172A)],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    if (_isListening)
                                      BoxShadow(
                                        color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _isListening ? 'Stop' : 'Speak',
                                      style: GoogleFonts.outfit(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Listening Banner
                      if (_isListening)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 10,
                                height: 10,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFEF4444)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Listening in $_selectedLangName... (speak now or tap Stop)',
                                  style: GoogleFonts.outfit(
                                      fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF991B1B)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      // The TextField for direct typing / editing
                      TextField(
                        controller: _details,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 1000,
                        style: GoogleFonts.outfit(fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Speak or type what happened (e.g. கையில் காயம் / finger cut)',
                          hintStyle: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF94A3B8)),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                      ),
                      // Original Text Chip (if translated)
                      if (_originalSpokenOrTyped != null && _originalSpokenOrTyped!.isNotEmpty) ...[
                        Container(
                          margin: const EdgeInsets.only(top: 4, bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF2563EB)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Spoken/Typed (${_detectedLang ?? 'Native'}): "$_originalSpokenOrTyped"',
                                  style: GoogleFonts.outfit(
                                      fontSize: 11.5, color: const Color(0xFF1E40AF), fontStyle: FontStyle.italic),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _details.text = _originalSpokenOrTyped!;
                                    _originalSpokenOrTyped = null;
                                  });
                                },
                                child: Text(
                                  'Revert',
                                  style: GoogleFonts.outfit(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF2563EB),
                                      decoration: TextDecoration.underline),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'I declare that I have completed my work for today and the information above is true.',
                      style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            SignaturePad(controller: _signature, height: 150),
            const SizedBox(height: 4),
            Text('Sign with your finger inside the box',
                style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF94A3B8))),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _signature.isEmpty || _saving ? null : _signature.clear,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('Clear', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _saving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      backgroundColor: const Color(0xFF1E1B4B),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(_saving ? 'Saving...' : 'Submit',
                        style: GoogleFonts.outfit(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

List<String> _getAiTalkingPointsForTopic(String topic) {
  final t = topic.toLowerCase();

  if (t.contains('kpi') || t.contains('safety kpi review') || t.contains('kpi review')) {
    return [
      'No LTI: 43 consecutive days — approaching 50-day milestone. Commend team.',
      'Near-miss count up to 3 this month — concentrated in hot work. Investigate causes.',
      'PPE compliance: supervisors to increase daily spot checks this week.',
    ];
  }
  if (t.contains('pre-task') || t.contains('daily pre-task')) {
    return [
      'Confirm daily work scope, active permit zone boundaries, and individual crew assignments.',
      'Enforce buddy system across all crews and inspect emergency egress paths.',
      'Every worker has absolute authority to invoke Stop Work Order if hazards arise.',
    ];
  }
  if (t.contains('ppe') || t.contains('protective equipment')) {
    return [
      'Mandatory 100% pre-shift inspection of safety helmets, chin straps, and steel-toe boots.',
      'High-vis vests must remain zipped and clean for 360° site machinery visibility.',
      'Task-specific PPE required: cut-resistant gloves for handling, safety goggles for drilling.',
    ];
  }
  if (t.contains('slip') || t.contains('trip') || t.contains('fall hazard')) {
    return [
      'Elevate all extension cables and welding leads minimum 2.1m using non-conductive hooks.',
      'Inspect transitional ramps, wet concrete zones, and scaffold floorboards for slip risks.',
      'Maintain 5S housekeeping: immediately stack offcuts and clear designated walkway routes.',
    ];
  }
  if (t.contains('incident') || t.contains('near-miss')) {
    return [
      'Debrief site near-misses and reinforce safety barriers and protection measures.',
      'Reinforce perimeter toe-board installation and double-check working platforms.',
      'All dropped-object incidents must be reported to safety officer immediately.',
    ];
  }
  if (t.contains('high-risk') || t.contains('upcoming')) {
    return [
      'Lifting & high-risk work scheduled in designated zones; check exclusion perimeters.',
      'Strict exclusion zone: no unauthorized personnel permitted within the swing zone.',
      'Banksman / rigger must wear high-visibility gear and maintain direct radio contact.',
    ];
  }
  if (t.contains('height') || t.contains('working at height') || t.contains('scaffold')) {
    return [
      '100% tie-off mandatory: attach double lanyards to certified anchorage points only.',
      'Verify green scaffold inspection tag before climbing; never alter scaffolding components.',
      'Secure all handheld tools with anti-drop tool lanyards to prevent falling object hazards.',
    ];
  }
  if (t.contains('hot work') || t.contains('welding') || t.contains('fire')) {
    return [
      'Verify active Hot Work Permit and clear all combustibles within a 10m radius.',
      'Dedicated fire watcher must remain stationed with charged 9kg fire extinguisher.',
      'Maintain mandatory 30-minute fire watch after welding or cutting operations conclude.',
    ];
  }
  if (t.contains('manual handling') || t.contains('ergonomics')) {
    return [
      'Adhere to MOM manual lifting limit: maximum 20kg per individual for unassisted lifts.',
      'Lift using legs with straight back and keep loads close to body center of gravity.',
      'Use mechanical aids (trolleys, pallet jacks) or team lifting for awkward or heavy loads.',
    ];
  }
  if (t.contains('tool') || t.contains('equipment') || t.contains('machinery')) {
    return [
      'Inspect electrical inspection tag before plugging into site power.',
      'Safety guards on angle grinders and chop saws must never be removed or bypassed.',
      'Damaged power cords or blunt blades must be immediately tagged out and returned to store.',
    ];
  }
  if (t.contains('heat') || t.contains('hydration') || t.contains('weather')) {
    return [
      'High wet bulb globe temperature (WBGT) expected today: mandatory rest per hour.',
      'Drink clean water at least every 20 minutes; do not wait until feeling thirsty.',
      'Recognize heat stress symptoms in buddies: confusion, dizziness, cessation of sweating.',
    ];
  }
  if (t.contains('evacuation') || t.contains('emergency')) {
    return [
      'Know primary assembly area and secondary assembly points at gate.',
      'Sound site siren signals immediate site evacuation; walk quickly, do not run.',
      'Conduct immediate roll call and report unaccounted personnel to site safety lead.',
    ];
  }

  return [
    'Pre-task check: verify risk assessment (RA) controls and work sequencing for "$topic".',
    'Ensure all required PPE, certifications, and supervisor clearances are active.',
    'Maintain continuous communication and monitor site conditions throughout execution.',
  ];
}
