part of 'main.dart';

class _InstructorData {
  const _InstructorData(this.analytics, this.courses);

  final Map<String, dynamic> analytics;
  final List<Course> courses;
}

/// "Enseigner" tab for instructors and admins.
class InstructorDashboardScreen extends StatelessWidget {
  const InstructorDashboardScreen({required this.api, super.key});

  final ApiService api;

  Future<_InstructorData> _load() async {
    final results = await Future.wait<Object>([
      api.getInstructorAnalytics(),
      api.getMyCourses(),
    ]);
    return _InstructorData(
      results[0] as Map<String, dynamic>,
      results[1] as List<Course>,
    );
  }

  @override
  Widget build(BuildContext context) => _Loader<_InstructorData>(
        load: _load,
        builder: (context, data, reload) {
          final stats = data.analytics;
          Future<void> openCourse(String courseId) async {
            await Navigator.of(context).push<void>(MaterialPageRoute(
              builder: (_) =>
                  InstructorCourseScreen(api: api, courseId: courseId),
            ));
            await reload();
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text('Espace instructeur',
                          style: Theme.of(context).textTheme.headlineSmall)),
                  FilledButton.icon(
                    onPressed: () async {
                      final course = await Navigator.of(context)
                          .push<Course>(MaterialPageRoute(
                        builder: (_) => CourseEditorScreen(api: api),
                      ));
                      if (course != null) await openCourse(course.id);
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Cours'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _StatGrid(stats: [
                _Stat('Cours', _num(stats['totalCourses']),
                    Icons.library_books_outlined),
                _Stat('Publiés', _num(stats['publishedCourses']), Icons.public),
                _Stat('En validation', _num(stats['pendingCourses']),
                    Icons.hourglass_top),
                _Stat('Inscriptions', _num(stats['totalEnrollments']),
                    Icons.groups_outlined),
                _Stat('Tentatives de test', _num(stats['totalQuizAttempts']),
                    Icons.quiz_outlined),
                _Stat('Taux de réussite', '${_num(stats['passRate'])} %',
                    Icons.emoji_events_outlined),
              ]),
              const _SectionTitle('Mes cours'),
              if (data.courses.isEmpty)
                const _EmptyState(
                  icon: Icons.school_outlined,
                  title: 'Aucun cours',
                  message: 'Crée ton premier cours pour commencer.',
                )
              else
                ...data.courses.map((course) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          title: Text(course.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              children: [
                                _StatusChip(course: course),
                                const SizedBox(width: 8),
                                Text('${course.modules.length} modules'),
                              ],
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => openCourse(course.id),
                        ),
                      ),
                    )),
            ],
          );
        },
      );
}

class CourseEditorScreen extends StatefulWidget {
  const CourseEditorScreen({required this.api, this.course, super.key});

  final ApiService api;
  final Course? course;

  @override
  State<CourseEditorScreen> createState() => _CourseEditorScreenState();
}

