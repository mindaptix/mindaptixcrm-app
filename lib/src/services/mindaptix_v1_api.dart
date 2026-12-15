import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiResult<T> {
  const ApiResult.success(this.data) : isSuccess = true, error = null;

  const ApiResult.failure(this.error) : isSuccess = false, data = null;

  final bool isSuccess;
  final T? data;
  final String? error;
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.managerId = '',
    this.projectIds = const [],
    this.leadIds = const [],
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id']?.toString() ?? '',
    fullName: json['fullName']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    role: json['role']?.toString() ?? 'EMPLOYEE',
    managerId: json['managerId']?.toString() ?? '',
    projectIds:
        (json['projectIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const [],
    leadIds:
        (json['leadIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const [],
  );

  final String id;
  final String fullName;
  final String email;
  final String role;
  final String managerId;
  final List<String> projectIds;
  final List<String> leadIds;

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'email': email,
    'role': role,
    'managerId': managerId,
    'projectIds': projectIds,
    'leadIds': leadIds,
  };
}

class AttendanceCheckInResponse {
  const AttendanceCheckInResponse({
    required this.status,
    required this.date,
    required this.checkInAt,
    required this.distanceMeters,
    this.isLate = false,
  });

  final String status;
  final String date;
  final String checkInAt;
  final double distanceMeters;
  final bool isLate;
}

class AttendanceCheckOutResponse {
  const AttendanceCheckOutResponse({
    required this.status,
    required this.date,
    required this.checkOutAt,
    required this.workedMinutes,
  });

  final String status;
  final String date;
  final String checkOutAt;
  final int workedMinutes;
}

class CrmNotificationItem {
  const CrmNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.actionUrl,
    required this.createdAt,
    this.readAt,
  });

  factory CrmNotificationItem.fromJson(Map<String, dynamic> json) =>
      CrmNotificationItem(
        id: json['id']?.toString() ?? '',
        type: json['type']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        actionUrl: json['actionUrl']?.toString() ?? '',
        createdAt: json['createdAt']?.toString() ?? '',
        readAt: json['readAt']?.toString(),
      );

  final String id;
  final String type;
  final String title;
  final String message;
  final String actionUrl;
  final String createdAt;
  final String? readAt;
}

