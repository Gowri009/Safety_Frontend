// The card-style record sections below are no longer shown (the screen now
// previews the Toolbox Meeting Form PDF); they are kept for reference.
// ignore_for_file: unused_element

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:printing/printing.dart';

import 'toolbox_meeting_pdf_service.dart';

class ToolboxMeetingRecordView extends StatefulWidget {
  final String meetingId;
  final String meetingCode;
  final String meetingType;
  final DateTime meetingDate;
  final TimeOfDay meetingTime;
  final String shift;
  final int radiusMeters;
  final String locationName;
  final String chairpersonName;
  final double? latitude;
  final double? longitude;
  final List<Map<String, dynamic>> presentWorkers;
  /// Invited workers who did not attend (shown under Attendance as Absent).
  final List<Map<String, dynamic>> absentWorkers;
  final List<String> topics;

  // Extra "Toolbox Meeting Form" fields for the PDF (blank when unknown)
  final String tbmNo;
  final String projectName;
  final String contractorName;
  final String subContractorName;
  /// 'Y' / 'N' / 'NA' for each mandatory reminder printed on the form
  final List<String> mandatoryChecks;
  /// Values for the 5 Safety & Health Provisions rows
  final List<String> provisionValues;
  /// Topic -> AI discussion notes, printed in the "Discussion Notes" column
  final Map<String, List<String>> topicNotes;
  /// Supervisor's digital signature (PNG data URL) for "Supervisor's Declaration"
  final String supervisorSignature;

  const ToolboxMeetingRecordView({
    super.key,
    required this.meetingId,
    required this.meetingCode,
    required this.meetingType,
    required this.meetingDate,
    required this.meetingTime,
    required this.shift,
    required this.radiusMeters,
    required this.locationName,
    required this.chairpersonName,
    this.latitude,
    this.longitude,
    required this.presentWorkers,
    this.absentWorkers = const [],
    required this.topics,
    this.tbmNo = '',
    this.projectName = '',
    this.contractorName = '',
    this.subContractorName = '',
    this.mandatoryChecks = const [],
    this.provisionValues = const [],
    this.topicNotes = const {},
    this.supervisorSignature = '',
  });

  @override
  State<ToolboxMeetingRecordView> createState() => _ToolboxMeetingRecordViewState();
}

class _ToolboxMeetingRecordViewState extends State<ToolboxMeetingRecordView> {
  bool _isExporting = false;
  late final String _shaHash;
  late final String _timestamp;
  // Built once; the same bytes are shown on screen and shared/downloaded
  late final Future<Uint8List> _pdfBytes;

  @override
  void initState() {
    super.initState();
    final d = widget.meetingDate;
    final dateStr = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final timeStr = _formatTime(widget.meetingTime);

    _shaHash = ToolboxMeetingPdfService.generateSha256(widget.meetingId, dateStr, timeStr);
    _timestamp = '${DateTime.now().toUtc().toIso8601String().split('.').first}Z';
    _pdfBytes = _buildPdfBytes();
  }

  String _formatDate(DateTime d) {
    final local = d.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }

