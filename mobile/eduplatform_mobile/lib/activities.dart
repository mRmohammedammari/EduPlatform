part of 'main.dart';

/// Activites ludiques (quiz, roue, anagramme, tri...) : memes modeles que le site web.
enum _EditorKind { lines, questions, pairs, groups, cloze, wheel }

class _ActivityTemplate {
  const _ActivityTemplate(this.key, this.name, this.description, this.icon,
      this.color, this.editor, this.hint);

  final String key;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final _EditorKind editor;
  final String hint;
}

const _activityTemplates = <_ActivityTemplate>[
  _ActivityTemplate('quiz', 'Quiz', 'Questions à choix multiples.',
      Icons.quiz_outlined, Color(0xFF0EA5E9), _EditorKind.questions,
      'Chaque question a une seule bonne réponse.'),
  _ActivityTemplate('tv-quiz', 'Quiz télévisé', 'Chrono de 20 s et 3 vies.',
      Icons.tv_outlined, Color(0xFF6366F1), _EditorKind.questions,
      'Chaque question a une seule bonne réponse.'),
  _ActivityTemplate('wheel', 'Roue aléatoire', 'Faites tourner la roue.',
      Icons.album_outlined, Color(0xFFF59E0B), _EditorKind.wheel,
      'Au moins 3 éléments.'),
  _ActivityTemplate('open-box', 'Ouvrir la boîte', 'Ouvrez les boîtes une à une.',
      Icons.card_giftcard_outlined, Color(0xFFEC4899), _EditorKind.lines,
      'Un élément par ligne (3 au minimum).'),
  _ActivityTemplate('anagram', 'Anagramme', 'Reformez le mot avec les lettres.',
      Icons.sort_by_alpha, Color(0xFF10B981), _EditorKind.lines,
      'Un mot ou une expression par ligne.'),
  _ActivityTemplate('unjumble', 'Démêler', 'Remettez les mots dans l\'ordre.',
      Icons.extension_outlined, Color(0xFF8B5CF6), _EditorKind.lines,
      'Une phrase par ligne (2 mots au minimum).'),
  _ActivityTemplate('group-sort', 'Trier par groupe', 'Placez chaque élément dans son groupe.',
      Icons.folder_copy_outlined, Color(0xFF14B8A6), _EditorKind.groups,
      '2 à 4 groupes, avec leurs éléments.'),
  _ActivityTemplate('match-up', 'Apparier', 'Associez mot-clé et description.',
      Icons.link, Color(0xFFF43F5E), _EditorKind.pairs,
      'Un mot-clé et sa description par ligne.'),
  _ActivityTemplate('flash-cards', 'Fiches de révision', 'Recto / verso.',
      Icons.style_outlined, Color(0xFF3B82F6), _EditorKind.pairs,
      'Recto (question) et verso (réponse).'),
  _ActivityTemplate('random-cards', 'Cartes aléatoires', 'Tirez des cartes au hasard.',
      Icons.casino_outlined, Color(0xFFEF4444), _EditorKind.lines,
      'Une carte par ligne (2 au minimum).'),
  _ActivityTemplate('complete-sentence', 'Complétez la phrase', 'Texte à trous.',
      Icons.edit_note, Color(0xFF84CC16), _EditorKind.cloze,
      'Entourez les mots à cacher de [[doubles crochets]].'),
  _ActivityTemplate('find-match', 'Trouver la correspondance', 'Éliminez les bonnes réponses.',
      Icons.gps_fixed, Color(0xFFA855F7), _EditorKind.pairs,
      'Un indice et sa réponse par ligne.'),
];

_ActivityTemplate? _templateOf(String key) {
  for (final template in _activityTemplates) {
    if (template.key == key) return template;
  }
  return null;
}

final _rng = math.Random();

List<T> _shuffled<T>(Iterable<T> source) => List<T>.of(source)..shuffle(_rng);

