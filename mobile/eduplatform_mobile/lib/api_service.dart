import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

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

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool authenticated = true,
    bool retry = true,
  }) async {
    final uri = Uri.parse('$_baseUrl/$path').replace(queryParameters: query);
    final headers = <String, String>{'Accept': 'application/json'};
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
      case 'GET':
        response = await _client.get(uri, headers: headers);
        break;
      default:
        throw UnsupportedError('HTTP method $method not supported');
    }

    if (response.statusCode == 401 && authenticated && retry && await _refresh()) {
      return _request(method, path, query: query, body: body, retry: false);
    }

    final decoded = response.bodyBytes.isEmpty
        ? null
        : jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map<String, dynamic>
          ? decoded['message'] as String? ?? 'Une erreur est survenue.'
          : 'Une erreur est survenue.';
      throw ApiException(message, response.statusCode);
    }
    return decoded;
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