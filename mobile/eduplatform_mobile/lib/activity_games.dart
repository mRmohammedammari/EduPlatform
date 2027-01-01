part of 'main.dart';

List<Map<String, dynamic>> _maps(Object? value) => (value is List ? value : const [])
    .whereType<Map>()
    .map((item) => Map<String, dynamic>.from(item))
    .toList();

List<String> _strings(Object? value) => (value is List ? value : const [])
    .map((item) => item.toString())
    .where((item) => item.trim().isNotEmpty)
    .toList();

/// Choisit le jeu correspondant au modele de l'activite.
class ActivityGame extends StatelessWidget {
  const ActivityGame({required this.template, required this.content, super.key});

  final String template;
  final Map<String, dynamic> content;

  @override
  Widget build(BuildContext context) => switch (template) {
        'quiz' => _QuizGame(questions: _maps(content['questions'])),
        'tv-quiz' => _QuizGame(questions: _maps(content['questions']), tv: true),
        'wheel' => _WheelGame(content: content),
        'open-box' => _OpenBoxGame(items: _strings(content['items'])),
        'anagram' => _BuildGame(items: _strings(content['items'])),
        'unjumble' => _BuildGame(items: _strings(content['items']), words: true),
        'group-sort' => _GroupSortGame(groups: _maps(content['groups'])),
        'match-up' => _MatchUpGame(pairs: _maps(content['pairs'])),
        'flash-cards' => _FlashCardsGame(pairs: _maps(content['pairs'])),
        'random-cards' => _RandomCardsGame(items: _strings(content['items'])),
        'complete-sentence' => _ClozeGame(content: content),
        'find-match' => _FindMatchGame(pairs: _maps(content['pairs'])),
        _ => const Text('Ce modèle d\'activité n\'est pas pris en charge.'),
      };
}

Widget _feedback(BuildContext context, bool ok, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: ok ? _green : _danger, fontWeight: FontWeight.w800)),
    );

Widget _tile(String text,
        {required VoidCallback? onTap,
        Color? color,
        bool selected = false,
        Key? key}) =>
    Material(
      key: key,
      color: selected
          ? _green
          : (color ?? Colors.white),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? _green : const Color(0xFFCBD5D1), width: 1.5),
          ),
          child: Text(text,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: selected ? Colors.white : const Color(0xFF17302A))),
        ),
      ),
    );

Widget _resultCard(BuildContext context, String title, String score, VoidCallback onRestart) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(score,
              style: Theme.of(context)
                  .textTheme
                  .displaySmall
                  ?.copyWith(color: _green, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRestart, child: const Text('Rejouer')),
        ],
      ),
    );

// ------------------------------------------------------------------ Quiz / Quiz televise
class _QuizGame extends StatefulWidget {
  const _QuizGame({required this.questions, this.tv = false});

  final List<Map<String, dynamic>> questions;
  final bool tv;

