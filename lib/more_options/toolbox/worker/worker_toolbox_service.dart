import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../services/api_service.dart';

/// Error shown to the worker. [sessionExpired] means they must sign in again.
class WorkerToolboxException implements Exception {
  final String message;
  final bool sessionExpired;

  const WorkerToolboxException(this.message, {this.sessionExpired = false});

  @override
  String toString() => message;
}

/// Attendance status of the logged-in worker for one meeting.
enum WorkerAttendanceStatus { invited, checkedIn, present, absent, acknowledged }

/// One toolbox meeting as seen by the invited worker.
class WorkerMeeting {
  final String id;
  final String title;
  final String meetingType;
  final String shift;

  /// 'YYYY-MM-DD' (meeting day, as stored by the supervisor).
  final String meetingDate;
  final String meetingTime;
  final String locationName;
  final double? latitude;
  final double? longitude;
  final int radiusMeters;
  final String chairpersonName;
  final String topics;
  final List<String> hazards;
  final List<String> ppeRequired;
  final String meetingStatus;
  final String projectName;
  final String siteName;
  final String contractor;
  final String subContractor;
  final String attendeeId;
  final WorkerAttendanceStatus attendanceStatus;
  final DateTime? checkedInAt;
  final DateTime? acknowledgedAt;
  final double? distanceMeters;
  final DateTime? seenAt;
  final bool hasSignature;

  // End of Day Health & Fitness Declaration
  final DateTime? checkedOutAt;
  /// true = injury / ill-health reported, false = none, null = not declared yet
  final bool? injuryReported;
  final String injuryDetails;
  final bool hasCheckoutSignature;

  const WorkerMeeting({
    required this.id,
    required this.title,
    required this.meetingType,
    required this.shift,
    required this.meetingDate,
    required this.meetingTime,
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.chairpersonName,
    required this.topics,
    required this.hazards,
    required this.ppeRequired,
    required this.meetingStatus,
    required this.projectName,
    required this.siteName,
    this.contractor = '',
    this.subContractor = '',
    required this.attendeeId,
    required this.attendanceStatus,
    required this.checkedInAt,
    required this.acknowledgedAt,
    required this.distanceMeters,
    required this.seenAt,
    required this.hasSignature,
    this.checkedOutAt,
    this.injuryReported,
    this.injuryDetails = '',
    this.hasCheckoutSignature = false,
  });

  static double? _toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  static DateTime? _toDate(dynamic v) {
    if (v == null) return null;
    return DateTime.tryParse(v.toString())?.toLocal();
  }