class _CourseEditorScreenState extends State<CourseEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.course?.title);
  late final _description =
      TextEditingController(text: widget.course?.description);
  late final _category = TextEditingController(text: widget.course?.category);
  late final _duration = TextEditingController(
      text: widget.course == null ? '' : '${widget.course!.durationMinutes}');
  late final _price = TextEditingController(
      text: widget.course == null
          ? '0'
          : widget.course!.price.toStringAsFixed(0));
  late String _level = _levels.containsKey(widget.course?.level)
      ? widget.course!.level
      : 'Debutant';
  List<String> _categories = const [];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.api.getCategories().then((items) {
      if (mounted) setState(() => _categories = items);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _category,
      _duration,
      _price
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final course = await widget.api.saveCourse(
        CourseInput(
          title: _title.text.trim(),
          description: _description.text.trim(),
          category: _category.text.trim(),
          level: _level,
          durationMinutes: int.parse(_duration.text.trim()),
          price: double.parse(_price.text.trim().replaceAll(',', '.')),
          thumbnailUrl: widget.course?.thumbnailUrl ?? '',
        ),
        courseId: widget.course?.id,
      );
      if (mounted) Navigator.of(context).pop(course);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Champ obligatoire' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(
                widget.course == null ? 'Nouveau cours' : 'Modifier le cours')),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Titre'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _category,
                decoration: const InputDecoration(labelText: 'Catégorie'),
                validator: _required,
              ),
              if (_categories.isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: _categories
                      .map((name) => ActionChip(
                            label: Text(name),
                            onPressed: () =>
                                setState(() => _category.text = name),
                          ))
                      .toList(),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _level,
                decoration: const InputDecoration(labelText: 'Niveau'),
                items: _levels.entries
                    .map((entry) => DropdownMenuItem(
                        value: entry.key, child: Text(entry.value)))
                    .toList(),
                onChanged: (value) =>
                    setState(() => _level = value ?? 'Debutant'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _duration,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Durée (minutes)'),
                validator: (value) =>
                    (int.tryParse(value?.trim() ?? '') ?? 0) > 0
                        ? null
                        : 'Durée supérieure à 0',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Prix (DZD, 0 = gratuit)'),
                validator: (value) => (double.tryParse(
                                value?.trim().replaceAll(',', '.') ?? '') ??
                            -1) >=
                        0
                    ? null
                    : 'Prix invalide',
              ),
              const SizedBox(height: 18),
              if (_error != null) ...[
                _ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50)),
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      );
}

class InstructorCourseScreen extends StatefulWidget {
  const InstructorCourseScreen(
      {required this.api, required this.courseId, super.key});

  final ApiService api;
  final String courseId;

  @override
  State<InstructorCourseScreen> createState() => _InstructorCourseScreenState();
}

class _InstructorCourseScreenState extends State<InstructorCourseScreen> {
  Key _contentKey = UniqueKey();

  void _refreshContent() => setState(() => _contentKey = UniqueKey());

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gérer le cours'),
            bottom: const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Contenu'),
                Tab(text: 'Test'),
                Tab(text: 'Ressources'),
                Tab(text: 'Apprenants'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _CourseContentTab(
                key: _contentKey,
                api: widget.api,
                courseId: widget.courseId,
                onChanged: _refreshContent,
              ),
              _QuizManagementTab(api: widget.api, courseId: widget.courseId),
              _ResourcesManagementTab(
                  api: widget.api, courseId: widget.courseId),
              _StudentsTab(api: widget.api, courseId: widget.courseId),
            ],
          ),
        ),
      );
}

class _CourseContentTab extends StatelessWidget {
  const _CourseContentTab({
    required this.api,
    required this.courseId,
    required this.onChanged,
    super.key,
  });

  final ApiService api;
  final String courseId;
  final VoidCallback onChanged;

  Future<(Course, List<Prerequisite>)> _load() async {
    final course = await api.getCourse(courseId);
    final prerequisites = await api.getPrerequisites(courseId);
    return (course, prerequisites);
  }

