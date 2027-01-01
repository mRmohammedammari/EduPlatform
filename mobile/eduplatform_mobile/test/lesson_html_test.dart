import 'package:eduplatform_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('plain text without tags stays as paragraphs', () {
    final blocks = parseLessonHtml('Numerateur, denominateur.\nDeuxieme ligne');
    expect(blocks.map((b) => b.plainText), ['Numerateur, denominateur.', 'Deuxieme ligne']);
  });

  test('headings, paragraphs and inline formatting are parsed', () {
    final blocks = parseLessonHtml(
        '<h3>L\'alphabet français</h3><p>Le français utilise <strong>accents</strong> et <em>cédille</em>.</p>');
    expect(blocks.length, 2);
    expect(blocks[0].kind, 'h3');
    expect(blocks[0].plainText, 'L\'alphabet français');
    expect(blocks[1].plainText, 'Le français utilise accents et cédille.');
    expect(blocks[1].runs.where((r) => r.bold).single.text, 'accents');
    expect(blocks[1].runs.where((r) => r.italic).single.text, 'cédille');
  });

  test('lists get bullets or numbers and nesting indentation', () {
    final blocks = parseLessonHtml('<ul><li>un</li><li>deux</li></ul><ol><li>a</li><li>b</li></ol>');
    expect(blocks.map((b) => '${b.prefix}${b.plainText}'), ['• un', '• deux', '1. a', '2. b']);
    expect(blocks.every((b) => b.indent == 1), isTrue);
  });

  test('entities are decoded and scripts are dropped', () {
    final blocks = parseLessonHtml('<p>Tom &amp; Jerry &lt;3 &#233;t&#xE9;</p><script>alert(1)</script><p>fin</p>');
    expect(blocks.map((b) => b.plainText), ['Tom & Jerry <3 été', 'fin']);
  });

  test('line breaks, rules, tables and quotes', () {
    final blocks = parseLessonHtml(
        '<p>a<br>b</p><hr><table><tr><td>x</td><td>y</td></tr></table><blockquote>cité</blockquote>');
    expect(blocks[0].plainText, 'a\nb');
    expect(blocks[1].kind, 'hr');
    expect(blocks[2].plainText, 'x  |  y');
    expect(blocks[3].quote, isTrue);
  });

  testWidgets('LessonHtml shows the text and never the raw tags', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: LessonHtml('<h3>Titre</h3><p>Du <strong>texte</strong>.</p><ul><li>point</li></ul>')))));
    final text = tester.widgetList<RichText>(find.byType(RichText)).map((r) => r.text.toPlainText()).join('|');
    expect(text, contains('Titre'));
    expect(text, contains('Du texte.'));
    expect(text, contains('• point'));
    expect(text, isNot(contains('<')));
  });
}
