import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/app_toast.dart';
import 'signature_pad.dart';
import 'worker_toolbox_meetings_view.dart' show WorkerStatusChip;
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

  Future<Position> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const WorkerToolboxException('Turn on Location (GPS) on your phone and try again.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const WorkerToolboxException('Location permission is needed to check in.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const WorkerToolboxException(
        'Location permission is blocked. Allow location for iSafety in your phone Settings.',
      );
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } on TimeoutException {
      throw const WorkerToolboxException(
        'Could not get your GPS location. Move to an open area and try again.',
      );
    }
  }

  Future<void> _checkIn() async {
    final meeting = _meeting;
    if (meeting == null || _busy) return;

    setState(() {
      _busy = true;
      _busyLabel = 'Getting your location...';
    });
    try {
      final pos = await _currentPosition();
      if (!mounted) return;
      setState(() => _busyLabel = 'Acknowledging...');
      final updated = await _service.checkIn(
        meeting.id,
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracy: pos.accuracy,
      );
      if (!mounted) return;
      setState(() => _meeting = updated);
      final distance = updated.distanceMeters;
      AppToast.success(
        context,
        distance != null
            ? 'You are ${distance.round()}m from the meeting point. Now sign your attendance.'
            : 'Check-in recorded. Now sign your attendance.',
        title: 'Checked in',
      );
    } on WorkerToolboxException catch (e) {
      if (mounted) AppToast.error(context, e.message, title: 'Check-in failed');
    } catch (_) {
      if (mounted) {
        AppToast.error(context, 'Could not get your location. Please try again.', title: 'Check-in failed');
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
    return _card(
      title: 'Meeting Info',
      icon: Icons.info_outline_rounded,
      child: Column(
        children: [
          _detailRow(Icons.calendar_today_rounded, 'Date', WorkerDateFormat.date(m.meetingDate)),
          _detailRow(Icons.schedule_rounded, 'Time', WorkerDateFormat.time(m.meetingTime)),
          if (m.shift.isNotEmpty) _detailRow(Icons.wb_twilight_rounded, 'Shift', m.shift),
          _detailRow(Icons.place_outlined, 'Location',
              m.locationName.isNotEmpty ? m.locationName : 'Not set'),
          if (m.projectName.isNotEmpty) _detailRow(Icons.work_outline_rounded, 'Project', m.projectName),
          if (m.siteName.isNotEmpty) _detailRow(Icons.apartment_rounded, 'Site', m.siteName),
          _detailRow(Icons.person_outline_rounded, 'Chairperson',
              m.chairpersonName.isNotEmpty ? m.chairpersonName : 'Not set'),
        ],
      ),
    );
  }

  Widget _buildTopics(WorkerMeeting m) {
    return _card(
      title: 'Topics',
      icon: Icons.record_voice_over_outlined,
      child: m.topics.trim().isEmpty
          ? _emptyText('No topics added by the supervisor.')
          : Text(m.topics.trim(),
              style: GoogleFonts.outfit(fontSize: 13.5, height: 1.45, color: const Color(0xFF334155))),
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
      checkInText = 'Tap "Acknowledge" when you reach the meeting point.';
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

    if (m.hasSignature || m.isClosed || m.isMissed || m.isAbsent) {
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

                      // What was conducted in the meeting (Meeting Topics)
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
                        ...topicLines.map((topic) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(Icons.check_circle_rounded, size: 15, color: Color(0xFF10B981)),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      topic,
                                      style: GoogleFonts.outfit(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF1E293B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ))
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
                          'By signing below, I confirm that I attended this briefing conducted by ${m.chairpersonName.isNotEmpty ? m.chairpersonName : "the supervisor"} and understood all topics discussed.',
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