  static List<String> _toList(dynamic v) {
    if (v is List) {
      return v
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static WorkerAttendanceStatus _toStatus(dynamic v) {
    switch ((v ?? '').toString().toUpperCase()) {
      case 'ACKNOWLEDGED':
      case 'SIGNED':
        return WorkerAttendanceStatus.acknowledged;
      case 'PRESENT':
      case 'P':
        return WorkerAttendanceStatus.present;
      case 'ABSENT':
      case 'A':
        return WorkerAttendanceStatus.absent;
      case 'CHECKED_IN':
        return WorkerAttendanceStatus.checkedIn;
      default:
        return WorkerAttendanceStatus.invited;
    }
  }

  factory WorkerMeeting.fromJson(Map<String, dynamic> json) {
    final title = (json['title'] ?? json['meeting_type'] ?? '').toString().trim();
    return WorkerMeeting(
      id: (json['id'] ?? '').toString(),
      title: title.isNotEmpty ? title : 'Toolbox Meeting',
      meetingType: (json['meeting_type'] ?? '').toString(),
      shift: (json['shift'] ?? '').toString(),
      meetingDate: (json['meeting_date'] ?? '').toString(),
      meetingTime: (json['meeting_time'] ?? '').toString(),
      locationName: (json['location_name'] ?? '').toString(),
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      radiusMeters: _toDouble(json['radius_meters'])?.round() ?? 100,
      chairpersonName: (json['chairperson_name'] ?? '').toString(),
      topics: (json['topics'] ?? '').toString(),
      hazards: _toList(json['hazards']),
      ppeRequired: _toList(json['ppe_required']),
      meetingStatus: (json['meeting_status'] ?? '').toString().toUpperCase(),
      projectName: (json['project_name'] ?? '').toString(),
      siteName: (json['site_name'] ?? '').toString(),
      contractor: (json['contractor'] ?? '').toString(),
      subContractor: (json['sub_contractor'] ?? json['subcontractor'] ?? '').toString(),
      attendeeId: (json['attendee_id'] ?? '').toString(),
      attendanceStatus: _toStatus(json['attendance_status']),
      checkedInAt: _toDate(json['checked_in_at']),
      acknowledgedAt: _toDate(json['acknowledged_at']),
      distanceMeters: _toDouble(json['distance_meters']),
      seenAt: _toDate(json['seen_at']),
      hasSignature: json['has_signature'] == true,
      checkedOutAt: _toDate(json['checked_out_at']),
      injuryReported: json['injury_reported'] is bool ? json['injury_reported'] as bool : null,
      injuryDetails: (json['injury_details'] ?? '').toString(),
      hasCheckoutSignature: json['has_checkout_signature'] == true,
    );
  }

  /// End of Day declaration done (time out recorded).
  bool get isCheckedOut => checkedOutAt != null;

  /// Worker signed the meeting and can now record time out / injury / signature.
  bool get canEndDay =>
      hasSignature && !isAbsent && !isCheckedOut && meetingStatus != 'CANCELLED';

  bool get isClosed => meetingStatus == 'COMPLETED' || meetingStatus == 'CANCELLED';
  bool get isAcknowledged =>
      attendanceStatus == WorkerAttendanceStatus.acknowledged || hasSignature;
  bool get isCheckedIn => attendanceStatus == WorkerAttendanceStatus.checkedIn;
  bool get isPresent => attendanceStatus == WorkerAttendanceStatus.present;
  bool get isAbsent => attendanceStatus == WorkerAttendanceStatus.absent;
  bool get isNew => seenAt == null;

  /// Worker attended this meeting (checked in, present, or signed).
  bool get isAttended => isAcknowledged || hasSignature || isCheckedIn || isPresent;

  /// Today's date on this phone as 'YYYY-MM-DD'.
  static String todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  bool get isToday => meetingDate == todayKey();
  bool get isUpcoming => meetingDate.compareTo(todayKey()) > 0;
  bool get isPast => meetingDate.compareTo(todayKey()) < 0;

  /// Meeting was missed: marked absent, or closed/past without worker attending.
  bool get isMissed => isAbsent || ((isPast || isClosed) && !isAttended);

  /// Sort key: newest first based on meeting id epoch or date/time.
  String get sortKey {
    final match = RegExp(r'tbm_(\d+)').firstMatch(id);
    if (match != null) {
      return match.group(1)!;
    }
    return '$meetingDate $meetingTime';
  }

  DateTime? get date => DateTime.tryParse(meetingDate);
}

/// A new invite the worker has not opened yet (for in-app alerts).
class WorkerInvite {
  final String meetingId;
  final String title;
  final String meetingDate;
  final String meetingTime;
  final String locationName;

  const WorkerInvite({
    required this.meetingId,
    required this.title,
    required this.meetingDate,
    required this.meetingTime,
    required this.locationName,
  });

  factory WorkerInvite.fromJson(Map<String, dynamic> json) {
    final title = (json['title'] ?? '').toString().trim();
    return WorkerInvite(
      meetingId: (json['id'] ?? '').toString(),
      title: title.isNotEmpty ? title : 'Toolbox Meeting',
      meetingDate: (json['meeting_date'] ?? '').toString(),
      meetingTime: (json['meeting_time'] ?? '').toString(),
      locationName: (json['location_name'] ?? '').toString(),
    );
  }
}

/// Talks to the worker endpoints under /toolbox-meetings/my.
///
/// Uses the worker's own login token from the user map (set at login) and
/// refreshes it once when it expires. It never falls back to another account.
class WorkerToolboxService {
  WorkerToolboxService([this.user]);

  final Map<String, dynamic>? user;

  /// Bumped whenever invites are marked as seen, so badges can refresh.
  static final ValueNotifier<int> invitesChanged = ValueNotifier<int>(0);

  static const Duration _timeout = Duration(seconds: 15);

  String? get _accessToken {
    final fromUser = user?['token']?.toString();
    if (fromUser != null && fromUser.isNotEmpty) return fromUser;
    final current = ApiService.currentToken;
    if (current != null && current.isNotEmpty && current != ApiService.defaultToken) {
      return current;
    }
    return null;
  }

  Uri _uri(String path) => Uri.parse('${ApiService.baseUrl}/toolbox-meetings$path');

  Future<bool> _refreshAccessToken() async {
    final refreshToken = user?['refreshToken']?.toString();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final res = await http
          .post(
            Uri.parse('${ApiService.baseUrl}/signin/refresh'),
            headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode({'refreshToken': refreshToken}),
          )
          .timeout(_timeout);
      if (res.statusCode != 200) return false;
      final decoded = jsonDecode(res.body);
      final newToken = decoded is Map ? decoded['accessToken']?.toString() : null;
      if (newToken == null || newToken.isEmpty) return false;
      user?['token'] = newToken;
      ApiService.currentToken = newToken;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<http.Response> _send(String method, String path, {Object? body}) {
    final token = _accessToken;
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = _uri(path);
    final encoded = body == null ? null : jsonEncode(body);
    final Future<http.Response> request = method == 'POST'
        ? http.post(uri, headers: headers, body: encoded)
        : http.get(uri, headers: headers);
    return request.timeout(_timeout);
  }

  /// Sends the request, refreshing the token once on 401, and returns the decoded body.
  Future<Map<String, dynamic>> _request(String method, String path, {Object? body}) async {
    if (_accessToken == null && !await _refreshAccessToken()) {
      throw const WorkerToolboxException(
        'Your session has expired. Please sign in again.',
        sessionExpired: true,
      );
    }

    http.Response res;
    try {
      res = await _send(method, path, body: body);
      if (res.statusCode == 401 && await _refreshAccessToken()) {
        res = await _send(method, path, body: body);
      }
    } on TimeoutException {
      throw const WorkerToolboxException('The server is taking too long. Please try again.');
    } catch (_) {
      throw const WorkerToolboxException('Unable to reach the server. Check your connection and try again.');
    }

    if (res.statusCode == 401) {
      throw const WorkerToolboxException(
        'Your session has expired. Please sign in again.',
        sessionExpired: true,
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(res.body);
      decoded = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
    } catch (_) {
      decoded = <String, dynamic>{};
    }

    if (res.statusCode < 200 || res.statusCode >= 300 || decoded['success'] == false) {
      final msg = decoded['error'] ?? decoded['message'] ?? 'Something went wrong (${res.statusCode}).';
      throw WorkerToolboxException(msg.toString());
    }
    return decoded;
  }

  WorkerMeeting _meetingFrom(Map<String, dynamic> decoded) {
    final data = decoded['data'];
    if (data is! Map) {
      throw const WorkerToolboxException('Unexpected response from the server.');
    }
    return WorkerMeeting.fromJson(Map<String, dynamic>.from(data));
  }

  Future<List<WorkerMeeting>> fetchMyMeetings() async {
    final decoded = await _request('GET', '/my');
    final list = decoded['data'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => WorkerMeeting.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<WorkerMeeting> fetchMeeting(String meetingId) async {
    final decoded = await _request('GET', '/my/${Uri.encodeComponent(meetingId)}');
    return _meetingFrom(decoded);
  }

  /// Acknowledge attendance. Location is optional (not used by the app now).
  Future<WorkerMeeting> checkIn(
    String meetingId, {
    double? latitude,
    double? longitude,
    double? accuracy,
  }) async {
    final decoded = await _request(
      'POST',
      '/my/${Uri.encodeComponent(meetingId)}/check-in',
      body: {
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy,
      },
    );
    return _meetingFrom(decoded);
  }

  /// [signaturePng] must be a 'data:image/png;base64,...' string.
  Future<WorkerMeeting> sign(String meetingId, String signaturePng) async {
    final decoded = await _request(
      'POST',
      '/my/${Uri.encodeComponent(meetingId)}/sign',
      body: {'signature': signaturePng},
    );
    return _meetingFrom(decoded);
  }

  /// End of Day: time out (server time), injury / ill-health, signature.
  Future<WorkerMeeting> checkOut(
    String meetingId, {
    required bool injuryReported,
    String injuryDetails = '',
    required String signaturePng,
  }) async {
    final decoded = await _request(
      'POST',
      '/my/${Uri.encodeComponent(meetingId)}/check-out',
      body: {
        'injury_reported': injuryReported,
        'injury_details': injuryDetails,
        'signature': signaturePng,
      },
    );
    return _meetingFrom(decoded);
  }

  Future<List<WorkerInvite>> fetchUnseenInvites() async {
    final decoded = await _request('GET', '/my/unseen-invites');
    final list = decoded['data'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => WorkerInvite.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> markInvitesSeen() async {
    await _request('POST', '/my/mark-seen');
    invitesChanged.value++;
  }

  /// Voice & Text AI Translation for injury / ill-health description
  Future<Map<String, dynamic>?> translateInjuryText(String text) async {
    try {
      final decoded = await _request(
        'POST',
        '/translate-injury',
        body: {'text': text},
      );
      if (decoded['data'] is Map<String, dynamic>) {
        return decoded['data'] as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[WorkerToolboxService] translateInjuryText error: $e');
    }
    return null;
  }
}

/// Small date/time helpers for the worker screens (no extra packages).
class WorkerDateFormat {
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// '2026-11-18' -> 'Wed, 18 Nov 2026'
  static String date(String ymd) {
    final d = DateTime.tryParse(ymd);
    if (d == null) return ymd.isEmpty ? '-' : ymd;
    return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  /// '07:00' -> '7:00 AM'. Returns the input unchanged if it is not HH:mm.
  static String time(String hhmm) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm.trim());
    if (match == null) return hhmm.isEmpty ? '-' : hhmm;
    final h = int.parse(match.group(1)!);
    final m = match.group(2)!;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$m $suffix';
  }

  /// DateTime -> '18 Nov, 7:05 AM'
  static String dateTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${_months[dt.month - 1]}, ${time('$hh:$mm')}';
  }
}