  @override
  State<_QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends State<_QuizGame> {
  late List<Map<String, dynamic>> _questions;
  List<int> _order = [];
  int _index = 0, _score = 0, _lives = 3, _timeLeft = 20, _selected = -1;
  bool _finished = false, _revealed = false, _timedOut = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _answers(int q) => _maps(_questions[q]['answers']);

  void _restart() {
    _questions = widget.questions.where((q) => _maps(q['answers']).length >= 2).toList();
    _index = 0;
    _score = 0;
    _lives = 3;
    _finished = false;
    _startQuestion();
  }

  void _startQuestion() {
    _timer?.cancel();
    _selected = -1;
    _revealed = false;
    _timedOut = false;
    _timeLeft = 20;
    if (_questions.isEmpty) return;
    _order = _shuffled(List.generate(_answers(_index).length, (i) => i));
    if (widget.tv) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_revealed || !mounted) return;
        setState(() {
          _timeLeft--;
          if (_timeLeft <= 0) {
            _timedOut = true;
            _reveal(-1);
          }
        });
      });
    }
  }

  void _reveal(int answer) {
    _timer?.cancel();
    _selected = answer;
    _revealed = true;
    final correct = answer >= 0 && _answers(_index)[answer]['correct'] == true;
    if (correct) {
      _score++;
    } else if (widget.tv) {
      _lives--;
    }
  }

  void _next() {
    if (_index + 1 >= _questions.length || (widget.tv && _lives <= 0)) {
      _timer?.cancel();
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _startQuestion();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) return const Text('Cette activité ne contient aucune question.');
    if (_finished) {
      return _resultCard(
          context,
          widget.tv && _lives <= 0 ? 'Plus de vies !' : 'Terminé !',
          '$_score / ${_questions.length}',
          () => setState(_restart));
    }
    final answers = _answers(_index);
    final correct = _selected >= 0 && answers[_selected]['correct'] == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Question ${_index + 1} / ${_questions.length}'),
            if (widget.tv) Text('${'❤️' * _lives}${'🖤' * (3 - _lives)}  ⏱ $_timeLeft s'),
            Text('Score : $_score'),
          ],
        ),
        const SizedBox(height: 16),
        Text('${_questions[_index]['text']}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        for (final i in _order)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _tile(
              '${answers[i]['text']}',
              color: !_revealed
                  ? null
                  : answers[i]['correct'] == true
                      ? const Color(0xFFD1FAE5)
                      : (i == _selected ? const Color(0xFFFEE2E2) : null),
              onTap: _revealed ? null : () => setState(() => _reveal(i)),
            ),
          ),
        if (_revealed) ...[
          _feedback(context, correct,
              _timedOut ? 'Temps écoulé !' : (correct ? 'Bonne réponse !' : 'Mauvaise réponse.')),
          FilledButton(
              onPressed: _next,
              child: Text(_index + 1 >= _questions.length || (widget.tv && _lives <= 0)
                  ? 'Voir le résultat'
                  : 'Question suivante')),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Roue aleatoire
class _WheelPainter extends CustomPainter {
  _WheelPainter(this.labels);

  final List<String> labels;
  static const _palette = [
    Color(0xFF0EA5E9), Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF10B981),
    Color(0xFF8B5CF6), Color(0xFFEF4444), Color(0xFF14B8A6), Color(0xFF6366F1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final n = labels.length;
    final step = 2 * math.pi / n;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < n; i++) {
      final start = -math.pi / 2 + i * step;
      paint.color = _palette[i % _palette.length];
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start, step, true, paint);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + step / 2);
      final text = labels[i].length > 14 ? '${labels[i].substring(0, 13)}…' : labels[i];
      final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: n > 12 ? 9 : 13)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: radius * 0.75);
      painter.paint(canvas, Offset(radius - 10 - painter.width, -painter.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(center, 10, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.labels != labels;
}

class _WheelGame extends StatefulWidget {
  const _WheelGame({required this.content});

  final Map<String, dynamic> content;

  @override
  State<_WheelGame> createState() => _WheelGameState();
}

class _WheelGameState extends State<_WheelGame> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(seconds: 4));
  double _from = 0, _to = 0;
  bool _spinning = false;
  int _result = -1, _picked = -1;

  bool get _questions => widget.content['mode'] == 'questions';
  List<Map<String, dynamic>> get _questionItems => _maps(widget.content['questions']);
  List<String> get _labels => _questions
      ? _questionItems.map((q) => '${q['text']}').toList()
      : _strings(widget.content['items']);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    final n = _labels.length;
    if (n == 0 || _spinning) return;
    final target = _rng.nextInt(n);
    final center = (target + 0.5) * 2 * math.pi / n;
    final current = _to % (2 * math.pi);
    setState(() {
      _spinning = true;
      _result = -1;
      _picked = -1;
      _from = _to;
      _to = _to + 2 * math.pi * 5 + ((2 * math.pi - center) - current + 4 * math.pi) % (2 * math.pi);
    });
    _controller.reset();
    await _controller.forward();
    if (!mounted) return;
    setState(() {
      _spinning = false;
      _result = target;
    });
  }

  @override
  Widget build(BuildContext context) {
    final labels = _labels;
    if (labels.length < 3) return const Text('Cette roue n\'a pas assez d\'éléments.');
    final answers = _result >= 0 && _questions ? _maps(_questionItems[_result]['answers']) : const <Map<String, dynamic>>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: Icon(Icons.arrow_drop_down, color: _danger, size: 40)),
        Center(
          child: SizedBox(
            width: 300,
            height: 300,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = Curves.easeOutCubic.transform(_controller.value);
                return Transform.rotate(angle: _from + (_to - _from) * t, child: child);
              },
              child: CustomPaint(painter: _WheelPainter(labels)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _spinning ? null : _spin,
            child: Text(_spinning ? 'La roue tourne…' : 'Tourner')),
        if (_result >= 0 && !_spinning) ...[
          const SizedBox(height: 16),
          Text(labels[_result],
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
          for (var i = 0; i < answers.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _tile('${answers[i]['text']}',
                  color: _picked < 0
                      ? null
                      : answers[i]['correct'] == true
                          ? const Color(0xFFD1FAE5)
                          : (_picked == i ? const Color(0xFFFEE2E2) : null),
                  onTap: _picked >= 0 ? null : () => setState(() => _picked = i)),
            ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Ouvrir la boite
class _OpenBoxGame extends StatefulWidget {
  const _OpenBoxGame({required this.items});

  final List<String> items;

  @override
  State<_OpenBoxGame> createState() => _OpenBoxGameState();
}

class _OpenBoxGameState extends State<_OpenBoxGame> {
  final _opened = <int>{};

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text('Touchez une boîte pour l\'ouvrir. ${_opened.length} / ${widget.items.length} ouverte(s).'),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                InkWell(
                  onTap: () => setState(() => _opened.contains(i) ? _opened.remove(i) : _opened.add(i)),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: _opened.contains(i) ? Colors.white : const Color(0xFF0EA5E9),
                      border: Border.all(color: const Color(0xFF0EA5E9), width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _opened.contains(i) ? widget.items[i] : '${i + 1}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: _opened.contains(i) ? 14 : 28,
                          color: _opened.contains(i) ? const Color(0xFF17302A) : Colors.white),
                    ),
                  ),
                ),
            ],
          ),
          TextButton(onPressed: () => setState(_opened.clear), child: const Text('Tout refermer')),
        ],
      );
}

