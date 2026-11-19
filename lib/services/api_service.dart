import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../dashboards/models/dashboard_stats_model.dart';
import '../projects/models/project_model.dart';
import '../sites/models/site_model.dart';
import '../users/models/user_model.dart';
import '../users/models/role_model.dart';
import '../subcons/models/subcontractor_model.dart';
import '../shifts/models/work_shift_model.dart';
import '../permits/models/permit_type_model.dart';

class ApiService {
  /// Servers tried when the current one fails. When API_BASE_URL is set in
  /// .env this becomes just that one server (see initFromEnv), so the app never
  /// silently switches to another backend running different code.
  static List<String> candidateBaseUrls = [
    'http://192.168.4.53:5000/api/v1',
    'https://isafety-backend.onrender.com/api/v1',
    'http://10.28.107.88:5000/api/v1',
    'http://10.28.107.38:5000/api/v1',
    'http://10.28.107.189:5000/api/v1',
    'http://192.168.4.45:5000/api/v1',
    'http://192.168.4.37:5000/api/v1',
    'http://127.0.0.1:5000/api/v1',
<<<<<<< HEAD
    'http://10.0.2.2:5000/api/v1',
=======
    'http://192.168.24.151:5000/api/v1',
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
    'http://localhost:5000/api/v1',
    'http://10.0.2.2:5000/api/v1',
    'https://backend-rk17.onrender.com/api/v1',
  ];

  static String baseUrl = 'http://192.168.4.53:5000/api/v1';

  static void initFromEnv() {
    try {
      final envUrl = dotenv.env['API_BASE_URL'];
      if (envUrl != null && envUrl.trim().isNotEmpty) {
        baseUrl = envUrl.trim();
        candidateBaseUrls = [baseUrl];
        debugPrint('[ApiService] Using only the .env server: $baseUrl');
      }
    } catch (e) {
      debugPrint('[ApiService] Failed to read .env: $e');
    }
  }

  // Global reactive notifiers to instantly broadcast changes across the app with 0 manual refresh
  static final ValueNotifier<int> dataChangeNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> projectsNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> usersNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> rolesNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> subconsNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> sitesNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> loaNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> shiftsNotifier = ValueNotifier<int>(0);
<<<<<<< HEAD
  static final ValueNotifier<int> toolboxNotifier = ValueNotifier<int>(0);
=======
  static final ValueNotifier<int> nearMissNotifier = ValueNotifier<int>(0);
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658

  // Backward compatibility alias
  static ValueNotifier<int> get usersUpdatedNotifier => usersNotifier;

  static void notifyDataChanged({
    bool projects = false,
    bool users = false,
    bool roles = false,
    bool subcons = false,
    bool sites = false,
    bool loa = false,
    bool shifts = false,
<<<<<<< HEAD
    bool toolbox = false,
=======
    bool nearMiss = false,
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
  }) {
    // Invalidate cached stats so dashboard always re-fetches live counts from DB
    _cachedStats = null;
    if (projects) _cachedProjects = null;
    if (sites) _cachedSites = null;
    if (users) _cachedUsers = null;
    if (roles) _cachedRoles = null;
    if (subcons) _cachedSubcons = null;

    if (projects) projectsNotifier.value++;
    if (users) usersNotifier.value++;
    if (roles) rolesNotifier.value++;
    if (subcons) subconsNotifier.value++;
    if (sites) sitesNotifier.value++;
    if (loa) loaNotifier.value++;
    if (shifts) shiftsNotifier.value++;
<<<<<<< HEAD
    if (toolbox) toolboxNotifier.value++;
=======
    if (nearMiss) nearMissNotifier.value++;
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
    dataChangeNotifier.value++;
  }

  // Active session token from signin
  static String? currentToken;

  // Fallback JWT Bearer token valid for 365 days
  static const String defaultToken =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJ1c2VySWQiOiJlY2EyZGMwMi01Y2Q0LTRkOWMtYmU1ZC00OTdjZDM0Y2QzYzkiLCJ1c2VybmFtZSI6IkRlZXBhTGFrc2htaSIsImVtYWlsIjoiYXJhdmludGhhc2hva2t1bWFyMDZAZ21haWwuY29tIiwicm9sZUlkIjoiYzhlZWMxZTAtYzJmZi00OGIzLTg0OWItZjRhODk5M2FjNTkzIiwicm9sZU5hbWUiOiJTdXBlcmFkbWluIiwiaWF0IjoxNzkzMTgwMDk5LCJleHAiOjE4MjQ3MTYwOTl9.EvkHaypQWWKsQiCkhIqyT6_7DoJIb7rXMPSpzkujdWk';

  static bool _tokenInvalid = false;

  static String get effectiveToken =>
      (currentToken != null && currentToken!.isNotEmpty) ? currentToken! : defaultToken;