/// Onglet « Activites » : liste des activites et creation (instructeurs).
class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({required this.api, required this.canCreate, super.key});

  final ApiService api;
  final bool canCreate;

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  late bool _mine = widget.canCreate;
  String _template = '';
  int _version = 0;

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _TemplatePickerScreen(api: widget.api),
    ));
    if (saved == true && mounted) setState(() => _version++);
  }

  Future<void> _open(ActivitySummary item) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => ActivityPlayerScreen(api: widget.api, id: item.id),
    ));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Row(
              children: [
                Expanded(
                    child: Text('Activités',
                        style: Theme.of(context).textTheme.headlineSmall)),
                if (widget.canCreate)
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add),
                    label: const Text('Créer'),
                  ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                if (widget.canCreate) ...[
                  ChoiceChip(
                    label: const Text('Mes activités'),
                    selected: _mine,
                    onSelected: (_) => setState(() => _mine = true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Communauté'),
                    selected: !_mine,
                    onSelected: (_) => setState(() => _mine = false),
                  ),
                  const SizedBox(width: 16),
                ],
                ChoiceChip(
                  label: const Text('Tous les modèles'),
                  selected: _template.isEmpty,
                  onSelected: (_) => setState(() => _template = ''),
                ),
                for (final template in _activityTemplates) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(template.name),
                    selected: _template == template.key,
                    onSelected: (_) => setState(() => _template = template.key),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _Loader<List<ActivitySummary>>(
              key: ValueKey('$_mine|$_template|$_version'),
              load: () => widget.api.getActivities(mine: _mine, template: _template),
              builder: (context, items, reload) {
                if (items.isEmpty) {
                  return ListView(
                    padding: const EdgeInsets.all(32),
                    children: [
                      Text(
                        widget.canCreate && _mine
                            ? 'Aucune activité pour le moment. Touchez « Créer » pour choisir un modèle.'
                            : 'Aucune activité pour le moment.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final template = _templateOf(item.template);
                    final color = template?.color ?? _green;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _open(item),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE8EBE4)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: color.withValues(alpha: 0.15),
                              child: Icon(template?.icon ?? Icons.extension, color: color),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.title,
                                      style: Theme.of(context).textTheme.titleMedium),
                                  Text(
                                    '${template?.name ?? item.template} · ${item.ownerName}${item.isPublic ? '' : ' · Privée'}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
}

/// Choix du modele (etape 1 de la creation).
class _TemplatePickerScreen extends StatelessWidget {
  const _TemplatePickerScreen({required this.api});

  final ApiService api;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Choisissez un modèle')),
        body: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _activityTemplates.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final template = _activityTemplates[index];
            return ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE8EBE4))),
              leading: CircleAvatar(
                backgroundColor: template.color.withValues(alpha: 0.15),
                child: Icon(template.icon, color: template.color),
              ),
              title: Text(template.name),
              subtitle: Text(template.description),
              onTap: () async {
                final saved = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                        builder: (_) => ActivityEditorScreen(
                            api: api, template: template.key)));
                if (saved == true && context.mounted) {
                  Navigator.of(context).pop(true);
                }
              },
            );
          },
        ),
      );
}

/// Lecteur d'une activite : charge le contenu puis affiche le jeu du modele.
class ActivityPlayerScreen extends StatefulWidget {
  const ActivityPlayerScreen({required this.api, required this.id, super.key});

  final ApiService api;
  final String id;

  @override
  State<ActivityPlayerScreen> createState() => _ActivityPlayerScreenState();
}

class _ActivityPlayerScreenState extends State<ActivityPlayerScreen> {
  late Future<ActivityDetail> _future = widget.api.getActivity(widget.id);
  int _playKey = 0;

  Future<void> _edit(ActivityDetail detail) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ActivityEditorScreen(api: widget.api, template: detail.template, existing: detail),
    ));
    if (saved == true && mounted) {
      setState(() {
        _future = widget.api.getActivity(widget.id);
        _playKey++;
      });
    }
  }

  Future<void> _delete() async {
    final ok = await _confirm(context,
        title: 'Supprimer l\'activité',
        message: 'Supprimer définitivement cette activité ?',
        confirmLabel: 'Supprimer',
        destructive: true);
    if (!ok || !mounted) return;
    final done = await _runAction(
        context, () => widget.api.deleteActivity(widget.id), 'Activité supprimée.');
    if (done && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ActivityDetail>(
        future: _future,
        builder: (context, snapshot) {
          final detail = snapshot.data;
          return Scaffold(
            appBar: AppBar(
              title: Text(detail?.title ?? 'Activité', overflow: TextOverflow.ellipsis),
              actions: [
                if (detail != null && detail.canEdit) ...[
                  IconButton(
                      tooltip: 'Modifier',
                      onPressed: () => _edit(detail),
                      icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                      tooltip: 'Supprimer',
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline)),
                ],
              ],
            ),
            body: () {
              if (snapshot.hasError) {
                return _RetryState(
                    message: snapshot.error.toString(),
                    onRetry: () async => setState(() {
                          _future = widget.api.getActivity(widget.id);
                        }));
              }
              if (detail == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_templateOf(detail.template)?.name ?? detail.template,
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: ValueKey(_playKey),
                      child: ActivityGame(template: detail.template, content: detail.content),
                    ),
                  ],
                ),
              );
            }(),
          );
        },
      );
}