// ------------------------------------------------------------------ Anagramme / Demeler
class _BuildGame extends StatefulWidget {
  const _BuildGame({required this.items, this.words = false});

  final List<String> items;
  final bool words;

  @override
  State<_BuildGame> createState() => _BuildGameState();
}

class _BuildGameState extends State<_BuildGame> {
  List<String> _tokens = [];
  List<int> _pool = [], _placed = [];
  int _index = 0, _score = 0;
  bool _finished = false, _checked = false, _correct = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final item = widget.items[_index];
    _tokens = widget.words
        ? item.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList()
        : item.runes.map(String.fromCharCode).where((c) => c.trim().isNotEmpty).toList();
    final order = List.generate(_tokens.length, (i) => i);
    var pool = _shuffled(order);
    for (var attempt = 0; attempt < 20 && _tokens.length > 1; attempt++) {
      if (pool.join(',') != order.join(',') || _tokens.toSet().length < 2) break;
      pool = _shuffled(order);
    }
    _pool = pool;
    _placed = [];
    _checked = false;
    _correct = false;
  }

  void _check() {
    final joined = _placed.map((t) => _tokens[t]).join(widget.words ? ' ' : '');
    final item = widget.items[_index];
    final expected = widget.words
        ? item.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ')
        : item.replaceAll(RegExp(r'\s+'), '');
    setState(() {
      _correct = joined.toLowerCase() == expected.toLowerCase();
      if (_correct) _score++;
      _checked = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const Text('Cette activité est vide.');
    if (_finished) {
      return _resultCard(context, 'Terminé !', '$_score / ${widget.items.length}', () {
        setState(() {
          _index = 0;
          _score = 0;
          _finished = false;
          _load();
        });
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${widget.words ? 'Phrase' : 'Mot'} ${_index + 1} / ${widget.items.length} · Score : $_score'),
        const SizedBox(height: 8),
        Text(widget.words
            ? 'Touchez les mots pour reconstituer la phrase.'
            : 'Touchez les lettres pour former le mot ou l\'expression.'),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _checked ? (_correct ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2)) : const Color(0xFFF4F6F3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFCBD5D1)),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_placed.isEmpty) const Text('Votre réponse apparaît ici'),
              for (final t in _placed)
                _tile(_tokens[t],
                    onTap: _checked ? null : () => setState(() {
                          _placed.remove(t);
                          _pool.add(t);
                        })),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _pool)
              _tile(_tokens[t],
                  onTap: _checked ? null : () => setState(() {
                        _pool.remove(t);
                        _placed.add(t);
                      })),
          ],
        ),
        const SizedBox(height: 16),
        if (!_checked)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                  onPressed: _placed.isEmpty ? null : () => setState(() { _pool.addAll(_placed); _placed.clear(); }),
                  child: const Text('Effacer')),
              const SizedBox(width: 12),
              FilledButton(onPressed: _pool.isEmpty ? _check : null, child: const Text('Vérifier')),
            ],
          )
        else ...[
          _feedback(context, _correct, _correct ? 'Correct !' : 'Non. La réponse était : ${widget.items[_index]}'),
          FilledButton(
              onPressed: () => setState(() {
                    if (_index + 1 >= widget.items.length) {
                      _finished = true;
                    } else {
                      _index++;
                      _load();
                    }
                  }),
              child: Text(_index + 1 >= widget.items.length ? 'Voir le résultat' : 'Suivant')),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Trier par groupe
class _GroupSortGame extends StatefulWidget {
  const _GroupSortGame({required this.groups});

  final List<Map<String, dynamic>> groups;

  @override
  State<_GroupSortGame> createState() => _GroupSortGameState();
}

class _GroupSortGameState extends State<_GroupSortGame> {
  final _texts = <String>[];
  final _owner = <int, int>{};
  List<int> _tray = [];
  List<List<int>> _placed = [];
  int? _selected;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _texts.clear();
    _owner.clear();
    for (var g = 0; g < widget.groups.length; g++) {
      for (final item in _strings(widget.groups[g]['items'])) {
        _owner[_texts.length] = g;
        _texts.add(item);
      }
    }
    _tray = _shuffled(List.generate(_texts.length, (i) => i));
    _placed = widget.groups.map((_) => <int>[]).toList();
    _selected = null;
    _checked = false;
  }

  void _drop(int group) {
    final item = _selected;
    if (item == null || _checked) return;
    setState(() {
      _tray.remove(item);
      for (final list in _placed) {
        list.remove(item);
      }
      _placed[group].add(item);
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_texts.isEmpty) return const Text('Cette activité est vide.');
    final good = _owner.entries.where((e) => _placed[e.value].contains(e.key)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Touchez un élément, puis le groupe où il va.'),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final item in _tray)
            _tile(_texts[item],
                selected: _selected == item,
                onTap: _checked ? null : () => setState(() => _selected = _selected == item ? null : item)),
          if (_tray.isEmpty) const Text('Tous les éléments sont placés.'),
        ]),
        const SizedBox(height: 14),
        for (var g = 0; g < widget.groups.length; g++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _drop(g),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _selected != null ? const Color(0xFFEFF6F3) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _selected != null ? _green : const Color(0xFFCBD5D1), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${widget.groups[g]['name']}', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final item in _placed[g])
                        _tile(_texts[item],
                            color: !_checked
                                ? null
                                : (_owner[item] == g ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2)),
                            onTap: _checked ? null : () => setState(() {
                                  _placed[g].remove(item);
                                  _tray.add(item);
                                })),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          OutlinedButton(onPressed: () => setState(_restart), child: const Text('Recommencer')),
          const SizedBox(width: 12),
          FilledButton(
              onPressed: _tray.isEmpty && !_checked ? () => setState(() => _checked = true) : null,
              child: const Text('Vérifier')),
        ]),
        if (_checked) _feedback(context, good == _texts.length, '$good / ${_texts.length} bien placé(s)'),
      ],
    );
  }
}

