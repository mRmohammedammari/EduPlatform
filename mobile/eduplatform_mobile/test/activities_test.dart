import 'dart:convert';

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

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Map<String, dynamic> _a(String text, [bool correct = false]) => {'text': text, 'correct': correct};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'token'});
  });

  test('ActivityDetail decodes the JSON string content and tolerates garbage', () {
    final ok = ActivityDetail.fromJson({
      'id': '1',
      'title': 'T',
      'template': 'wheel',
      'content': jsonEncode({'items': ['a', 'b', 'c']}),
      'canEdit': true,
    });
    expect(ok.content['items'], ['a', 'b', 'c']);
    expect(ok.canEdit, isTrue);
    final bad = ActivityDetail.fromJson({'id': '1', 'title': 'T', 'template': 'wheel', 'content': 'pas du json'});
    expect(bad.content, isEmpty);
  });

  test('activities API: list filters and save body', () async {
    final requests = <http.Request>[];
    final api = ApiService(client: MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET') {
        return _json([
          {'id': 'a1', 'title': 'Quiz', 'template': 'quiz', 'ownerName': 'Prof', 'isPublic': true, 'mine': true}
        ]);
      }
      return _json({'id': 'new-id'}, 201);
    }));
    final list = await api.getActivities(mine: true, template: 'quiz');
    expect(list.single.title, 'Quiz');
    expect(requests.first.url.queryParameters, {'mine': 'true', 'template': 'quiz'});
    final id = await api.saveActivity(
        title: 'Roue', template: 'wheel', content: {'mode': 'simple', 'items': ['a', 'b', 'c']}, isPublic: false);
    expect(id, 'new-id');
    final body = jsonDecode(requests.last.body) as Map<String, dynamic>;
    expect(requests.last.method, 'POST');
    expect(body['template'], 'wheel');
    expect(body['isPublic'], false);
    expect(jsonDecode(body['content'] as String)['items'], ['a', 'b', 'c']);
  });

  testWidgets('quiz: a correct answer scores and the result is shown', (tester) async {
    await tester.pumpWidget(_host(ActivityGame(template: 'quiz', content: {
      'questions': [
        {'text': 'Capitale de la France ?', 'answers': [_a('Paris', true), _a('Lyon')]}
      ]
    })));
    expect(find.text('Capitale de la France ?'), findsOneWidget);
    await tester.tap(find.text('Paris'));
    await tester.pump();
    expect(find.text('Bonne réponse !'), findsOneWidget);
    await tester.tap(find.text('Voir le résultat'));
    await tester.pump();
    expect(find.text('1 / 1'), findsOneWidget);
  });

  testWidgets('group sort: items go to their group and are checked', (tester) async {
    await tester.pumpWidget(_host(const ActivityGame(template: 'group-sort', content: {
      'groups': [
        {'name': 'Cause', 'items': ['parce que']},
        {'name': 'But', 'items': ['pour']},
      ]
    })));
    for (final entry in {'parce que': 'Cause', 'pour': 'But'}.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pump();
      await tester.tap(find.text(entry.value));
      await tester.pump();
    }
    await tester.tap(find.text('Vérifier'));
    await tester.pump();
    expect(find.text('2 / 2 bien placé(s)'), findsOneWidget);
  });

  testWidgets('complete-sentence: the bank words fill the blanks', (tester) async {
    await tester.pumpWidget(_host(const ActivityGame(template: 'complete-sentence', content: {
      'text': 'Le {{1}} mange.',
      'answers': ['chat'],
      'distractors': ['chien'],
    })));
    await tester.tap(find.text('chat'));
    await tester.pump();
    // Le trou est un WidgetSpan : on le touche c'est le premier InkWell de l'arbre.
    await tester.tap(find.byType(InkWell).first);
    await tester.pump();
    await tester.tap(find.text('Vérifier'));
    await tester.pump();
    expect(find.text('1 / 1 correct(s)'), findsOneWidget);
  });

  testWidgets('find-match: wrong taps count as mistakes, right taps finish', (tester) async {
    await tester.pumpWidget(_host(const ActivityGame(template: 'find-match', content: {
      'pairs': [
        {'left': 'grand', 'right': 'petit'},
        {'left': 'chaud', 'right': 'froid'},
      ]
    })));
    for (var round = 0; round < 2; round++) {
      final clue = find.textContaining(RegExp(r'^(grand|chaud)$'));
      final text = (tester.widget<Text>(clue.first)).data;
      final good = text == 'grand' ? 'petit' : 'froid';
      final bad = text == 'grand' ? 'froid' : 'petit';
      if (round == 0) {
        await tester.tap(find.text(bad));
        await tester.pump();
        expect(find.textContaining('Erreurs : 1'), findsOneWidget);
      }
      await tester.tap(find.text(good));
      await tester.pump();
    }
    expect(find.text('Bravo, tout est trouvé !'), findsOneWidget);
    expect(find.text('1 erreur(s)'), findsOneWidget);
  });

  testWidgets('wheel: spinning ends on a result', (tester) async {
    await tester.pumpWidget(_host(const ActivityGame(template: 'wheel', content: {
      'mode': 'simple',
      'items': ['Karim', 'Salma', 'Omar'],
    })));
    await tester.tap(find.text('Tourner'));
    await tester.pump();
    expect(find.text('La roue tourne…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Tourner'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^(Karim|Salma|Omar)$')), findsWidgets);
  });

  testWidgets('editor: lines template posts the cleaned content', (tester) async {
    late http.Request captured;
    final api = ApiService(client: MockClient((request) async {
      captured = request;
      return _json({'id': 'x'}, 201);
    }));
    await tester.pumpWidget(MaterialApp(home: ActivityEditorScreen(api: api, template: 'open-box')));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Mon activité');
    await tester.enterText(fields.at(1), 'a\n\n b \nc');
    await tester.tap(find.text('Terminé'));
    await tester.pumpAndSettle();
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    expect(body['title'], 'Mon activité');
    expect(body['template'], 'open-box');
    expect(jsonDecode(body['content'] as String)['items'], ['a', 'b', 'c']);
  });

  testWidgets('editor: cloze converts [[words]] into numbered blanks', (tester) async {
    late http.Request captured;
    final api = ApiService(client: MockClient((request) async {
      captured = request;
      return _json({'id': 'x'}, 201);
    }));
    await tester.pumpWidget(MaterialApp(home: ActivityEditorScreen(api: api, template: 'complete-sentence')));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Trous');
    await tester.enterText(fields.at(1), 'Le [[soleil]] brille.');
    await tester.enterText(fields.at(2), 'lune, nuage');
    await tester.tap(find.text('Terminé'));
    await tester.pumpAndSettle();
    final content = jsonDecode((jsonDecode(captured.body) as Map<String, dynamic>)['content'] as String) as Map<String, dynamic>;
    expect(content['text'], 'Le {{1}} brille.');
    expect(content['answers'], ['soleil']);
    expect(content['distractors'], ['lune', 'nuage']);
  });

  testWidgets('editor: a missing title is refused before any request', (tester) async {
    var calls = 0;
    final api = ApiService(client: MockClient((request) async {
      calls++;
      return _json({});
    }));
    await tester.pumpWidget(MaterialApp(home: ActivityEditorScreen(api: api, template: 'open-box')));
    await tester.tap(find.text('Terminé'));
    await tester.pump();
    expect(find.text('Le titre de l\'activité est obligatoire.'), findsOneWidget);
    expect(calls, 0);
  });
}