class MindaptixV1ApiClient {
  MindaptixV1ApiClient({String? baseUrl, http.Client? httpClient})
    : baseUrl =
          baseUrl ??
          const String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'https://mindaptixcrm.com/api/v1',
          ),
      _http = _TimeoutClient(httpClient ?? http.Client());

  static const String _cookiePrefKey = 'mindaptix_session_cookie';
  static const String _userPrefKey = 'mindaptix_cached_user';

  final String baseUrl;
  final http.Client _http;

  String? _sessionCookie;
  AuthUser? _currentUser;
  final Map<String, _CacheEntry> _cache = {};

  AuthUser? get currentUser => _currentUser;
  bool get isAuthenticated =>
      _sessionCookie != null && _sessionCookie!.isNotEmpty;

  T? _readCache<T>(String key, Duration maxAge) {
    final entry = _cache[key];
    if (entry == null || DateTime.now().difference(entry.savedAt) > maxAge) {
      _cache.remove(key);
      return null;
    }
    return entry.value is T ? entry.value as T : null;
  }

  void _writeCache(String key, Object value) {
    _cache[key] = _CacheEntry(value, DateTime.now());
  }

  void _invalidateCache(String prefix) {
    _cache.removeWhere((key, _) => key.startsWith(prefix));
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _sessionCookie = prefs.getString(_cookiePrefKey);
    final userJsonStr = prefs.getString(_userPrefKey);
    if (userJsonStr != null) {
      try {
        _currentUser = AuthUser.fromJson(
          jsonDecode(userJsonStr) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
  }

  Map<String, String> _headers() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': 'Mindaptix CRM Mobile (v1)',
    };
    if (_sessionCookie != null && _sessionCookie!.isNotEmpty) {
      headers['Cookie'] = 'mindaptix_session=$_sessionCookie';
    }
    return headers;
  }

  Future<void> _saveSession(String sessionToken, [AuthUser? user]) async {
    _sessionCookie = sessionToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cookiePrefKey, sessionToken);
    if (user != null) {
      _currentUser = user;
      await prefs.setString(_userPrefKey, jsonEncode(user.toJson()));
    }
  }

  Future<void> _extractAndSaveCookie(http.Response response) async {
    final rawCookie = response.headers['set-cookie'];
    if (rawCookie != null) {
      // Look for mindaptix_session=<value>;
      final match = RegExp(r'mindaptix_session=([^;]+)').firstMatch(rawCookie);
      if (match != null) {
        final token = match.group(1);
        if (token != null && token.isNotEmpty) {
          await _saveSession(token);
        }
      }
    }
  }

  // ─────────────────────────────────────────────────────────────
  // 1. Authentication
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<AuthUser>> login(String email, String password) async {
    try {
      final uri = Uri.parse('$baseUrl/auth/login');
      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode({'email': email, 'password': password}),
      );

      await _extractAndSaveCookie(response);
      final json = jsonDecode(response.body) as Map<String, dynamic>?;

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          json != null) {
        final userObj = json['user'] as Map<String, dynamic>?;
        if (userObj != null) {
          final user = AuthUser.fromJson(userObj);
          _currentUser = user;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_userPrefKey, jsonEncode(user.toJson()));
          return ApiResult.success(user);
        }
      }

      final errorMsg =
          json?['error']?.toString() ?? 'Login failed (${response.statusCode})';
      return ApiResult.failure(errorMsg);
    } catch (e) {
      return ApiResult.failure('Network connection error: $e');
    }
  }

  Future<ApiResult<AuthUser?>> getMe() async {
    try {
      final uri = Uri.parse('$baseUrl/auth/me');
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>?;
        final session = json?['session'] as Map<String, dynamic>?;
        if (session != null && session['user'] != null) {
          final user = AuthUser.fromJson(
            session['user'] as Map<String, dynamic>,
          );
          _currentUser = user;
          return ApiResult.success(user);
        }
        return const ApiResult.success(null);
      }
      return const ApiResult.success(null);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<void> logout() async {
    try {
      final uri = Uri.parse('$baseUrl/auth/logout');
      await _http.post(uri, headers: _headers());
    } catch (_) {}
    _sessionCookie = null;
    _currentUser = null;
    _cache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cookiePrefKey);
    await prefs.remove(_userPrefKey);
  }

  // ─────────────────────────────────────────────────────────────
  // 2. Tasks
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<List<Map<String, dynamic>>>> getTasks({
    String? status,
    String? assignedUserId,
    int limit = 20,
    bool openOnly = true,
  }) async {
    final cacheKey = 'tasks:$status:$assignedUserId:$limit:$openOnly';
    final cached = _readCache<List<Map<String, dynamic>>>(
      cacheKey,
      const Duration(seconds: 20),
    );
    if (cached != null) return ApiResult.success(cached);
    try {
      final queryParams = <String, String>{'limit': limit.toString()};
      if (status != null && status.isNotEmpty) queryParams['status'] = status;
      if (assignedUserId != null && assignedUserId.isNotEmpty) {
        queryParams['assignedUserId'] = assignedUserId;
      }

      final uri = Uri.parse('$baseUrl/tasks')
          .replace(queryParameters: queryParams);
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>?;
        final list =
            (json?['tasks'] as List<dynamic>?)
                ?.map((e) => e as Map<String, dynamic>)
                .toList() ??
            [];
        final visible = openOnly && (status == null || status.isEmpty)
            ? list
                  .where(
                    (task) => const {
                      'PENDING',
                      'IN_PROGRESS',
                    }.contains(task['status']?.toString().toUpperCase()),
                  )
                  .toList()
            : list;
        _writeCache(cacheKey, visible);
        return ApiResult.success(visible);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to load tasks';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<Map<String, dynamic>>> createTask({
    required String title,
    required String description,
    String? dueDate,
    String? dueTime,
    String? priority,
    List<String>? labels,
    String? assignedUserId,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/tasks');
      final body = <String, dynamic>{
        'title': title,
        'description': description,
      };
      if (dueDate != null) body['dueDate'] = dueDate;
      if (dueTime != null) body['dueTime'] = dueTime;
      if (priority != null) body['priority'] = priority;
      if (labels != null) body['labels'] = labels;
      if (assignedUserId != null) body['assignedUserId'] = assignedUserId;

      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode(body),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 201 || response.statusCode == 200) {
        _invalidateCache('tasks:');
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return ApiResult.success(json['task'] as Map<String, dynamic>);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to create task';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> updateTaskStatus(String taskId, String status) async {
    try {
      final uri = Uri.parse('$baseUrl/tasks/$taskId/status');
      final response = await _http.patch(
        uri,
        headers: _headers(),
        body: jsonEncode({'status': status}),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        _invalidateCache('tasks:');
        return const ApiResult.success(null);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to update status';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> addTaskComment(String taskId, String message) async {
    try {
      final uri = Uri.parse('$baseUrl/tasks/$taskId/comments');
      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode({'message': message}),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        return const ApiResult.success(null);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to add comment';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<List<Map<String, dynamic>>>> getProjects({
    String? status,
    int limit = 50,
  }) async {
    final cacheKey = 'projects:$status:$limit';
    final cached = _readCache<List<Map<String, dynamic>>>(
      cacheKey,
      const Duration(seconds: 45),
    );
    if (cached != null) return ApiResult.success(cached);
    try {
      final query = <String, String>{'limit': limit.toString()};
      if (status != null && status.isNotEmpty) query['status'] = status;
      final uri = Uri.parse('$baseUrl/projects')
          .replace(queryParameters: query);
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);
      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      if (response.statusCode == 200) {
        final projects = (json?['projects'] as List<dynamic>? ?? const [])
            .cast<Map<String, dynamic>>();
        _writeCache(cacheKey, projects);
        return ApiResult.success(projects);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to load projects',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // 3. Attendance
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<Map<String, dynamic>?>> getTodayAttendance() async {
    try {
      final uri = Uri.parse('$baseUrl/attendance/today');
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);
      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      if (response.statusCode == 200) {
        return ApiResult.success(json?['attendance'] as Map<String, dynamic>?);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to load attendance',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<AttendanceCheckInResponse>> checkIn({
    required double latitude,
    required double longitude,
    String workMode = 'OFFICE',
    double? accuracy,
    String? notes,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/attendance/check-in');
      final body = <String, dynamic>{
        'workMode': workMode,
        'lat': latitude,
        'lng': longitude,
        'latitude': latitude,
        'longitude': longitude,
      };
      if (accuracy != null) body['accuracy'] = accuracy;
      if (notes != null) body['notes'] = notes;

      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode(body),
      );
      await _extractAndSaveCookie(response);

      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      if (response.statusCode == 200 && json != null) {
        return ApiResult.success(
          AttendanceCheckInResponse(
            status: json['status']?.toString() ?? 'PRESENT',
            date: json['date']?.toString() ?? '',
            checkInAt:
                json['checkInAt']?.toString() ??
                DateTime.now().toIso8601String(),
            distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0.0,
            isLate: json['isLate'] == true,
          ),
        );
      }
      final err = json?['error']?.toString() ?? 'Check-in failed';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<Map<String, dynamic>>> getCheckoutPendingTasks() async {
    try {
      final uri = Uri.parse('$baseUrl/attendance/checkout-pending-tasks');
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        return ApiResult.success(json);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to fetch pending tasks';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<AttendanceCheckOutResponse>> checkOut({
    required double latitude,
    required double longitude,
    double? accuracy,
    String? pendingTaskReason,
    String? notes,
    bool force = false,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/attendance/check-out');
      final body = <String, dynamic>{
        'lat': latitude,
        'lng': longitude,
        'latitude': latitude,
        'longitude': longitude,
      };
      if (accuracy != null) body['accuracy'] = accuracy;
      if (pendingTaskReason != null && pendingTaskReason.isNotEmpty) {
        body['pendingTaskReason'] = pendingTaskReason;
      }
      if (notes != null) body['notes'] = notes;
      if (force) body['force'] = true;

      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode(body),
      );
      await _extractAndSaveCookie(response);

      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      if (response.statusCode == 200 && json != null) {
        return ApiResult.success(
          AttendanceCheckOutResponse(
            status: json['status']?.toString() ?? 'COMPLETED',
            date: json['date']?.toString() ?? '',
            checkOutAt:
                json['checkOutAt']?.toString() ??
                DateTime.now().toIso8601String(),
            workedMinutes: (json['workedMinutes'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      final err = json?['error']?.toString() ?? 'Check-out failed';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> cancelCheckout() async {
    try {
      final uri = Uri.parse('$baseUrl/attendance/cancel-checkout');
      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode({}),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        return const ApiResult.success(null);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to cancel checkout';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Map<String, dynamic>? _safeJson(http.Response response) {
    if (response.body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────
  // 4. Daily Status Report (DSR)
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<Map<String, dynamic>>> getDsrData() async {
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/dsr'),
        headers: _headers(),
      );
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode == 200 && json != null) {
        return ApiResult.success(json);
      }
      if (response.statusCode == 405) {
        return const ApiResult.failure(
          'DSR API returned 405 Method Not Allowed. The server (mindaptixcrm.com) only supports POST for /api/v1/dsr. GET is not deployed yet.',
        );
      }
      return ApiResult.failure(
        json?['error']?.toString() ??
            'Server error (${response.statusCode}): ${response.reasonPhrase ?? 'Failed to load DSR data'}',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> submitDsr({
    required String workDate,
    String? projectId,
    required String summary,
    required String accomplishments,
    String? blockers,
    String? nextPlan,
    List<String>? githubRepoUrls,
    String? githubUsername,
    String? githubBranch,
    List<String> attachmentPaths = const [],
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/dsr');
      if (attachmentPaths.isNotEmpty) {
        final request = http.MultipartRequest('POST', uri);
        request.headers['accept'] = 'application/json';
        if (_sessionCookie != null) {
          request.headers['cookie'] = 'mindaptix_session=$_sessionCookie';
        }
        request.fields.addAll({
          'workDate': workDate,
          'summary': summary,
          'accomplishments': accomplishments,
          if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
          if (githubUsername != null && githubUsername.isNotEmpty)
            'githubUsername': githubUsername,
          if (githubBranch != null && githubBranch.isNotEmpty)
            'githubBranch': githubBranch,
          if (githubRepoUrls != null && githubRepoUrls.isNotEmpty)
            'githubRepoUrls': githubRepoUrls.join('\n'),
        });
        if (blockers != null) request.fields['blockers'] = blockers;
        if (nextPlan != null) request.fields['nextPlan'] = nextPlan;
        for (final path in attachmentPaths) {
          request.files.add(
            await http.MultipartFile.fromPath('attachments', path),
          );
        }
        final streamed = await _http.send(request);
        final response = await http.Response.fromStream(streamed);
        await _extractAndSaveCookie(response);
        final json = jsonDecode(response.body) as Map<String, dynamic>?;
        if (response.statusCode == 200) return const ApiResult.success(null);
        return ApiResult.failure(
          json?['error']?.toString() ?? 'Failed to submit DSR',
        );
      }
      final body = <String, dynamic>{
        'workDate': workDate,
        'summary': summary,
        'accomplishments': accomplishments,
      };
      if (projectId != null && projectId.isNotEmpty) {
        body['projectId'] = projectId;
      }
      if (blockers != null) body['blockers'] = blockers;
      if (nextPlan != null) body['nextPlan'] = nextPlan;
      if (githubRepoUrls != null && githubRepoUrls.isNotEmpty) {
        body['githubRepoUrls'] = githubRepoUrls;
      }
      if (githubUsername != null && githubUsername.isNotEmpty) {
        body['githubUsername'] = githubUsername;
      }
      if (githubBranch != null && githubBranch.isNotEmpty) {
        body['githubBranch'] = githubBranch;
      }

      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode(body),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        return const ApiResult.success(null);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to submit DSR';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // 5. Notifications
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<List<CrmNotificationItem>>> getNotifications({
    int limit = 8,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications?limit=$limit');
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>?;
        final list =
            (json?['notifications'] as List<dynamic>?)
                ?.map(
                  (e) =>
                      CrmNotificationItem.fromJson(e as Map<String, dynamic>),
                )
                .toList() ??
            [];
        return ApiResult.success(list);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to load notifications';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> markNotificationsAsRead(List<String> ids) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications/read');
      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode({'ids': ids}),
      );
      await _extractAndSaveCookie(response);

      if (response.statusCode == 200) {
        return const ApiResult.success(null);
      }
      final err =
          jsonDecode(response.body)?['error']?.toString() ??
          'Failed to mark read';
      return ApiResult.failure(err);
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // 6. Leaves
  // ─────────────────────────────────────────────────────────────
  Future<ApiResult<Map<String, dynamic>>> getLeavesData() async {
    try {
      final uri = Uri.parse('$baseUrl/leaves');
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);

      final json = _safeJson(response);
      if (response.statusCode == 200 && json != null) {
        return ApiResult.success(json);
      }
      return ApiResult.failure(
        json?['error']?.toString() ??
            'Server error (${response.statusCode}): ${response.reasonPhrase ?? 'Failed to load leaves'}',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> applyLeave({
    required String leaveType,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/leaves');
      final response = await _http.post(
        uri,
        headers: _headers(),
        body: jsonEncode({
          'leaveType': leaveType,
          'startDate': startDate,
          'endDate': endDate,
          'reason': reason,
        }),
      );
      await _extractAndSaveCookie(response);

      final json = _safeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const ApiResult.success(null);
      }
      return ApiResult.failure(
        json?['error']?.toString() ??
            'Server error (${response.statusCode}): ${response.reasonPhrase ?? 'Failed to apply leave'}',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<Map<String, dynamic>>> getDashboard() =>
      _getMap('/dashboard', 'dashboard');

  Future<ApiResult<Map<String, dynamic>>> getAttendanceHistory({
    required String month,
  }) => _getMap('/attendance/history?month=$month', 'attendance history');

  Future<ApiResult<List<Map<String, dynamic>>>> getRegularizations() async {
    final result = await _getMap(
      '/attendance/regularizations',
      'attendance corrections',
    );
    if (!result.isSuccess) return ApiResult.failure(result.error);
    final requests = (result.data?['requests'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return ApiResult.success(requests);
  }

  Future<ApiResult<void>> submitRegularization({
    required String dateKey,
    required String requestedCheckIn,
    required String requestedCheckOut,
    required String workMode,
    required String reason,
  }) => _postJson('/attendance/regularizations', {
    'dateKey': dateKey,
    'requestedCheckIn': requestedCheckIn,
    'requestedCheckOut': requestedCheckOut,
    'workMode': workMode,
    'reason': reason,
  }, 'attendance correction');

  Future<ApiResult<Map<String, dynamic>>> getSalary() =>
      _getMap('/salary', 'salary');

  Future<ApiResult<Map<String, dynamic>>> getDocuments() =>
      _getMap('/documents', 'documents');

  Future<ApiResult<void>> uploadDocument({
    required String documentType,
    required String filePath,
    String? note,
    String? expiryDate,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/documents'),
      );
      request.headers['accept'] = 'application/json';
      request.headers['user-agent'] = 'Mindaptix CRM Mobile (v1)';
      if (_sessionCookie != null) {
        request.headers['cookie'] = 'mindaptix_session=$_sessionCookie';
      }
      request.fields['documentType'] = documentType;
      if (note != null && note.isNotEmpty) request.fields['note'] = note;
      if (expiryDate != null && expiryDate.isNotEmpty) {
        request.fields['expiryDate'] = expiryDate;
      }
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      final response = await http.Response.fromStream(
        await _http.send(request),
      );
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const ApiResult.success(null);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to upload document',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> deleteDocument(String documentId) async {
    try {
      final response = await _http.delete(
        Uri.parse('$baseUrl/documents/$documentId'),
        headers: _headers(),
      );
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const ApiResult.success(null);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to delete document',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // 7. Role-aware modules (same data and permissions as the web CRM)
  // ─────────────────────────────────────────────────────────────

  /// GET /modules/{key}: the data the web dashboard shows for this module and role.
  Future<ApiResult<Map<String, dynamic>>> getModule(
    String key, {
    Map<String, String>? query,
    bool forceRefresh = false,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/modules/$key',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
    final cacheKey = 'module:$uri';
    if (!forceRefresh) {
      final cached = _readCache<Map<String, dynamic>>(
        cacheKey,
        const Duration(seconds: 30),
      );
      if (cached != null) return ApiResult.success(cached);
    }
    try {
      final response = await _http.get(uri, headers: _headers());
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode == 200 && json != null) {
        final data = json['data'];
        final map = data is Map<String, dynamic>
            ? data
            : <String, dynamic>{'items': data};
        _writeCache(cacheKey, map);
        return ApiResult.success(map);
      }
      if (response.statusCode == 404 && json == null) {
        return const ApiResult.failure(
          'This feature needs the latest CRM server update.',
        );
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to load (${response.statusCode})',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  /// GET /details/{employee|project}/{id}: leadership profile pages.
  Future<ApiResult<Map<String, dynamic>>> getDetail(
    String kind,
    String id,
  ) async {
    final result = await _getMap('/details/$kind/$id', kind);
    if (!result.isSuccess) return ApiResult.failure(result.error);
    final data = result.data?['data'];
    return data is Map<String, dynamic>
        ? ApiResult.success(data)
        : const ApiResult.failure('Not found');
  }

  /// GET /navigation: the signed-in role's menu, same as the web sidebar.
  Future<ApiResult<List<String>>> getNavigationKeys() async {
    final result = await _getMap('/navigation', 'navigation');
    if (!result.isSuccess) return ApiResult.failure(result.error);
    final items = (result.data?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((item) => item['key']?.toString() ?? '')
        .where((key) => key.isNotEmpty)
        .toList();
    return ApiResult.success(items);
  }

  /// POST /actions/{action}: any write the web dashboard can do. Returns the success message.
  Future<ApiResult<String>> runAction(
    String action,
    Map<String, dynamic> fields, {
    Map<String, String> files = const {},
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/actions/$action');
      http.Response response;
      if (files.isEmpty) {
        response = await _http.post(
          uri,
          headers: _headers(),
          body: jsonEncode(fields),
        );
      } else {
        final request = http.MultipartRequest('POST', uri);
        request.headers['accept'] = 'application/json';
        request.headers['user-agent'] = 'Mindaptix CRM Mobile (v1)';
        if (_sessionCookie != null) {
          request.headers['cookie'] = 'mindaptix_session=$_sessionCookie';
        }
        fields.forEach((key, value) {
          if (value == null) return;
          if (value is bool) {
            if (value) request.fields[key] = 'on';
          } else {
            request.fields[key] = value.toString();
          }
        });
        for (final entry in files.entries) {
          request.files.add(
            await http.MultipartFile.fromPath(entry.key, entry.value),
          );
        }
        response = await http.Response.fromStream(await _http.send(request));
      }
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        _cache.removeWhere(
          (key, _) => key.startsWith('module:') || key.startsWith('tasks:'),
        );
        return ApiResult.success(json?['success']?.toString() ?? 'Done.');
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Request failed (${response.statusCode})',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  /// Super Admin voice task. `{text}` returns `{draft}` (nothing saved); `{create: true, ...}` assigns it.
  /// Uses a longer timeout because Kryvo AI reads the spoken command.
  Future<ApiResult<Map<String, dynamic>>> voiceTask(
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/admin/voice-task'),
            headers: _headers(),
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 75));
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          json != null) {
        if (body['create'] == true) {
          _cache.removeWhere(
            (key, _) => key.startsWith('module:') || key.startsWith('tasks:'),
          );
        }
        return ApiResult.success(json);
      }
      return ApiResult.failure(
        json?['error']?.toString() ??
            'Request failed (${response.statusCode})',
      );
    } on TimeoutException {
      return const ApiResult.failure(
        'Kryvo AI took too long. Please try again.',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  /// Root of the CRM API (…/api), for the few web routes that live outside /api/v1.
  String get _apiRoot => baseUrl.replaceFirst(RegExp(r'/v1/?$'), '');

  /// Kryvo AI evidence review of one DSR (Super Admin / Admin). GET returns the cached result.
  Future<ApiResult<Map<String, dynamic>>> getDsrAiReview(String dsrId) async {
    try {
      final response = await _http.get(
        Uri.parse('$_apiRoot/dsr/$dsrId/review'),
        headers: _headers(),
      );
      final json = _safeJson(response);
      if (response.statusCode == 200 && json != null)
        return ApiResult.success(json);
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Could not load the Kryvo review',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  /// Runs Kryvo on a DSR's GitHub evidence. Can take up to ~3 minutes.
  Future<ApiResult<Map<String, dynamic>>> runDsrAiReview(
    String dsrId, {
    bool refresh = false,
  }) async {
    final inner = http.Client();
    try {
      final response = await inner
          .post(
            Uri.parse('$_apiRoot/dsr/$dsrId/review'),
            headers: _headers(),
            body: jsonEncode({'confirmAuthor': true, 'refresh': refresh}),
          )
          .timeout(const Duration(seconds: 190));
      final json = _safeJson(response);
      final result = json?['result'];
      if (response.statusCode == 200 && result is Map<String, dynamic>) {
        return ApiResult.success(result);
      }
      return ApiResult.failure(
        json?['error']?.toString() ??
            'Kryvo review failed (${response.statusCode})',
      );
    } catch (e) {
      return ApiResult.failure('Kryvo review did not finish: $e');
    } finally {
      inner.close();
    }
  }

  /// Registers this phone for push notifications (task deadlines, approvals, announcements).
  Future<void> registerDevice(String token, String platform) async {
    if (!isAuthenticated) return;
    try {
      await _http.post(
        Uri.parse('$baseUrl/devices'),
        headers: _headers(),
        body: jsonEncode({
          'token': token,
          'platform': platform,
          'appVersion': '1.1.0',
        }),
      );
    } catch (_) {}
  }

  Future<void> unregisterDevice(String token) async {
    if (!isAuthenticated) return;
    try {
      final request = http.Request('DELETE', Uri.parse('$baseUrl/devices'))
        ..headers.addAll(_headers())
        ..body = jsonEncode({'token': token});
      await _http.send(request);
    } catch (_) {}
  }

  Future<ApiResult<Map<String, dynamic>>> _getMap(
    String path,
    String label,
  ) async {
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl$path'),
        headers: _headers(),
      );
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode == 200 && json != null) {
        return ApiResult.success(json);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to load $label',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }

  Future<ApiResult<void>> _postJson(
    String path,
    Map<String, dynamic> body,
    String label,
  ) async {
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl$path'),
        headers: _headers(),
        body: jsonEncode(body),
      );
      await _extractAndSaveCookie(response);
      final json = _safeJson(response);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return const ApiResult.success(null);
      }
      return ApiResult.failure(
        json?['error']?.toString() ?? 'Failed to submit $label',
      );
    } catch (e) {
      return ApiResult.failure('Network error: $e');
    }
  }
}

class _TimeoutClient extends http.BaseClient {
  _TimeoutClient(this._inner);

  final http.Client _inner;
  static const _requestTimeout = Duration(seconds: 15);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _inner
      .send(request)
      .timeout(
        _requestTimeout,
        onTimeout: () => throw http.ClientException(
          'The server took too long to respond. Please try again.',
        ),
      );

  @override
  void close() => _inner.close();
}

class _CacheEntry {
  const _CacheEntry(this.value, this.savedAt);

  final Object value;
  final DateTime savedAt;
}
