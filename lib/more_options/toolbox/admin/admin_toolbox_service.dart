import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../services/api_service.dart';
import '../worker/worker_toolbox_service.dart' show WorkerToolboxException;

/// One invited worker on a meeting, with live attendance status.
class AdminAttendee {
  final String id;
  final String userId;
  final String workerName;
  final String tradeOrRole;
  final String subcontractorName;

  /// INVITED, CHECKED_IN or ACKNOWLEDGED
  final String status;
  final DateTime? checkedInAt;
  final DateTime? acknowledgedAt;
  final double? distanceMeters;

  /// 'data:image/png;base64,...' when the worker signed.
  final String? signatureData;

  // End of Day Health & Fitness Declaration
  final DateTime? checkedOutAt;
  /// true = injury / ill-health reported, false = none, null = not declared
  final bool? injuryReported;
  final String injuryDetails;
  final String? checkoutSignature;

  const AdminAttendee({
    required this.id,
    required this.userId,
    required this.workerName,
    required this.tradeOrRole,
    required this.subcontractorName,
    required this.status,
    required this.checkedInAt,
    required this.acknowledgedAt,
    required this.distanceMeters,
    required this.signatureData,
    this.checkedOutAt,
    this.injuryReported,
    this.injuryDetails = '',
    this.checkoutSignature,
  });

  factory AdminAttendee.fromJson(Map<String, dynamic> json) {
    DateTime? date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    final dist = json['distance_meters'];
    final sig = json['signature_data']?.toString();
    return AdminAttendee(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      workerName: (json['worker_name'] ?? 'Worker').toString(),
      tradeOrRole: (json['trade_or_role'] ?? '').toString(),
      subcontractorName: (json['subcontractor_name'] ?? '').toString(),
      status: (json['status'] ?? 'INVITED').toString().toUpperCase(),
      checkedInAt: date(json['checked_in_at']),
      acknowledgedAt: date(json['acknowledged_at']),
      distanceMeters: dist == null ? null : double.tryParse(dist.toString()),
      signatureData: (sig != null && sig.startsWith('data:image')) ? sig : null,
      checkedOutAt: date(json['checked_out_at']),
      injuryReported: json['injury_reported'] is bool ? json['injury_reported'] as bool : null,
      injuryDetails: (json['injury_details'] ?? '').toString(),
      checkoutSignature: (json['checkout_signature']?.toString().startsWith('data:image') ?? false)
          ? json['checkout_signature'].toString()
          : null,
    );
  }

  bool get isSigned => status == 'ACKNOWLEDGED';
  bool get isCheckedIn => status == 'CHECKED_IN' || isSigned;
}

/// A toolbox meeting as listed for admins / supervisors.
class AdminMeeting {
  final String id;
  final String title;
  final String meetingType;
  final String shift;

  /// 'YYYY-MM-DD'
  final String meetingDate;
  final String meetingTime;
  final String locationName;
  final String chairpersonName;
  final int radiusMeters;
  final String status;
  /// TBM number given by the server (TBM-1, TBM-2, ...); '' for older meetings
  final String tbmNo;
  final String contractor;
  final String subContractor;
  final bool hasMeetingPoint;
  final int totalAttendees;
  final int checkedInCount;
  final int signedCount;
  final List<AdminAttendee> attendees;
  final double? latitude;
  final double? longitude;
  final List<String> topics;
  final int presentCount;
  final int absentCount;
  final List<String> discussedTopics;
  final String projectName;
  /// Saved pre-meeting checklist: the 5 provisions, 'mandatory_checks'
  /// ({'medical': 'Y', 'physical': 'NA'}) and 'supervisor_signature'.
  final Map<String, dynamic> safetyHealthProvisions;

  const AdminMeeting({
    required this.id,
    required this.title,
    required this.meetingType,
    required this.shift,
    required this.meetingDate,
    required this.meetingTime,
    required this.locationName,
    required this.chairpersonName,
    required this.radiusMeters,
    required this.status,
    required this.hasMeetingPoint,
    required this.totalAttendees,
    required this.checkedInCount,
    required this.signedCount,
    required this.attendees,
    this.latitude,
    this.longitude,
    this.topics = const [],
    this.presentCount = 0,
    this.absentCount = 0,
    this.discussedTopics = const [],
    this.tbmNo = '',
    this.contractor = '',
    this.subContractor = '',
    this.projectName = '',
    this.safetyHealthProvisions = const {},
  });

  static int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

  /// Prefers the server's plain 'YYYY-MM-DD' text so the date never shifts by time zone.
  static String _dateText(Map<String, dynamic> json) {
    final text = json['meeting_date_text']?.toString();
    if (text != null && text.length >= 10) return text.substring(0, 10);
    final parsed = DateTime.tryParse('${json['meeting_date'] ?? ''}')?.toLocal();
    if (parsed == null) return '';
    return '${parsed.year.toString().padLeft(4, '0')}-'
        '${parsed.month.toString().padLeft(2, '0')}-'
        '${parsed.day.toString().padLeft(2, '0')}';
  }