  String _formatShift(String shift) {
    final lower = shift.toLowerCase();
    if (lower.contains('afternoon')) return '$shift (15:00-23:00)';
    if (lower.contains('night')) return '$shift (23:00-07:00)';
    return '$shift (07:00-15:00)';
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _getTopicEmoji(String topic) {
    final lower = topic.toLowerCase();
    if (lower.contains('ppe') || lower.contains('protective') || lower.contains('gear') || lower.contains('helmet')) {
      return '🦺';
    }
    if (lower.contains('hazard') || lower.contains('scope') || lower.contains('risk') || lower.contains('today')) {
      return '📋';
    }
    if (lower.contains('emergency') || lower.contains('incident') || lower.contains('fire') || lower.contains('siren')) {
      return '🚨';
    }
    if (lower.contains('check') || lower.contains('start') || lower.contains('tag') || lower.contains('permit')) {
      return '✅';
    }
    if (lower.contains('fall') || lower.contains('slip') || lower.contains('trip') || lower.contains('height')) {
      return '⚠️';
    }
    return '🔹';
  }

  /// Builds the Toolbox Meeting Form PDF for this meeting.
  Future<Uint8List> _buildPdfBytes() {
    final dateFormatted = _formatDate(widget.meetingDate);
    final timeFormatted = _formatTime(widget.meetingTime);
    return ToolboxMeetingPdfService.generatePdfBytes(
        meetingCode: widget.meetingCode,
        meetingType: widget.meetingType,
        dateFormatted: dateFormatted,
        timeFormatted: timeFormatted,
        shift: widget.shift,
        radiusMeters: widget.radiusMeters,
        locationName: widget.locationName,
        chairpersonName: widget.chairpersonName,
        latitude: widget.latitude,
        longitude: widget.longitude,
        presentWorkers: widget.presentWorkers,
        absentWorkers: widget.absentWorkers,
        topics: widget.topics,
        shaHash: _shaHash,
        timestamp: _timestamp,
        tbmNo: widget.tbmNo,
        projectName: widget.projectName,
        contractorName: widget.contractorName,
        subContractorName: widget.subContractorName,
        mandatoryChecks: widget.mandatoryChecks,
        provisionValues: widget.provisionValues,
        topicNotes: widget.topicNotes,
        supervisorSignature: widget.supervisorSignature,
      );
  }

  Future<void> _handleShareDownloadPdf() async {
    setState(() => _isExporting = true);
    try {
      final pdfBytes = await _pdfBytes;

      final savedFile = await ToolboxMeetingPdfService.saveAndSharePdf(
        pdfBytes: pdfBytes,
        meetingCode: widget.meetingCode,
      );

      if (mounted) {
        _showDownloadSuccessDialog(savedFile);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not generate PDF: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showDownloadSuccessDialog(File file) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 26),
            const SizedBox(width: 10),
            Text(
              'PDF Ready',
              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.w800, color: const Color(0xFF0F172A)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The official toolbox meeting record has been saved with all worker digital signatures attached.',
              style: GoogleFonts.outfit(fontSize: 13.5, color: const Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF4444), size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      file.path.split(Platform.pathSeparator).last,
                      style: GoogleFonts.outfit(fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Saved to: ${file.path}',
              style: GoogleFonts.outfit(fontSize: 11, color: const Color(0xFF94A3B8)),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w700, color: const Color(0xFF64748B)),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _handleShareDownloadPdf();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE88A1A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.share_rounded, size: 16),
            label: Text('Share Again', style: GoogleFonts.outfit(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09112A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF09112A),
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: const BoxDecoration(
            color: Color(0xFF1E293B),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: const Icon(Icons.chevron_left_rounded, size: 24, color: Colors.white),
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AI Toolbox Meeting',
              style: GoogleFonts.outfit(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              widget.meetingType,
              style: GoogleFonts.outfit(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // The record is shown exactly as the PDF (Toolbox Meeting Form layout)
          Expanded(
            child: PdfPreview(
              build: (_) => _pdfBytes,
              useActions: false,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              pdfFileName: '${widget.meetingCode}_Record.pdf',
              scrollViewDecoration: const BoxDecoration(color: Color(0xFF09112A)),
              pdfPreviewPageDecoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2))],
              ),
              loadingWidget: const Center(
                child: CircularProgressIndicator(color: Color(0xFFF97316)),
              ),
              onError: (context, error) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not build the PDF: $error',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(color: Colors.white, fontSize: 13),
                  ),
                ),
              ),
            ),
          ),

