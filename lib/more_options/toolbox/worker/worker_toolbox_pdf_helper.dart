import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../services/api_service.dart';
import '../../../services/app_toast.dart';
import '../toolbox_meeting_pdf_service.dart';
import '../toolbox_meeting_record_view.dart';

/// Helper to generate, preview, or download the dynamic Toolbox Meeting PDF
/// directly from the worker dashboard or meeting detail screen.
class WorkerToolboxPdfHelper {
  static Future<void> openPdf(
    BuildContext context, {
    required String meetingId,
    Map<String, dynamic>? user,
    bool downloadOnly = false,
  }) async {
    // 1. Show quick modal spinner
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 14),
              Text(
                downloadOnly ? 'Generating PDF...' : 'Loading PDF Record...',
                style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF1E293B)),
              ),
            ],
          ),
        ),
      ),
    );

    try {
      final token = user != null ? (user['token'] ?? user['access_token'])?.toString() : null;
      final fullMeeting = await ApiService.getToolboxMeetingById(meetingId, token: token);
      if (context.mounted) Navigator.of(context, rootNavigator: true).pop(); // dismiss loading

      if (fullMeeting == null) {
        if (context.mounted) AppToast.error(context, 'Could not load meeting details for PDF');
        return;
      }

      final rawAttendees = fullMeeting['attendees'];
      final List<Map<String, dynamic>> attendees = rawAttendees is List
          ? rawAttendees.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];

      bool acknowledged(Map<String, dynamic> a) =>
          a['status'] == 'ACKNOWLEDGED' ||
          a['status'] == 'SIGNED' ||
          a['checked_in_at'] != null ||
          a['acknowledged_at'] != null ||
          a['signature_data'] != null;

      Map<String, dynamic> workerMap(Map<String, dynamic> a) {
        final signTime = a['acknowledged_at'] ?? a['checked_in_at'];
        return {
          'id': a['id'],
          'name': a['worker_name'] ?? a['name'] ?? '',
          'role': (a['trade_or_role'] ?? '').toString().isNotEmpty ? a['trade_or_role'] : 'General Worker',
          'company': (a['subcontractor_name'] ?? '').toString().isNotEmpty ? a['subcontractor_name'] : 'Internal',
          'signature_data': a['signature_data'] ?? '',
          'signed_time': ToolboxMeetingPdfService.timeOf(signTime),
          'time_in': ToolboxMeetingPdfService.timeOf(a['checked_in_at'] ?? signTime),
          // End of Day Health & Fitness Declaration
          'time_out': ToolboxMeetingPdfService.timeOf(a['checked_out_at']),
          'injury': ToolboxMeetingPdfService.injuryText(a['injury_reported'], a['injury_details']),
          'checkout_signature': a['checkout_signature'] ?? '',
        };
      }

      final ackAttendees = attendees.where(acknowledged).toList();
      final presentWorkers = ackAttendees.where((a) => a['status'] != 'ABSENT').map(workerMap).toList();
      final absentWorkers = ackAttendees.where((a) => a['status'] == 'ABSENT').map(workerMap).toList();

      final mDateStr = (fullMeeting['meeting_date'] ?? fullMeeting['meeting_date_text'] ?? '').toString();
      final mDate = DateTime.tryParse(mDateStr) ?? DateTime.now();
      final mTimeStr = (fullMeeting['meeting_time'] ?? '08:00').toString();
      final parts = mTimeStr.split(':');
      final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 8 : 8;
      final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      final tbmNo = (fullMeeting['tbm_no'] ?? '').toString();

      final shp = fullMeeting['safety_health_provisions'] is Map
          ? Map<String, dynamic>.from(fullMeeting['safety_health_provisions'])
          : const <String, dynamic>{};
      final checks = shp['mandatory_checks'] is Map
          ? Map<String, dynamic>.from(shp['mandatory_checks'])
          : const <String, dynamic>{};

      final List<String> topicsList = fullMeeting['topics'] is List
          ? (fullMeeting['topics'] as List).map((e) => e.toString()).toList()
          : ['Daily Safety Briefing', 'PPE Compliance', 'Hazard Awareness'];

      final dateFmt =
          '${mDate.year}-${mDate.month.toString().padLeft(2, '0')}-${mDate.day.toString().padLeft(2, '0')}';
      final timeFmt = '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
      final meetingCode = tbmNo.isNotEmpty ? tbmNo : 'TBM-${meetingId.replaceAll(RegExp(r'[^0-9]'), '').padRight(8, '0').substring(0, 8)}';

      if (downloadOnly) {
        final sha = ToolboxMeetingPdfService.generateSha256(meetingId, dateFmt, timeFmt);
        final bytes = await ToolboxMeetingPdfService.generatePdfBytes(
          meetingCode: meetingCode,
          meetingType: (fullMeeting['title'] ?? fullMeeting['meeting_type'] ?? 'General Toolbox Meeting').toString(),
          dateFormatted: dateFmt,
          timeFormatted: timeFmt,
          shift: (fullMeeting['shift'] ?? 'Morning').toString(),
          radiusMeters: int.tryParse(fullMeeting['radius_meters']?.toString() ?? '50') ?? 50,
          locationName: (fullMeeting['location_name'] ?? 'Site Office').toString(),
          chairpersonName: (fullMeeting['chairperson_name'] ?? 'Safety Supervisor').toString(),
          latitude: double.tryParse(fullMeeting['latitude']?.toString() ?? ''),
          longitude: double.tryParse(fullMeeting['longitude']?.toString() ?? ''),
          presentWorkers: presentWorkers,
          absentWorkers: absentWorkers,
          topics: topicsList,
          shaHash: sha,
          timestamp: '${dateFmt}T$timeFmt:00',
          tbmNo: tbmNo,
          projectName: (fullMeeting['project_name'] ?? '').toString(),
          contractorName: (fullMeeting['contractor'] ?? '').toString(),
          subContractorName: (fullMeeting['sub_contractor'] ?? '').toString(),
          mandatoryChecks: [
            (checks['medical'] ?? '').toString(),
            (checks['physical'] ?? '').toString(),
            (checks['ppe'] ?? '').toString(),
            (checks['mental'] ?? '').toString(),
          ],
          provisionValues: [
            (shp['first_aid'] ?? '').toString(),
            (shp['drinking_water'] ?? '').toString(),
            (shp['toilet'] ?? '').toString(),
            (shp['shelter'] ?? '').toString(),
            (shp['washing'] ?? '').toString(),
          ],
          supervisorSignature: (fullMeeting['supervisor_signature'] ?? '').toString(),
        );

        await ToolboxMeetingPdfService.saveAndSharePdf(
          pdfBytes: bytes,
          meetingCode: meetingCode,
        );
        if (context.mounted) {
          AppToast.success(context, 'PDF saved successfully!', title: 'Download Complete');
        }
        return;
      }

      // Preview / View Mode
      if (context.mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ToolboxMeetingRecordView(
              meetingId: meetingId,
              meetingCode: meetingCode,
              meetingType: (fullMeeting['title'] ?? fullMeeting['meeting_type'] ?? 'General Toolbox Meeting').toString(),
              meetingDate: mDate,
              meetingTime: TimeOfDay(hour: h, minute: m),
              shift: (fullMeeting['shift'] ?? 'Morning').toString(),
              radiusMeters: int.tryParse(fullMeeting['radius_meters']?.toString() ?? '50') ?? 50,
              locationName: (fullMeeting['location_name'] ?? 'Site Office').toString(),
              chairpersonName: (fullMeeting['chairperson_name'] ?? 'Safety Supervisor').toString(),
              latitude: double.tryParse(fullMeeting['latitude']?.toString() ?? ''),
              longitude: double.tryParse(fullMeeting['longitude']?.toString() ?? ''),
              presentWorkers: presentWorkers,
              absentWorkers: absentWorkers,
              topics: topicsList,
              tbmNo: tbmNo,
              projectName: (fullMeeting['project_name'] ?? '').toString(),
              contractorName: (fullMeeting['contractor'] ?? '').toString(),
              subContractorName: (fullMeeting['sub_contractor'] ?? '').toString(),
              mandatoryChecks: [
                (checks['medical'] ?? '').toString(),
                (checks['physical'] ?? '').toString(),
                (checks['ppe'] ?? '').toString(),
                (checks['mental'] ?? '').toString(),
              ],
              provisionValues: [
                (shp['first_aid'] ?? '').toString(),
                (shp['drinking_water'] ?? '').toString(),
                (shp['toilet'] ?? '').toString(),
                (shp['shelter'] ?? '').toString(),
                (shp['washing'] ?? '').toString(),
              ],
              supervisorSignature: (fullMeeting['supervisor_signature'] ?? '').toString(),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppToast.error(context, 'Error opening PDF: $e');
      }
    }
  }
}
