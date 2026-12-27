import 'dart:convert';
import 'dart:io';

import 'package:eduplatform_mobile/api_service.dart';
import 'package:eduplatform_mobile/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'token'});
  });

  test('roleName understands numeric and textual roles from the API', () {
    expect(roleName(0), 'Student');
    expect(roleName(1), 'Instructor');
    expect(roleName(2), 'Admin');
    expect(roleName('admin'), 'Admin');
    expect(roleName(null), 'Student');
  });

  test('video upload is multipart with the MIME type the API requires',
      () async {
    final directory = await Directory.systemTemp.createTemp('edu_upload');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}${Platform.pathSeparator}lesson.MP4')
      ..writeAsBytesSync([0, 1, 2]);
    late http.Request captured;
    final api = ApiService(client: MockClient((request) async {
      captured = request;
      return _json({'id': 'm1'});
    }));

    await api.uploadModuleVideo('c1', 'm1', file.path);

    expect(captured.url.path, endsWith('/courses/c1/modules/m1/video'));
    expect(captured.headers['Authorization'], 'Bearer token');
    final body = latin1.decode(captured.bodyBytes);
    expect(body, contains('name="video"'));
    expect(body, contains('content-type: video/mp4'));
  });

  test('permanent course deletion sends the DELETE confirmation', () async {
    late http.Request captured;
    final api = ApiService(client: MockClient((request) async {
      captured = request;
      return http.Response('', 204);
    }));

    await api.deleteArchivedCourse('c1');

    expect(captured.method, 'DELETE');
    expect(captured.url.queryParameters['confirm'], 'DELETE');
  });

  testWidgets(
      'QuestionEditorScreen rejects duplicate answers and returns the chosen one',
      (tester) async {
    ManagedQuestion? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.of(context).push<ManagedQuestion>(
              MaterialPageRoute(builder: (_) => const QuestionEditorScreen()),
            );
          },
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Capitale de la France ?');
    await tester.enterText(fields.at(2), 'Paris');
    await tester.enterText(fields.at(3), 'Paris');
    await tester.tap(find.text('Valider'));
    await tester.pump();
    expect(find.text('Les réponses doivent être différentes.'), findsOneWidget);

    await tester.enterText(fields.at(3), 'Lyon');
    await tester.tap(find.byType(Radio<int>).at(1));
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();

    expect(result?.text, 'Capitale de la France ?');
    expect(result?.options, ['Paris', 'Lyon']);
    expect(result?.correctAnswer, 'Lyon');
  });

  testWidgets('PendingCoursesScreen approves a course and refreshes the queue',
      (tester) async {
    var approved = false;
    final api = ApiService(client: MockClient((request) async {
      if (request.method == 'POST') {
        expect(request.url.path, endsWith('/courses/c1/approve'));
        approved = true;
        return _json({});
      }
      return _json(approved
          ? []
          : [
              {
                'id': 'c1',
                'title': 'Cours à valider',
                'description': 'Description',
                'category': 'Web',
                'moduleCount': 2,
                'instructorName': 'Ada Lovelace',
                'instructorEmail': 'ada@example.test',
              },
            ]);
    }));

    await tester.pumpWidget(MaterialApp(home: PendingCoursesScreen(api: api)));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Cours à valider'), findsOneWidget);

    await tester.tap(find.text('Approuver'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(approved, isTrue);
    expect(find.text('Rien à valider'), findsOneWidget);
  });
}
