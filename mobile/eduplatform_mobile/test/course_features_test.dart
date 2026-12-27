import 'dart:async';
import 'dart:convert';

import 'package:eduplatform_mobile/api_service.dart';
import 'package:eduplatform_mobile/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'expired',
      'refresh_token': 'refresh-1',
    });
  });

  test('submitQuiz sends answers and parses the graded result', () async {
    late Map<String, dynamic> sent;
    final api = ApiService(client: MockClient((request) async {
      expect(request.url.path, endsWith('/tests/course-1/submit'));
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return _json({
        'score': 1,
        'maxScore': 2,
        'passed': false,
        'percentage': 50.0,
        'details': [
          {
            'questionId': 'q1',
            'text': 'Q1',
            'userAnswer': 'A',
            'correctAnswer': 'A',
            'isCorrect': true,
            'points': 1,
          },
        ],
      });
    }));

    final result = await api.submitQuiz('course-1', {'q1': 'A'});

    expect(sent['answers'], {'q1': 'A'});
    expect(sent['sessionId'], isNotEmpty);
    expect(result.passed, isFalse);
    expect(result.percentage, 50);
    expect(result.details.single.isCorrect, isTrue);
  });

  test('getCertificate returns null until the quiz is passed', () async {
    final api = ApiService(
        client: MockClient((_) async => _json(
            {'message': 'Réussissez le test pour obtenir le certificat.'},
            409)));

    expect(await api.getCertificate('course-1'), isNull);
  });

  test('PUT requests refresh an expired token and retry once', () async {
    final authHeaders = <String?>[];
    final api = ApiService(client: MockClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        return _json({'token': 'fresh', 'refreshToken': 'refresh-2'});
      }
      expect(request.method, 'PUT');
      authHeaders.add(request.headers['Authorization']);
      return authHeaders.length == 1
          ? http.Response('', 401)
          : _json({'notificationsEnabled': false});
    }));

    expect(await api.setNotificationsEnabled(false), isFalse);
    expect(authHeaders, ['Bearer expired', 'Bearer fresh']);
  });

  test('binary downloads return raw bytes and map 403 to a readable error',
      () async {
    final api = ApiService(
        client: MockClient((request) async => request.url.path.endsWith('/pdf')
            ? http.Response.bytes([37, 80, 68, 70], 200)
            : http.Response('', 403)));

    expect(await api.downloadCertificatePdf('course-1'), [37, 80, 68, 70]);
    await expectLater(
      api.downloadResource('course-1', 'res-1'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
    );
  });

  test('realtime token is refreshed before it expires and hub URL skips /api',
      () async {
    String jwt(DateTime expiresAt) {
      String part(Map<String, Object> json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      return '${part({'alg': 'none'})}.'
          '${part({'exp': expiresAt.millisecondsSinceEpoch ~/ 1000})}.sig';
    }

    FlutterSecureStorage.setMockInitialValues({
      'access_token': jwt(DateTime.now().add(const Duration(seconds: 20))),
      'refresh_token': 'refresh-1',
    });
    final fresh = jwt(DateTime.now().add(const Duration(minutes: 15)));
    var refreshCalls = 0;
    final api = ApiService(client: MockClient((request) async {
      expect(request.url.path, endsWith('/auth/refresh'));
      refreshCalls++;
      return _json({'token': fresh, 'refreshToken': 'refresh-2'});
    }));

    expect(api.notificationsHubUrl, endsWith('/hubs/notifications'));
    expect(api.notificationsHubUrl, isNot(contains('/api/')));
    expect(await api.realtimeAccessToken(), fresh);
    expect(await api.realtimeAccessToken(), fresh);
    expect(refreshCalls, 1);
  });

  testWidgets('NotificationBell counts pushed notifications and shows them',
      (tester) async {
    final live = StreamController<AppNotification>.broadcast();
    addTearDown(live.close);
    final api = ApiService(client: MockClient((_) async => _json([])));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        appBar:
            AppBar(actions: [NotificationBell(api: api, live: live.stream)]),
      ),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);

    live.add(const AppNotification(
      id: 'n1',
      title: 'Test réussi',
      message: 'Score 2/2',
      isRead: false,
      createdAt: null,
    ));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('1'), findsOneWidget);
    expect(find.text('Test réussi — Score 2/2'), findsOneWidget);
  });

  testWidgets(
      'QuizScreen submits answers, shows the correction and allows a retake',
      (tester) async {
    final api = ApiService(client: MockClient((request) async {
      if (request.method == 'GET') {
        return _json([
          {
            'id': 'q1',
            'text': 'Capitale de la France ?',
            'options': ['Paris', 'Lyon'],
            'points': 1
          },
        ]);
      }
      final answers = (jsonDecode(request.body) as Map)['answers'] as Map;
      final correct = answers['q1'] == 'Paris';
      return _json({
        'score': correct ? 1 : 0,
        'maxScore': 1,
        'passed': correct,
        'percentage': correct ? 100 : 0,
        'details': [
          {
            'questionId': 'q1',
            'text': 'Capitale de la France ?',
            'userAnswer': answers['q1'],
            'correctAnswer': 'Paris',
            'isCorrect': correct,
            'points': 1,
          },
        ],
      });
    }));
    const course = Course(
      id: 'course-1',
      title: 'Géographie',
      description: '',
      category: '',
      level: '',
      durationMinutes: 0,
      thumbnailUrl: '',
      price: 0,
    );

    await tester
        .pumpWidget(MaterialApp(home: QuizScreen(api: api, course: course)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Paris'));
    await tester.pump();
    await tester.tap(find.text('Valider mes réponses'));
    await tester.pumpAndSettle();

    expect(find.text('Test réussi !'), findsOneWidget);
    expect(find.text('Certificat'), findsOneWidget);

    await tester.tap(find.text('Repasser'));
    await tester.pumpAndSettle();
    expect(find.text('Valider mes réponses'), findsOneWidget);
    expect(find.text('1 questions · 0 répondue(s)'), findsOneWidget);
  });
}