  static Map<String, String> getHeaders([String? token]) {
    String t = defaultToken;
    if (!_tokenInvalid && token != null && token.isNotEmpty) {
      t = token;
    } else if (currentToken != null && currentToken!.isNotEmpty) {
      t = currentToken!;
    }
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $t',
    };
  }

  /// Internal HTTP wrappers with automatic token-expiration retry
  static Future<http.Response> _get(Uri uri, {String? token, Duration timeout = const Duration(seconds: 4)}) async {
    try {
      var response = await http.get(uri, headers: getHeaders(token)).timeout(timeout);
      if (response.statusCode == 401) {
        _tokenInvalid = true;
        currentToken = defaultToken;
        response = await http.get(uri, headers: getHeaders(defaultToken)).timeout(timeout);
      }
      if (response.statusCode == 404 || response.body.contains('Cannot GET')) {
        for (final candidate in candidateBaseUrls) {
          if (!uri.toString().startsWith(candidate)) {
            try {
              final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
              final candidateUri = Uri.parse('$candidate$subPath').replace(query: uri.query.isNotEmpty ? uri.query : null);
              final altRes = await http.get(candidateUri, headers: getHeaders(token)).timeout(const Duration(seconds: 2));
              if (altRes.statusCode == 200 && !altRes.body.contains('Cannot GET')) {
                baseUrl = candidate;
                return altRes;
              }
            } catch (_) {}
          }
        }
      }
      return response;
    } catch (_) {
      for (final candidate in candidateBaseUrls) {
        if (!uri.toString().startsWith(candidate)) {
          try {
            final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
            final candidateUri = Uri.parse('$candidate$subPath').replace(query: uri.query.isNotEmpty ? uri.query : null);
            final altRes = await http.get(candidateUri, headers: getHeaders(token)).timeout(const Duration(seconds: 2));
            if (altRes.statusCode == 200 && !altRes.body.contains('Cannot GET')) {
              baseUrl = candidate;
              return altRes;
            }
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  static Future<http.Response> _post(Uri uri, {required Object body, String? token, Duration timeout = const Duration(seconds: 5)}) async {
    final payload = body is String ? body : jsonEncode(body);
    try {
      var response = await http.post(uri, headers: getHeaders(token), body: payload).timeout(timeout);
      if (response.statusCode == 401) {
        _tokenInvalid = true;
        currentToken = defaultToken;
        response = await http.post(uri, headers: getHeaders(defaultToken), body: payload).timeout(timeout);
      }
      if (response.statusCode == 404 || response.body.contains('Cannot POST') || response.body.trim().startsWith('<')) {
        for (final candidate in candidateBaseUrls) {
          if (!uri.toString().startsWith(candidate)) {
            try {
              final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
              final candidateUri = Uri.parse('$candidate$subPath');
              final altRes = await http.post(candidateUri, headers: getHeaders(token), body: payload).timeout(const Duration(seconds: 2));
              if ((altRes.statusCode == 200 || altRes.statusCode == 201) && !altRes.body.contains('Cannot POST') && !altRes.body.trim().startsWith('<')) {
                baseUrl = candidate;
                return altRes;
              }
            } catch (_) {}
          }
        }
      }
      return response;
    } catch (_) {
      for (final candidate in candidateBaseUrls) {
        if (!uri.toString().startsWith(candidate)) {
          try {
            final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
            final candidateUri = Uri.parse('$candidate$subPath');
            final altRes = await http.post(candidateUri, headers: getHeaders(token), body: payload).timeout(const Duration(seconds: 2));
            if ((altRes.statusCode == 200 || altRes.statusCode == 201) && !altRes.body.contains('Cannot POST') && !altRes.body.trim().startsWith('<')) {
              baseUrl = candidate;
              return altRes;
            }
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  static Future<http.Response> _put(Uri uri, {required Object body, String? token, Duration timeout = const Duration(seconds: 5)}) async {
    final payload = body is String ? body : jsonEncode(body);
    try {
      var response = await http.put(uri, headers: getHeaders(token), body: payload).timeout(timeout);
      if (response.statusCode == 401) {
        _tokenInvalid = true;
        currentToken = defaultToken;
        response = await http.put(uri, headers: getHeaders(defaultToken), body: payload).timeout(timeout);
      }
      if (response.statusCode == 404 || response.body.contains('Cannot PUT')) {
        for (final candidate in candidateBaseUrls) {
          if (!uri.toString().startsWith(candidate)) {
            try {
              final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
              final candidateUri = Uri.parse('$candidate$subPath');
              final altRes = await http.put(candidateUri, headers: getHeaders(token), body: payload).timeout(const Duration(seconds: 2));
              if (altRes.statusCode == 200 && !altRes.body.contains('Cannot PUT')) {
                baseUrl = candidate;
                return altRes;
              }
            } catch (_) {}
          }
        }
      }
      return response;
    } catch (_) {
      for (final candidate in candidateBaseUrls) {
        if (!uri.toString().startsWith(candidate)) {
          try {
            final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
            final candidateUri = Uri.parse('$candidate$subPath');
            final altRes = await http.put(candidateUri, headers: getHeaders(token), body: payload).timeout(const Duration(seconds: 2));
            if (altRes.statusCode == 200 && !altRes.body.contains('Cannot PUT')) {
              baseUrl = candidate;
              return altRes;
            }
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  static Future<http.Response> _patch(Uri uri, {required Object body, String? token, Duration timeout = const Duration(seconds: 5)}) async {
    final payload = body is String ? body : jsonEncode(body);
    try {
      var response = await http.patch(uri, headers: getHeaders(token), body: payload).timeout(timeout);
      if (response.statusCode == 401) {
        _tokenInvalid = true;
        currentToken = defaultToken;
        response = await http.patch(uri, headers: getHeaders(defaultToken), body: payload).timeout(timeout);
      }
      return response;
    } catch (_) {
      for (final candidate in candidateBaseUrls) {
        if (!uri.toString().startsWith(candidate)) {
          try {
            final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
            final candidateUri = Uri.parse('$candidate$subPath');
            final altRes = await http.patch(candidateUri, headers: getHeaders(token), body: payload).timeout(const Duration(seconds: 2));
            if (altRes.statusCode == 200 && !altRes.body.contains('Cannot PATCH')) {
              baseUrl = candidate;
              return altRes;
            }
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  static Future<http.Response> _delete(Uri uri, {String? token, Duration timeout = const Duration(seconds: 5)}) async {
    try {
      var response = await http.delete(uri, headers: getHeaders(token)).timeout(timeout);
      if (response.statusCode == 401) {
        _tokenInvalid = true;
        currentToken = defaultToken;
        response = await http.delete(uri, headers: getHeaders(defaultToken)).timeout(timeout);
      }
      return response;
    } catch (_) {
      for (final candidate in candidateBaseUrls) {
        if (!uri.toString().startsWith(candidate)) {
          try {
            final subPath = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
            final candidateUri = Uri.parse('$candidate$subPath');
            final altRes = await http.delete(candidateUri, headers: getHeaders(token)).timeout(const Duration(seconds: 2));
            if (altRes.statusCode == 200 && !altRes.body.contains('Cannot DELETE')) {
              baseUrl = candidate;
              return altRes;
            }
          } catch (_) {}
        }
      }
      rethrow;
    }
  }

  // In-memory cache to eliminate repeated loading spinners
  static DashboardStatsModel? _cachedStats;
  static List<ProjectModel>? _cachedProjects;
  static List<SiteModel>? _cachedSites;
  // Clean list: no dummy or hardcoded mock users
  static List<UserModel> get initialUsers => const [];

  // Master Document Types

  // ----------------------------------------------------
  // PERMITS: AI DYNAMIC CHECKLIST GENERATION
  // ----------------------------------------------------
  static Future<Map<String, dynamic>?> generatePermitChecklist({
    required String workType,
    required String location,
    String? shift,
    String? description,
    String? token,
  }) async {
    try {
      final res = await _post(
        Uri.parse('$baseUrl/permits/generate-checklist'),
        body: {
          'workType': workType,
          'location': location,
          'shift': shift ?? 'Day Shift',
          'description': description ?? '',
        },
        token: token,
        timeout: const Duration(seconds: 25),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
          return decoded['data'] as Map<String, dynamic>;
        }
      } else if (res.statusCode == 400) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          return {
            'is_valid': false,
            'error_message': decoded['message'] ?? 'Invalid or unclear work description.',
            'ppe': <String>[],
            'equipment': <dynamic>[],
            'jsa_items': <dynamic>[],
          };
        }
      }
    } catch (e) {
      debugPrint('Error generating permit checklist: $e');
    }
    return null;
  }

  // ----------------------------------------------------
  // PERMITS: AI CLASSIFY JOB DESCRIPTION (GEMINI LLM)
  // ----------------------------------------------------
  static Future<Map<String, dynamic>?> classifyJobWithAi({
    required String text,
    String? token,
  }) async {
    try {
      final res = await _post(
        Uri.parse('$baseUrl/permits/classify-job'),
        body: {'text': text},
        token: token,
        timeout: const Duration(seconds: 10),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
          return decoded['data'] as Map<String, dynamic>;
        }
      } else if (res.statusCode == 400) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) {
          return {
            'is_valid': false,
            'work_type': 'Unrecognized / Invalid',
            'confidence_score': 0,
            'risk_score': 0,
            'risk_level': 'UNKNOWN',
            'rationale': decoded['message'] ?? 'Unclear or invalid work description.',
          };
        }
      }
    } catch (e) {
      debugPrint('[ApiService] classifyJobWithAi error: $e');
    }
    return null;
  }

  // ----------------------------------------------------
  // PERMITS: AI VOICE TRANSLATE & REFINE
  // ----------------------------------------------------
  static Future<Map<String, dynamic>?> translateDescription({
    required String text,
    String? token,
  }) async {
    try {
      final res = await _post(
        Uri.parse('$baseUrl/permits/translate-description'),
        body: {'text': text},
        token: token,
        timeout: const Duration(seconds: 25),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
          return decoded['data'] as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error translating description: $e');
    }
    return null;
  }

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// 1. GET /api/v1/permits (List all permits with pagination, status, and site filter)
  static Future<List<Map<String, dynamic>>> fetchPermits({
    String? token,
    String? siteId,
    String? status,
    String? search,
    int page = 1,
    int limit = 100,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (siteId != null && siteId.isNotEmpty && _uuidRegex.hasMatch(siteId)) {
        queryParams['site_id'] = siteId;
      }
      if (status != null && status.isNotEmpty) queryParams['status'] = status.toUpperCase();
      if (search != null && search.isNotEmpty) queryParams['search'] = search;

      final uri = Uri.parse('$baseUrl/permits').replace(queryParameters: queryParams);
      final res = await _get(uri, token: token, timeout: const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final list = List<Map<String, dynamic>>.from(decoded['data']);
          _syncRemotePermits(list);
          return list;
        }
      }
    } catch (e) {
      debugPrint('Error fetching permits: $e');
    }
    return issuedPermits;
  }

  /// 2. GET /api/v1/permits/:id (Fetch single permit details)
  static Future<Map<String, dynamic>?> getPermitById({
    required String permitId,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/permits/$permitId');
      final res = await _get(uri, token: token, timeout: const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
    } catch (e) {
      debugPrint('Error fetching permit details: $e');
    }
    return null;
  }

  /// 3. POST /api/v1/permits (Create / Submit a new Permit)
  static Future<Map<String, dynamic>?> createPermit({
    required Map<String, dynamic> permitData,
    String? token,
  }) async {
    try {
      // Resolve site_id if missing or not a UUID
      String? resolvedSiteId = permitData['site_id']?.toString();
      if (resolvedSiteId == null || !_uuidRegex.hasMatch(resolvedSiteId)) {
        final siteName = (permitData['site_name'] ?? permitData['site'] ?? permitData['location'] ?? '').toString().toLowerCase().trim();
        final sites = await fetchSites(token: token);
        if (sites.isNotEmpty && siteName.isNotEmpty) {
          try {
            final match = sites.firstWhere(
              (s) => s.name.toLowerCase().trim() == siteName ||
                     s.name.toLowerCase().contains(siteName) ||
                     siteName.contains(s.name.toLowerCase()),
            );
            resolvedSiteId = match.siteId;
          } catch (_) {}
        }
      }

      final payload = Map<String, dynamic>.from(permitData);
      if (resolvedSiteId != null && _uuidRegex.hasMatch(resolvedSiteId)) {
        payload['site_id'] = resolvedSiteId;
      }

      final uri = Uri.parse('$baseUrl/permits');
      final res = await _post(
        uri,
        body: jsonEncode(payload),
        token: token,
        timeout: const Duration(seconds: 12),
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map) {
          final created = Map<String, dynamic>.from(decoded['data']);
          addIssuedPermit(created);
          return created;
        }
      } else {
        debugPrint('createPermit failed (${res.statusCode}): ${res.body}');
      }
    } catch (e) {
      debugPrint('Error creating permit: $e');
    }

    // Local fallback in case network error/offline
    addIssuedPermit(permitData);
    return permitData;
  }

  /// 4. PATCH /api/v1/permits/:id/status (Approve / Reject / Close Permit)
  static Future<bool> updatePermitStatus({
    required String permitId,
    required String status,
    String? approverName,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'status': status.toUpperCase(),
        if (approverName != null && approverName.isNotEmpty) 'approver_name': approverName,
      };

      final uri = Uri.parse('$baseUrl/permits/$permitId/status');
      final res = await _patch(
        uri,
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (res.statusCode == 200) {
        _updateLocalPermitStatus(permitId, status, approverName);
        return true;
      }
    } catch (e) {
      debugPrint('Error updating permit status: $e');
    }

    _updateLocalPermitStatus(permitId, status, approverName);
    return false;
  }

  /// 5. DELETE /api/v1/permits/:id (Delete Permit)
  static Future<bool> deletePermit({
    required String permitId,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/permits/$permitId');
      final res = await _delete(uri, token: token, timeout: const Duration(seconds: 10));
      if (res.statusCode == 200) {
        _removeLocalPermit(permitId);
        return true;
      }
    } catch (e) {
      debugPrint('Error deleting permit: $e');
    }

    _removeLocalPermit(permitId);
    return false;
  }

  static void _syncRemotePermits(List<Map<String, dynamic>> remotes) {
    _ensureDiskLoaded();
    bool changed = false;
    for (final r in remotes) {
      final rId = (r['permit_id'] ?? r['id'] ?? r['permit_number'] ?? '').toString();
      final idx = _issuedPermits.indexWhere((p) {
        final pId = (p['permit_id'] ?? p['id'] ?? p['permit_number'] ?? '').toString();
        return pId == rId;
      });
      if (idx != -1) {
        _issuedPermits[idx] = r;
      } else {
        _issuedPermits.add(r);
        changed = true;
      }
    }
    if (changed) {
      _saveAssignmentsToDisk();
    }
  }

  static void _updateLocalPermitStatus(String permitId, String status, String? approver) {
    _ensureDiskLoaded();
    for (int i = 0; i < _issuedPermits.length; i++) {
      final p = _issuedPermits[i];
      final id = (p['permit_id'] ?? p['id'] ?? p['permit_number'] ?? '').toString();
      if (id == permitId) {
        p['status'] = status.toUpperCase();
        if (approver != null) p['approver_name'] = approver;
        _saveAssignmentsToDisk();
        permitsNotifier.value++;
        dataChangeNotifier.value++;
        break;
      }
    }
  }

  static void _removeLocalPermit(String permitId) {
    _ensureDiskLoaded();
    _issuedPermits.removeWhere((p) {
      final id = (p['permit_id'] ?? p['id'] ?? p['permit_number'] ?? '').toString();
      return id == permitId;
    });
    _saveAssignmentsToDisk();
    permitsNotifier.value++;
    dataChangeNotifier.value++;
  }
  static final List<String> _masterDocumentTypes = [
    'NRIC / FIN Copy',
    'Relevant Certification / Licence',
    'CV / Resume',
    'bizSAFE Certificate',
    'Medical Fitness Certificate',
  ];
  static final Map<String, String> _docTypeNameToId = {};

  static List<String> get masterDocumentTypes {
    _ensureDiskLoaded();
    return List<String>.from(_masterDocumentTypes);
  }

  static void addMasterDocumentType(String docType) {
    _ensureDiskLoaded();
    final trimmed = docType.trim();
    if (trimmed.isNotEmpty && !_masterDocumentTypes.any((d) => d.toLowerCase() == trimmed.toLowerCase())) {
      _masterDocumentTypes.add(trimmed);
      _saveAssignmentsToDisk();
    }
  }

  static void deleteMasterDocumentType(String docType) {
    _ensureDiskLoaded();
    final trimmed = docType.trim();
    _masterDocumentTypes.removeWhere((d) => d.toLowerCase() == trimmed.toLowerCase());
    _saveAssignmentsToDisk();
  }

  // ----------------------------------------------------
  // WORK SHIFTS MANAGEMENT
  // ----------------------------------------------------
  static final List<WorkShiftModel> _workShifts = [
    const WorkShiftModel(
      id: 'shift_morning',
      name: 'Morning Shift',
      startTime: '07:00',
      endTime: '15:00',
      type: 'Morning',
      description: 'Standard early morning operations',
    ),
    const WorkShiftModel(
      id: 'shift_afternoon',
      name: 'Afternoon Shift',
      startTime: '15:00',
      endTime: '23:00',
      type: 'Afternoon',
      description: 'Afternoon and evening operations',
    ),
    const WorkShiftModel(
      id: 'shift_night',
      name: 'Night Shift',
      startTime: '23:00',
      endTime: '07:00',
      type: 'Night',
      description: 'Overnight work operations',
    ),
  ];

  static List<WorkShiftModel> get workShifts {
    _ensureDiskLoaded();
    return List<WorkShiftModel>.from(_workShifts);
  }

  static Future<List<WorkShiftModel>> fetchWorkShifts({String? token}) async {
    _ensureDiskLoaded();
    try {
      final res = await _get(Uri.parse('$baseUrl/work-shifts'), token: token);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final list = (decoded['data'] as List)
              .whereType<Map>()
              .map((m) => WorkShiftModel.fromJson(Map<String, dynamic>.from(m)))
              .toList();
          if (list.isNotEmpty) {
            _workShifts.clear();
            _workShifts.addAll(list);
            _saveAssignmentsToDisk();
            shiftsNotifier.value++;
            dataChangeNotifier.value++;
          }
        }
      }
    } catch (e) {
      debugPrint('fetchWorkShifts error: $e');
    }
    return workShifts;
  }

  static void addWorkShift(WorkShiftModel shift, {String? token}) {
    _ensureDiskLoaded();
    _workShifts.add(shift);
    _saveAssignmentsToDisk();
    shiftsNotifier.value++;
    dataChangeNotifier.value++;

    _post(
      Uri.parse('$baseUrl/work-shifts'),
      body: {
        'id': shift.id,
        'name': shift.name,
        'start_time': shift.startTime,
        'end_time': shift.endTime,
        'type': shift.type,
        'description': shift.description ?? '',
        'is_active': shift.isActive,
      },
      token: token,
    ).catchError((e) {
      debugPrint('addWorkShift sync error: $e');
      return http.Response('{}', 500);
    });
  }

  static void updateWorkShift(WorkShiftModel shift, {String? token}) {
    _ensureDiskLoaded();
    final index = _workShifts.indexWhere((s) => s.id == shift.id);
    if (index != -1) {
      _workShifts[index] = shift;
      _saveAssignmentsToDisk();
      shiftsNotifier.value++;
      dataChangeNotifier.value++;
    }

    _put(
      Uri.parse('$baseUrl/work-shifts/${shift.id}'),
      body: {
        'name': shift.name,
        'start_time': shift.startTime,
        'end_time': shift.endTime,
        'type': shift.type,
        'description': shift.description ?? '',
        'is_active': shift.isActive,
      },
      token: token,
    ).catchError((e) {
      debugPrint('updateWorkShift sync error: $e');
      return http.Response('{}', 500);
    });
  }

  static void deleteWorkShift(String shiftId, {String? token}) {
    _ensureDiskLoaded();
    _workShifts.removeWhere((s) => s.id == shiftId);
    _saveAssignmentsToDisk();
    shiftsNotifier.value++;
    dataChangeNotifier.value++;

    _delete(
      Uri.parse('$baseUrl/work-shifts/$shiftId'),
      token: token,
    ).catchError((e) {
      debugPrint('deleteWorkShift sync error: $e');
      return http.Response('{}', 500);
    });
  }

  // ----------------------------------------------------
  // ISSUED PERMITS MANAGEMENT
  // ----------------------------------------------------
  static final List<Map<String, dynamic>> _issuedPermits = [];
  static final ValueNotifier<int> permitsNotifier = ValueNotifier<int>(0);

  static List<Map<String, dynamic>> get issuedPermits {
    _ensureDiskLoaded();
    return List<Map<String, dynamic>>.from(_issuedPermits);
  }

  static void addIssuedPermit(Map<String, dynamic> permit) {
    _ensureDiskLoaded();
    _issuedPermits.insert(0, permit);
    _saveAssignmentsToDisk();
    permitsNotifier.value++;
    dataChangeNotifier.value++;
  }

  static List<Map<String, dynamic>> getSitePermits({
    required String projectName,
    required String siteName,
    String? siteId,
  }) {
    _ensureDiskLoaded();
    final pLower = projectName.toLowerCase().trim();
    final sLower = siteName.toLowerCase().trim();
    final targetSiteId = (siteId ?? '').trim();

    return _issuedPermits.where((p) {
      final pProjName = (p['project_name'] ?? p['project'] ?? '').toString().toLowerCase().trim();
      if (pLower.isNotEmpty && pProjName.isNotEmpty && pProjName != pLower && !pProjName.contains(pLower) && !pLower.contains(pProjName)) {
        return false;
      }

      final pSiteId = (p['site_id'] ?? '').toString().trim();
      final pSiteName = (p['site_name'] ?? p['site'] ?? '').toString().toLowerCase().trim();

      // 1. If site ID is provided and matches
      if (targetSiteId.isNotEmpty && pSiteId.isNotEmpty) {
        return pSiteId == targetSiteId;
      }

      // 2. If site name matches
      if (sLower.isNotEmpty && pSiteName.isNotEmpty) {
        return pSiteName == sLower || pSiteName.contains(sLower) || sLower.contains(pSiteName);
      }

      // If permit has no explicit site info, match if project matches and location mentions site
      if (pSiteId.isEmpty && pSiteName.isEmpty) {
        final loc = (p['location'] ?? '').toString().toLowerCase().trim();
        if (sLower.isNotEmpty && loc.isNotEmpty && (loc.contains(sLower) || sLower.contains(loc))) {
          return true;
        }
      }

      return false;
    }).toList();
  }

  // ----------------------------------------------------
  // PERMIT TYPES MASTER MANAGEMENT
  // ----------------------------------------------------
  static final List<PermitTypeModel> _defaultPermitTypes = [
    const PermitTypeModel(
      id: 'pt_hot_work',
      title: 'Hot Work',
      subtitle: 'Welding · Cutting · Grinding · Thermal',
      riskLevel: 'High',
      iconKey: 'fire',
      colorHex: '#EF4444',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_work_at_height',
      title: 'Work at Height',
      subtitle: 'Scaffold · Roof · Elevated Platform',
      riskLevel: 'Very High',
      iconKey: 'height',
      colorHex: '#3B82F6',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_electrical_loto',
      title: 'Electrical LOTO',
      subtitle: 'HV Isolation · Switchboard · Panels',
      riskLevel: 'Very High',
      iconKey: 'electric',
      colorHex: '#F59E0B',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_confined_space',
      title: 'Confined Space',
      subtitle: 'Tank · Vessel · Manhole · Chamber',
      riskLevel: 'Very High',
      iconKey: 'confined',
      colorHex: '#8B5CF6',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_excavation',
      title: 'Excavation & Earthwork',
      subtitle: 'Trenching · Digging · Shoring · Drilling',
      riskLevel: 'High',
      iconKey: 'excavation',
      colorHex: '#D97706',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_lifting_rigging',
      title: 'Lifting & Rigging',
      subtitle: 'Cranes · Hoists · Slings · Heavy Loads',
      riskLevel: 'High',
      iconKey: 'lifting',
      colorHex: '#0284C7',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_chemical',
      title: 'Chemical & Hazardous',
      subtitle: 'Solvents · Acids · Toxic Gases · Hazmat',
      riskLevel: 'Very High',
      iconKey: 'chemical',
      colorHex: '#DC2626',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_demolition',
      title: 'Demolition & Dismantling',
      subtitle: 'Jackhammers · Breaking · Teardown',
      riskLevel: 'Very High',
      iconKey: 'warning',
      colorHex: '#7C3AED',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_painting',
      title: 'Painting & Coating',
      subtitle: 'Spray Painting · Blasting · Epoxy',
      riskLevel: 'Medium',
      iconKey: 'general',
      colorHex: '#EC4899',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_plumbing',
      title: 'Plumbing & Piping',
      subtitle: 'Pipe Fitting · Pressure Test · Valves',
      riskLevel: 'Medium',
      iconKey: 'general',
      colorHex: '#06B6D4',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_civil',
      title: 'Civil & Construction',
      subtitle: 'Concrete · Masonry · Formwork · Rebar',
      riskLevel: 'Medium',
      iconKey: 'general',
      colorHex: '#10B981',
      isSystem: false,
      isActive: true,
    ),
    const PermitTypeModel(
      id: 'pt_general_work',
      title: 'General Work',
      subtitle: 'Routine Maintenance · Inspection · Cleaning',
      riskLevel: 'Low',
      iconKey: 'general',
      colorHex: '#64748B',
      isSystem: false,
      isActive: true,
    ),
  ];

  static final List<PermitTypeModel> _permitTypes = List<PermitTypeModel>.from(_defaultPermitTypes);

  static final ValueNotifier<int> permitTypesNotifier = ValueNotifier<int>(0);

  static List<PermitTypeModel> get permitTypes {
    _ensureDiskLoaded();
    return List<PermitTypeModel>.from(_permitTypes);
  }

  static Future<List<PermitTypeModel>> fetchPermitTypes({String? token}) async {
    _ensureDiskLoaded();
    try {
      final res = await _get(Uri.parse('$baseUrl/permit-types'), token: token);
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is List) {
          final list = (decoded['data'] as List)
              .whereType<Map>()
              .map((m) => PermitTypeModel.fromJson(Map<String, dynamic>.from(m)))
              .toList();
          if (list.isNotEmpty) {
            _permitTypes.clear();
            _permitTypes.addAll(list);
            _saveAssignmentsToDisk();
            permitTypesNotifier.value++;
            dataChangeNotifier.value++;
          }
        }
      }
    } catch (e) {
      debugPrint('fetchPermitTypes error: $e');
    }
    return permitTypes;
  }

  static void addPermitType(PermitTypeModel type, {String? token}) {
    _ensureDiskLoaded();
    _permitTypes.add(type);
    _saveAssignmentsToDisk();
    permitTypesNotifier.value++;
    dataChangeNotifier.value++;

    _post(
      Uri.parse('$baseUrl/permit-types'),
      body: {
        'id': type.id,
        'title': type.title,
        'subtitle': type.subtitle,
        'risk_level': type.riskLevel,
        'icon_key': type.iconKey,
        'color_hex': type.colorHex,
        'is_active': type.isActive,
        'is_system': type.isSystem,
      },
      token: token,
    ).catchError((e) {
      debugPrint('addPermitType sync error: $e');
      return http.Response('{}', 500);
    });
  }

  static void updatePermitType(PermitTypeModel type, {String? token}) {
    _ensureDiskLoaded();
    final index = _permitTypes.indexWhere((t) => t.id == type.id);
    if (index != -1) {
      _permitTypes[index] = type;
      _saveAssignmentsToDisk();
      permitTypesNotifier.value++;
      dataChangeNotifier.value++;
    }

    _put(
      Uri.parse('$baseUrl/permit-types/${type.id}'),
      body: {
        'title': type.title,
        'subtitle': type.subtitle,
        'risk_level': type.riskLevel,
        'icon_key': type.iconKey,
        'color_hex': type.colorHex,
        'is_active': type.isActive,
        'is_system': type.isSystem,
      },
      token: token,
    ).catchError((e) {
      debugPrint('updatePermitType sync error: $e');
      return http.Response('{}', 500);
    });
  }

  static void deletePermitType(String id, {String? token}) {
    _ensureDiskLoaded();
    _permitTypes.removeWhere((t) => t.id == id);
    _saveAssignmentsToDisk();
    permitTypesNotifier.value++;
    dataChangeNotifier.value++;

    _delete(
      Uri.parse('$baseUrl/permit-types/$id'),
      token: token,
    ).catchError((e) {
      debugPrint('deletePermitType sync error: $e');
      return http.Response('{}', 500);
    });
  }

  static final Map<String, List<ProjectSiteItem>> _projectSitesMap = {};

  // Track project assignments: projectId -> Set of userIds
  static final Map<String, Set<String>> _projectAssignedUserIds = {};
  // Track site selections inside a project for a user: "${projectId}_${userId}" -> Set of site names
  static final Map<String, Set<String>> _userProjectAssignedSites = {};
  // Track local project status overrides: projectId -> status string (e.g. 'ARCHIVED', 'ACTIVE')
  static final Map<String, String> _projectStatuses = {};

  static File _getAssignmentsFile() {
    try {
      final appDir = Directory('/data/user/0/com.example.frontend/files');
      if (appDir.existsSync()) {
        return File('${appDir.path}/isafety_project_assignments.json');
      }
    } catch (_) {}
    return File('${Directory.systemTemp.path}/isafety_project_assignments.json');
  }

  static bool _diskLoaded = false;
  static void _ensureDiskLoaded() {
    if (_diskLoaded) return;
    _diskLoaded = true;
    try {
      final file = _getAssignmentsFile();
      if (file.existsSync()) {
        final content = file.readAsStringSync();
        final decoded = jsonDecode(content);
        if (decoded is Map<String, dynamic>) {
          if (decoded['projectSites'] is Map) {
            (decoded['projectSites'] as Map).forEach((k, v) {
              if (v is List) {
                _projectSitesMap[k.toString()] = v
                    .whereType<Map>()
                    .map((item) => ProjectSiteItem.fromJson(Map<String, dynamic>.from(item)))
                    .toList();
              }
            });
          }
          if (decoded['projectUsers'] is Map) {
            (decoded['projectUsers'] as Map).forEach((k, v) {
              if (v is List) {
                _projectAssignedUserIds[k.toString()] = v.map((e) => e.toString()).toSet();
              }
            });
          }
          if (decoded['userSites'] is Map) {
            (decoded['userSites'] as Map).forEach((k, v) {
              if (v is List) {
                _userProjectAssignedSites[k.toString()] = v.map((e) => e.toString()).toSet();
              }
            });
          }
          if (decoded['projectStatuses'] is Map) {
            (decoded['projectStatuses'] as Map).forEach((k, v) {
              _projectStatuses[k.toString()] = v.toString();
            });
          }
          if (decoded['masterDocTypes'] is List) {
            final loadedList = (decoded['masterDocTypes'] as List).map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
            if (loadedList.isNotEmpty) {
              _masterDocumentTypes.clear();
              _masterDocumentTypes.addAll(loadedList);
            }
          }
          if (decoded['workShifts'] is List) {
            final loadedShifts = (decoded['workShifts'] as List)
                .whereType<Map>()
                .map((m) => WorkShiftModel.fromJson(Map<String, dynamic>.from(m)))
                .toList();
            if (loadedShifts.isNotEmpty) {
              _workShifts.clear();
              _workShifts.addAll(loadedShifts);
            }
          }
          if (decoded['issuedPermits'] is List) {
            final loadedPermits = (decoded['issuedPermits'] as List)
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();
            _issuedPermits.clear();
            _issuedPermits.addAll(loadedPermits);
          }
          if (decoded['permitTypes'] is List) {
            final loadedTypes = (decoded['permitTypes'] as List)
                .whereType<Map>()
                .map((m) => PermitTypeModel.fromJson(Map<String, dynamic>.from(m)))
                .toList();
            if (loadedTypes.isNotEmpty) {
              for (final def in _defaultPermitTypes) {
                if (!loadedTypes.any((t) => t.id == def.id || t.title.toLowerCase().trim() == def.title.toLowerCase().trim())) {
                  loadedTypes.add(def);
                }
              }
              _permitTypes.clear();
              _permitTypes.addAll(loadedTypes);
            }
          }
        }
      }
    } catch (_) {}
  }

  static void _saveAssignmentsToDisk() {
    try {
      final file = _getAssignmentsFile();
      final data = {
        'projectSites': _projectSitesMap.map((k, v) => MapEntry(k, v.map((s) => s.toJson()).toList())),
        'projectUsers': _projectAssignedUserIds.map((k, v) => MapEntry(k, v.toList())),
        'userSites': _userProjectAssignedSites.map((k, v) => MapEntry(k, v.toList())),
        'projectStatuses': _projectStatuses,
        'masterDocTypes': _masterDocumentTypes,
        'workShifts': _workShifts.map((s) => s.toJson()).toList(),
        'issuedPermits': _issuedPermits,
        'permitTypes': _permitTypes.map((t) => t.toJson()).toList(),
      };
      file.writeAsStringSync(jsonEncode(data));
    } catch (_) {}
  }

  static void setProjectStatus(String projectId, String status) {
    _ensureDiskLoaded();
    _projectStatuses[projectId] = status;
    _saveAssignmentsToDisk();
  }

  static String? getProjectStatus(String projectId) {
    _ensureDiskLoaded();
    return _projectStatuses[projectId];
  }

  static bool hasUserSitesRecord(String projectId, String userId) {
    _ensureDiskLoaded();
    return _userProjectAssignedSites.containsKey('${projectId}_$userId');
  }

  static int getUsersCountForSiteInProject(String projectId, String siteName) {
    _ensureDiskLoaded();
    final assignedUsers = getAssignedUserIdsForProject(projectId);
    int count = 0;
    for (final userId in assignedUsers) {
      final userSites = getAssignedSitesForUserInProject(projectId, userId);
      if (userSites.contains(siteName)) {
        count++;
      }
    }
    return count;
  }

  static List<UserModel> getUsersForSiteInProject(String projectId, String siteName) {
    _ensureDiskLoaded();
    final assignedUsers = getAssignedUserIdsForProject(projectId);
    final users = <UserModel>[];
    for (final userId in assignedUsers) {
      final userSites = getAssignedSitesForUserInProject(projectId, userId);
      if (userSites.contains(siteName)) {
        final u = cachedUsersList.where((u) => u.id == userId).firstOrNull;
        if (u != null) {
          users.add(u);
        }
      }
    }
    return users;
  }

  static Set<String> getAssignedUserIdsForProject(String projectId) {
    _ensureDiskLoaded();
    final set = _projectAssignedUserIds[projectId] ?? <String>{};
    final validUserIds = (_cachedUsers != null && _cachedUsers!.isNotEmpty)
        ? _cachedUsers!.map((u) => u.id).toSet()
        : null;

    final trackedSites = getSitesForProject(projectId);
    // If project has no tracked sites, user count is 0 as users are site-based!
    if (trackedSites == null || trackedSites.isEmpty) {
      return <String>{};
    }

    final validUsers = <String>{};
    for (final id in set) {
      if (validUserIds != null && !validUserIds.contains(id)) continue;
      final userSites = getAssignedSitesForUserInProject(projectId, id);
      if (userSites.isNotEmpty) {
        validUsers.add(id);
      }
    }
    return validUsers;
  }

  static void onUserDeleted(String userId) {
    _ensureDiskLoaded();
    for (final set in _projectAssignedUserIds.values) {
      set.remove(userId);
    }
    _userProjectAssignedSites.removeWhere((k, _) => k.endsWith('_$userId'));
    _cachedUsers?.removeWhere((u) => u.id == userId);

    // Update usersCount in _cachedProjects
    if (_cachedProjects != null) {
      for (int i = 0; i < _cachedProjects!.length; i++) {
        final p = _cachedProjects![i];
        final remainingUsers = getAssignedUserIdsForProject(p.id);
        _cachedProjects![i] = p.copyWith(usersCount: remainingUsers.length);
      }
    }

    _cachedStats = null;
    _saveAssignmentsToDisk();
    notifyDataChanged(projects: true, users: true, roles: true, subcons: true, sites: true);
  }

  static void sanitizeAssignedUsers(List<String> validUserIds) {
    _ensureDiskLoaded();
    final validSet = validUserIds.toSet();
    bool changed = false;
    for (final entry in _projectAssignedUserIds.entries) {
      final before = entry.value.length;
      entry.value.retainWhere((id) => validSet.contains(id));
      if (entry.value.length != before) changed = true;
    }
    final prefixToRemove = <String>[];
    for (final key in _userProjectAssignedSites.keys) {
      final parts = key.split('_');
      if (parts.length >= 2) {
        final userId = parts.sublist(1).join('_');
        if (!validSet.contains(userId)) {
          prefixToRemove.add(key);
        }
      }
    }
    for (final k in prefixToRemove) {
      _userProjectAssignedSites.remove(k);
      changed = true;
    }
    if (changed) {
      _saveAssignmentsToDisk();
      notifyDataChanged(projects: true);
    }
  }

  static List<RoleModel> getJobRoles() {
    final roles = _cachedRoles ?? [];
    return roles.where((r) {
      final name = r.roleName.trim().toLowerCase();
      return name.isNotEmpty &&
          !name.contains('superadmin') &&
          !name.contains('super admin') &&
          name != 'user';
    }).toList();
  }

  static List<String> getJobRoleNames() {
    return getJobRoles().map((r) => r.roleName.trim()).toList();
  }

  static Set<String> getAssignedProjectIdsForUser(String userId) {
    _ensureDiskLoaded();
    final res = <String>{};
    for (final entry in _projectAssignedUserIds.entries) {
      if (entry.value.contains(userId)) {
        res.add(entry.key);
      }
    }
    return res;
  }

  static Set<String> getAssignedSitesForUserInProject(String projectId, String userId) {
    _ensureDiskLoaded();
    final rawSites = _userProjectAssignedSites['${projectId}_$userId'] ?? <String>{};
    if (rawSites.isEmpty) return <String>{};

    // Filter to only sites that currently exist in this project
    final existingSites = getSitesForProject(projectId);
    if (existingSites == null || existingSites.isEmpty) return <String>{};

    final validSiteNames = <String>{};
    for (final s in existingSites) {
      validSiteNames.add(s.name.trim().toLowerCase());
      validSiteNames.add(s.siteId.trim().toLowerCase());
    }

    final res = <String>{};
    for (final s in rawSites) {
      if (validSiteNames.contains(s.trim().toLowerCase())) {
        res.add(s);
      }
    }
    return res;
  }

  static Set<String> getAllAssignedSitesForUser(String userId) {
    _ensureDiskLoaded();
    final res = <String>{};
    final userProjectIds = getAssignedProjectIdsForUser(userId);
    for (final pId in userProjectIds) {
      final validSitesForProj = getAssignedSitesForUserInProject(pId, userId);
      res.addAll(validSitesForProj);
    }
    return res;
  }

  static void setUserSitesForProject(String projectId, String userId, Set<String> sites) {
    _ensureDiskLoaded();
    _userProjectAssignedSites['${projectId}_$userId'] = Set<String>.from(sites);
    _saveAssignmentsToDisk();
  }

  /// Assign multiple users to a specific site in a project
  static void assignUsersToSite({
    required String projectId,
    required String siteName,
    required Set<String> userIds,
  }) {
    _ensureDiskLoaded();
    for (final uId in userIds) {
      final sites = getAssignedSitesForUserInProject(projectId, uId);
      sites.add(siteName);
      setUserSitesForProject(projectId, uId, sites);
    }
    final currentProjectUsers = getAssignedUserIdsForProject(projectId);
    currentProjectUsers.addAll(userIds);
    assignUsersToProject(projectId: projectId, userIds: currentProjectUsers);
  }

  /// Remove a user from a specific site in a project
  static void unassignUserFromSite({
    required String projectId,
    required String siteName,
    required String userId,
  }) {
    _ensureDiskLoaded();
    final sites = getAssignedSitesForUserInProject(projectId, userId);
    sites.remove(siteName);
    setUserSitesForProject(projectId, userId, sites);

    if (sites.isEmpty) {
      final currentProjectUsers = getAssignedUserIdsForProject(projectId);
      currentProjectUsers.remove(userId);
      assignUsersToProject(projectId: projectId, userIds: currentProjectUsers);
    } else {
      if (_cachedUsers != null) {
        final uIdx = _cachedUsers!.indexWhere((u) => u.id == userId);
        if (uIdx != -1) {
          final sCount = getAllAssignedSitesForUser(userId).length;
          _cachedUsers![uIdx] = _cachedUsers![uIdx].copyWith(sitesCount: sCount);
        }
      }
      notifyDataChanged(projects: true, users: true);
    }
  }

  /// Assign a set of users to a project, updating counts on both project and all affected users
  static void assignUsersToProject({
    required String projectId,
    required Set<String> userIds,
  }) {
    _ensureDiskLoaded();
    _projectAssignedUserIds[projectId] = Set<String>.from(userIds);
    _saveAssignmentsToDisk();

    // Update cached project usersCount
    if (_cachedProjects != null) {
      final pIdx = _cachedProjects!.indexWhere((p) => p.id == projectId);
      if (pIdx != -1) {
        _cachedProjects![pIdx] = _cachedProjects![pIdx].copyWith(
          usersCount: userIds.length,
        );
      }
    }

    // Update cached users: re-calculate their projectsCount & sitesCount
    if (_cachedUsers != null) {
      for (int i = 0; i < _cachedUsers!.length; i++) {
        final u = _cachedUsers![i];
        final pCount = getAssignedProjectIdsForUser(u.id).length;
        final sCount = getAllAssignedSitesForUser(u.id).length;
        _cachedUsers![i] = u.copyWith(
          projectsCount: pCount,
          sitesCount: sCount,
        );
      }
    }
    notifyDataChanged(projects: true, users: true);
  }

  /// Assign a single user to multiple projects
  static void assignUserToProjects({
    required String userId,
    required Set<String> projectIds,
  }) {
    _ensureDiskLoaded();
    for (final pId in projectIds) {
      _projectAssignedUserIds.putIfAbsent(pId, () => <String>{}).add(userId);
      if (_cachedProjects != null) {
        final pIdx = _cachedProjects!.indexWhere((p) => p.id == pId);
        if (pIdx != -1) {
          final cUsers = _projectAssignedUserIds[pId] ?? <String>{};
          _cachedProjects![pIdx] = _cachedProjects![pIdx].copyWith(
            usersCount: cUsers.length,
          );
        }
      }
    }
    _saveAssignmentsToDisk();

    if (_cachedUsers != null) {
      final uIdx = _cachedUsers!.indexWhere((u) => u.id == userId);
      if (uIdx != -1) {
        final u = _cachedUsers![uIdx];
        _cachedUsers![uIdx] = u.copyWith(
          projectsCount: getAssignedProjectIdsForUser(userId).length,
        );
      }
    }
    notifyDataChanged(projects: true, users: true);
  }

  // Helper to match a site to a project based on name / code / keywords
  static bool isSiteMatchingProject(String siteName, String projectName, {String? siteDesc, String? projectCode}) {
    final sName = siteName.toLowerCase().trim();
    final pName = projectName.toLowerCase().trim();
    final sDesc = (siteDesc ?? '').toLowerCase().trim();
    final pCode = (projectCode ?? '').toLowerCase().trim();

    if (sName.isEmpty || pName.isEmpty) return false;

    // Direct containment
    if (sName.contains(pName) || pName.contains(sName)) return true;

    // Check project keywords (excluding generic words)
    const stopWords = {'line', 'safety', 'audit', 'work', 'wrk', 'bridge', 'construction', 'side', 'project', 'the', 'and', 'for'};
    final pTokens = pName.split(RegExp(r'[\s\-_,.]+')).map((t) => t.trim()).where((t) => t.length >= 3 && !stopWords.contains(t)).toList();
    for (final tok in pTokens) {
      if (sName.contains(tok) || sDesc.contains(tok)) return true;
    }

    // Check site keywords against project
    const siteStopWords = {
      'site', 'line', 'main', 'works', 'work', 'wrk', 'area', 'branch',
      'the', 'and', 'bridge', 'construction', 'side', 'project', 'road',
      'street', 'building', 'east', 'west', 'north', 'south', 'central'
    };
    final sTokens = sName.split(RegExp(r'[\s\-_,.]+')).map((t) => t.trim()).where((t) => t.length >= 3 && !siteStopWords.contains(t)).toList();
    for (final tok in sTokens) {
      if (pName.contains(tok)) return true;
    }

    if (pCode.isNotEmpty && pCode.length >= 2) {
      if (sName.contains(pCode) || sDesc.contains(pCode)) return true;
    }

    return false;
  }

  static List<ProjectSiteItem>? getSitesForProject(String projectId, [String? projectName]) {
    _ensureDiskLoaded();
    if (_projectSitesMap.containsKey(projectId) && _projectSitesMap[projectId]!.isNotEmpty) {
      return _projectSitesMap[projectId];
    }
    if (projectName != null && projectName.trim().isNotEmpty) {
      final key = projectName.trim().toLowerCase();
      if (_projectSitesMap.containsKey(key) && _projectSitesMap[key]!.isNotEmpty) {
        return _projectSitesMap[key];
      }
    }
    if (_cachedProjects != null) {
      final p = _cachedProjects!.where((p) =>
        p.id == projectId ||
        (projectName != null && p.name.trim().toLowerCase() == projectName.trim().toLowerCase())
      ).firstOrNull;
      if (p != null && p.sites.isNotEmpty) return p.sites;
    }
    return null;
  }

  static void addSiteToProject(String projectId, ProjectSiteItem site, {String? projectName}) {
    _ensureDiskLoaded();
    final list = _projectSitesMap.putIfAbsent(projectId, () => []);
    if (!list.any((s) => s.siteId == site.siteId || s.name.trim().toLowerCase() == site.name.trim().toLowerCase())) {
      list.add(site);
    }
    if (projectName != null && projectName.trim().isNotEmpty) {
      final key = projectName.trim().toLowerCase();
      final pList = _projectSitesMap.putIfAbsent(key, () => []);
      if (!pList.any((s) => s.siteId == site.siteId || s.name.trim().toLowerCase() == site.name.trim().toLowerCase())) {
        pList.add(site);
      }
    }
    _saveAssignmentsToDisk();
    if (_cachedProjects != null) {
      final idx = _cachedProjects!.indexWhere((p) =>
        p.id == projectId ||
        (projectName != null && p.name.trim().toLowerCase() == projectName.trim().toLowerCase())
      );
      if (idx != -1) {
        final updatedSites = List<ProjectSiteItem>.from(_cachedProjects![idx].sites);
        if (!updatedSites.any((s) => s.siteId == site.siteId || s.name.trim().toLowerCase() == site.name.trim().toLowerCase())) {
          updatedSites.add(site);
        }
        _cachedProjects![idx] = _cachedProjects![idx].copyWith(
          sites: updatedSites,
          sitesCount: updatedSites.length,
        );
      }
    }
    notifyDataChanged(projects: true, sites: true);
  }

  static void removeSiteFromProject(String projectId, String siteId, {String? siteName, String? projectName}) {
    _ensureDiskLoaded();

    // 1. Determine siteName if not passed
    String? nameToRemove = siteName;
    if (nameToRemove == null && _projectSitesMap[projectId] != null) {
      final found = _projectSitesMap[projectId]!.where((s) => s.siteId == siteId).firstOrNull;
      nameToRemove = found?.name;
    }

    _projectSitesMap[projectId]?.removeWhere((s) => s.siteId == siteId || (nameToRemove != null && s.name.trim().toLowerCase() == nameToRemove.trim().toLowerCase()));

    if (projectName != null && projectName.trim().isNotEmpty) {
      final key = projectName.trim().toLowerCase();
      _projectSitesMap[key]?.removeWhere((s) => s.siteId == siteId || (nameToRemove != null && s.name.trim().toLowerCase() == nameToRemove.trim().toLowerCase()));
    }
    if (nameToRemove == null && _cachedProjects != null) {
      final p = _cachedProjects!.where((p) => p.id == projectId).firstOrNull;
      final found = p?.sites.where((s) => s.siteId == siteId).firstOrNull;
      nameToRemove = found?.name;
    }

    // 2. Remove site from _projectSitesMap
    _projectSitesMap[projectId]?.removeWhere((s) =>
        s.siteId == siteId ||
        (nameToRemove != null && s.name.trim().toLowerCase() == nameToRemove.trim().toLowerCase()));

    // 3. Remove site from _cachedProjects
    if (_cachedProjects != null) {
      final idx = _cachedProjects!.indexWhere((p) => p.id == projectId);
      if (idx != -1) {
        final updatedSites = List<ProjectSiteItem>.from(_cachedProjects![idx].sites)
          ..removeWhere((s) =>
              s.siteId == siteId ||
              (nameToRemove != null && s.name.trim().toLowerCase() == nameToRemove.trim().toLowerCase()));
        _cachedProjects![idx] = _cachedProjects![idx].copyWith(
          sites: updatedSites,
          sitesCount: updatedSites.length,
        );
      }
    }

    // 4. Remove this site from all users assigned to this project
    final prefix = '${projectId}_';
    for (final entry in _userProjectAssignedSites.entries) {
      if (entry.key.startsWith(prefix)) {
        entry.value.remove(siteId);
        if (nameToRemove != null) {
          entry.value.remove(nameToRemove);
          entry.value.removeWhere((val) => val.trim().toLowerCase() == nameToRemove!.trim().toLowerCase());
        }
      }
    }
    _userProjectAssignedSites.removeWhere((k, v) => k.startsWith(prefix) && v.isEmpty);

    // 5. Re-calculate remaining assigned users for this project
    final remainingUsers = <String>{};
    final currentProjectUsers = Set<String>.from(_projectAssignedUserIds[projectId] ?? <String>{});
    for (final uId in currentProjectUsers) {
      final userSites = getAssignedSitesForUserInProject(projectId, uId);
      if (userSites.isNotEmpty) {
        remainingUsers.add(uId);
      }
    }
    _projectAssignedUserIds[projectId] = remainingUsers;

    // 6. Update _cachedProjects with updated sites and usersCount
    if (_cachedProjects != null) {
      final idx = _cachedProjects!.indexWhere((p) => p.id == projectId);
      if (idx != -1) {
        _cachedProjects![idx] = _cachedProjects![idx].copyWith(
          usersCount: remainingUsers.length,
        );
      }
    }

    _saveAssignmentsToDisk();

    // 7. Update cached users' sitesCount and projectsCount immediately
    if (_cachedUsers != null) {
      for (int i = 0; i < _cachedUsers!.length; i++) {
        final u = _cachedUsers![i];
        final pCount = getAssignedProjectIdsForUser(u.id).length;
        final sCount = getAllAssignedSitesForUser(u.id).length;
        _cachedUsers![i] = u.copyWith(
          projectsCount: pCount,
          sitesCount: sCount,
        );
      }
    }

    // 8. Notify projects, users, AND sites
    notifyDataChanged(projects: true, users: true, sites: true);
  }

  static Future<Map<String, dynamic>> addSiteToProjectApi({
    required String projectId,
    required ProjectSiteItem site,
    String? token,
    String? projectName,
  }) async {
    ProjectSiteItem finalSite = site;
    try {
      final uri = Uri.parse('$baseUrl/projects/$projectId/sites');
      final res = await http.post(
        uri,
        headers: getHeaders(token),
        body: jsonEncode({
          if (site.siteId.isNotEmpty && !site.siteId.startsWith('site_'))
            'site_id': site.siteId,
          'name': site.name,
          'description': site.description,
        }),
      ).timeout(const Duration(seconds: 7));

      if (res.statusCode == 200 || res.statusCode == 201) {
        final decoded = jsonDecode(res.body);
        final data = decoded['data'] ?? decoded;
        if (data is Map) {
          finalSite = ProjectSiteItem.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      debugPrint('addSiteToProjectApi error: $e');
    }

    addSiteToProject(projectId, finalSite, projectName: projectName);
    return {'success': true, 'data': finalSite};
  }

  static Future<Map<String, dynamic>> removeSiteFromProjectApi({
    required String projectId,
    required String siteId,
    String? siteName,
    String? projectName,
    String? token,
  }) async {
    removeSiteFromProject(projectId, siteId, siteName: siteName, projectName: projectName);
    try {
      final uri = Uri.parse('$baseUrl/projects/$projectId/sites/$siteId');
      final res = await http.delete(
        uri,
        headers: getHeaders(token),
      ).timeout(const Duration(seconds: 7));

      if (res.statusCode == 200 || res.statusCode == 204) {
        return {'success': true};
      }
    } catch (e) {
      debugPrint('removeSiteFromProjectApi error: $e');
    }
    return {'success': true};
  }

  static Future<List<ProjectSiteItem>> fetchSitesForProjectApi({
    required String projectId,
    String? token,
    String? projectName,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/projects/$projectId/sites');
      final res = await http.get(
        uri,
        headers: getHeaders(token),
      ).timeout(const Duration(seconds: 7));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final list = (decoded is Map ? decoded['data'] : decoded) as List?;
        if (list != null) {
          final items = list
              .whereType<Map>()
              .map((e) => ProjectSiteItem.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _projectSitesMap[projectId] = items;
          if (projectName != null && projectName.trim().isNotEmpty) {
            _projectSitesMap[projectName.trim().toLowerCase()] = items;
          }
          _saveAssignmentsToDisk();
          return items;
        }
      }
    } catch (e) {
      debugPrint('fetchSitesForProjectApi error: $e');
    }
    return getSitesForProject(projectId, projectName) ?? [];
  }

  static List<UserModel>? _cachedUsers;
  static List<UserModel> get cachedUsersList => _cachedUsers ?? initialUsers;
  static List<SubcontractorModel>? _cachedSubcons;
  static List<SubcontractorModel>? get cachedSubcons => _cachedSubcons;
  static List<RoleModel>? _cachedRoles;
  static List<RoleModel>? get cachedRoles => _cachedRoles;

  static List<ProjectModel>? get cachedProjects => _cachedProjects;
  static bool get hasCachedProjects => _cachedProjects != null && _cachedProjects!.isNotEmpty;
  static List<SiteModel>? get cachedSites => _cachedSites;
  static bool get hasCachedSites => _cachedSites != null && _cachedSites!.isNotEmpty;

  /// Clear cached data (e.g. on logout)
  static void clearCache() {
    _cachedStats = null;
    _cachedProjects = null;
    _cachedSites = null;
    _cachedUsers = null;
    _cachedSubcons = null;
    _cachedRoles = null;
  }

  // -------------------------------------------------------------
  // DASHBOARD STATS
  // -------------------------------------------------------------
  static Future<DashboardStatsModel> fetchDashboardStats({
    String? token,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedStats != null) {
      return _cachedStats!;
    }

    int projCount = 0;
    int sitesCount = 0;
    int usersCount = 0;
    int subconsCount = 0;

    // Parallel fetch for lightning-fast refresh
    final results = await Future.wait([
      // 1. Projects count
      _get(
        Uri.parse('$baseUrl/projects/list?page=1&limit=1'),
        token: token,
        timeout: const Duration(seconds: 4),
      ).then<int>((pRes) {
        if (pRes.statusCode == 200) {
          final decoded = jsonDecode(pRes.body);
          if (decoded is Map<String, dynamic>) {
            return (decoded['pagination']?['total'] ??
                (decoded['projects'] as List?)?.length ??
                0) as int;
          }
        }
        return 0;
      }).catchError((_) => 0),

      // 2. Sites count (directly based on live sites in DB)
      fetchSites(token: token, forceRefresh: forceRefresh)
          .then<int>((sList) => sList.length)
          .catchError((_) => 0),

      // 3. Live users count
      fetchUsers(token: token, forceRefresh: forceRefresh)
          .then<int>((uList) => uList.length)
          .catchError((_) => 0),

      // 4. Subcons count
      fetchSubcontractors(token: token, forceRefresh: forceRefresh)
          .then<int>((sList) => sList.length)
          .catchError((_) => 0),
    ]);

    projCount = results[0];
    sitesCount = results[1];
    usersCount = results[2];
    subconsCount = results[3];

    _cachedStats = DashboardStatsModel(
      projectsCount: projCount,
      sitesCount: sitesCount,
      usersCount: usersCount,
      subconsCount: subconsCount,
    );

    return _cachedStats!;
  }

  // -------------------------------------------------------------
  // SITES MODULE (/api/v1/sites)
  // Protected endpoints (Bearer token required)
  // -------------------------------------------------------------

  /// GET /api/v1/sites/list?page=&limit=&search=&sortBy=&sortOrder=
  static Future<List<SiteModel>> fetchSites({
    String? token,
    int page = 1,
    int limit = 50,
    String? search,
    String sortBy = 'created_at',
    String sortOrder = 'desc',
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedSites != null && (search == null || search.isEmpty)) {
      return _cachedSites!;
    }

    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      'sortBy': sortBy,
      'sortOrder': sortOrder,
    };
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final uri = Uri.parse('$baseUrl/sites/list').replace(queryParameters: queryParams);

    try {
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map) {
          list = decoded['data'] ?? decoded['sites'] ?? [];
        }
        final sites = list
            .whereType<Map>()
            .map((item) => SiteModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        if (search == null || search.isEmpty) {
          _cachedSites = sites;
        }
        return sites;
      }
    } catch (_) {}

    return _cachedSites ?? [];
  }

  /// GET /api/v1/sites/:id
  static Future<SiteModel?> getSiteById({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/sites/$id'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> ? (decoded['data'] ?? decoded) : null;
        if (data != null && data is Map<String, dynamic>) {
          return SiteModel.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  /// POST /api/v1/sites
  /// Body: { "name": "...", "description": "..." }
  static Future<Map<String, dynamic>> createSite({
    required String name,
    required String description,
    String? token,
  }) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/sites'),
        token: token,
        body: jsonEncode({
          'name': name.trim(),
          'description': description.trim(),
        }),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        final siteData = decoded['data'] ?? decoded;
        final site = SiteModel.fromJson(Map<String, dynamic>.from(siteData));
        _cachedSites?.insert(0, site);
        notifyDataChanged(sites: true);
        return {
          'success': true,
          'message': 'Site created successfully',
          'data': site,
        };
      } else {
        // Fallback: If site name already exists in backend DB, retrieve it
        try {
          final existingSites = await fetchSites(token: token);
          final match = existingSites.where((s) => s.name.trim().toLowerCase() == name.trim().toLowerCase()).firstOrNull;
          if (match != null) {
            return {
              'success': true,
              'message': 'Site already exists',
              'data': match,
            };
          }
        } catch (_) {}
        return {
          'success': false,
          'message': 'Unable to create site. Please try again.',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to create site. Please check connection.',
      };
    }
  }

  /// PUT /api/v1/sites/:id
  static Future<Map<String, dynamic>> updateSite({
    required String id,
    String? name,
    String? description,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name.trim();
      if (description != null) body['description'] = description.trim();

      final response = await _put(
        Uri.parse('$baseUrl/sites/$id'),
        token: token,
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final siteData = decoded['data'] ?? body;
        final updatedSite = SiteModel.fromJson(Map<String, dynamic>.from(siteData));

        if (_cachedSites != null) {
          final idx = _cachedSites!.indexWhere((s) => s.siteId == id);
          if (idx != -1) {
            _cachedSites![idx] = updatedSite;
          }
        }
        notifyDataChanged(sites: true);

        return {
          'success': true,
          'message': 'Site updated successfully',
          'data': updatedSite,
        };
      } else {
        return {
          'success': false,
          'message': 'Unable to update site. Please try again.',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to update site. Please check connection.',
      };
    }
  }

  /// DELETE /api/v1/sites/:id
  static Future<Map<String, dynamic>> deleteSite({
    required String id,
    String? token,
  }) async {
    _cachedStats = null;
    try {
      final response = await _delete(
        Uri.parse('$baseUrl/sites/$id'),
        token: token,
      );

      final isSuccessCode = response.statusCode == 200 || response.statusCode == 204;
      bool isSuccessBody = false;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['success'] == true) {
          isSuccessBody = true;
        }
      } catch (_) {}

      if (isSuccessCode || isSuccessBody || response.statusCode == 404) {
        _cachedSites?.removeWhere((s) => s.siteId == id);
        final pIds = _projectSitesMap.keys.toList();
        for (final pId in pIds) {
          removeSiteFromProject(pId, id);
        }
        _saveAssignmentsToDisk();
        notifyDataChanged(projects: true, users: true, sites: true);
        return {
          'success': true,
          'message': 'Site deleted successfully',
        };
      } else {
        // Double check against live DB in case backend processed deletion
        final checkSites = await fetchSites(token: token, forceRefresh: true);
        if (!checkSites.any((s) => s.siteId == id)) {
          _cachedSites?.removeWhere((s) => s.siteId == id);
          final pIds = _projectSitesMap.keys.toList();
          for (final pId in pIds) {
            removeSiteFromProject(pId, id);
          }
          _saveAssignmentsToDisk();
          notifyDataChanged(projects: true, users: true, sites: true);
          return {
            'success': true,
            'message': 'Site deleted successfully',
          };
        }
        String errorMsg = 'Unable to remove site. Please try again.';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['error'] != null) {
            errorMsg = decoded['error'].toString();
          }
        } catch (_) {}
        return {
          'success': false,
          'message': errorMsg,
        };
      }
    } catch (_) {
      // Even on exception (e.g. Wi-Fi timeout), verify if DB actually deleted it
      try {
        final checkSites = await fetchSites(token: token, forceRefresh: true);
        if (!checkSites.any((s) => s.siteId == id)) {
          _cachedSites?.removeWhere((s) => s.siteId == id);
          final pIds = _projectSitesMap.keys.toList();
          for (final pId in pIds) {
            removeSiteFromProject(pId, id);
          }
          _saveAssignmentsToDisk();
          notifyDataChanged(projects: true, users: true, sites: true);
          return {
            'success': true,
            'message': 'Site deleted successfully',
          };
        }
      } catch (_) {}
      return {
        'success': false,
        'message': 'Unable to remove site. Please check connection.',
      };
    }
  }

  /// GET /api/v1/sites/stats
  static Future<Map<String, dynamic>?> fetchSiteStats({
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/sites/stats'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        return decoded is Map<String, dynamic> ? (decoded['data'] ?? decoded) : null;
      }
    } catch (_) {}
    return null;
  }

  // -------------------------------------------------------------
  // PROJECTS MODULE (/api/v1/projects)
  // GET: optional auth | POST, PUT, DELETE: strictly protected
  // -------------------------------------------------------------

  /// GET /api/v1/projects/list
  static Future<List<ProjectModel>> fetchProjects({
    String? token,
    int page = 1,
    int limit = 50,
    String? search,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedProjects != null && (search == null || search.isEmpty)) {
      return _cachedProjects!;
    }

    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
    };
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }

    final uri = Uri.parse('$baseUrl/projects/list').replace(queryParameters: queryParams);

    try {
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map<String, dynamic>) {
          list = decoded['data'] ?? decoded['projects'] ?? [];
        }
        // Ensure master sites are loaded for auto-association
        if (_cachedSites == null || _cachedSites!.isEmpty) {
          try {
            await fetchSites(token: token);
          } catch (_) {}
        }

        final projects = list
            .whereType<Map>()
            .map((item) {
              var p = ProjectModel.fromJson(Map<String, dynamic>.from(item));
              final overrideStatus = getProjectStatus(p.id);
              if (overrideStatus != null && overrideStatus.isNotEmpty) {
                p = p.copyWith(status: overrideStatus);
              }
              final assigned = getAssignedUserIdsForProject(p.id);

              // Use API/DB sites directly as the single source of truth
              final dbSites = p.sites;
              _projectSitesMap[p.id] = List<ProjectSiteItem>.from(dbSites);
              if (p.name.trim().isNotEmpty) {
                _projectSitesMap[p.name.trim().toLowerCase()] = List<ProjectSiteItem>.from(dbSites);
              }

              return p.copyWith(
                sites: dbSites,
                sitesCount: dbSites.length,
                usersCount: assigned.length,
              );
            })
            .toList();
        _saveAssignmentsToDisk();

        if (search == null || search.isEmpty) {
          _cachedProjects = projects;
        }
        return projects;
      }
    } catch (_) {}

    return _cachedProjects ?? [];
  }

  /// GET /api/v1/projects/:id
  static Future<ProjectModel?> getProjectById({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/projects/$id'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded is Map<String, dynamic> ? (decoded['data'] ?? decoded) : null;
        if (data != null && data is Map<String, dynamic>) {
          return ProjectModel.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  /// POST /api/v1/projects
  static Future<Map<String, dynamic>> createProject({
    required String projectName,
    required String projectCode,
    required String client,
    required String riskLevel,
    String? description,
    String status = 'active',
    DateTime? startDate,
    DateTime? endDate,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'project_name': projectName.trim(),
        'project_code': projectCode.trim(),
        'client': client.trim(),
        'risk_level': riskLevel.toLowerCase(),
        'status': status,
      };
      if (description != null && description.trim().isNotEmpty) {
        body['description'] = description.trim();
      } else {
        body['description'] = 'Comprehensive safety and risk evaluation project';
      }
      if (startDate != null) {
        body['start_date'] = startDate.toIso8601String().split('T')[0];
      }
      if (endDate != null) {
        body['end_date'] = endDate.toIso8601String().split('T')[0];
      }

      final response = await _post(
        Uri.parse('$baseUrl/projects'),
        token: token,
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        final projectData = decoded['data'] ?? decoded;
        final project = ProjectModel.fromJson(Map<String, dynamic>.from(projectData));
        _cachedProjects?.insert(0, project);
        notifyDataChanged(projects: true);
        return {
          'success': true,
          'message': 'Project created successfully',
          'data': project,
        };
      } else {
        return {
          'success': false,
          'message': 'Unable to create project. Please try again.',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to create project. Please check connection.',
      };
    }
  }

  /// PUT /api/v1/projects/:id
  static Future<Map<String, dynamic>> updateProject({
    required String id,
    String? projectName,
    String? projectCode,
    String? client,
    String? riskLevel,
    String? description,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (projectName != null) body['project_name'] = projectName.trim();
      if (projectCode != null) body['project_code'] = projectCode.trim();
      if (client != null) body['client'] = client.trim();
      if (riskLevel != null) body['risk_level'] = riskLevel.toLowerCase();
      if (description != null) body['description'] = description.trim();
      if (status != null) {
        body['status'] = status;
        setProjectStatus(id, status);
      }
      if (startDate != null) body['start_date'] = startDate.toIso8601String().split('T')[0];
      if (endDate != null) body['end_date'] = endDate.toIso8601String().split('T')[0];

      final response = await _put(
        Uri.parse('$baseUrl/projects/$id'),
        token: token,
        body: jsonEncode(body),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final projectData = decoded['data'] ?? body;
        final updatedProject = ProjectModel.fromJson(Map<String, dynamic>.from(projectData));

        if (_cachedProjects != null) {
          final idx = _cachedProjects!.indexWhere((p) => p.id == id);
          if (idx != -1) {
            _cachedProjects![idx] = updatedProject;
          }
        }
        notifyDataChanged(projects: true);

        return {
          'success': true,
          'message': 'Project updated successfully',
          'data': updatedProject,
        };
      } else {
        return {
          'success': false,
          'message': 'Unable to update project. Please try again.',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to update project. Please check connection.',
      };
    }
  }

  /// Clean up all associations, sites and user assignments when a project is deleted
  static void onProjectDeleted(String projectId) {
    _ensureDiskLoaded();
    _projectAssignedUserIds.remove(projectId);
    _projectSitesMap.remove(projectId);
    _projectStatuses.remove(projectId);

    // Remove any user site assignments tied to this project
    final prefix = '${projectId}_';
    _userProjectAssignedSites.removeWhere((k, _) => k.startsWith(prefix));

    _saveAssignmentsToDisk();

    // Re-calculate all users' projectsCount & sitesCount immediately
    if (_cachedUsers != null) {
      for (int i = 0; i < _cachedUsers!.length; i++) {
        final u = _cachedUsers![i];
        final pCount = getAssignedProjectIdsForUser(u.id).length;
        final sCount = getAllAssignedSitesForUser(u.id).length;
        _cachedUsers![i] = u.copyWith(
          projectsCount: pCount,
          sitesCount: sCount,
        );
      }
    }

    notifyDataChanged(projects: true, users: true, sites: true);
  }

  /// DELETE /api/v1/projects/:id
  static Future<Map<String, dynamic>> deleteProject({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _delete(
        Uri.parse('$baseUrl/projects/$id'),
        token: token,
      );

      if (response.statusCode == 200) {
        _cachedProjects?.removeWhere((p) => p.id == id);
        onProjectDeleted(id);
        return {
          'success': true,
          'message': 'Project deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': 'Unable to delete project. Please try again.',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to delete project. Please check connection.',
      };
    }
  }

  /// GET /api/v1/projects/stats
  static Future<Map<String, dynamic>?> fetchProjectStats({
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/projects/stats'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        return decoded is Map<String, dynamic> ? (decoded['data'] ?? decoded) : null;
      }
    } catch (_) {}
    return null;
  }

  // -------------------------------------------------------------
  // USERS MODULE (/api/v1/users)
  // -------------------------------------------------------------

  /// GET /api/v1/users/list?page=&limit=&search=&employer=&role=&sortBy=&sortOrder=
  static Future<List<UserModel>> fetchUsers({
    String? token,
    bool forceRefresh = false,
    int page = 1,
    int limit = 100,
    String? search,
    String? employer,
    String? role,
    String sortBy = 'created_at',
    String sortOrder = 'DESC',
  }) async {
    final hasFilters = (search != null && search.isNotEmpty) ||
        (employer != null && employer.isNotEmpty) ||
        (role != null && role.isNotEmpty);

    if (!forceRefresh && !hasFilters && _cachedUsers != null) {
      return _cachedUsers!;
    }

    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        'sortBy': sortBy,
        'sortOrder': sortOrder,
      };
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (employer != null && employer.isNotEmpty) queryParams['employer'] = employer;
      if (role != null && role.isNotEmpty && role.toLowerCase() != 'all') {
        queryParams['role'] = role;
      }

      final uri = Uri.parse('$baseUrl/users/list').replace(queryParameters: queryParams);
      var response = await _get(
        uri,
        token: token,
        timeout: const Duration(seconds: 4),
      );

      // Fallback to /users if /users/list returns 404
      if (response.statusCode == 404) {
        response = await _get(
          Uri.parse('$baseUrl/users'),
          token: token,
          timeout: const Duration(seconds: 4),
        );
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map) {
          list = decoded['data'] ?? decoded['users'] ?? [];
        }
        final users = list
            .whereType<Map>()
            .map((item) {
              final u = UserModel.fromJson(Map<String, dynamic>.from(item));
              final pCount = getAssignedProjectIdsForUser(u.id).length;
              final sCount = getAllAssignedSitesForUser(u.id).length;
              return u.copyWith(
                projectsCount: pCount,
                sitesCount: sCount,
              );
            })
            .where((u) => u.isJobUser)
            .toList();

        if (!hasFilters) {
          _cachedUsers = users;
          sanitizeAssignedUsers(users.map((u) => u.id).toList());
        }
        return users;
      }
    } catch (_) {}

    return _cachedUsers ?? const [];
  }

  /// PUT /api/v1/users/:id - update role only
  static Future<Map<String, dynamic>> updateUserRole({
    required String id,
    required String role,
    String? token,
  }) async {
    return updateUser(
      id: id,
      role: role.trim(),
      token: token,
    );
  }

  /// GET /api/v1/users/stats
  static Future<Map<String, dynamic>?> fetchUserStats({String? token}) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/users/stats'),
        token: token,
        timeout: const Duration(seconds: 8),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded['data'] is Map<String, dynamic>
              ? Map<String, dynamic>.from(decoded['data'])
              : decoded;
        }
      }
    } catch (_) {}
    return null;
  }

  /// GET /api/v1/users/:id
  static Future<UserModel?> getUserById({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/users/$id'),
        token: token,
        timeout: const Duration(seconds: 8),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded['data'] ?? decoded;
        if (data is Map<String, dynamic>) {
          return UserModel.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  /// POST /api/v1/users
  static Future<Map<String, dynamic>> createUser({
    required String name,
    required String email,
    String employer = 'Internal',
    String? role,
    String? employeeCode,
    String? username,
    String? password,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'name': name,
        'email': email,
        'employer': employer,
      };
      if (role != null && role.isNotEmpty) body['role'] = role;
      if (employeeCode != null && employeeCode.isNotEmpty) {
        body['employee_code'] = employeeCode;
        body['user_code'] = employeeCode;
      }
      if (username != null && username.isNotEmpty) body['username'] = username;
      if (password != null && password.isNotEmpty) body['password'] = password;

      final response = await _post(
        Uri.parse('$baseUrl/users'),
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 12),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final userData = decoded['data'] ?? decoded;
        final rawUserMap = Map<String, dynamic>.from(userData);
        if (rawUserMap['name'] == null || rawUserMap['name'].toString().trim().isEmpty) {
          rawUserMap['name'] = name;
        }
        if (rawUserMap['role'] == null || rawUserMap['role'].toString().trim().isEmpty) {
          rawUserMap['role'] = role ?? 'User';
        }
        final user = UserModel.fromJson(rawUserMap);
        if (_cachedUsers != null) {
          _cachedUsers!.removeWhere((u) => u.id == user.id || (u.email != null && u.email!.toLowerCase() == user.email?.toLowerCase()));
          _cachedUsers!.insert(0, user);
        }
        usersUpdatedNotifier.value++;
        notifyDataChanged(users: true, subcons: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'User created successfully',
          'data': user,
        };
      } else {
        String errMsg = 'Failed to create user';
        if (decoded is Map<String, dynamic>) {
          if (decoded['details'] is List && (decoded['details'] as List).isNotEmpty) {
            errMsg = (decoded['details'] as List).join('\n');
          } else if (decoded['error'] != null) {
            errMsg = decoded['error'].toString();
          } else if (decoded['message'] != null) {
            errMsg = decoded['message'].toString();
          }
        }
        return {
          'success': false,
          'message': errMsg,
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to connect to server. Please check your network.',
      };
    }
  }

  /// PUT /api/v1/users/:id
  static Future<Map<String, dynamic>> updateUser({
    required String id,
    String? name,
    String? employer,
    String? role,
    bool? isActive,
    String? employeeCode,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (name != null) body['name'] = name;
      if (employer != null) body['employer'] = employer;
      if (role != null) body['role'] = role;
      if (isActive != null) body['is_active'] = isActive;
      if (employeeCode != null) body['employee_code'] = employeeCode;

      final response = await _put(
        Uri.parse('$baseUrl/users/$id'),
        body: body,
        token: token,
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final userData = decoded['data'] ?? body;
        final updatedUser = UserModel.fromJson(Map<String, dynamic>.from(userData));
        if (_cachedUsers != null) {
          final idx = _cachedUsers!.indexWhere((u) => u.id == id);
          if (idx != -1) {
            _cachedUsers![idx] = updatedUser;
          }
        }
        usersUpdatedNotifier.value++;
        return {
          'success': true,
          'message': decoded['message'] ?? 'User updated successfully',
          'data': updatedUser,
        };
      } else {
        return {
          'success': false,
          'message': decoded['error'] ?? decoded['message'] ?? 'Failed to update user',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to update user. Please check your network.',
      };
    }
  }

  /// DELETE /api/v1/users/:id
  static Future<Map<String, dynamic>> deleteUser({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _delete(
        Uri.parse('$baseUrl/users/$id'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 204) {
        onUserDeleted(id);
        return {
          'success': true,
          'message': decoded is Map ? (decoded['message'] ?? 'User deleted successfully') : 'User deleted successfully',
        };
      } else {
        // Fallback cleanup even if server reports error/404
        onUserDeleted(id);
        return {
          'success': false,
          'message': decoded is Map ? (decoded['error'] ?? decoded['message'] ?? 'Failed to delete user') : 'Failed to delete user',
        };
      }
    } catch (e) {
      // Local fallback in case network error/offline
      onUserDeleted(id);
      return {
        'success': true,
        'message': 'User deleted locally.',
      };
    }
  }

  // -------------------------------------------------------------
  // SUBCONTRACTORS MODULE (/api/v1/subcons)
  // -------------------------------------------------------------

  /// GET /api/v1/subcons/list?page=&limit=&search=&sortBy=&sortOrder=
  static Future<List<SubcontractorModel>> fetchSubcontractors({
    String? token,
    bool forceRefresh = false,
    String? search,
    int page = 1,
    int limit = 100,
    String sortBy = 'created_at',
    String sortOrder = 'DESC',
  }) async {
    final hasSearch = search != null && search.trim().isNotEmpty;
    if (!forceRefresh && !hasSearch && _cachedSubcons != null) {
      return _cachedSubcons!;
    }

    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        'sortBy': sortBy,
        'sortOrder': sortOrder,
      };
      if (hasSearch) queryParams['search'] = search.trim();

      final uri = Uri.parse('$baseUrl/subcons/list').replace(queryParameters: queryParams);
      var response = await _get(
        uri,
        token: token,
        timeout: const Duration(seconds: 4),
      );

      // Fallback to /subcons or /subcontractors if 404
      if (response.statusCode == 404) {
        response = await _get(
          Uri.parse('$baseUrl/subcons'),
          token: token,
          timeout: const Duration(seconds: 4),
        );
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map) {
          list = decoded['data'] ?? decoded['subcontractors'] ?? decoded['subcons'] ?? [];
        }
        final parsed = list
            .whereType<Map>()
            .map((item) => SubcontractorModel.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        if (!hasSearch) {
          _cachedSubcons = parsed;
        }
        return parsed;
      }
    } catch (_) {}

    return _cachedSubcons ?? [];
  }

  /// POST /api/v1/subcons
  static Future<Map<String, dynamic>> createSubcontractor({
    required String companyName,
    String? userCode,
    String? uen,
    required String trade,
    String bizSafeLevel = 'Level 3',
    String status = 'Active',
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'company_name': companyName.trim(),
        'trade': trade.trim(),
        'bizsafe_level': bizSafeLevel.trim(),
        'status': status.trim(),
      };
      if (userCode != null && userCode.trim().isNotEmpty) {
        body['user_code'] = userCode.trim();
      }
      if (uen != null && uen.trim().isNotEmpty) {
        body['uen'] = uen.trim();
      }

      final response = await _post(
        Uri.parse('$baseUrl/subcons'),
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 8),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = decoded['data'] ?? decoded;
        final subcon = SubcontractorModel.fromJson(Map<String, dynamic>.from(data));
        _cachedSubcons ??= [];
        _cachedSubcons!.insert(0, subcon);
        notifyDataChanged(subcons: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Subcontractor created successfully',
          'data': subcon,
        };
      } else {
        String msg = 'Failed to create subcontractor';
        if (decoded is Map<String, dynamic>) {
          msg = decoded['error'] ?? decoded['message'] ?? msg;
          if (decoded['details'] is List && (decoded['details'] as List).isNotEmpty) {
            msg = (decoded['details'] as List).first.toString();
          }
        }
        return {
          'success': false,
          'message': msg,
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to connect to server. Please check connection.',
      };
    }
  }

  /// PUT /api/v1/subcons/:id
  static Future<Map<String, dynamic>> updateSubcontractor({
    required String id,
    String? companyName,
    String? uen,
    String? trade,
    String? bizSafeLevel,
    String? status,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (companyName != null) body['company_name'] = companyName.trim();
      if (uen != null) body['uen'] = uen.trim();
      if (trade != null) body['trade'] = trade.trim();
      if (bizSafeLevel != null) body['bizsafe_level'] = bizSafeLevel.trim();
      if (status != null) body['status'] = status.trim();

      final response = await _put(
        Uri.parse('$baseUrl/subcons/$id'),
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 8),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = decoded['data'] ?? body;
        final updated = SubcontractorModel.fromJson(Map<String, dynamic>.from(data));
        if (_cachedSubcons != null) {
          final idx = _cachedSubcons!.indexWhere((s) => s.id == id);
          if (idx != -1) {
            _cachedSubcons![idx] = updated;
          }
        }
        notifyDataChanged(subcons: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Subcontractor updated successfully',
          'data': updated,
        };
      } else {
        return {
          'success': false,
          'message': decoded['error'] ?? decoded['message'] ?? 'Failed to update subcontractor',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to update subcontractor. Please check connection.',
      };
    }
  }

  /// DELETE /api/v1/subcons/:id
  static Future<Map<String, dynamic>> deleteSubcontractor({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _delete(
        Uri.parse('$baseUrl/subcons/$id'),
        token: token,
        timeout: const Duration(seconds: 8),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        _cachedSubcons?.removeWhere((s) => s.id == id);
        notifyDataChanged(subcons: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Subcontractor deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': decoded['error'] ?? decoded['message'] ?? 'Failed to delete subcontractor',
        };
      }
    } catch (_) {
      return {
        'success': false,
        'message': 'Unable to delete subcontractor. Please check connection.',
      };
    }
  }

  /// GET /api/v1/subcons/stats
  static Future<Map<String, dynamic>> fetchSubcontractorStats({String? token}) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/subcons/stats'),
        token: token,
        timeout: const Duration(seconds: 4),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
    } catch (_) {}
    return {
      'totalSubcons': _cachedSubcons?.length ?? 0,
      'activeSubcons': _cachedSubcons?.where((s) => s.status.toLowerCase() == 'active').length ?? 0,
      'inactiveSubcons': _cachedSubcons?.where((s) => s.status.toLowerCase() != 'active').length ?? 0,
    };
  }

  // -------------------------------------------------------------
  // ROLES MODULE (/api/v1/roles)
  // -------------------------------------------------------------

  /// GET /api/v1/roles/list
  static Future<List<RoleModel>> fetchRoles({
    String? token,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _cachedRoles != null) {
      return _cachedRoles!;
    }

    try {
      final response = await _get(
        Uri.parse('$baseUrl/roles/list'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> list = [];
        if (decoded is List) {
          list = decoded;
        } else if (decoded is Map) {
          list = decoded['data'] ?? decoded['roles'] ?? [];
        }
        final roles = list
            .whereType<Map>()
            .map((item) => RoleModel.fromJson(Map<String, dynamic>.from(item)))
            .where((r) {
              final name = r.roleName.trim().toLowerCase();
              return !name.contains('superadmin') && !name.contains('super admin');
            })
            .toList();

        _cachedRoles = roles;
        return roles;
      }
    } catch (_) {}

    return _cachedRoles ?? [];
  }

  /// POST /api/v1/roles
  static Future<Map<String, dynamic>> createRole({
    required String roleName,
    String? description,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'role_name': roleName.trim(),
      };
      if (description != null && description.trim().isNotEmpty) {
        body['description'] = description.trim();
      }

      final response = await _post(
        Uri.parse('$baseUrl/roles'),
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = decoded['data'] ?? decoded;
        final rawMap = Map<String, dynamic>.from(data);
        if (rawMap['role_name'] == null || rawMap['role_name'].toString().trim().isEmpty) {
          rawMap['role_name'] = roleName.trim();
        }
        final newRole = RoleModel.fromJson(rawMap);
        _cachedRoles ??= [];
        if (!_cachedRoles!.any((r) => r.roleName.toLowerCase() == newRole.roleName.toLowerCase())) {
          _cachedRoles!.add(newRole);
        }
        notifyDataChanged(roles: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Role created successfully',
          'data': newRole,
        };
      } else {
        String msg = 'Failed to create role';
        if (decoded is Map<String, dynamic>) {
          msg = decoded['error'] ?? decoded['message'] ?? msg;
        }
        return {
          'success': false,
          'message': msg,
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to connect to server. Please check your network.',
      };
    }
  }

  /// GET /api/v1/roles/:id
  static Future<RoleModel?> getRoleById({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _get(
        Uri.parse('$baseUrl/roles/$id'),
        token: token,
        timeout: const Duration(seconds: 8),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final data = decoded['data'] ?? decoded;
        if (data is Map<String, dynamic>) {
          return RoleModel.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  /// PUT /api/v1/roles/:id
  static Future<Map<String, dynamic>> updateRole({
    required String id,
    required String roleName,
    String? description,
    String? token,
  }) async {
    try {
      final body = <String, dynamic>{
        'role_name': roleName.trim(),
      };
      if (description != null) {
        body['description'] = description.trim();
      }

      final response = await _put(
        Uri.parse('$baseUrl/roles/$id'),
        body: jsonEncode(body),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = decoded['data'] ?? body;
        final updatedRole = RoleModel.fromJson(Map<String, dynamic>.from(data));
        if (_cachedRoles != null) {
          final idx = _cachedRoles!.indexWhere((r) => r.roleId == id);
          if (idx != -1) {
            _cachedRoles![idx] = updatedRole;
          }
        }
        notifyDataChanged(roles: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Role updated successfully',
          'data': updatedRole,
        };
      } else {
        return {
          'success': false,
          'message': decoded['error'] ?? decoded['message'] ?? 'Failed to update role',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to update role. Please check your network.',
      };
    }
  }

  /// DELETE /api/v1/roles/:id
  static Future<Map<String, dynamic>> deleteRole({
    required String id,
    String? token,
  }) async {
    try {
      final response = await _delete(
        Uri.parse('$baseUrl/roles/$id'),
        token: token,
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        _cachedRoles?.removeWhere((r) => r.roleId == id);
        notifyDataChanged(roles: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Role deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': decoded['error'] ?? decoded['message'] ?? 'Failed to delete role',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Unable to delete role. Please check your network.',
      };
    }
  }

  // ==========================================================
  // MASTER DOCUMENT TYPES API METHODS (Node.js backend)
  // ==========================================================

  /// GET /api/v1/document-types
  static Future<List<String>> fetchMasterDocumentTypes({String? token}) async {
    _ensureDiskLoaded();
    try {
      final response = await _get(Uri.parse('$baseUrl/document-types'), token: token);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] is List) {
          final list = <String>[];
          _docTypeNameToId.clear();
          for (final item in (decoded['data'] as List)) {
            final name = item['name']?.toString().trim() ?? '';
            final id = item['id']?.toString() ?? '';
            if (name.isNotEmpty) {
              list.add(name);
              if (id.isNotEmpty) {
                _docTypeNameToId[name.toLowerCase()] = id;
              }
            }
          }
          if (list.isNotEmpty) {
            _masterDocumentTypes.clear();
            _masterDocumentTypes.addAll(list);
            _saveAssignmentsToDisk();
          }
        }
      }
    } catch (_) {}
    return masterDocumentTypes;
  }

  /// POST /api/v1/document-types
  static Future<bool> addMasterDocumentTypeOnline(String docType, {String? token}) async {
    final trimmed = docType.trim();
    if (trimmed.isEmpty) return false;
    addMasterDocumentType(trimmed);
    try {
      final response = await _post(
        Uri.parse('$baseUrl/document-types'),
        token: token,
        body: jsonEncode({'name': trimmed}),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final item = decoded['data'];
        if (item != null && item['id'] != null) {
          _docTypeNameToId[trimmed.toLowerCase()] = item['id'].toString();
        }
        return true;
      }
    } catch (_) {}
    return true;
  }

  /// DELETE /api/v1/document-types/:id
  static Future<bool> deleteMasterDocumentTypeOnline(String docType, {String? token}) async {
    final trimmed = docType.trim();
    final id = _docTypeNameToId[trimmed.toLowerCase()];
    deleteMasterDocumentType(trimmed);
    if (id != null && id.isNotEmpty) {
      try {
        final response = await _delete(
          Uri.parse('$baseUrl/document-types/$id'),
          token: token,
        );
        return response.statusCode == 200;
      } catch (_) {}
    }
    return true;
  }

  // ==========================================================
  // LETTER OF APPOINTMENT (LOA) API METHODS (Node.js backend)
  // ==========================================================

  /// GET /api/v1/loa
  static Future<List<Map<String, dynamic>>> fetchIssuedLoas({
    String? search,
    String? siteId,
    String? projectId,
    String? status,
    int page = 1,
    int limit = 50,
    String? token,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (search != null && search.trim().isNotEmpty) {
        queryParams['search'] = search.trim();
      }
      if (siteId != null && siteId.isNotEmpty) {
        queryParams['site_id'] = siteId;
      }
      if (projectId != null && projectId.isNotEmpty) {
        queryParams['project_id'] = projectId;
      }
      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status.toUpperCase();
      }

      final uri = Uri.parse('$baseUrl/loa').replace(queryParameters: queryParams);
      final response = await _get(uri, token: token);

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(
            (decoded['data'] as List).map((e) => Map<String, dynamic>.from(e)),
          );
        }
      }
    } catch (e) {
      debugPrint('Error fetching LOAs from backend: $e');
    }
    return [];
  }

  /// GET /api/v1/loa/:id
  static Future<Map<String, dynamic>?> fetchLoaById(String id, {String? token}) async {
    try {
      final response = await _get(Uri.parse('$baseUrl/loa/$id'), token: token);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] != null) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
    } catch (_) {}
    return null;
  }

  /// POST /api/v1/loa
  static Future<Map<String, dynamic>> issueLoa(Map<String, dynamic> payload, {String? token}) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/loa'),
        token: token,
        body: jsonEncode(payload),
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        loaNotifier.value++;
        notifyDataChanged(loa: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Letter of Appointment issued successfully',
          'data': decoded['data'],
        };
      } else {
        final err = decoded['error'] ?? decoded['message'] ?? 'Failed to issue Letter of Appointment';
        final details = decoded['details'] is List ? (decoded['details'] as List).join(', ') : null;
        return {
          'success': false,
          'error': details != null ? '$err: $details' : err.toString(),
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': 'Network connection error: $e',
      };
    }
  }

  /// PATCH /api/v1/loa/:id/status
  static Future<Map<String, dynamic>> updateLoaStatus(String loaId, String status, {String? token}) async {
    try {
      final response = await _patch(
        Uri.parse('$baseUrl/loa/$loaId/status'),
        token: token,
        body: jsonEncode({'status': status.toUpperCase()}),
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        loaNotifier.value++;
        notifyDataChanged(loa: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Status updated successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to update LOA status',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  // ==========================================
<<<<<<< HEAD
  // TOOLBOX MEETINGS (TBM)
  // ==========================================

  /// GET /api/v1/toolbox-meetings/radar-workers
  static Future<List<Map<String, dynamic>>> fetchRadarWorkers({
    double? latitude,
    double? longitude,
    double? radius,
=======
  // NEAR MISS REPORTING API (Live PostgreSQL)
  // ==========================================

  /// POST /api/v1/near-miss
  static Future<Map<String, dynamic>> submitNearMissReport(
    Map<String, dynamic> data, {
    String? token,
  }) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/near-miss'),
        token: token,
        body: jsonEncode(data),
        timeout: const Duration(seconds: 10),
      );

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        nearMissNotifier.value++;
        notifyDataChanged(nearMiss: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Near Miss report submitted successfully',
          'data': decoded['data'],
        };
      } else {
        final err = decoded['error'] ?? decoded['message'] ?? 'Failed to submit report';
        return {
          'success': false,
          'error': err.toString(),
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': 'Network connection error: $e',
      };
    }
  }

  /// GET /api/v1/near-miss/list
  static Future<Map<String, dynamic>> fetchNearMissReports({
    int page = 1,
    int limit = 30,
    String? projectId,
    String? siteId,
    String? status,
    String? search,
    String? token,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (projectId != null && projectId.isNotEmpty) queryParams['project_id'] = projectId;
      if (siteId != null && siteId.isNotEmpty) queryParams['site_id'] = siteId;
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (search != null && search.isNotEmpty) queryParams['search'] = search;

      final uri = Uri.parse('$baseUrl/near-miss/list').replace(queryParameters: queryParams);
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 && decoded['success'] == true) {
        final list = decoded['reports'] ?? decoded['data'] ?? [];
        return {
          'success': true,
          'data': list is List ? list : [],
          'total': decoded['total'] ?? (list is List ? list.length : 0),
          'pagination': decoded['pagination'] ?? {},
        };
      } else {
        return {
          'success': false,
          'error': decoded['error'] ?? 'Failed to load near miss reports',
          'data': [],
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': 'Network connection error: $e',
        'data': [],
      };
    }
  }

  /// GET /api/v1/near-miss/stats
  static Future<Map<String, dynamic>> fetchNearMissStats({String? token}) async {
    try {
      final uri = Uri.parse('$baseUrl/near-miss/stats');
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 6));
      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 && decoded['success'] == true) {
        return {
          'success': true,
          'data': decoded['data'] ?? {},
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to load stats',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// PATCH /api/v1/near-miss/:id/status
  static Future<Map<String, dynamic>> updateNearMissStatus(
    String id, {
    required String status,
    String? assignedTo,
    String? immediateAction,
    String? token,
  }) async {
    try {
      final payload = <String, dynamic>{
        'status': status.toUpperCase(),
      };
      if (assignedTo != null) payload['assigned_to'] = assignedTo;
      if (immediateAction != null) payload['immediate_action_taken'] = immediateAction;

      final uri = Uri.parse('$baseUrl/near-miss/$id/status');
      final response = await _patch(uri, token: token, body: jsonEncode(payload));
      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200) {
        nearMissNotifier.value++;
        notifyDataChanged(nearMiss: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Status updated successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to update status',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// GET /api/v1/near-miss/metadata (100% Dynamic Categories & Causes)
  static Future<Map<String, dynamic>> fetchNearMissMetadata({String? token}) async {
    try {
      final uri = Uri.parse('$baseUrl/near-miss/metadata');
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 6));
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded['success'] == true) {
        return {
          'success': true,
          'data': decoded['data'] ?? {},
        };
      }
      return {'success': false, 'error': decoded['error'] ?? 'Failed to load metadata'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// POST /api/v1/near-miss/ai-classify (100% Google Gemini AI Multimodal Vision & Text Auto-Classification)
  static Future<Map<String, dynamic>> aiClassifyNearMiss({
    String? text,
    String? imageBase64,
    String? mimeType,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/near-miss/ai-classify');
      final payload = <String, dynamic>{};
      if (text != null && text.trim().isNotEmpty) payload['text'] = text.trim();
      if (imageBase64 != null && imageBase64.isNotEmpty) {
        payload['image_base64'] = imageBase64;
        payload['mime_type'] = mimeType ?? 'image/jpeg';
      }

      final response = await _post(
        uri,
        token: token,
        body: jsonEncode(payload),
        timeout: const Duration(seconds: 25),
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200 && decoded['success'] == true) {
        return {
          'success': true,
          'data': decoded['data'] ?? {},
        };
      }
      return {'success': false, 'error': decoded['error'] ?? 'AI classification failed'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // =========================================================================
  // CERTIFICATES API (Master & User Mapping)
  // =========================================================================

  /// GET /api/v1/certificates/master
  static Future<List<Map<String, dynamic>>> fetchMasterCertificates({
    String? category,
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
    String? token,
  }) async {
    try {
      final queryParams = <String, String>{};
<<<<<<< HEAD
      if (latitude != null) queryParams['latitude'] = latitude.toString();
      if (longitude != null) queryParams['longitude'] = longitude.toString();
      if (radius != null) queryParams['radius'] = radius.toString();

      final uri = Uri.parse('$baseUrl/toolbox-meetings/radar-workers')
          .replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final response = await _get(uri, token: token);
=======
      if (category != null && category.isNotEmpty) {
        queryParams['category'] = category;
      }
      final uri = Uri.parse('$baseUrl/certificates/master').replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 8));
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
<<<<<<< HEAD
    } catch (e) {
      debugPrint('[ApiService] fetchRadarWorkers error: $e');
    }
    return [];
  }

  /// GET /api/v1/toolbox-meetings
  static Future<List<Map<String, dynamic>>> fetchToolboxMeetings({
    String? search,
    String? status,
    String? date,
    String? projectId,
    String? siteId,
=======
    } catch (_) {}
    return [];
  }

  /// POST /api/v1/certificates/master
  static Future<Map<String, dynamic>> createMasterCertificate({
    required String name,
    required String category,
    String? issuingBody,
    bool isMandatory = false,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/certificates/master');
      final payload = {
        'name': name.trim(),
        'category': category.trim(),
        'issuing_body': issuingBody?.trim(),
        'is_mandatory': isMandatory,
      };
      final response = await _post(uri, token: token, body: jsonEncode(payload));
      final decoded = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 || response.statusCode == 201,
        'data': decoded['data'],
        'message': decoded['message'] ?? 'Created',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// GET /api/v1/certificates/user/:userId
  static Future<List<Map<String, dynamic>>> fetchUserCertificates(
    String userId, {
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/certificates/user/$userId');
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
    } catch (_) {}
    return [];
  }

  /// POST /api/v1/certificates/user/:userId
  static Future<Map<String, dynamic>> addUserCertificate(
    String userId, {
    required String certificateId,
    String? certificateNumber,
    String? issuingBody,
    String? gradeLevel,
    bool isLifetime = false,
    String? issueDate,
    String? expiryDate,
    String? documentUrl,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/certificates/user/$userId');
      final payload = {
        'certificateId': certificateId,
        'certificateNumber': certificateNumber,
        'issuingBody': issuingBody,
        'gradeLevel': gradeLevel,
        'isLifetime': isLifetime,
        'issueDate': issueDate,
        'expiryDate': isLifetime ? null : expiryDate,
        'documentUrl': documentUrl,
      };
      final response = await _post(uri, token: token, body: jsonEncode(payload));
      final decoded = jsonDecode(response.body);
      return {
        'success': response.statusCode == 200 || response.statusCode == 201,
        'data': decoded['data'],
        'message': decoded['message'] ?? 'Saved',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// DELETE /api/v1/certificates/:certId
  static Future<bool> deleteUserCertificate(String certId, {String? token}) async {
    try {
      final uri = Uri.parse('$baseUrl/certificates/$certId');
      final response = await _delete(uri, token: token);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// GET /api/v1/certificates/users-with-certificates?workType=...
  static Future<List<Map<String, dynamic>>> fetchUsersWithCertificates({
    String? workType,
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
    String? token,
  }) async {
    try {
      final queryParams = <String, String>{};
<<<<<<< HEAD
      if (search != null && search.trim().isNotEmpty) queryParams['search'] = search.trim();
      if (status != null && status.trim().isNotEmpty) queryParams['status'] = status.trim();
      if (date != null && date.trim().isNotEmpty) queryParams['date'] = date.trim();
      if (projectId != null && projectId.trim().isNotEmpty) queryParams['project_id'] = projectId.trim();
      if (siteId != null && siteId.trim().isNotEmpty) queryParams['site_id'] = siteId.trim();

      final uri = Uri.parse('$baseUrl/toolbox-meetings').replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);
      final response = await _get(uri, token: token);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
    } catch (e) {
      debugPrint('[ApiService] fetchToolboxMeetings error: $e');
    }
    return [];
  }

  /// GET /api/v1/toolbox-meetings/:id
  static Future<Map<String, dynamic>?> getToolboxMeetingById(String id, {String? token}) async {
    try {
      final response = await _get(Uri.parse('$baseUrl/toolbox-meetings/$id'), token: token);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] != null) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
    } catch (e) {
      debugPrint('[ApiService] getToolboxMeetingById error: $e');
    }
    return null;
  }

  /// POST /api/v1/toolbox-meetings
  static Future<Map<String, dynamic>> createToolboxMeeting(Map<String, dynamic> meetingData, {String? token}) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/toolbox-meetings'),
        token: token,
        body: jsonEncode(meetingData),
      );
      if (response.body.trim().startsWith('<')) {
        return {
          'success': false,
          'error': response.statusCode == 404
              ? 'Toolbox API not found on $baseUrl. That server is running old code: restart the backend (npm run dev).'
              : 'Server error at $baseUrl: non-JSON response (${response.statusCode})',
        };
      }
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        notifyDataChanged(toolbox: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Toolbox meeting created successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to create toolbox meeting',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network connection error: $e',
      };
    }
  }

  /// POST /api/v1/toolbox-meetings/generate-briefing
  static Future<Map<String, dynamic>?> generateToolboxBriefing({
    required String meetingType,
    required List<String> topics,
    String? location,
    String? shift,
    String? chairpersonName,
    String? token,
  }) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/toolbox-meetings/generate-briefing'),
        token: token,
        body: jsonEncode({
          'meeting_type': meetingType,
          'topics': topics,
          'location': location ?? '',
          'shift': shift ?? '',
          'chairperson_name': chairpersonName ?? '',
        }),
      );
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['success'] == true && decoded['data'] != null) {
          return Map<String, dynamic>.from(decoded['data']);
        }
      }
      return null;
    } catch (e) {
      debugPrint('[ApiService] generateToolboxBriefing error: $e');
      return null;
    }
  }

  /// PUT /api/v1/toolbox-meetings/:id
  static Future<Map<String, dynamic>> updateToolboxMeeting(String id, Map<String, dynamic> updates, {String? token}) async {
    try {
      final response = await _put(
        Uri.parse('$baseUrl/toolbox-meetings/$id'),
        token: token,
        body: jsonEncode(updates),
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        notifyDataChanged(toolbox: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Toolbox meeting updated successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to update toolbox meeting',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// POST /api/v1/toolbox-meetings/:id/acknowledge
  static Future<Map<String, dynamic>> acknowledgeToolboxMeeting(
    String meetingId, {
    String? attendeeId,
    String? userId,
    double? latitude,
    double? longitude,
    String? signature,
    String? token,
  }) async {
    try {
      final payload = <String, dynamic>{};
      if (attendeeId != null) payload['attendee_id'] = attendeeId;
      if (userId != null) payload['user_id'] = userId;
      if (latitude != null) payload['latitude'] = latitude;
      if (longitude != null) payload['longitude'] = longitude;
      if (signature != null) payload['signature'] = signature;

      final response = await _post(
        Uri.parse('$baseUrl/toolbox-meetings/$meetingId/acknowledge'),
        token: token,
        body: jsonEncode(payload),
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        notifyDataChanged(toolbox: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Attendance acknowledged successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to acknowledge attendance',
      };
    } catch (e) {
      return {
        'success': false,
        'error': 'Network connection error: $e',
      };
    }
  }

  /// PUT /api/v1/toolbox-meetings/:id/attendance
  static Future<bool> updateToolboxAttendance(String meetingId, Map<String, String> attendance, {String? token}) async {
    try {
      final response = await _put(
        Uri.parse('$baseUrl/toolbox-meetings/$meetingId/attendance'),
        token: token,
        body: jsonEncode({'attendance': attendance}),
      );
      if (response.statusCode == 200) {
        notifyDataChanged(toolbox: true);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[ApiService] updateToolboxAttendance error: $e');
      return false;
    }
  }

  /// POST /api/v1/toolbox-meetings/:id/attendees
  static Future<Map<String, dynamic>> addToolboxAttendee(
    String meetingId,
    Map<String, dynamic> attendeeData, {
    String? token,
  }) async {
    try {
      final response = await _post(
        Uri.parse('$baseUrl/toolbox-meetings/$meetingId/attendees'),
        token: token,
        body: jsonEncode(attendeeData),
      );
      final decoded = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        notifyDataChanged(toolbox: true);
        return {
          'success': true,
          'message': decoded['message'] ?? 'Attendee added successfully',
          'data': decoded['data'],
        };
      }
      return {
        'success': false,
        'error': decoded['error'] ?? 'Failed to add attendee',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }
=======
      if (workType != null && workType.isNotEmpty) {
        queryParams['workType'] = workType;
      }
      final uri = Uri.parse('$baseUrl/certificates/users-with-certificates').replace(
        queryParameters: queryParams.isNotEmpty ? queryParams : null,
      );
      final response = await _get(uri, token: token, timeout: const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
    } catch (_) {}
    return [];
  }
>>>>>>> 7e132004cbb2f0639e3c2b7b390ddd3667e8f658
}