  Future<void> _action(
      BuildContext context, String action, String message) async {
    if (await _runAction(
        context, () => api.courseAction(courseId, action), message)) {
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context) => _Loader<(Course, List<Prerequisite>)>(
        load: _load,
        builder: (context, data, reload) {
          final (course, prerequisites) = data;
          final modules = [...course.modules]
            ..sort((a, b) => a.order.compareTo(b.order));
          final canSubmit = !course.isArchived &&
              (course.status == 'Draft' || course.status == 'Rejected');
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _CourseArtwork(
                  url: course.thumbnailUrl,
                  category: course.category,
                  width: double.infinity,
                  height: 150,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                      child: Text(course.title,
                          style: Theme.of(context).textTheme.headlineSmall)),
                  _StatusChip(course: course),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                  '${course.category} · ${_levels[course.level] ?? course.level} · '
                  '${course.durationMinutes} min · '
                  '${course.price <= 0 ? 'Gratuit' : '${course.price.toStringAsFixed(0)} DZD'}'),
              if (course.status == 'Rejected' &&
                  (course.rejectionReason ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                _ErrorBanner(
                    message: 'Motif du refus : ${course.rejectionReason}'),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Modifier'),
                    onPressed: () async {
                      final saved = await Navigator.of(context)
                          .push<Course>(MaterialPageRoute(
                        builder: (_) =>
                            CourseEditorScreen(api: api, course: course),
                      ));
                      if (saved != null) onChanged();
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Vignette'),
                    onPressed: () async {
                      final path =
                          await _pickFile(['jpg', 'jpeg', 'png', 'webp']);
                      if (path == null || !context.mounted) return;
                      if (await _runAction(
                          context,
                          () => api.uploadThumbnail(courseId, path),
                          'Vignette mise à jour.')) {
                        onChanged();
                      }
                    },
                  ),
                  if (canSubmit)
                    FilledButton.icon(
                      icon: const Icon(Icons.send_outlined),
                      label: const Text('Soumettre'),
                      onPressed: () => _action(context, 'submit-for-review',
                          'Cours soumis pour validation.'),
                    ),
                  if (!course.isArchived &&
                      !course.isPublished &&
                      course.status == 'Approved')
                    FilledButton.icon(
                      icon: const Icon(Icons.public),
                      label: const Text('Publier'),
                      onPressed: () =>
                          _action(context, 'publish', 'Cours publié.'),
                    ),
                  if (course.isPublished)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.visibility_off_outlined),
                      label: const Text('Dépublier'),
                      onPressed: () => _action(
                          context, 'unpublish', 'Cours retiré du catalogue.'),
                    ),
                  if (!course.isArchived)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.archive_outlined),
                      label: const Text('Archiver'),
                      onPressed: () async {
                        if (await _confirm(context,
                            title: 'Archiver ce cours ?',
                            message:
                                'Il sera retiré du catalogue. Tu pourras le restaurer.',
                            confirmLabel: 'Archiver')) {
                          if (context.mounted) {
                            await _action(context, 'archive', 'Cours archivé.');
                          }
                        }
                      },
                    )
                  else
                    OutlinedButton.icon(
                      icon: const Icon(Icons.unarchive_outlined),
                      label: const Text('Restaurer'),
                      onPressed: () => _action(
                          context, 'restore', 'Cours restauré en brouillon.'),
                    ),
                ],
              ),
              _SectionTitle(
                'Modules',
                action: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                  onPressed: () async {
                    final saved = await Navigator.of(context)
                        .push<bool>(MaterialPageRoute(
                      builder: (_) => ModuleEditorScreen(
                        api: api,
                        courseId: courseId,
                        nextOrder: modules.isEmpty ? 1 : modules.last.order + 1,
                      ),
                    ));
                    if (saved == true) await reload();
                  },
                ),
              ),
              if (modules.isEmpty)
                const Text(
                    'Ajoute au moins un module avant de soumettre le cours.')
              else
                ...modules.map((module) => Card(
                      elevation: 0,
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFE7F0E9),
                          child: Text('${module.order}',
                              style: const TextStyle(
                                  color: _green, fontWeight: FontWeight.w800)),
                        ),
                        title: Text(module.title),
                        subtitle: Text(
                            '${module.durationMinutes} min · ${module.videoUrl.isEmpty ? 'sans vidéo' : 'vidéo'}'),
                        trailing: IconButton(
                          tooltip: 'Supprimer',
                          icon:
                              const Icon(Icons.delete_outline, color: _danger),
                          onPressed: () async {
                            if (!await _confirm(context,
                                title: 'Supprimer ce module ?',
                                message: module.title,
                                confirmLabel: 'Supprimer',
                                destructive: true)) {
                              return;
                            }
                            if (context.mounted &&
                                await _runAction(
                                    context,
                                    () => api.deleteModule(courseId, module.id),
                                    'Module supprimé.')) {
                              await reload();
                            }
                          },
                        ),
                        onTap: () async {
                          final saved = await Navigator.of(context)
                              .push<bool>(MaterialPageRoute(
                            builder: (_) => ModuleEditorScreen(
                              api: api,
                              courseId: courseId,
                              module: module,
                              nextOrder: module.order,
                            ),
                          ));
                          if (saved == true) await reload();
                        },
                      ),
                    )),
              _SectionTitle(
                'Prérequis',
                action: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                  onPressed: () async {
                    final selected = await showModalBottomSheet<Course>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) =>
                          _CoursePickerSheet(api: api, excludeId: courseId),
                    );
                    if (selected == null || !context.mounted) return;
                    if (await _runAction(
                        context,
                        () => api.addPrerequisite(courseId, selected.id),
                        'Prérequis ajouté.')) {
                      await reload();
                    }
                  },
                ),
              ),
              if (prerequisites.isEmpty)
                const Text('Aucun prérequis.')
              else
                ...prerequisites.map((item) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.link),
                      title: Text(item.title),
                      trailing: IconButton(
                        tooltip: 'Retirer',
                        icon: const Icon(Icons.close),
                        onPressed: () async {
                          if (await _runAction(
                              context,
                              () => api.removePrerequisite(
                                  courseId, item.courseId),
                              'Prérequis retiré.')) {
                            await reload();
                          }
                        },
                      ),
                    )),
            ],
          );
        },
      );
}

