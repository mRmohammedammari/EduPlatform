part of 'main.dart';

/// Rendu du contenu HTML d'une lecon sans dependance : le site stocke des lecons en HTML assaini
/// (titres, paragraphes, listes, gras, italique...). On les transforme en blocs de texte mis en forme.
class LessonRun {
  const LessonRun(this.text, {this.bold = false, this.italic = false, this.underline = false, this.code = false});

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool code;
}

class LessonBlock {
  const LessonBlock(this.kind, this.runs, {this.indent = 0, this.prefix = '', this.quote = false});

  /// p, h1..h6, li ou hr.
  final String kind;
  final List<LessonRun> runs;
  final int indent;
  final String prefix;
  final bool quote;

  String get plainText => runs.map((r) => r.text).join();
}

String _decodeEntities(String text) => text
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAllMapped(RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m.group(1)!)))
    .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)))
    .replaceAll('&amp;', '&');

List<LessonBlock> parseLessonHtml(String html) {
  if (!html.contains('<')) {
    return [
      for (final line in _decodeEntities(html).split('\n'))
        if (line.trim().isNotEmpty) LessonBlock('p', [LessonRun(line.trim())]),
    ];
  }
  final blocks = <LessonBlock>[];
  var runs = <LessonRun>[];
  var kind = 'p';
  var bold = 0, italic = 0, underline = 0, code = 0, quote = 0, skip = 0;
  final lists = <List<int>>[]; // [ordered(0/1), compteur]
  var prefix = '';

  void flush() {
    while (runs.isNotEmpty && runs.first.text.trim().isEmpty) {
      runs.removeAt(0);
    }
    while (runs.isNotEmpty && runs.last.text.trim().isEmpty) {
      runs.removeLast();
    }
    if (runs.isNotEmpty) {
      runs[0] = LessonRun(runs.first.text.trimLeft(),
          bold: runs.first.bold, italic: runs.first.italic, underline: runs.first.underline, code: runs.first.code);
      final last = runs.last;
      runs[runs.length - 1] = LessonRun(last.text.trimRight(),
          bold: last.bold, italic: last.italic, underline: last.underline, code: last.code);
      blocks.add(LessonBlock(kind, List.of(runs),
          indent: kind == 'li' ? lists.length : 0, prefix: kind == 'li' ? prefix : '', quote: quote > 0));
    }
    runs = <LessonRun>[];
  }

  const blockTags = {'p', 'div', 'section', 'article', 'table', 'tr', 'pre', 'figure', 'figcaption', 'dl', 'dt', 'dd', 'caption'};
  final token = RegExp(r'<(/?)([a-zA-Z][a-zA-Z0-9]*)[^>]*?(/?)>|<!--.*?-->|([^<]+)|<', dotAll: true);
  for (final m in token.allMatches(html)) {
    final text = m.group(4);
    if (text != null) {
      if (skip > 0) continue;
      final collapsed = _decodeEntities(text).replaceAll(RegExp(r'\s+'), ' ');
      if (collapsed.isNotEmpty) {
        runs.add(LessonRun(collapsed, bold: bold > 0, italic: italic > 0, underline: underline > 0, code: code > 0));
      }
      continue;
    }
    final name = m.group(2)?.toLowerCase();
    if (name == null) continue;
    final closing = m.group(1) == '/';
    if (name == 'script' || name == 'style') {
      skip += closing ? -1 : 1;
      if (skip < 0) skip = 0;
      continue;
    }
    if (skip > 0) continue;
    switch (name) {
      case 'strong':
      case 'b':
        bold += closing ? -1 : 1;
      case 'em':
      case 'i':
        italic += closing ? -1 : 1;
      case 'u':
        underline += closing ? -1 : 1;
      case 'code':
      case 'kbd':
      case 'samp':
        code += closing ? -1 : 1;
      case 'br':
        runs.add(const LessonRun('\n'));
      case 'hr':
        flush();
        blocks.add(const LessonBlock('hr', []));
      case 'td':
      case 'th':
        if (!closing && runs.isNotEmpty) runs.add(const LessonRun('  |  '));
      case 'ul':
      case 'ol':
        flush();
        if (closing) {
          if (lists.isNotEmpty) lists.removeLast();
        } else {
          lists.add([name == 'ol' ? 1 : 0, 0]);
        }
        kind = 'p';
      case 'li':
        flush();
        if (closing) {
          kind = 'p';
        } else {
          kind = 'li';
          if (lists.isNotEmpty && lists.last[0] == 1) {
            lists.last[1]++;
            prefix = '${lists.last[1]}. ';
          } else {
            prefix = '• ';
          }
        }
      case 'blockquote':
        flush();
        quote += closing ? -1 : 1;
        if (quote < 0) quote = 0;
        kind = 'p';
      default:
        if (RegExp(r'^h[1-6]$').hasMatch(name)) {
          flush();
          kind = closing ? 'p' : name;
        } else if (blockTags.contains(name)) {
          flush();
          if (!closing && kind != 'li') kind = 'p';
        }
    }
  }
  flush();
  return blocks;
}

class LessonHtml extends StatelessWidget {
  const LessonHtml(this.html, {super.key});

  final String html;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle(fontSize: 14);
    const headingSize = {'h1': 24.0, 'h2': 21.0, 'h3': 18.0, 'h4': 16.0, 'h5': 15.0, 'h6': 14.0};
    final children = <Widget>[];
    for (final block in parseLessonHtml(html)) {
      if (block.kind == 'hr') {
        children.add(const Divider(height: 24));
        continue;
      }
      final heading = headingSize[block.kind];
      final style = heading == null ? base : base.copyWith(fontSize: heading, fontWeight: FontWeight.w800, height: 1.3);
      Widget text = Text.rich(
        TextSpan(
          style: style,
          children: [
            if (block.prefix.isNotEmpty) TextSpan(text: block.prefix),
            for (final run in block.runs)
              TextSpan(
                text: run.text,
                style: TextStyle(
                  fontWeight: run.bold ? FontWeight.w800 : null,
                  fontStyle: run.italic ? FontStyle.italic : null,
                  decoration: run.underline ? TextDecoration.underline : null,
                  fontFamily: run.code ? 'monospace' : null,
                  backgroundColor: run.code ? const Color(0xFFEEF1EC) : null,
                ),
              ),
          ],
        ),
      );
      if (block.quote) {
        text = Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: _green, width: 3))),
          child: text,
        );
      }
      children.add(Padding(
        padding: EdgeInsets.only(
            left: block.kind == 'li' ? 8.0 * block.indent : 0,
            top: heading != null ? 10 : 0,
            bottom: block.kind == 'li' ? 4 : 10),
        child: text,
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