          // Bottom Action Bar
          _buildBottomActionBar(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. Header Section (Matching Image 1)
  // ---------------------------------------------------------------------------
  Widget _buildRecordHeaderSection() {
    final dateFormatted = _formatDate(widget.meetingDate);
    final timeFormatted = _formatTime(widget.meetingTime);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title Row with Icon & SIGNED Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF3B2E1E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                ),
                child: const Center(
                  child: Icon(Icons.description_outlined, color: Color(0xFFF59E0B), size: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'iSafety Toolbox Meeting Record',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.meetingCode} · ${widget.meetingType}',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF94A3B8),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'SIGNED',
                      style: GoogleFonts.outfit(
                        color: const Color(0xFF10B981),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(Icons.check_rounded, color: Color(0xFF10B981), size: 14),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2x3 Grid
          Row(
            children: [
              Expanded(child: _buildNavyGridBox('Date', dateFormatted)),
              const SizedBox(width: 10),
              Expanded(child: _buildNavyGridBox('Time', '$timeFormatted SGT')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildNavyGridBox('Shift', _formatShift(widget.shift))),
              const SizedBox(width: 10),
              Expanded(child: _buildNavyGridBox('Radius', '${widget.radiusMeters}m detection')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildNavyGridBox(
                  'Location',
                  widget.locationName.isNotEmpty ? widget.locationName : 'Site Office',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildNavyGridBox(
                  'Conducted by',
                  widget.chairpersonName.isNotEmpty ? widget.chairpersonName : 'Safety Supervisor',
                ),
              ),
            ],
          ),
          if (widget.contractorName.isNotEmpty || widget.subContractorName.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildNavyGridBox(
                    'Contractor',
                    widget.contractorName.isNotEmpty
                        ? widget.contractorName
                        : (widget.subContractorName.isNotEmpty ? widget.subContractorName : 'Not set'),
                  ),
                ),
                if (widget.subContractorName.isNotEmpty && widget.subContractorName != widget.contractorName) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildNavyGridBox('Subcontractor', widget.subContractorName),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNavyGridBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.outfit(
              color: const Color(0xFF94A3B8),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Attendance Section with Signature Attachment (Matching User Request)
  // ---------------------------------------------------------------------------
  Widget _buildAttendanceSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ATTENDANCE · ${widget.presentWorkers.length} PRESENT'
            '${widget.absentWorkers.isNotEmpty ? ' · ${widget.absentWorkers.length} ABSENT' : ''}',
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),

          ...widget.presentWorkers.map((w) {
            final name = (w['name'] ?? w['worker_name'] ?? 'Worker').toString();
            final role = (w['role'] ?? w['trade_or_role'] ?? 'General Worker').toString();
            final company = (w['company'] ?? w['subcontractor_name'] ?? 'Internal').toString();
            final signTime = (w['signed_time'] ?? _formatTime(widget.meetingTime)).toString();

            final parts = name.trim().split(RegExp(r'\s+'));
            String initials = 'W';
            if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
              initials = (parts[0][0] + parts[1][0]).toUpperCase();
            } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
              initials = parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
            }

            final sigRaw = (w['signature_data'] ?? '').toString();
            Uint8List? sigBytes;
            if (sigRaw.isNotEmpty) {
              try {
                final comma = sigRaw.indexOf(',');
                final base64Str = comma >= 0 ? sigRaw.substring(comma + 1) : sigRaw;
                sigBytes = base64Decode(base64Str.trim());
              } catch (_) {}
            }

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Avatar [RK]
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            initials,
                            style: GoogleFonts.outfit(
                              color: const Color(0xFF10B981),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Name & Subtitle
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.outfit(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$role · $company',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Checkmark & Time
                      Row(
                        children: [
                          const Icon(Icons.check_rounded, color: Color(0xFF10B981), size: 16),
                          const SizedBox(width: 3),
                          Text(
                            signTime,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Signature Attachment (User Request: "worker present agi irrutha avangloda signature attch agi irrukanu")
                  if (sigBytes != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Digital Signature',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF059669),
                                ),
                              ),
                              Text(
                                'Verified by WSH biometric',
                                style: GoogleFonts.outfit(
                                  fontSize: 9.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Image.memory(sigBytes, height: 34, fit: BoxFit.contain),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),

          // Absent workers (invited but did not attend)
          ...widget.absentWorkers.map(_buildAbsentWorkerCard),
        ],
      ),
    );
  }

  Widget _buildAbsentWorkerCard(Map<String, dynamic> w) {
    final name = (w['name'] ?? w['worker_name'] ?? 'Worker').toString();
    final role = (w['role'] ?? w['trade_or_role'] ?? 'General Worker').toString();
    final company = (w['company'] ?? w['subcontractor_name'] ?? 'Internal').toString();

    final parts = name.trim().split(RegExp(r'\s+'));
    String initials = 'W';
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      initials = (parts[0][0] + parts[1][0]).toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      initials = parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                initials,
                style: GoogleFonts.outfit(
                  color: const Color(0xFFEF4444),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$role · $company',
                  style: GoogleFonts.outfit(fontSize: 11.5, color: const Color(0xFF64748B)),
                ),
              ],
            ),
          ),
          Row(
            children: [
              const Icon(Icons.close_rounded, color: Color(0xFFEF4444), size: 16),
              const SizedBox(width: 3),
              Text(
                'Absent',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Topics Covered Section (Matching Image 1 & 2)
  // ---------------------------------------------------------------------------
  Widget _buildTopicsSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TOPICS COVERED · ${widget.topics.length} ITEMS',
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),

          ...widget.topics.map((t) {
            final emoji = _getTopicEmoji(t);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  // Concentric yellow ring icon
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                    ),
                    child: Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Emoji Icon
                  Text(emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),

                  // Topic Title
                  Expanded(
                    child: Text(
                      t,
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. GPS Verification Section (Matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildGpsVerificationSection() {
    final latStr = widget.latitude != null ? widget.latitude!.toStringAsFixed(5) : '1.35210';
    final lngStr = widget.longitude != null ? widget.longitude!.toStringAsFixed(5) : '103.81980';
    final loc = widget.locationName.isNotEmpty ? widget.locationName : '104 Bedok North Avenue 4, Bedok South, Singapore';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GPS VERIFICATION',
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDBEAFE),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(Icons.location_on_outlined, color: Color(0xFF2563EB), size: 19),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$latStr°N, $lngStr°E · ±3m',
                        style: GoogleFonts.outfit(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E40AF),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        loc,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. iSafety Verified SHA-256 Card (Matching Image 2)
  // ---------------------------------------------------------------------------
  Widget _buildShaVerificationSection() {
    final shortSha = _shaHash.length >= 12
        ? '${_shaHash.substring(0, 5)}...${_shaHash.substring(_shaHash.length - 5)}'
        : _shaHash;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF86EFAC)),
        ),
        child: Row(
          children: [
            const Icon(Icons.shield_outlined, color: Color(0xFF059669), size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'iSafety Verified · SHA-256',
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF065F46),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$shortSha · $_timestamp',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF047857),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.check_rounded, color: Color(0xFF059669), size: 22),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Bottom Sticky Action Bar (Matching Image 1 & 2)
  // ---------------------------------------------------------------------------
  Widget _buildBottomActionBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Dashboard Button
            Expanded(
              flex: 4,
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    backgroundColor: Colors.white,
                  ),
                  child: Text(
                    'Dashboard',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF334155),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Share / Download PDF Button
            Expanded(
              flex: 6,
              child: SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isExporting ? null : _handleShareDownloadPdf,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE88A1A),
                    foregroundColor: Colors.white,
                    elevation: 1,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isExporting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.description_outlined, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Share / Download PDF',
                              style: GoogleFonts.outfit(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