class _CoursePickerSheet extends StatefulWidget {
  const _CoursePickerSheet({required this.api, required this.excludeId});

  final ApiService api;
  final String excludeId;

  @override
  State<_CoursePickerSheet> createState() => _CoursePickerSheetState();
}

class _CoursePickerSheetState extends State<_CoursePickerSheet> {
  final _search = TextEditingController();
  Timer? _debounce;
  Future<List<Course>>? _results;

  @override
  void initState() {
    super.initState();
    _results = widget.api.getCourses();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            children: [
              TextField(
                controller: _search,
                decoration: const InputDecoration(
                  hintText: 'Rechercher un cours publié',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () {
                    setState(() {
                      _results = widget.api.getCourses(search: value);
                    });
                  });
                },
              ),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<Course>>(
                  future: _results,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return snapshot.hasError
                          ? Center(child: Text(snapshot.error.toString()))
                          : const Center(child: CircularProgressIndicator());
                    }
                    final courses = snapshot.data!
                        .where((course) => course.id != widget.excludeId)
                        .toList();
                    return ListView(
                      children: courses
                          .map((course) => ListTile(
                                title: Text(course.title),
                                subtitle: Text(course.category),
                                onTap: () => Navigator.of(context).pop(course),
                              ))
                          .toList(),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
}

class ModuleEditorScreen extends StatefulWidget {
  const ModuleEditorScreen({
    required this.api,
    required this.courseId,
    required this.nextOrder,
    this.module,
    super.key,
  });

  final ApiService api;
  final String courseId;
  final int nextOrder;
  final CourseModule? module;

  @override
  State<ModuleEditorScreen> createState() => _ModuleEditorScreenState();
}

class _ModuleEditorScreenState extends State<ModuleEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.module?.title);
  late final _description =
      TextEditingController(text: widget.module?.description);
  late final _videoUrl = TextEditingController(text: widget.module?.videoUrl);
  late final _duration = TextEditingController(
      text: widget.module == null ? '' : '${widget.module!.durationMinutes}');
  late final _order = TextEditingController(text: '${widget.nextOrder}');
  late String? _moduleId = widget.module?.id;
  bool _saving = false;
  bool _uploading = false;
  bool _changed = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _title,
      _description,
      _videoUrl,
      _duration,
      _order
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = await widget.api.saveModule(
        widget.courseId,
        ModuleInput(
          title: _title.text.trim(),
          description: _description.text.trim(),
          videoUrl: _videoUrl.text.trim(),
          durationMinutes: int.parse(_duration.text.trim()),
          order: int.parse(_order.text.trim()),
        ),
        moduleId: _moduleId,
      );
      _changed = true;
      if (!mounted) return;
      final created = _moduleId == null;
      setState(() => _moduleId = id);
      if (created) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Module créé. Tu peux maintenant ajouter une vidéo ou des sous-titres.'),
        ));
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _upload(List<String> extensions,
      Future<void> Function(String path) upload, String success) async {
    final path = await _pickFile(extensions);
    if (path == null || !mounted) return;
    setState(() => _uploading = true);
    final ok = await _runAction(context, () => upload(path), success);
    if (mounted) {
      setState(() {
        _uploading = false;
        _changed = _changed || ok;
      });
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Champ obligatoire' : null;

  String? _positive(String? value) =>
      (int.tryParse(value?.trim() ?? '') ?? 0) > 0
          ? null
          : 'Nombre supérieur à 0';

  @override
  Widget build(BuildContext context) => PopScope<bool>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.of(context).pop(_changed);
        },
        child: Scaffold(
          appBar: AppBar(
              title: Text(
                  _moduleId == null ? 'Nouveau module' : 'Modifier le module')),
          body: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Titre'),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Contenu de la leçon',
                    helperText: 'Texte ou HTML simple (nettoyé côté serveur).',
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _videoUrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL vidéo (optionnel)',
                    helperText:
                        'YouTube ou lien direct ; sinon importe un fichier ci-dessous.',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _duration,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Durée (min)'),
                        validator: _positive,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _order,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Ordre'),
                        validator: _positive,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_error != null) ...[
                  _ErrorBanner(message: _error!),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Enregistrer'),
                ),
                if (_moduleId != null) ...[
                  const _SectionTitle('Médias'),
                  if (_uploading) const LinearProgressIndicator(),
                  _ActionTile(
                    icon: Icons.video_file_outlined,
                    title: 'Importer une vidéo',
                    subtitle: 'MP4, WebM ou OGG · 100 Mo max',
                    onTap: () {
                      if (_uploading) return;
                      _upload(
                          ['mp4', 'webm', 'ogg'],
                          (path) => widget.api.uploadModuleVideo(
                              widget.courseId, _moduleId!, path),
                          'Vidéo importée.');
                    },
                  ),
                  _ActionTile(
                    icon: Icons.subtitles_outlined,
                    title: 'Importer des sous-titres',
                    subtitle: 'Fichier WebVTT (.vtt)',
                    onTap: () {
                      if (_uploading) return;
                      _upload(
                          ['vtt'],
                          (path) => widget.api.uploadModuleSubtitles(
                              widget.courseId, _moduleId!, path),
                          'Sous-titres importés.');
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

class _QuizManagementTab extends StatelessWidget {
  const _QuizManagementTab({required this.api, required this.courseId});

  final ApiService api;
  final String courseId;

  Future<(List<ManagedQuestion>, Map<String, dynamic>)> _load() async {
    final questions = await api.getManagedQuestions(courseId);
    Map<String, dynamic> analytics = const {};
    try {
      analytics = await api.getQuizAnalytics(courseId);
    } catch (_) {
      // Analytics depend on Cassandra; questions remain editable without them.
    }
    return (questions, analytics);
  }

  @override
  Widget build(BuildContext context) =>
      _Loader<(List<ManagedQuestion>, Map<String, dynamic>)>(
        load: _load,
        builder: (context, data, reload) {
          final (questions, analytics) = data;
          Future<void> edit([ManagedQuestion? question]) async {
            final edited = await Navigator.of(context)
                .push<ManagedQuestion>(MaterialPageRoute(
              builder: (_) => QuestionEditorScreen(question: question),
            ));
            if (edited == null || !context.mounted) return;
            if (await _runAction(
                context,
                () => api.saveQuestion(courseId, edited),
                'Question enregistrée.')) {
              await reload();
            }
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              if (analytics.isNotEmpty)
                _StatGrid(stats: [
                  _Stat('Tentatives', _num(analytics['totalAttempts']),
                      Icons.quiz_outlined),
                  _Stat('Score moyen', '${_num(analytics['averageScore'])} %',
                      Icons.speed),
                  _Stat('Taux de réussite', '${_num(analytics['passRate'])} %',
                      Icons.emoji_events_outlined),
                ]),
              _SectionTitle(
                'Questions (${questions.length})',
                action: TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                  onPressed: edit,
                ),
              ),
              if (questions.isEmpty)
                const Text(
                    'Aucune question. Le test et le certificat ne sont pas disponibles sans questions.')
              else
                ...questions.asMap().entries.map((entry) {
                  final question = entry.value;
                  return Card(
                    elevation: 0,
                    color: Colors.white,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text('${entry.key + 1}. ${question.text}'),
                      subtitle: Text(
                          'Réponse : ${question.correctAnswer} · ${question.points} pt'),
                      onTap: () => edit(question),
                      trailing: IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline, color: _danger),
                        onPressed: () async {
                          if (!await _confirm(context,
                              title: 'Supprimer la question ?',
                              message: question.text,
                              confirmLabel: 'Supprimer',
                              destructive: true)) {
                            return;
                          }
                          if (context.mounted &&
                              await _runAction(
                                  context,
                                  () =>
                                      api.deleteQuestion(courseId, question.id),
                                  'Question supprimée.')) {
                            await reload();
                          }
                        },
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      );
}

class QuestionEditorScreen extends StatefulWidget {
  const QuestionEditorScreen({this.question, super.key});

  final ManagedQuestion? question;

  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  late final _text = TextEditingController(text: widget.question?.text);
  late final _points =
      TextEditingController(text: '${widget.question?.points ?? 1}');
  late final List<TextEditingController> _options = [
    for (final option in widget.question?.options ?? const ['', ''])
      TextEditingController(text: option),
  ];
  late int _correct = () {
    final index =
        widget.question?.options.indexOf(widget.question!.correctAnswer) ?? -1;
    return index < 0 ? 0 : index;
  }();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _points.dispose();
    for (final controller in _options) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final options =
        _options.map((controller) => controller.text.trim()).toList();
    if (_text.text.trim().isEmpty) {
      setState(() => _error = 'L\u2019énoncé est obligatoire.');
      return;
    }
    if (options.where((option) => option.isNotEmpty).length < 2 ||
        options.any((o) => o.isEmpty)) {
      setState(
          () => _error = 'Renseigne au moins deux réponses, sans champ vide.');
      return;
    }
    if (options.toSet().length != options.length) {
      setState(() => _error = 'Les réponses doivent être différentes.');
      return;
    }
    Navigator.of(context).pop(ManagedQuestion(
      id: widget.question?.id ?? '',
      text: _text.text.trim(),
      options: options,
      correctAnswer: options[_correct],
      points: int.tryParse(_points.text.trim()) ?? 1,
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.question == null
                ? 'Nouvelle question'
                : 'Modifier la question')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            TextField(
              controller: _text,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Énoncé'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _points,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Points'),
            ),
            const _SectionTitle('Réponses (cocher la bonne)'),
            RadioGroup<int>(
              groupValue: _correct,
              onChanged: (value) => setState(() => _correct = value ?? 0),
              child: Column(
                children: [
                  for (var index = 0; index < _options.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Radio<int>(value: index),
                          Expanded(
                            child: TextField(
                              controller: _options[index],
                              decoration: InputDecoration(
                                  hintText: 'Réponse ${index + 1}'),
                            ),
                          ),
                          if (_options.length > 2)
                            IconButton(
                              tooltip: 'Retirer',
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () => setState(() {
                                _options.removeAt(index).dispose();
                                if (_correct >= _options.length) {
                                  _correct = _options.length - 1;
                                }
                              }),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Ajouter une réponse'),
              onPressed: () =>
                  setState(() => _options.add(TextEditingController())),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              _ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50)),
              child: const Text('Valider'),
            ),
          ],
        ),
      );
}

class _ResourcesManagementTab extends StatelessWidget {
  const _ResourcesManagementTab({required this.api, required this.courseId});

  final ApiService api;
  final String courseId;

  @override
  Widget build(BuildContext context) => _Loader<List<CourseResource>>(
        load: () => api.getResources(courseId),
        builder: (context, resources, reload) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.upload_file),
              label: const Text('Importer une ressource'),
              onPressed: () async {
                final path = await _pickFile([
                  'pdf',
                  'zip',
                  'txt',
                  'md',
                  'doc',
                  'docx',
                  'ppt',
                  'pptx',
                  'csv',
                  'py',
                  'js',
                  'cs',
                  'html'
                ]);
                if (path == null || !context.mounted) return;
                if (await _runAction(
                    context,
                    () => api.uploadResource(courseId, path),
                    'Ressource ajoutée.')) {
                  await reload();
                }
              },
            ),
            const SizedBox(height: 6),
            const Text(
                'PDF, ZIP, documents, présentations, texte ou code · 25 Mo max.'),
            const SizedBox(height: 12),
            if (resources.isEmpty)
              const _EmptyState(
                icon: Icons.folder_open_outlined,
                title: 'Aucune ressource',
                message:
                    'Ajoute des supports téléchargeables pour tes apprenants.',
              )
            else
              ...resources.map((resource) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading:
                        const Icon(Icons.description_outlined, color: _green),
                    title: Text(resource.fileName),
                    subtitle: Text(_formatBytes(resource.sizeBytes)),
                    onTap: () => _saveAndOpen(
                      context,
                      () => api.downloadResource(courseId, resource.id),
                      resource.fileName,
                    ),
                    trailing: IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline, color: _danger),
                      onPressed: () async {
                        if (!await _confirm(context,
                            title: 'Supprimer la ressource ?',
                            message: resource.fileName,
                            confirmLabel: 'Supprimer',
                            destructive: true)) {
                          return;
                        }
                        if (context.mounted &&
                            await _runAction(
                                context,
                                () => api.deleteResource(courseId, resource.id),
                                'Ressource supprimée.')) {
                          await reload();
                        }
                      },
                    ),
                  )),
          ],
        ),
      );
}