// ------------------------------------------------------------------ Apparier
class _MatchUpGame extends StatefulWidget {
  const _MatchUpGame({required this.pairs});

  final List<Map<String, dynamic>> pairs;

  @override
  State<_MatchUpGame> createState() => _MatchUpGameState();
}

class _MatchUpGameState extends State<_MatchUpGame> {
  List<int> _slots = [], _bank = [];
  int? _selected;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _slots = List.filled(widget.pairs.length, -1);
    _bank = _shuffled(List.generate(widget.pairs.length, (i) => i));
    _selected = null;
    _checked = false;
  }

  void _tapSlot(int slot) {
    if (_checked) return;
    setState(() {
      final def = _selected;
      if (def == null) {
        if (_slots[slot] >= 0) {
          _bank.add(_slots[slot]);
          _slots[slot] = -1;
        }
        return;
      }
      final from = _slots.indexOf(def);
      if (from >= 0) _slots[from] = -1;
      _bank.remove(def);
      if (_slots[slot] >= 0) _bank.add(_slots[slot]);
      _slots[slot] = def;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pairs.isEmpty) return const Text('Cette activité est vide.');
    final good = [for (var i = 0; i < _slots.length; i++) if (_slots[i] == i) i].length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Touchez une description, puis le mot-clé qui lui correspond.'),
        const SizedBox(height: 10),
        for (var i = 0; i < widget.pairs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(10)),
                  child: Text('${widget.pairs[i]['left']}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () => _tapSlot(i),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(minHeight: 46),
                    decoration: BoxDecoration(
                      color: !_checked || _slots[i] < 0
                          ? Colors.white
                          : (_slots[i] == i ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2)),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _selected != null ? _green : const Color(0xFFCBD5D1), width: 1.5),
                    ),
                    child: Text(_slots[i] >= 0 ? '${widget.pairs[_slots[i]]['right']}' : 'Déposez ici'),
                  ),
                ),
              ),
            ]),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final def in _bank)
            _tile('${widget.pairs[def]['right']}',
                selected: _selected == def,
                onTap: _checked ? null : () => setState(() => _selected = _selected == def ? null : def)),
          if (_bank.isEmpty) const Text('Toutes les descriptions sont placées.'),
        ]),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          OutlinedButton(onPressed: () => setState(_restart), child: const Text('Recommencer')),
          const SizedBox(width: 12),
          FilledButton(
              onPressed: _bank.isEmpty && !_checked ? () => setState(() => _checked = true) : null,
              child: const Text('Vérifier')),
        ]),
        if (_checked) _feedback(context, good == _slots.length, '$good / ${_slots.length} correct(s)'),
      ],
    );
  }
}

