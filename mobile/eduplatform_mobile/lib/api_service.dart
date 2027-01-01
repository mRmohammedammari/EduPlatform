import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  const ApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}

class ApiService {
  ApiService({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();

  static const _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.eduplatform.com/api',
  );
  static const _tokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';

  final http.Client _client;
  final FlutterSecureStorage _storage;
  late final String _sessionId = _newSessionId();
  Future<bool>? _refreshInProgress;

  String get _baseUrl => _apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');

  /// SignalR hub is mapped at the server root, outside the `/api` prefix.
  String get notificationsHubUrl =>
      '${_baseUrl.replaceFirst(RegExp(r'/api$'), '')}/hubs/notifications';

  /// Returns an access token valid for at least another minute, refreshing it if needed,
  /// so SignalR (re)connections never present an expired token.
  Future<String> realtimeAccessToken() async {
    var token = await _storage.read(key: _tokenKey);
    if (token == null || _expiresSoon(token)) {
      if (!await _refresh()) throw const ApiException('Session expirée.', 401);
      token = await _storage.read(key: _tokenKey);
    }
    return token ?? '';
  }

  static bool _expiresSoon(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      ) as Map<String, dynamic>;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return false;
      final expiresAt =
          DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
      return DateTime.now()
          .toUtc()
          .isAfter(expiresAt.subtract(const Duration(minutes: 1)));
    } on FormatException {
      return false;
    }
  }

  Future<bool> get hasSession async =>
      (await _storage.read(key: _tokenKey))?.isNotEmpty ?? false;

  Future<Map<String, dynamic>> signIn(String email, String password) async {
    final result = await _request(
      'POST',
      'auth/login',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
    await _saveTokens(result as Map<String, dynamic>);
    return getProfile();
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    final result = await _request(
      'POST',
      'auth/register',
      body: {
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
      },
      authenticated: false,
    );
    await _saveTokens(result as Map<String, dynamic>);
    return getProfile();
  }

  Future<Map<String, dynamic>> getProfile() async =>
      Map<String, dynamic>.from(await _request('GET', 'auth/me') as Map);

  Future<void> signOut() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    try {
      if (refreshToken != null) {
        await _request(
          'POST',
          'auth/logout',
          body: {'refreshToken': refreshToken},
          authenticated: false,
        );
      }
    } finally {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _refreshTokenKey);
    }
  }

  Future<List<Course>> getCourses({
    String search = '',
    String category = '',
    int page = 1,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '20'};
    if (search.trim().isNotEmpty) query['search'] = search.trim();
    if (category.isNotEmpty) query['category'] = category;
    final result = await _request(
      'GET',
      'courses/paged',
      query: query,
      authenticated: false,
    ) as Map<String, dynamic>;
    return (result['items'] as List<dynamic>? ?? const [])
        .map((item) => Course.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<String>> getCategories() async {
    final result = await _request(
      'GET',
      'courses/categories',
      authenticated: false,
    ) as List<dynamic>;
    return result
        .map((item) => item['name'] as String? ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
  }

  Future<Course> getCourse(String id) async => Course.fromJson(
        Map<String, dynamic>.from(await _request('GET', 'courses/$id') as Map),
      );

  Future<List<Enrollment>> getEnrollments() async {
    final result = await _request('GET', 'progress/enrollments') as List<dynamic>;
    return result
        .map((item) => Enrollment.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<ModuleProgress>> getModuleProgress(String courseId) async {
    final result = await _request(
      'GET',
      'progress/course/$courseId/modules',
    ) as List<dynamic>;
    return result
        .map((item) => ModuleProgress.fromJson(
            Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> saveModuleProgress({
    required String moduleId,
    required int positionSeconds,
    required double watchedRatio,
    bool markCompleted = false,
  }) async {
    await _request('POST', 'progress/module', body: {
      'moduleId': moduleId,
      'positionSeconds': positionSeconds,
      'watchedRatio': watchedRatio,
      'markCompleted': markCompleted,
    });
  }

  Future<void> logStudyTime({
    required String courseId,
    required String moduleId,
    required int durationSeconds,
  }) async {
    if (durationSeconds <= 0) return;
    await _request('POST', 'progress/log', body: {
      'courseId': courseId,
      'sessionId': _sessionId,
      'actionType': 'video_view',
      'durationSec': durationSeconds,
      'pageUrl': '/courses/$courseId/modules/$moduleId',
      'deviceType': 'mobile',
    });
  }

  Future<void> enrollFreeCourse(String courseId) async {
    await _request('POST', 'progress/enroll', body: {
      'courseId': courseId,
      'sessionId': _newSessionId(),
      'plan': 'Free',
      'amountPaid': 0,
    });
  }

  Future<List<QuizQuestion>> getQuizQuestions(String courseId) async {
    final result = await _request('GET', 'tests/$courseId') as List<dynamic>;
    return result
        .map((item) =>
            QuizQuestion.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<QuizResult> submitQuiz(
          String courseId, Map<String, String> answers) async =>
      QuizResult.fromJson(Map<String, dynamic>.from(await _request(
        'POST',
        'tests/$courseId/submit',
        body: {'sessionId': _sessionId, 'answers': answers},
      ) as Map));

  Future<CourseReviews> getReviews(String courseId) async =>
      CourseReviews.fromJson(Map<String, dynamic>.from(await _request(
        'GET',
        'reviews/course/$courseId',
        authenticated: false,
      ) as Map));

  Future<void> submitReview(String courseId, int rating, String comment) async {
    await _request('POST', 'reviews/course/$courseId', body: {
      'rating': rating,
      'comment': comment,
    });
  }

  Future<void> reportReview(String reviewId, String reason) async {
    await _request('POST', 'reviews/$reviewId/report',
        body: {'reason': reason});
  }

  /// Returns null when the student has not passed the course quiz yet.
  Future<Certificate?> getCertificate(String courseId) async {
    try {
      return Certificate.fromJson(Map<String, dynamic>.from(
          await _request('GET', 'certificates/$courseId') as Map));
    } on ApiException catch (error) {
      if (error.statusCode == 409) return null;
      rethrow;
    }
  }

  Future<List<int>> downloadCertificatePdf(String courseId) =>
      _download('certificates/$courseId/pdf');

  Future<List<CourseResource>> getResources(String courseId) async {
    final result =
        await _request('GET', 'courses/$courseId/resources') as List<dynamic>;
    return result
        .map((item) =>
            CourseResource.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<int>> downloadResource(String courseId, String resourceId) =>
      _download('courses/$courseId/resources/$resourceId/download');

  Future<List<AppNotification>> getNotifications() async {
    final result = await _request('GET', 'notifications') as List<dynamic>;
    return result
        .map((item) =>
            AppNotification.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> markNotificationRead(String id) async {
    await _request('POST', 'notifications/$id/read');
  }

  Future<bool> getNotificationsEnabled() async {
    final result = await _request('GET', 'notifications/preferences') as Map;
    return result['notificationsEnabled'] as bool? ?? true;
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    final result = await _request(
      'PUT',
      'notifications/preferences',
      body: {'notificationsEnabled': enabled},
    ) as Map;
    return result['notificationsEnabled'] as bool? ?? enabled;
  }

  // ---- Student extras --------------------------------------------------

  Future<List<Recommendation>> getRecommendations() async {
    final result = await _request('GET', 'recommendations') as List<dynamic>;
    return result
        .map((item) => Recommendation.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<String> sendChatMessage({
    required String sessionId,
    required String message,
    String? courseId,
  }) async {
    final result = await _request('POST', 'chatbot/message', body: {
      'sessionId': sessionId,
      'courseId': courseId,
      'message': message,
    }) as Map;
    return result['message'] as String? ?? '';
  }

  Future<List<ChatEntry>> getChatHistory(String sessionId) async {
    final result = await _request('GET', 'chatbot/history/$sessionId') as List<dynamic>;
    return result
        .map((item) => ChatEntry.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  String newChatSessionId() => _newSessionId();

  // ---- Instructor -------------------------------------------------------

  Future<List<Course>> getMyCourses() async {
    final result = await _request('GET', 'courses/mine') as List<dynamic>;
    return result
        .map((item) => Course.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> getInstructorAnalytics() async =>
      Map<String, dynamic>.from(await _request('GET', 'courses/instructor-analytics') as Map);

  Future<Course> saveCourse(CourseInput input, {String? courseId}) async =>
      Course.fromJson(Map<String, dynamic>.from(await _request(
        courseId == null ? 'POST' : 'PUT',
        courseId == null ? 'courses' : 'courses/$courseId',
        body: input.toJson(),
      ) as Map));

  /// [action] is one of submit-for-review, publish, unpublish, archive, restore, approve.
  Future<void> courseAction(String courseId, String action) async {
    await _request('POST', 'courses/$courseId/$action');
  }

  Future<void> rejectCourse(String courseId, String reason) async {
    await _request('POST', 'courses/$courseId/reject', body: {'reason': reason});
  }

  Future<void> deleteArchivedCourse(String courseId) async {
    await _request('DELETE', 'courses/$courseId', query: {'confirm': 'DELETE'});
  }

  /// Returns the saved module id so media can be uploaded right after creation.
  Future<String> saveModule(String courseId, ModuleInput input, {String? moduleId}) async {
    final result = await _request(
      moduleId == null ? 'POST' : 'PUT',
      moduleId == null ? 'courses/$courseId/modules' : 'courses/$courseId/modules/$moduleId',
      body: input.toJson(),
    );
    return result is Map ? result['id']?.toString() ?? moduleId ?? '' : moduleId ?? '';
  }

  Future<void> deleteModule(String courseId, String moduleId) async {
    await _request('DELETE', 'courses/$courseId/modules/$moduleId');
  }

  Future<void> uploadModuleVideo(String courseId, String moduleId, String filePath) =>
      _upload('courses/$courseId/modules/$moduleId/video', 'video', filePath);

  Future<void> uploadModuleSubtitles(String courseId, String moduleId, String filePath) =>
      _upload('courses/$courseId/modules/$moduleId/subtitles', 'subtitles', filePath);

  Future<void> uploadThumbnail(String courseId, String filePath) =>
      _upload('courses/$courseId/thumbnail', 'thumbnail', filePath);

  Future<void> uploadResource(String courseId, String filePath) =>
      _upload('courses/$courseId/resources', 'resource', filePath);

  Future<void> deleteResource(String courseId, String resourceId) async {
    await _request('DELETE', 'courses/$courseId/resources/$resourceId');
  }

  Future<List<ManagedQuestion>> getManagedQuestions(String courseId) async {
    final result = await _request('GET', 'tests/$courseId/manage') as List<dynamic>;
    return result
        .map((item) => ManagedQuestion.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> saveQuestion(String courseId, ManagedQuestion question) async {
    await _request(
      question.id.isEmpty ? 'POST' : 'PUT',
      question.id.isEmpty
          ? 'tests/$courseId/questions'
          : 'tests/$courseId/questions/${question.id}',
      body: question.toJson(),
    );
  }

  Future<void> deleteQuestion(String courseId, String questionId) async {
    await _request('DELETE', 'tests/$courseId/questions/$questionId');
  }

  // ---- Activites ludiques (modeles type Wordwall) ----
  Future<List<ActivitySummary>> getActivities(
      {bool mine = false, String? template}) async {
    final result = await _request('GET', 'activities', query: {
      'mine': mine.toString(),
      if (template != null && template.isNotEmpty) 'template': template,
    }) as List<dynamic>;
    return result
        .map((item) =>
            ActivitySummary.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<ActivityDetail> getActivity(String id) async =>
      ActivityDetail.fromJson(Map<String, dynamic>.from(
          await _request('GET', 'activities/$id') as Map));

  /// Creates (id == null) or updates an activity; returns its id.
  Future<String> saveActivity({
    String? id,
    required String title,
    required String template,
    required Map<String, dynamic> content,
    required bool isPublic,
  }) async {
    final result = await _request(
      id == null ? 'POST' : 'PUT',
      id == null ? 'activities' : 'activities/$id',
      body: {
        'title': title,
        'template': template,
        'content': jsonEncode(content),
        'isPublic': isPublic,
      },
    );
    return (result is Map ? result['id']?.toString() : null) ?? id ?? '';
  }

  Future<void> deleteActivity(String id) async {
    await _request('DELETE', 'activities/$id');
  }

  Future<Map<String, dynamic>> getQuizAnalytics(String courseId) async =>
      Map<String, dynamic>.from(await _request('GET', 'tests/$courseId/analytics') as Map);

  Future<Map<String, dynamic>> getReviewAnalytics(String courseId) async =>
      Map<String, dynamic>.from(
          await _request('GET', 'reviews/course/$courseId/analytics') as Map);

  Future<List<EnrolledStudent>> getStudents(String courseId) async {
    final result = await _request('GET', 'courses/$courseId/students') as List<dynamic>;
    return result
        .map((item) => EnrolledStudent.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> sendNotification(String userId, String title, String message) async {
    await _request('POST', 'notifications/send', body: {
      'userId': userId,
      'title': title,
      'message': message,
    });
  }

  Future<List<Prerequisite>> getPrerequisites(String courseId) async {
    final result = await _request(
      'GET',
      'courses/$courseId/prerequisites',
      authenticated: false,
    ) as List<dynamic>;
    return result
        .map((item) => Prerequisite.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> addPrerequisite(String courseId, String prerequisiteId) async {
    await _request('POST', 'courses/$courseId/prerequisites/$prerequisiteId');
  }

  Future<void> removePrerequisite(String courseId, String prerequisiteId) async {
    await _request('DELETE', 'courses/$courseId/prerequisites/$prerequisiteId');
  }

  // ---- Admin ------------------------------------------------------------

  Future<Map<String, dynamic>> getAdminOverview() async =>
      Map<String, dynamic>.from(await _request('GET', 'admin/overview') as Map);

  Future<Map<String, dynamic>> getAdminAnalytics() async =>
      Map<String, dynamic>.from(await _request('GET', 'admin/analytics') as Map);

  Future<List<AdminUser>> getUsers() async {
    final result = await _request('GET', 'admin/users') as List<dynamic>;
    return result
        .map((item) => AdminUser.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> updateUserRole(String userId, String role) async {
    await _request('PUT', 'admin/users/$userId/role', body: {'role': role});
  }

  Future<void> setUserSuspended(String userId, bool suspended) async {
    await _request('PUT', 'admin/users/$userId/${suspended ? 'suspend' : 'reactivate'}');
  }

  Future<List<PendingCourse>> getPendingCourses() async {
    final result = await _request('GET', 'courses/pending') as List<dynamic>;
    return result
        .map((item) => PendingCourse.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<CourseCategory>> getAdminCategories() async {
    final result = await _request('GET', 'admin/categories') as List<dynamic>;
    return result
        .map((item) => CourseCategory.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> createCategory(String name) async {
    await _request('POST', 'admin/categories', body: {'name': name});
  }

  Future<void> toggleCategory(String categoryId) async {
    await _request('PUT', 'admin/categories/$categoryId/toggle');
  }

  Future<List<AdminReview>> getAdminReviews() async {
    final result = await _request('GET', 'admin/reviews') as List<dynamic>;
    return result
        .map((item) => AdminReview.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> deleteReview(String reviewId) async {
    await _request('DELETE', 'admin/reviews/$reviewId');
  }

  Future<AuditLogPage> getAuditLogs({int page = 1}) async =>
      AuditLogPage.fromJson(Map<String, dynamic>.from(await _request(
        'GET',
        'admin/audit-logs',
        query: {'page': '$page', 'pageSize': '30'},
      ) as Map));

  Future<List<int>> downloadCoursesReport() => _download('admin/reports/courses.csv');

  Future<String> trainRecommender() async {
    final result = await _request('POST', 'recommendations/train') as Map;
    return result['message'] as String? ?? 'Modèle entraîné.';
  }

  Future<void> _upload(String path, String field, String filePath) async {
    Future<http.Response> send() async {
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/$path'));
      request.headers['Accept'] = 'application/json';
      final token = await _storage.read(key: _tokenKey);
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath(
        field,
        filePath,
        contentType: MediaType.parse(mimeTypeFor(filePath)),
      ));
      return http.Response.fromStream(await _client.send(request));
    }

    var response = await send();
    if (response.statusCode == 401 && await _refresh()) response = await send();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_errorMessage(response), response.statusCode);
    }
  }

  /// The API checks video MIME types strictly, so they are derived from the extension.
  static String mimeTypeFor(String filePath) {
    final extension = filePath.split('.').last.toLowerCase();
    return const {
          'mp4': 'video/mp4',
          'webm': 'video/webm',
          'ogg': 'video/ogg',
          'vtt': 'text/vtt',
          'jpg': 'image/jpeg',
          'jpeg': 'image/jpeg',
          'png': 'image/png',
          'webp': 'image/webp',
          'pdf': 'application/pdf',
          'zip': 'application/zip',
          'txt': 'text/plain',
          'md': 'text/markdown',
          'csv': 'text/csv',
          'html': 'text/html',
          'doc': 'application/msword',
          'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          'ppt': 'application/vnd.ms-powerpoint',
          'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        }[extension] ??
        'application/octet-stream';
  }

  Future<List<int>> _download(String path) async {
    final response = await _send('GET', path, accept: '*/*');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_errorMessage(response), response.statusCode);
    }
    return response.bodyBytes;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool authenticated = true,
    bool retry = true,
  }) async {
    final response = await _send(
      method,
      path,
      query: query,
      body: body,
      authenticated: authenticated,
      retry: retry,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(_errorMessage(response), response.statusCode);
    }
    return response.bodyBytes.isEmpty
        ? null
        : jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool authenticated = true,
    bool retry = true,
    String accept = 'application/json',
  }) async {
    final uri = Uri.parse('$_baseUrl/$path').replace(queryParameters: query);
    final headers = <String, String>{'Accept': accept};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (authenticated) {
      final token = await _storage.read(key: _tokenKey);
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }

    late http.Response response;
    final encodedBody = body == null ? null : jsonEncode(body);
    switch (method) {
      case 'POST':
        response = await _client.post(uri, headers: headers, body: encodedBody);
        break;
      case 'PUT':
        response = await _client.put(uri, headers: headers, body: encodedBody);
        break;
      case 'DELETE':
        response = await _client.delete(uri, headers: headers, body: encodedBody);
        break;
      case 'GET':
        response = await _client.get(uri, headers: headers);
        break;
      default:
        throw UnsupportedError('HTTP method $method not supported');
    }

    if (response.statusCode == 401 &&
        authenticated &&
        retry &&
        await _refresh()) {
      return _send(method, path,
          query: query, body: body, retry: false, accept: accept);
    }
    return response;
  }

  static String _errorMessage(http.Response response) {
    const fallback = 'Une erreur est survenue.';
    if (response.statusCode == 403) {
      return 'Accès refusé : inscrivez-vous à ce cours pour continuer.';
    }
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['message'] is String) {
        return decoded['message'] as String;
      }
    } on FormatException {
      // Non-JSON error bodies fall back to the generic message.
    }
    return fallback;
  }

  Future<void> _saveTokens(Map<String, dynamic> result) async {
    await _storage.write(key: _tokenKey, value: result['token'] as String?);
    await _storage.write(
      key: _refreshTokenKey,
      value: result['refreshToken'] as String?,
    );
  }

  Future<bool> _refresh() {
    final inProgress = _refreshInProgress;
    if (inProgress != null) return inProgress;

    final pending = _refreshOnce();
    _refreshInProgress = pending;
    return pending.whenComplete(() {
      if (identical(_refreshInProgress, pending)) _refreshInProgress = null;
    });
  }

  Future<bool> _refreshOnce() async {
    final refreshToken = await _storage.read(key: _refreshTokenKey);
    if (refreshToken == null) return false;
    try {
      final result = await _request(
        'POST',
        'auth/refresh',
        body: {'refreshToken': refreshToken},
        authenticated: false,
        retry: false,
      ) as Map<String, dynamic>;
      await _saveTokens(result);
      return true;
    } on ApiException {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _refreshTokenKey);
      return false;
    }
  }

  String _newSessionId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.level,
    required this.durationMinutes,
    required this.thumbnailUrl,
    required this.price,
    this.moduleCount = 0,
    this.enrollmentCount = 0,
    this.averageRating = 0,
    this.reviewCount = 0,
    this.modules = const [],
    this.status = 'Draft',
    this.isPublished = false,
    this.isArchived = false,
    this.rejectionReason,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String level;
  final int durationMinutes;
  final String thumbnailUrl;
  final double price;
  final int moduleCount;
  final int enrollmentCount;
  final double averageRating;
  final int reviewCount;
  final List<CourseModule> modules;
  final String status;
  final bool isPublished;
  final bool isArchived;
  final String? rejectionReason;

  factory Course.fromJson(Map<String, dynamic> json) => Course(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        category: json['category'] as String? ?? '',
        level: json['level'] as String? ?? '',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        moduleCount: (json['moduleCount'] as num?)?.toInt() ??
            (json['modules'] as List<dynamic>?)?.length ?? 0,
        enrollmentCount: (json['enrollmentCount'] as num?)?.toInt() ?? 0,
        averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0,
        reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
        modules: (json['modules'] as List<dynamic>? ?? const [])
            .map((item) => CourseModule.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
        status: json['status']?.toString() ?? 'Draft',
        isPublished: json['isPublished'] as bool? ?? false,
        isArchived: json['isArchived'] as bool? ?? false,
        rejectionReason: json['rejectionReason'] as String?,
      );
}

class CourseModule {
  const CourseModule({
    required this.id,
    required this.title,
    required this.description,
    required this.durationMinutes,
    required this.videoUrl,
    required this.order,
  });

  final String id;
  final String title;
  final String description;
  final int durationMinutes;
  final String videoUrl;
  final int order;

  factory CourseModule.fromJson(Map<String, dynamic> json) => CourseModule(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
        videoUrl: json['videoUrl'] as String? ?? '',
        order: (json['order'] as num?)?.toInt() ?? 0,
      );
}

class ModuleProgress {
  const ModuleProgress({
    required this.moduleId,
    required this.lastPositionSeconds,
    required this.watchedRatio,
    required this.isCompleted,
  });

  final String moduleId;
  final int lastPositionSeconds;
  final double watchedRatio;
  final bool isCompleted;

  factory ModuleProgress.fromJson(Map<String, dynamic> json) => ModuleProgress(
        moduleId: json['moduleId']?.toString() ?? '',
        lastPositionSeconds: (json['lastPositionSeconds'] as num?)?.toInt() ?? 0,
        watchedRatio: (json['watchedRatio'] as num?)?.toDouble() ?? 0,
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

class Enrollment {
  const Enrollment({
    required this.courseId,
    required this.courseTitle,
    required this.progressPercent,
  });

  final String courseId;
  final String courseTitle;
  final int progressPercent;

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
        courseId: json['courseId']?.toString() ?? '',
        courseTitle: json['courseTitle'] as String? ?? '',
        progressPercent: (json['progressPercent'] as num?)?.toInt() ?? 0,
      );
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.text,
    required this.options,
    required this.points,
  });

  final String id;
  final String text;
  final List<String> options;
  final int points;

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
        id: json['id']?.toString() ?? '',
        text: json['text'] as String? ?? '',
        options: (json['options'] as List<dynamic>? ?? const [])
            .map((option) => option.toString())
            .toList(),
        points: (json['points'] as num?)?.toInt() ?? 1,
      );
}

class QuizAnswerDetail {
  const QuizAnswerDetail({
    required this.questionId,
    required this.text,
    required this.userAnswer,
    required this.correctAnswer,
    required this.isCorrect,
    required this.points,
  });

  final String questionId;
  final String text;
  final String? userAnswer;
  final String correctAnswer;
  final bool isCorrect;
  final int points;

  factory QuizAnswerDetail.fromJson(Map<String, dynamic> json) =>
      QuizAnswerDetail(
        questionId: json['questionId']?.toString() ?? '',
        text: json['text'] as String? ?? '',
        userAnswer: json['userAnswer'] as String?,
        correctAnswer: json['correctAnswer'] as String? ?? '',
        isCorrect: json['isCorrect'] as bool? ?? false,
        points: (json['points'] as num?)?.toInt() ?? 1,
      );
}

class QuizResult {
  const QuizResult({
    required this.score,
    required this.maxScore,
    required this.passed,
    required this.percentage,
    required this.details,
  });

  final double score;
  final double maxScore;
  final bool passed;
  final double percentage;
  final List<QuizAnswerDetail> details;

  factory QuizResult.fromJson(Map<String, dynamic> json) => QuizResult(
        score: (json['score'] as num?)?.toDouble() ?? 0,
        maxScore: (json['maxScore'] as num?)?.toDouble() ?? 0,
        passed: json['passed'] as bool? ?? false,
        percentage: (json['percentage'] as num?)?.toDouble() ?? 0,
        details: (json['details'] as List<dynamic>? ?? const [])
            .map((item) => QuizAnswerDetail.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

class Review {
  const Review({
    required this.id,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.userName,
  });

  final String id;
  final int rating;
  final String comment;
  final DateTime? createdAt;
  final String userName;

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: json['id']?.toString() ?? '',
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        comment: json['comment'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
        userName: json['userName'] as String? ?? '',
      );
}

class CourseReviews {
  const CourseReviews({
    required this.averageRating,
    required this.totalReviews,
    required this.reviews,
  });

  final double averageRating;
  final int totalReviews;
  final List<Review> reviews;

  factory CourseReviews.fromJson(Map<String, dynamic> json) => CourseReviews(
        averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0,
        totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
        reviews: (json['reviews'] as List<dynamic>? ?? const [])
            .map((item) =>
                Review.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

class Certificate {
  const Certificate({
    required this.certificateId,
    required this.studentName,
    required this.courseTitle,
    required this.issuedAt,
    required this.score,
    required this.maxScore,
    required this.verificationUrl,
  });

  final String certificateId;
  final String studentName;
  final String courseTitle;
  final DateTime? issuedAt;
  final double score;
  final double maxScore;
  final String verificationUrl;

  factory Certificate.fromJson(Map<String, dynamic> json) => Certificate(
        certificateId: json['certificateId'] as String? ?? '',
        studentName: json['studentName'] as String? ?? '',
        courseTitle: json['courseTitle'] as String? ?? '',
        issuedAt: DateTime.tryParse(json['issuedAt']?.toString() ?? ''),
        score: (json['score'] as num?)?.toDouble() ?? 0,
        maxScore: (json['maxScore'] as num?)?.toDouble() ?? 0,
        verificationUrl: json['verificationUrl'] as String? ?? '',
      );
}

class CourseResource {
  const CourseResource({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
  });

  final String id;
  final String fileName;
  final String contentType;
  final int sizeBytes;

  factory CourseResource.fromJson(Map<String, dynamic> json) => CourseResource(
        id: json['id']?.toString() ?? '',
        fileName: json['fileName'] as String? ?? 'ressource',
        contentType:
            json['contentType'] as String? ?? 'application/octet-stream',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification markedRead() => AppNotification(
        id: id,
        title: title,
        message: message,
        isRead: true,
        createdAt: createdAt,
      );

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        isRead: json['isRead'] as bool? ?? false,
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      );
}

/// `/auth/me` serialises the role enum as a number (0 Student, 1 Instructor, 2 Admin).
String roleName(Object? raw) {
  const roles = ['Student', 'Instructor', 'Admin'];
  if (raw is num && raw >= 0 && raw < roles.length) return roles[raw.toInt()];
  final text = raw?.toString() ?? '';
  return roles.firstWhere(
    (role) => role.toLowerCase() == text.toLowerCase(),
    orElse: () => 'Student',
  );
}

String roleLabel(String role) => switch (role) {
      'Admin' => 'Administrateur',
      'Instructor' => 'Instructeur',
      _ => 'Étudiant',
    };

class Recommendation {
  const Recommendation({required this.course, required this.reason});

  final Course course;
  final String reason;

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
        course: Course.fromJson(json),
        reason: json['recommendationReason'] as String? ?? '',
      );
}

class ChatEntry {
  const ChatEntry({required this.role, required this.content});

  final String role;
  final String content;

  bool get isUser => role == 'user';

  factory ChatEntry.fromJson(Map<String, dynamic> json) => ChatEntry(
        role: json['role'] as String? ?? 'assistant',
        content: json['content'] as String? ?? '',
      );
}

class CourseInput {
  const CourseInput({
    required this.title,
    required this.description,
    required this.category,
    required this.level,
    required this.durationMinutes,
    required this.price,
    this.thumbnailUrl = '',
  });

  final String title;
  final String description;
  final String category;
  final String level;
  final int durationMinutes;
  final double price;
  final String thumbnailUrl;

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'category': category,
        'level': level,
        'durationMinutes': durationMinutes,
        'price': price,
        'thumbnailUrl': thumbnailUrl,
      };
}

class ModuleInput {
  const ModuleInput({
    required this.title,
    required this.description,
    required this.videoUrl,
    required this.durationMinutes,
    required this.order,
  });

  final String title;
  final String description;
  final String videoUrl;
  final int durationMinutes;
  final int order;

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'videoUrl': videoUrl,
        'durationMinutes': durationMinutes,
        'order': order,
      };
}

class ManagedQuestion {
  const ManagedQuestion({
    this.id = '',
    required this.text,
    required this.options,
    required this.correctAnswer,
    this.points = 1,
  });

  final String id;
  final String text;
  final List<String> options;
  final String correctAnswer;
  final int points;

  factory ManagedQuestion.fromJson(Map<String, dynamic> json) => ManagedQuestion(
        id: json['id']?.toString() ?? '',
        text: json['text'] as String? ?? '',
        options: (json['options'] as List<dynamic>? ?? const [])
            .map((option) => option.toString())
            .toList(),
        correctAnswer: json['correctAnswer'] as String? ?? '',
        points: (json['points'] as num?)?.toInt() ?? 1,
      );

  Map<String, dynamic> toJson() => {
        'text': text,
        'options': options,
        'correctAnswer': correctAnswer,
        'points': points,
      };
}

class EnrolledStudent {
  const EnrolledStudent({
    required this.userId,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.enrolledAt,
    required this.progressPercent,
  });

  final String userId;
  final String firstName;
  final String lastName;
  final String email;
  final DateTime? enrolledAt;
  final int progressPercent;

  String get fullName => '$firstName $lastName'.trim();

  factory EnrolledStudent.fromJson(Map<String, dynamic> json) => EnrolledStudent(
        userId: json['userId']?.toString() ?? '',
        firstName: json['firstName'] as String? ?? '',
        lastName: json['lastName'] as String? ?? '',
        email: json['email'] as String? ?? '',
        enrolledAt: DateTime.tryParse(json['enrolledAt']?.toString() ?? ''),
        progressPercent: (json['progressPercent'] as num?)?.toInt() ?? 0,
      );
}

class Prerequisite {
  const Prerequisite({required this.courseId, required this.title});

  final String courseId;
  final String title;

  factory Prerequisite.fromJson(Map<String, dynamic> json) => Prerequisite(
        courseId: json['prerequisiteCourseId']?.toString() ?? '',
        title: json['title'] as String? ?? '',
      );
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.isSuspended,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final bool isSuspended;

  String get fullName => '$firstName $lastName'.trim();

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
        id: json['id']?.toString() ?? '',
        email: json['email'] as String? ?? '',
        firstName: json['firstName'] as String? ?? '',
        lastName: json['lastName'] as String? ?? '',
        role: roleName(json['role']),
        isSuspended: json['isSuspended'] as bool? ?? false,
      );
}

class PendingCourse {
  const PendingCourse({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.moduleCount,
    required this.instructorName,
    required this.instructorEmail,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final int moduleCount;
  final String instructorName;
  final String instructorEmail;

  factory PendingCourse.fromJson(Map<String, dynamic> json) => PendingCourse(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        category: json['category'] as String? ?? '',
        moduleCount: (json['moduleCount'] as num?)?.toInt() ?? 0,
        instructorName: json['instructorName'] as String? ?? '',
        instructorEmail: json['instructorEmail'] as String? ?? '',
      );
}

class CourseCategory {
  const CourseCategory({required this.id, required this.name, required this.isActive});

  final String id;
  final String name;
  final bool isActive;

  factory CourseCategory.fromJson(Map<String, dynamic> json) => CourseCategory(
        id: json['id']?.toString() ?? '',
        name: json['name'] as String? ?? '',
        isActive: json['isActive'] as bool? ?? true,
      );
}

class AdminReview {
  const AdminReview({
    required this.id,
    required this.rating,
    required this.comment,
    required this.courseTitle,
    required this.userName,
    required this.reportReasons,
  });

  final String id;
  final int rating;
  final String comment;
  final String courseTitle;
  final String userName;
  final List<String> reportReasons;

  factory AdminReview.fromJson(Map<String, dynamic> json) => AdminReview(
        id: json['id']?.toString() ?? '',
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        comment: json['comment'] as String? ?? '',
        courseTitle: json['courseTitle'] as String? ?? '',
        userName: json['userName'] as String? ?? '',
        reportReasons: (json['reports'] as List<dynamic>? ?? const [])
            .map((report) => (report as Map)['reason']?.toString() ?? '')
            .where((reason) => reason.isNotEmpty)
            .toList(),
      );
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.action,
    required this.entityType,
    required this.details,
    required this.actor,
    required this.createdAt,
  });

  final String action;
  final String entityType;
  final String details;
  final String actor;
  final DateTime? createdAt;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'] as Map?;
    return AuditLogEntry(
      action: json['action'] as String? ?? '',
      entityType: json['entityType'] as String? ?? '',
      details: json['details'] as String? ?? '',
      actor: actor == null
          ? 'Système'
          : '${actor['firstName'] ?? ''} ${actor['lastName'] ?? ''}'.trim(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

class AuditLogPage {
  const AuditLogPage({required this.page, required this.total, required this.items});

  final int page;
  final int total;
  final List<AuditLogEntry> items;

  factory AuditLogPage.fromJson(Map<String, dynamic> json) => AuditLogPage(
        page: (json['page'] as num?)?.toInt() ?? 1,
        total: (json['total'] as num?)?.toInt() ?? 0,
        items: (json['items'] as List<dynamic>? ?? const [])
            .map((item) => AuditLogEntry.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList(),
      );
}

class ActivitySummary {
  const ActivitySummary({
    required this.id,
    required this.title,
    required this.template,
    required this.ownerName,
    required this.isPublic,
    required this.mine,
  });

  final String id;
  final String title;
  final String template;
  final String ownerName;
  final bool isPublic;
  final bool mine;

  factory ActivitySummary.fromJson(Map<String, dynamic> json) =>
      ActivitySummary(
        id: json['id']?.toString() ?? '',
        title: json['title'] as String? ?? '',
        template: json['template'] as String? ?? '',
        ownerName: json['ownerName'] as String? ?? '',
        isPublic: json['isPublic'] as bool? ?? true,
        mine: json['mine'] as bool? ?? false,
      );
}

class ActivityDetail {
  const ActivityDetail({
    required this.id,
    required this.title,
    required this.template,
    required this.content,
    required this.isPublic,
    required this.canEdit,
  });

  final String id;
  final String title;
  final String template;
  final Map<String, dynamic> content;
  final bool isPublic;
  final bool canEdit;

  factory ActivityDetail.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> content = const {};
    try {
      final raw = json['content'];
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is Map) content = Map<String, dynamic>.from(decoded);
    } catch (_) {
      // Contenu illisible : l'activite s'affichera vide plutot que de planter.
    }
    return ActivityDetail(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      template: json['template'] as String? ?? '',
      content: content,
      isPublic: json['isPublic'] as bool? ?? true,
      canEdit: json['canEdit'] as bool? ?? false,
    );
  }
}