  static Map<String, dynamic> _map(dynamic v) {
    if (v is Map) return Map<String, dynamic>.from(v);
    if (v is String && v.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(v);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return const {};
  }

  factory AdminMeeting.fromJson(Map<String, dynamic> json) {
    final attendees = (json['attendees'] is List)
        ? (json['attendees'] as List)
            .whereType<Map>()
            .map((e) => AdminAttendee.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <AdminAttendee>[];
    final title = (json['title'] ?? json['meeting_type'] ?? '').toString().trim();
    final hasDetail = json['attendees'] is List;

    return AdminMeeting(
      id: (json['id'] ?? '').toString(),
      title: title.isNotEmpty ? title : 'Toolbox Meeting',
      meetingType: (json['meeting_type'] ?? '').toString(),
      shift: (json['shift'] ?? '').toString(),
      meetingDate: _dateText(json),
      meetingTime: (json['meeting_time'] ?? '').toString(),
      locationName: (json['location_name'] ?? '').toString(),
      chairpersonName: (json['chairperson_name'] ?? '').toString(),
      radiusMeters: _int(json['radius_meters']) == 0 ? 100 : _int(json['radius_meters']),
      status: (json['status'] ?? '').toString().toUpperCase(),
      tbmNo: (json['tbm_no'] ?? '').toString().trim(),
      contractor: (json['contractor'] ?? '').toString().trim(),
      subContractor: (json['sub_contractor'] ?? json['subcontractor'] ?? '').toString().trim(),
      projectName: (json['project_name'] ?? '').toString().trim(),
      safetyHealthProvisions: _map(json['safety_health_provisions']),
      hasMeetingPoint: json['latitude'] != null && json['longitude'] != null,
      totalAttendees: hasDetail ? attendees.length : _int(json['total_attendees']),
      checkedInCount: hasDetail
          ? attendees.where((a) => a.isCheckedIn).length
          : _int(json['checked_in_count']),
      signedCount: hasDetail
          ? attendees.where((a) => a.isSigned).length
          : _int(json['acknowledged_count']),
      presentCount: hasDetail
          ? attendees
              .where((a) => a.status == 'PRESENT' || a.status == 'CHECKED_IN' || a.status == 'ACKNOWLEDGED')
              .length
          : _int(json['present_count']),
      absentCount: hasDetail
          ? attendees.where((a) => a.status == 'ABSENT').length
          : _int(json['absent_count']),
      discussedTopics: (json['discussed_topics'] is List)
          ? (json['discussed_topics'] as List)
              .map((t) => t?.toString().trim() ?? '')
              .where((t) => t.isNotEmpty)
              .toList()
          : const <String>[],
      attendees: attendees,
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      topics: (json['topics'] != null
          ? json['topics'].toString().split(RegExp(r'\r?\n')).map((t) => t.trim()).where((t) => t.isNotEmpty).toList()
          : <String>[]),
    );
  }

  bool get isClosed => status == 'COMPLETED' || status == 'CANCELLED';
  String get sortKey {
    final match = RegExp(r'tbm_(\d+)').firstMatch(id);
    if (match != null) {
      return match.group(1)!;
    }
    return '$meetingDate $meetingTime';
  }
}

/// Loads meetings saved on the server, so admins see them after signing in again.
class AdminToolboxService {
  static const Duration _timeout = Duration(seconds: 15);

  static Future<Map<String, dynamic>> _get(Uri uri) async {
    http.Response res;
    try {
      res = await http
          .get(uri, headers: ApiService.getHeaders(ApiService.currentToken))
          .timeout(_timeout);
    } on TimeoutException {
      throw const WorkerToolboxException('The server is taking too long. Please try again.');
    } catch (_) {
      throw const WorkerToolboxException('Unable to reach the server. Check your connection and try again.');
    }

    Map<String, dynamic> decoded = const {};
    try {
      final raw = jsonDecode(res.body);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {}

    if (res.statusCode != 200 || decoded['success'] == false) {
      final msg = decoded['error'] ?? decoded['message'] ??
          'Server ${ApiService.baseUrl} answered ${res.statusCode}. Restart the backend and try again.';
      throw WorkerToolboxException(msg.toString());
    }
    return decoded;
  }

  /// Most recent meetings first.
  /// [status] e.g. 'COMPLETED' to list only conducted meetings.
  static Future<List<AdminMeeting>> fetchMeetings({int limit = 100, String? status}) async {
    final uri = Uri.parse('${ApiService.baseUrl}/toolbox-meetings').replace(queryParameters: {
      'limit': '$limit',
      if (status != null && status.isNotEmpty) 'status': status,
    });
    final decoded = await _get(uri);
    final list = decoded['data'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => AdminMeeting.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Permanently deletes a meeting and its invite list. Returns true on success.
  /// The TBM number the next new meeting will get, e.g. "TBM-4" (null if unavailable).
  /// The final number is given by the server when the meeting is saved.
  static Future<String?> fetchNextTbmNo() async {
    try {
      final decoded = await _get(Uri.parse('${ApiService.baseUrl}/toolbox-meetings/next-tbm-no'));
      final data = decoded['data'];
      final value = data is Map ? data['tbm_no']?.toString().trim() : null;
      return (value != null && value.isNotEmpty) ? value : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteMeeting(String id) async {
    try {
      final res = await http
          .delete(
            Uri.parse('${ApiService.baseUrl}/toolbox-meetings/${Uri.encodeComponent(id)}'),
            headers: ApiService.getHeaders(ApiService.currentToken),
          )
          .timeout(_timeout);
      return res.statusCode == 200 || res.statusCode == 204;
    } catch (_) {
      return false;
    }
  }

  /// Meeting with its full invite list and each worker's status.
  static Future<AdminMeeting> fetchMeeting(String id) async {
    final decoded = await _get(
      Uri.parse('${ApiService.baseUrl}/toolbox-meetings/${Uri.encodeComponent(id)}'),
    );
    final data = decoded['data'];
    if (data is! Map) {
      throw const WorkerToolboxException('Unexpected response from the server.');
    }
    return AdminMeeting.fromJson(Map<String, dynamic>.from(data));
  }
}