// ------------------------------------------------------------------ Fiches de revision
class _FlashCardsGame extends StatefulWidget {
  const _FlashCardsGame({required this.pairs});

  final List<Map<String, dynamic>> pairs;

  @override
  State<_FlashCardsGame> createState() => _FlashCardsGameState();
}

class _FlashCardsGameState extends State<_FlashCardsGame> {
  List<int> _deck = [];
  int _index = 0, _known = 0;
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    _shuffle();
  }

  void _shuffle() {
    _deck = _shuffled(List.generate(widget.pairs.length, (i) => i));
    _index = 0;
    _known = 0;
    _flipped = false;
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= _deck.length) return;
    setState(() {
      _index = next;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_deck.isEmpty) return const Text('Cette activité est vide.');
    final card = widget.pairs[_deck[_index]];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fiche ${_index + 1} / ${_deck.length} · Je sais : $_known', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        InkWell(
          onTap: () => setState(() => _flipped = !_flipped),
          child: Container(
            height: 220,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _flipped ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
              border: Border.all(color: _flipped ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6), width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_flipped ? 'RÉPONSE' : 'QUESTION', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 10),
              Text(_flipped ? '${card['right']}' : '${card['left']}',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              Text('Touchez pour retourner', style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          OutlinedButton(onPressed: _index == 0 ? null : () => _go(-1), child: const Text('← Précédente')),
          if (_flipped) ...[
            OutlinedButton(onPressed: () => _go(1), child: const Text('À revoir')),
            FilledButton(
                onPressed: () {
                  _known++;
                  _go(1);
                  setState(() {});
                },
                child: const Text('Je sais')),
          ],
          OutlinedButton(onPressed: _index + 1 >= _deck.length ? null : () => _go(1), child: const Text('Suivante →')),
        ]),
        TextButton(onPressed: () => setState(_shuffle), child: const Text('Mélanger')),
      ],
    );
  }
}