class _StudentsTab extends StatelessWidget {
  const _StudentsTab({required this.api, required this.courseId});

  final ApiService api;
  final String courseId;

  Future<(List<EnrolledStudent>, Map<String, dynamic>)> _load() async {
    final students = await api.getStudents(courseId);
    final reviews = await api.getReviewAnalytics(courseId);
    return (students, reviews);
  }

  Future<void> _message(BuildContext context, EnrolledStudent student) async {
    final title = await _promptText(context,
        title: 'Message à ${student.fullName}', hint: 'Objet');
    if (title == null || !context.mounted) return;
    final message = await _promptText(context,
        title: title,
        hint: 'Ton message',
        maxLines: 4,
        confirmLabel: 'Envoyer');
    if (message == null || !context.mounted) return;
    await _runAction(
        context,
        () => api.sendNotification(student.userId, title, message),
        'Message envoyé.');
  }

  @override
  Widget build(BuildContext context) =>
      _Loader<(List<EnrolledStudent>, Map<String, dynamic>)>(
        load: _load,
        builder: (context, data, reload) {
          final (students, reviews) = data;
          final distribution = Map<String, dynamic>.from(
              reviews['distribution'] as Map? ?? const {});
          final total = (reviews['totalReviews'] as num?)?.toInt() ?? 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              _SectionTitle(
                  'Avis ($total) · moyenne ${_num(reviews['averageRating'])}'),
              for (var rating = 5; rating >= 1; rating--)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      SizedBox(width: 26, child: Text('$rating★')),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: total == 0
                              ? 0
                              : ((distribution['$rating'] as num?) ?? 0) /
                                  total,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: const Color(0xFFE8EEE9),
                          color: const Color(0xFFE5A50A),
                        ),
                      ),
                      SizedBox(
                          width: 30,
                          child: Text(' ${_num(distribution['$rating'])}')),
                    ],
                  ),
                ),
              _SectionTitle('Apprenants (${students.length})'),
              if (students.isEmpty)
                const Text('Aucun apprenant inscrit pour le moment.')
              else
                ...students.map((student) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7F0E9),
                        child: Text(
                            student.firstName.isEmpty
                                ? '?'
                                : student.firstName[0].toUpperCase(),
                            style: const TextStyle(
                                color: _green, fontWeight: FontWeight.w800)),
                      ),
                      title: Text(student.fullName.isEmpty
                          ? student.email
                          : student.fullName),
                      subtitle: Text(
                          '${student.email}\nInscrit le ${_formatDate(student.enrolledAt)} · '
                          '${student.progressPercent} %'),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: 'Envoyer un message',
                        icon: const Icon(Icons.mail_outline),
                        onPressed: () => _message(context, student),
                      ),
                    )),
            ],
          );
        },
      );
}
