import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../worker/worker_toolbox_service.dart' show WorkerDateFormat, WorkerToolboxException;
import 'admin_toolbox_service.dart';
import '../toolbox_meeting_record_view.dart';
import '../toolbox_meeting_pdf_service.dart';

/// One saved meeting with its invite list and each worker's live status.
/// Refreshes every 20 seconds while open, so check-ins and signatures appear.
class AdminToolboxMeetingDetailView extends StatefulWidget {
  final String meetingId;
  final AdminMeeting? initial;

  const AdminToolboxMeetingDetailView({super.key, required this.meetingId, this.initial});

  @override
  State<AdminToolboxMeetingDetailView> createState() => _AdminToolboxMeetingDetailViewState();
}

class _AdminToolboxMeetingDetailViewState extends State<AdminToolboxMeetingDetailView> {
  static const _navy = Color(0xFF09112A);
  static const _accent = Color(0xFFE11D48);

  AdminMeeting? _meeting;
  bool _loadedDetail = false;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _meeting = widget.initial;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final meeting = await AdminToolboxService.fetchMeeting(widget.meetingId);
      if (!mounted) return;
      setState(() {
        _meeting = meeting;
        _loadedDetail = true;
        _error = null;
      });
    } on WorkerToolboxException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  void _showSignature(AdminAttendee a) {
    final data = a.signatureData;
    if (data == null) return;
    final comma = data.indexOf(',');
    if (comma < 0) return;
    final bytes = base64Decode(data.substring(comma + 1));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('${a.workerName} – signature',
            style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w800)),
        content: Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Image.memory(bytes, fit: BoxFit.contain),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _openRecordView() {
    final m = _meeting;
    if (m == null) return;

    // Only workers who acknowledged are printed; those who never acknowledged are left out.
    bool acknowledged(AdminAttendee a) =>
        a.isCheckedIn || a.checkedInAt != null || a.acknowledgedAt != null || a.signatureData != null;

    Map<String, dynamic> workerMap(AdminAttendee a) {
      final signTime = a.acknowledgedAt ?? a.checkedInAt;
      return {
        'id': a.id,
        'name': a.workerName,
        'role': a.tradeOrRole.isNotEmpty ? a.tradeOrRole : 'General Worker',
        'company': a.subcontractorName.isNotEmpty ? a.subcontractorName : 'Internal',
        'signature_data': a.signatureData ?? '',
        'signed_time': ToolboxMeetingPdfService.timeOf(signTime),
        'time_in': ToolboxMeetingPdfService.timeOf(a.checkedInAt ?? signTime),
        // End of Day Health & Fitness Declaration
        'time_out': ToolboxMeetingPdfService.timeOf(a.checkedOutAt),
        'injury': ToolboxMeetingPdfService.injuryText(a.injuryReported, a.injuryDetails),
        'checkout_signature': a.checkoutSignature ?? '',
      };
    }

    final ackAttendees = m.attendees.where(acknowledged).toList();
    final presentWorkers = ackAttendees.where((a) => a.status != 'ABSENT').map(workerMap).toList();
    final absentWorkers = ackAttendees.where((a) => a.status == 'ABSENT').map(workerMap).toList();

    // Saved pre-meeting checklist (drawer) values
    final shp = m.safetyHealthProvisions;
    final checks = shp['mandatory_checks'] is Map ? Map<String, dynamic>.from(shp['mandatory_checks']) : const {};
    String text(String key) => (shp[key] ?? '').toString().trim();

    final parts = m.meetingTime.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 7 : 7;
    final min = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ToolboxMeetingRecordView(
          meetingId: m.id,
          meetingCode: m.tbmNo.isNotEmpty
              ? m.tbmNo
              : 'TBM-${m.id.replaceAll(RegExp(r'[^0-9]'), '').padRight(11, '0').substring(0, 11)}',
          meetingType: m.title.isNotEmpty ? m.title : 'General Toolbox Meeting',
          meetingDate: DateTime.tryParse(m.meetingDate) ?? DateTime.now(),
          meetingTime: TimeOfDay(hour: h, minute: min),
          shift: m.shift.isNotEmpty ? m.shift : 'Morning',
          radiusMeters: m.radiusMeters,
          locationName: m.locationName.isNotEmpty ? m.locationName : 'Site Office',
          chairpersonName: m.chairpersonName.isNotEmpty ? m.chairpersonName : 'Safety Supervisor',
          latitude: m.latitude,
          longitude: m.longitude,
          presentWorkers: presentWorkers,
          absentWorkers: absentWorkers,
          topics: m.topics.isNotEmpty
              ? m.topics
              : ['Daily Safety Briefing', 'PPE Compliance', 'Hazard Awareness'],
          tbmNo: m.tbmNo,
          projectName: m.projectName,
          contractorName: m.contractor,
          subContractorName: m.subContractor,
          mandatoryChecks: [
            (checks['medical'] ?? '').toString(),
            (checks['physical'] ?? '').toString(),
          ],
          provisionValues: [
            text('drinking_water_location'),
            text('rest_area_location'),
            text('first_aid_box'),
            text('nearest_aed'),
            text('emergency_assembly_point'),
          ],
          supervisorSignature: text('supervisor_signature'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _meeting;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Meeting & Invite List',
            style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            onPressed: _openRecordView,
            icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFF59E0B)),
            tooltip: 'View Record & PDF',
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: m == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: _accent)
                  : Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(_error!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(fontSize: 14, color: const Color(0xFF334155))),
                    ),
            )
          : RefreshIndicator(
              color: _accent,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  if (_error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(_error!,
                          style: GoogleFonts.outfit(fontSize: 12.5, color: const Color(0xFFB91C1C))),
                    ),
                  _buildInfo(m),
                  const SizedBox(height: 12),
                  _buildCounts(m),
                  const SizedBox(height: 16),
                  Text('Invited workers',
                      style: GoogleFonts.outfit(
                          fontSize: 14, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
                  const SizedBox(height: 8),
                  if (!_loadedDetail)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator(color: _accent)),
                    )
                  else if (m.attendees.isEmpty)
                    Text('No workers were invited to this meeting.',
                        style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF94A3B8)))
                  else
                    ...m.attendees.map((a) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _buildAttendee(a),
                        )),
                ],
              ),
            ),
    );
  }

  Widget _buildInfo(AdminMeeting m) {
    Widget row(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Icon(icon, size: 15, color: const Color(0xFF64748B)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text, style: GoogleFonts.outfit(fontSize: 13, color: const Color(0xFF334155))),
              ),
            ],
          ),
        );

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
          Text(m.title,
              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A))),
          const SizedBox(height: 4),
          if (m.meetingType.isNotEmpty && m.meetingType != m.title)
            row(Icons.campaign_outlined, 'Meeting Type: ${m.meetingType}'),
          row(Icons.calendar_today_rounded,
              '${WorkerDateFormat.date(m.meetingDate)} · ${WorkerDateFormat.time(m.meetingTime)}'
              '${m.shift.isNotEmpty ? ' · ${m.shift}' : ''}'),
          row(Icons.place_outlined, m.locationName.isNotEmpty ? m.locationName : 'Location not set'),
          row(Icons.business_rounded, 'Contractor: ${m.contractor.isNotEmpty ? m.contractor : (m.subContractor.isNotEmpty ? m.subContractor : "Not set")}'),
          if (m.subContractor.isNotEmpty && m.subContractor != m.contractor)
            row(Icons.engineering_outlined, 'Subcontractor: ${m.subContractor}'),
          if (m.chairpersonName.isNotEmpty) row(Icons.person_outline_rounded, 'Conducted by: ${m.chairpersonName}'),
          row(
            Icons.my_location_rounded,
            m.hasMeetingPoint
                ? 'Workers must check in within ${m.radiusMeters}m'
                : 'No meeting point set (check-in records location only)',
          ),
          if (m.isClosed) row(Icons.lock_outline_rounded, 'Meeting closed'),
        ],
      ),
    );
  }

  Widget _buildCounts(AdminMeeting m) {
    Widget stat(String label, int value, Color color) => Expanded(
          child: Column(
            children: [
              Text('$value', style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
              Text(label, style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B))),
            ],
          ),
        );
    final pending = m.totalAttendees - m.checkedInCount;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          stat('Invited', m.totalAttendees, const Color(0xFF2563EB)),
          stat('Not arrived', pending < 0 ? 0 : pending, const Color(0xFF94A3B8)),
          stat('Checked in', m.checkedInCount, const Color(0xFFF59E0B)),
          stat('Signed', m.signedCount, const Color(0xFF10B981)),
        ],
      ),
    );
  }

  Widget _buildAttendee(AdminAttendee a) {
    final String label;
    final Color color;
    if (a.isSigned) {
      label = 'Signed';
      color = const Color(0xFF10B981);
    } else if (a.isCheckedIn) {
      label = 'Checked in';
      color = const Color(0xFFF59E0B);
    } else {
      label = 'Invited';
      color = const Color(0xFF2563EB);
    }

    final details = <String>[
      if (a.tradeOrRole.isNotEmpty) a.tradeOrRole,
      if (a.subcontractorName.isNotEmpty) a.subcontractorName,
    ].join(' · ');

    final timeline = <String>[
      if (a.checkedInAt != null)
        'In ${WorkerDateFormat.dateTime(a.checkedInAt!)}'
            '${a.distanceMeters != null ? ' (${a.distanceMeters!.round()}m)' : ''}',
      if (a.acknowledgedAt != null) 'Signed ${WorkerDateFormat.dateTime(a.acknowledgedAt!)}',
    ].join('  ·  ');

    final initials = a.workerName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(initials.isEmpty ? 'W' : initials,
                style: GoogleFonts.outfit(fontSize: 12.5, fontWeight: FontWeight.w800, color: color)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.workerName,
                    style: GoogleFonts.outfit(
                        fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A))),
                if (details.isNotEmpty)
                  Text(details, style: GoogleFonts.outfit(fontSize: 12, color: const Color(0xFF64748B))),
                if (timeline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(timeline, style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF475569))),
                ],
                if (a.signatureData != null)
                  GestureDetector(
                    onTap: () => _showSignature(a),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('View signature',
                          style: GoogleFonts.outfit(
                              fontSize: 12, fontWeight: FontWeight.w700, color: const Color(0xFF2563EB))),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(label, style: GoogleFonts.outfit(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
          ),
        ],
      ),
    );
  }
}