// ------------------------------------------------------------------ Cartes aleatoires
class _RandomCardsGame extends StatefulWidget {
  const _RandomCardsGame({required this.items});

  final List<String> items;

  @override
  State<_RandomCardsGame> createState() => _RandomCardsGameState();
}

class _RandomCardsGameState extends State<_RandomCardsGame> {
  List<int> _order = [];
  int _drawn = 0;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _order = _shuffled(List.generate(widget.items.length, (i) => i));
    _drawn = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const Text('Cette activité est vide.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$_drawn / ${widget.items.length} cartes tirées', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Container(
          height: 200,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _drawn == 0 ? const Color(0xFFEF4444) : Colors.white,
            border: Border.all(color: const Color(0xFFEF4444), width: 3),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(_drawn == 0 ? '🃏' : widget.items[_order[_drawn - 1]],
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: _drawn == 0 ? 56 : 24, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          FilledButton(
              onPressed: _drawn >= _order.length ? null : () => setState(() => _drawn++),
              child: Text(_drawn == 0 ? 'Tirer une carte' : 'Carte suivante')),
          OutlinedButton(onPressed: () => setState(_reset), child: const Text('Mélanger à nouveau')),
        ]),
        if (_drawn > 1) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            const Text('Déjà tirées :'),
            for (var i = _drawn - 2; i >= 0; i--) Chip(label: Text(widget.items[_order[i]])),
          ]),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ Completez la phrase
class _ClozeGame extends StatefulWidget {
  const _ClozeGame({required this.content});

  final Map<String, dynamic> content;

  @override
  State<_ClozeGame> createState() => _ClozeGameState();
}

