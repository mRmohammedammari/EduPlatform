part of 'main.dart';

class _QuestionEdit {
  _QuestionEdit({String text = '', List<String>? answers, Set<int>? correct})
      : question = TextEditingController(text: text),
        correct = correct ?? <int>{} {
    for (final answer in answers ?? const ['', '']) {
      this.answers.add(TextEditingController(text: answer));
    }
  }

  final TextEditingController question;
  final List<TextEditingController> answers = [];
  final Set<int> correct;

  void dispose() {
    question.dispose();
    for (final answer in answers) {
      answer.dispose();
    }
  }
}

List<String> _lines(String text) =>
    text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

/// Creation / modification d'une activite : saisie du contenu selon le modele.
class ActivityEditorScreen extends StatefulWidget {
  const ActivityEditorScreen(
      {required this.api, required this.template, this.existing, super.key});

  final ApiService api;
  final String template;
  final ActivityDetail? existing;

  @override
  State<ActivityEditorScreen> createState() => _ActivityEditorScreenState();
}

class _ActivityEditorScreenState extends State<ActivityEditorScreen> {
  late final _ActivityTemplate _info = _templateOf(widget.template)!;
  final _title = TextEditingController();
  final _linesController = TextEditingController();
  final _cloze = TextEditingController();
  final _distractors = TextEditingController();
  final _questions = <_QuestionEdit>[];
  final _pairs = <(TextEditingController, TextEditingController)>[];
  final _groups = <(TextEditingController, TextEditingController)>[];
  bool _wheelQuestions = false;
  bool _isPublic = true;
  bool _saving = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final c = existing?.content ?? const <String, dynamic>{};
    if (existing != null) {
      _title.text = existing.title;
      _isPublic = existing.isPublic;
    }
    _wheelQuestions = c['mode'] == 'questions';
    _linesController.text = _strings(c['items']).join('\n');
    for (final q in _maps(c['questions'])) {
      final answers = _maps(q['answers']);
      _questions.add(_QuestionEdit(
        text: '${q['text']}',
        answers: answers.map((a) => '${a['text']}').toList(),
        correct: {
          for (var i = 0; i < answers.length; i++)
            if (answers[i]['correct'] == true) i
        },
      ));
    }
    for (final p in _maps(c['pairs'])) {
      _pairs.add((TextEditingController(text: '${p['left']}'), TextEditingController(text: '${p['right']}')));
    }
    for (final g in _maps(c['groups'])) {
      _groups.add((TextEditingController(text: '${g['name']}'), TextEditingController(text: _strings(g['items']).join('\n'))));
    }
    final answers = _strings(c['answers']);
    _cloze.text = '${c['text'] ?? ''}'.replaceAllMapped(RegExp(r'\{\{(\d+)\}\}'), (m) {
      final n = int.parse(m.group(1)!) - 1;
      return n >= 0 && n < answers.length ? '[[${answers[n]}]]' : m.group(0)!;
    });
    _distractors.text = _strings(c['distractors']).join(', ');