class _ClozeGameState extends State<_ClozeGame> {
  final _segments = <(String, int)>[];
  List<String> _words = [], _answers = [];
  List<int> _slots = [], _bank = [];
  int? _selected;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    final text = '${widget.content['text'] ?? ''}';
    _answers = _strings(widget.content['answers']);
    _segments.clear();
    var last = 0;
    for (final m in RegExp(r'\{\{(\d+)\}\}').allMatches(text)) {
      if (m.start > last) _segments.add((text.substring(last, m.start), -1));
      _segments.add(('', int.parse(m.group(1)!) - 1));
      last = m.end;
    }
    if (last < text.length) _segments.add((text.substring(last), -1));
    _words = [..._answers, ..._strings(widget.content['distractors'])];
    _slots = List.filled(_answers.length, -1);
    _bank = _shuffled(List.generate(_words.length, (i) => i));
    _selected = null;
    _checked = false;
  }

  bool _ok(int blank) =>
      _slots[blank] >= 0 && _words[_slots[blank]].toLowerCase() == _answers[blank].toLowerCase();

  void _tapBlank(int blank) {
    if (_checked || blank < 0 || blank >= _slots.length) return;
    setState(() {
      final word = _selected;
      if (word == null) {
        if (_slots[blank] >= 0) {
          _bank.add(_slots[blank]);
          _slots[blank] = -1;
        }
        return;
      }
      final from = _slots.indexOf(word);
      if (from >= 0) _slots[from] = -1;
      _bank.remove(word);
      if (_slots[blank] >= 0) _bank.add(_slots[blank]);
      _slots[blank] = word;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_answers.isEmpty) return const Text('Cette activité est vide.');
    final good = [for (var i = 0; i < _slots.length; i++) if (_ok(i)) i].length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Touchez un mot, puis le trou à remplir. Touchez un trou rempli pour le vider.'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0xFFF4F6F3), borderRadius: BorderRadius.circular(12)),
          child: Text.rich(TextSpan(
            style: const TextStyle(fontSize: 18, height: 2.2, color: Color(0xFF17302A)),
            children: [
              for (final seg in _segments)
                if (seg.$2 < 0)
                  TextSpan(text: seg.$1)
                else if (seg.$2 < _slots.length)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: InkWell(
                      onTap: () => _tapBlank(seg.$2),
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 70),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: !_checked
                              ? Colors.white
                              : (_ok(seg.$2) ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2)),
                          border: Border(bottom: BorderSide(color: _selected != null ? _green : const Color(0xFF94A3A0), width: 3)),
                        ),
                        child: Text(_slots[seg.$2] >= 0 ? _words[_slots[seg.$2]] : ' ',
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
            ],
          )),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in _bank)
            _tile(_words[w],
                selected: _selected == w,
                onTap: _checked ? null : () => setState(() => _selected = _selected == w ? null : w)),
          if (_bank.isEmpty) const Text('Tous les mots sont placés.'),
        ]),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          OutlinedButton(onPressed: () => setState(_restart), child: const Text('Recommencer')),
          const SizedBox(width: 12),
          FilledButton(
              onPressed: !_slots.contains(-1) && !_checked ? () => setState(() => _checked = true) : null,
              child: const Text('Vérifier')),
        ]),
        if (_checked) _feedback(context, good == _slots.length, '$good / ${_slots.length} correct(s)'),
      ],
    );
  }
}

// ------------------------------------------------------------------ Trouver la correspondance
class _FindMatchGame extends StatefulWidget {
  const _FindMatchGame({required this.pairs});

  final List<Map<String, dynamic>> pairs;

  @override
  State<_FindMatchGame> createState() => _FindMatchGameState();
}

class _FindMatchGameState extends State<_FindMatchGame> {
  List<int> _clues = [], _tiles = [];
  int _total = 0, _mistakes = 0, _wrong = -1;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _total = widget.pairs.length;
    _mistakes = 0;
    _wrong = -1;
    _clues = _shuffled(List.generate(_total, (i) => i));
    _tiles = _shuffled(List.generate(_total, (i) => i));
  }

  @override
  Widget build(BuildContext context) {
    if (_total == 0) return const Text('Cette activité est vide.');
    if (_clues.isEmpty) {
      return _resultCard(context, 'Bravo, tout est trouvé !', '$_mistakes erreur(s)',
          () => setState(_restart));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Restant : ${_clues.length} / $_total · Erreurs : $_mistakes', textAlign: TextAlign.center),
        const SizedBox(height: 14),
        Text('${widget.pairs[_clues.first]['left']}',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final tile in _tiles)
            _tile('${widget.pairs[tile]['right']}',
                color: _wrong == tile ? const Color(0xFFFEE2E2) : null,
                onTap: () => setState(() {
                      if (tile == _clues.first) {
                        _tiles.remove(tile);
                        _clues.removeAt(0);
                        _wrong = -1;
                      } else {
                        _mistakes++;
                        _wrong = tile;
                      }
                    })),
        ]),
      ],
    );
  }
}