    if (_questions.isEmpty && (_info.editor == _EditorKind.questions || _info.editor == _EditorKind.wheel)) {
      _questions.add(_QuestionEdit());
    }
    while (_info.editor == _EditorKind.pairs && _pairs.length < 3) {
      _pairs.add((TextEditingController(), TextEditingController()));
    }
    while (_info.editor == _EditorKind.groups && _groups.length < 2) {
      _groups.add((TextEditingController(), TextEditingController()));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _linesController.dispose();
    _cloze.dispose();
    _distractors.dispose();
    for (final q in _questions) {
      q.dispose();
    }
    for (final p in _pairs) {
      p.$1.dispose();
      p.$2.dispose();
    }
    for (final g in _groups) {
      g.$1.dispose();
      g.$2.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _content() {
    List<Map<String, dynamic>> questions() => [
          for (final q in _questions)
            if (q.question.text.trim().isNotEmpty)
              {
                'text': q.question.text.trim(),
                'answers': [
                  for (var i = 0; i < q.answers.length; i++)
                    if (q.answers[i].text.trim().isNotEmpty)
                      {'text': q.answers[i].text.trim(), 'correct': q.correct.contains(i)},
                ],
              },
        ];
    switch (_info.editor) {
      case _EditorKind.lines:
        return {'items': _lines(_linesController.text)};
      case _EditorKind.questions:
        return {'questions': questions()};
      case _EditorKind.wheel:
        return _wheelQuestions
            ? {'mode': 'questions', 'questions': questions()}
            : {'mode': 'simple', 'items': _lines(_linesController.text)};
      case _EditorKind.pairs:
        return {
          'pairs': [
            for (final p in _pairs)
              if (p.$1.text.trim().isNotEmpty || p.$2.text.trim().isNotEmpty)
                {'left': p.$1.text.trim(), 'right': p.$2.text.trim()},
          ]
        };
      case _EditorKind.groups:
        return {
          'groups': [
            for (final g in _groups)
              if (g.$1.text.trim().isNotEmpty || g.$2.text.trim().isNotEmpty)
                {'name': g.$1.text.trim(), 'items': _lines(g.$2.text)},
          ]
        };
      case _EditorKind.cloze:
        final answers = <String>[];
        final text = _cloze.text.replaceAllMapped(RegExp(r'\[\[(.+?)\]\]'), (m) {
          answers.add(m.group(1)!.trim());
          return '{{${answers.length}}}';
        });
        return {
          'text': text,
          'answers': answers,
          'distractors': _distractors.text
              .split(',')
              .map((d) => d.trim())
              .where((d) => d.isNotEmpty)
              .toList(),
        };
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Le titre de l\'activité est obligatoire.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await widget.api.saveActivity(
        id: widget.existing?.id,
        title: _title.text.trim(),
        template: widget.template,
        content: _content(),
        isPublic: _isPublic,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _saving = false;
        });
      }
    }
  }

  Widget _questionEditor() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var qi = 0; qi < _questions.length; qi++)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Expanded(child: Text('Question ${qi + 1}', style: Theme.of(context).textTheme.titleSmall)),
                      if (_questions.length > 1)
                        IconButton(
                            tooltip: 'Supprimer la question',
                            onPressed: () => setState(() => _questions.removeAt(qi).dispose()),
                            icon: const Icon(Icons.delete_outline)),
                    ]),
                    TextField(
                        controller: _questions[qi].question,
                        decoration: const InputDecoration(labelText: 'Question')),
                    for (var ai = 0; ai < _questions[qi].answers.length; ai++)
                      Row(children: [
                        Checkbox(
                          value: _questions[qi].correct.contains(ai),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              if (widget.template != 'wheel') _questions[qi].correct.clear();
                              _questions[qi].correct.add(ai);
                            } else {
                              _questions[qi].correct.remove(ai);
                            }
                          }),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _questions[qi].answers[ai],
                            decoration: InputDecoration(
                                labelText: widget.template == 'wheel'
                                    ? 'Réponse (facultatif)'
                                    : 'Réponse ${ai + 1}'),
                          ),
                        ),
                      ]),
                    if (_questions[qi].answers.length < 6)
                      TextButton.icon(
                          onPressed: () => setState(
                              () => _questions[qi].answers.add(TextEditingController())),
                          icon: const Icon(Icons.add),
                          label: const Text('Ajouter une réponse')),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
              onPressed: () => setState(() => _questions.add(_QuestionEdit())),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter une question')),
          const SizedBox(height: 6),
          const Text('Cochez la bonne réponse de chaque question.'),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final leftLabel = widget.template == 'match-up'
        ? 'Mot-clé'
        : widget.template == 'flash-cards'
            ? 'Recto'
            : 'Indice';
    final rightLabel = widget.template == 'match-up'
        ? 'Description'
        : widget.template == 'flash-cards'
            ? 'Verso'
            : 'Réponse';
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? _info.name : 'Modifier : ${_info.name}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_info.description, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          TextField(
              controller: _title,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Titre de l\'activité')),
          if (_info.editor == _EditorKind.wheel)
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Roue simple')),
                ButtonSegment(value: true, label: Text('Avec questions')),
              ],
              selected: {_wheelQuestions},
              onSelectionChanged: (s) => setState(() => _wheelQuestions = s.first),
            ),
          const SizedBox(height: 12),
          if (_info.editor == _EditorKind.lines || (_info.editor == _EditorKind.wheel && !_wheelQuestions))
            TextField(
              controller: _linesController,
              minLines: 6,
              maxLines: 14,
              decoration: InputDecoration(labelText: 'Contenu', helperText: _info.hint, alignLabelWithHint: true),
            ),
          if (_info.editor == _EditorKind.questions || (_info.editor == _EditorKind.wheel && _wheelQuestions))
            _questionEditor(),
          if (_info.editor == _EditorKind.pairs) ...[
            for (var i = 0; i < _pairs.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(child: TextField(controller: _pairs[i].$1, decoration: InputDecoration(labelText: '$leftLabel ${i + 1}'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _pairs[i].$2, decoration: InputDecoration(labelText: '$rightLabel ${i + 1}'))),
                  if (_pairs.length > 2)
                    IconButton(
                        tooltip: 'Retirer',
                        onPressed: () => setState(() {
                              final p = _pairs.removeAt(i);
                              p.$1.dispose();
                              p.$2.dispose();
                            }),
                        icon: const Icon(Icons.close)),
                ]),
              ),
            OutlinedButton.icon(
                onPressed: () => setState(() => _pairs.add((TextEditingController(), TextEditingController()))),
                icon: const Icon(Icons.add),
                label: const Text('Ajouter une paire')),
          ],
          if (_info.editor == _EditorKind.groups) ...[
            for (var i = 0; i < _groups.length; i++)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: Text('Groupe ${i + 1}', style: Theme.of(context).textTheme.titleSmall)),
                      if (_groups.length > 2)
                        IconButton(
                            tooltip: 'Supprimer le groupe',
                            onPressed: () => setState(() {
                                  final g = _groups.removeAt(i);
                                  g.$1.dispose();
                                  g.$2.dispose();
                                }),
                            icon: const Icon(Icons.delete_outline)),
                    ]),
                    TextField(controller: _groups[i].$1, decoration: const InputDecoration(labelText: 'Nom du groupe')),
                    TextField(
                        controller: _groups[i].$2,
                        minLines: 3,
                        maxLines: 8,
                        decoration: const InputDecoration(labelText: 'Éléments (un par ligne)')),
                  ]),
                ),
              ),
            if (_groups.length < 4)
              OutlinedButton.icon(
                  onPressed: () => setState(() => _groups.add((TextEditingController(), TextEditingController()))),
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter un groupe')),
          ],
          if (_info.editor == _EditorKind.cloze) ...[
            TextField(
              controller: _cloze,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                  labelText: 'Texte', helperText: _info.hint, alignLabelWithHint: true),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _distractors,
              decoration: const InputDecoration(
                  labelText: 'Mots en trop (séparés par des virgules, facultatif)'),
            ),
          ],
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Visible par tous les utilisateurs connectés'),
            value: _isPublic,
            onChanged: (v) => setState(() => _isPublic = v),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error, style: const TextStyle(color: _danger, fontWeight: FontWeight.w700)),
            ),
          FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Enregistrement…' : 'Terminé')),
        ],
      ),
    );
  }
}
