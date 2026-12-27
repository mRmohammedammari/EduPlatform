part of 'main.dart';

const _green = Color(0xFF176B58);
const _danger = Color(0xFFB44F3B);

String _formatDate(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes o';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} Ko';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
}

String _formatScore(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1);

/// Writes downloaded bytes into the app documents folder and opens them with the OS viewer.
Future<void> _saveAndOpen(
  BuildContext context,
  Future<List<int>> Function() download,
  String fileName,
) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger
      .showSnackBar(const SnackBar(content: Text('Téléchargement en cours…')));
  try {
    final bytes = await download();
    final directory = await getApplicationDocumentsDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    messenger.hideCurrentSnackBar();
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      messenger.showSnackBar(
          SnackBar(content: Text('Fichier enregistré : ${file.path}')));
    }
  } catch (error) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(error.toString())));
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFE7F0E9),
              child: Icon(icon, color: _green),
            ),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right, color: Color(0xFF7B8983)),
            onTap: onTap,
          ),
        ),
      );
}

/// Quiz, resources, certificate and review entry points shown under the course programme.
class CourseToolsSection extends StatelessWidget {
  const CourseToolsSection(
      {required this.api, required this.course, super.key});

  final ApiService api;
  final Course course;

  void _open(BuildContext context, Widget screen) => Navigator.of(context)
      .push<void>(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 14),
          Text('Aller plus loin',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          _ActionTile(
            icon: Icons.quiz_outlined,
            title: 'Passer le test',
            subtitle: '60 % de bonnes réponses pour obtenir le certificat',
            onTap: () => _open(context, QuizScreen(api: api, course: course)),
          ),
          _ActionTile(
            icon: Icons.workspace_premium_outlined,
            title: 'Mon certificat',
            subtitle: 'Consulter et télécharger en PDF',
            onTap: () =>
                _open(context, CertificateScreen(api: api, course: course)),
          ),
          _ActionTile(
            icon: Icons.folder_open_outlined,
            title: 'Ressources',
            subtitle: 'Supports et fichiers du cours',
            onTap: () =>
                _open(context, ResourcesScreen(api: api, course: course)),
          ),
          _ActionTile(
            icon: Icons.smart_toy_outlined,
            title: 'Assistant IA',
            subtitle: 'Poser une question sur ce cours',
            onTap: () =>
                _open(context, ChatbotScreen(api: api, course: course)),
          ),
          _ActionTile(
            icon: Icons.rate_review_outlined,
            title: 'Avis',
            subtitle: 'Noter le cours et lire les avis',
            onTap: () => _open(
              context,
              Scaffold(
                appBar: AppBar(title: const Text('Avis')),
                body: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    ReviewsSection(
                        api: api, courseId: course.id, canReview: true)
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({required this.api, required this.course, super.key});

  final ApiService api;
  final Course course;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late Future<List<QuizQuestion>> _questions;
  final Map<String, String> _answers = {};
  QuizResult? _result;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _questions = widget.api.getQuizQuestions(widget.course.id);
  }

  Future<void> _submit(List<QuizQuestion> questions) async {
    if (_answers.length < questions.length) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Questions sans réponse'),
          content: Text(
              '${questions.length - _answers.length} question(s) sans réponse '
              'seront comptées comme fausses. Envoyer quand même ?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Continuer')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Envoyer')),
          ],
        ),
      );
      if (confirm != true) return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result =
          await widget.api.submitQuiz(widget.course.id, Map.of(_answers));
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _retake() => setState(() {
        _answers.clear();
        _result = null;
        _error = null;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Test du cours')),
        body: FutureBuilder<List<QuizQuestion>>(
          future: _questions,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _RetryState(
                message: snapshot.error.toString(),
                onRetry: () => setState(() {
                  _questions = widget.api.getQuizQuestions(widget.course.id);
                }),
              );
            }
            final questions = snapshot.data ?? [];
            if (questions.isEmpty) {
              return const _EmptyState(
                icon: Icons.quiz_outlined,
                title: 'Pas encore de test',
                message: 'Ce cours ne propose pas encore de questions.',
              );
            }
            final result = _result;
            return result == null
                ? _buildQuiz(questions)
                : _buildResult(result);
          },
        ),
      );

  Widget _buildQuiz(List<QuizQuestion> questions) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(widget.course.title,
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
              '${questions.length} questions · ${_answers.length} répondue(s)'),
          const SizedBox(height: 18),
          ...questions.asMap().entries.map((entry) {
            final question = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: Color(0xFFE8EBE4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Question ${entry.key + 1} · ${question.points} pt',
                          style: const TextStyle(
                              color: _green,
                              fontSize: 11,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(question.text,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      RadioGroup<String>(
                        groupValue: _answers[question.id],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _answers[question.id] = value);
                          }
                        },
                        child: Column(
                          children: question.options
                              .map((option) => RadioListTile<String>(
                                    contentPadding: EdgeInsets.zero,
                                    value: option,
                                    title: Text(option),
                                  ))
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (_error != null) ...[
            _ErrorBanner(message: _error!),
            const SizedBox(height: 12),
          ],
          FilledButton(
            onPressed: _submitting ? null : () => _submit(questions),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            child: _submitting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Valider mes réponses'),
          ),
        ],
      );

  Widget _buildResult(QuizResult result) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: result.passed
                  ? const Color(0xFFE7F0E9)
                  : const Color(0xFFFFEEE9),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Icon(result.passed ? Icons.emoji_events_outlined : Icons.replay,
                    size: 40, color: result.passed ? _green : _danger),
                const SizedBox(height: 10),
                Text(result.passed ? 'Test réussi !' : 'Test non validé',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(
                    '${_formatScore(result.score)} / ${_formatScore(result.maxScore)} · '
                    '${_formatScore(result.percentage)} %'),
                const SizedBox(height: 4),
                Text(result.passed
                    ? 'Ton certificat est disponible.'
                    : 'Il faut au moins 60 % pour valider le cours.'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _retake,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Repasser'),
                ),
              ),
              if (result.passed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) => CertificateScreen(
                          api: widget.api, course: widget.course),
                    )),
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('Certificat'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 22),
          Text('Correction', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...result.details.map((detail) => Card(
                elevation: 0,
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                      detail.isCorrect ? Icons.check_circle : Icons.cancel,
                      color: detail.isCorrect ? _green : _danger),
                  title: Text(detail.text),
                  subtitle: Text(detail.isCorrect
                      ? 'Ta réponse : ${detail.userAnswer}'
                      : 'Ta réponse : ${detail.userAnswer ?? '—'}\n'
                          'Bonne réponse : ${detail.correctAnswer}'),
                ),
              )),
        ],
      );
}

class CertificateScreen extends StatefulWidget {
  const CertificateScreen({required this.api, required this.course, super.key});

  final ApiService api;
  final Course course;

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  late Future<Certificate?> _certificate;

  @override
  void initState() {
    super.initState();
    _certificate = widget.api.getCertificate(widget.course.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Certificat')),
        body: FutureBuilder<Certificate?>(
          future: _certificate,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _RetryState(
                message: snapshot.error.toString(),
                onRetry: () => setState(() {
                  _certificate = widget.api.getCertificate(widget.course.id);
                }),
              );
            }
            final certificate = snapshot.data;
            if (certificate == null) {
              return Column(
                children: [
                  const _EmptyState(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Certificat pas encore disponible',
                    message:
                        'Réussis le test du cours (60 % minimum) pour l\u2019obtenir.',
                  ),
                  FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) =>
                          QuizScreen(api: widget.api, course: widget.course),
                    )),
                    icon: const Icon(Icons.quiz_outlined),
                    label: const Text('Passer le test'),
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: const Color(0xFFD7E5DB), width: 2),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.workspace_premium,
                          size: 46, color: _green),
                      const SizedBox(height: 8),
                      const Text('CERTIFICAT DE RÉUSSITE',
                          style: TextStyle(
                              color: _green,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1)),
                      const SizedBox(height: 14),
                      const Text('Décerné à'),
                      Text(certificate.studentName,
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      const Text('pour avoir réussi le cours'),
                      Text(certificate.courseTitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 14),
                      Text(
                          'Score : ${_formatScore(certificate.score)} / ${_formatScore(certificate.maxScore)}'),
                      Text('Délivré le ${_formatDate(certificate.issuedAt)}'),
                      const SizedBox(height: 10),
                      SelectableText(certificate.certificateId,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: () => _saveAndOpen(
                    context,
                    () => widget.api.downloadCertificatePdf(widget.course.id),
                    '${certificate.certificateId}.pdf',
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Télécharger le PDF'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: certificate.verificationUrl));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Lien de vérification copié.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.link),
                  label: const Text('Copier le lien de vérification'),
                ),
              ],
            );
          },
        ),
      );
}

class ResourcesScreen extends StatefulWidget {
  const ResourcesScreen({required this.api, required this.course, super.key});

  final ApiService api;
  final Course course;

  @override
  State<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends State<ResourcesScreen> {
  late Future<List<CourseResource>> _resources;

  @override
  void initState() {
    super.initState();
    _resources = widget.api.getResources(widget.course.id);
  }

  IconData _iconFor(CourseResource resource) {
    final name = resource.fileName.toLowerCase();
    if (name.endsWith('.pdf')) return Icons.picture_as_pdf_outlined;
    if (name.endsWith('.zip')) return Icons.folder_zip_outlined;
    if (RegExp(r'\.(py|js|cs|html|md)$').hasMatch(name)) return Icons.code;
    return Icons.description_outlined;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ressources')),
        body: FutureBuilder<List<CourseResource>>(
          future: _resources,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _RetryState(
                message: snapshot.error.toString(),
                onRetry: () => setState(() {
                  _resources = widget.api.getResources(widget.course.id);
                }),
              );
            }
            final resources = snapshot.data ?? [];
            if (resources.isEmpty) {
              return const _EmptyState(
                icon: Icons.folder_open_outlined,
                title: 'Aucune ressource',
                message:
                    'L\u2019instructeur n\u2019a pas encore ajouté de fichiers.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: resources
                  .map((resource) => _ActionTile(
                        icon: _iconFor(resource),
                        title: resource.fileName,
                        subtitle: _formatBytes(resource.sizeBytes),
                        onTap: () => _saveAndOpen(
                          context,
                          () => widget.api
                              .downloadResource(widget.course.id, resource.id),
                          resource.fileName,
                        ),
                      ))
                  .toList(),
            );
          },
        ),
      );
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, this.size = 16});

  final num rating;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
          5,
          (index) => Icon(
            index < rating.round()
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
            size: size,
            color: const Color(0xFFE5A50A),
          ),
        ),
      );
}

class ReviewsSection extends StatefulWidget {
  const ReviewsSection({
    required this.api,
    required this.courseId,
    required this.canReview,
    super.key,
  });

  final ApiService api;
  final String courseId;

  /// Only enrolled students may post or report reviews.
  final bool canReview;

  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  late Future<CourseReviews> _reviews;

  @override
  void initState() {
    super.initState();
    _reviews = widget.api.getReviews(widget.courseId);
  }

  void _reload() => setState(() {
        _reviews = widget.api.getReviews(widget.courseId);
      });

  Future<void> _writeReview() async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReviewForm(api: widget.api, courseId: widget.courseId),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Merci pour ton avis !')));
      _reload();
    }
  }

  Future<void> _report(Review review) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Signaler cet avis'),
        content: TextField(
          controller: controller,
          maxLength: 1000,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Motif du signalement'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Signaler'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;
    try {
      await widget.api.reportReview(review.id, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signalement envoyé à la modération.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CourseReviews>(
        future: _reviews,
        builder: (context, snapshot) {
          final header = Row(
            children: [
              Expanded(
                  child: Text('Avis',
                      style: Theme.of(context).textTheme.titleLarge)),
              if (widget.canReview)
                TextButton.icon(
                  onPressed: _writeReview,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Donner mon avis'),
                ),
            ],
          );
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Column(children: [header, const LinearProgressIndicator()]);
          }
          if (snapshot.hasError) {
            return Column(children: [
              header,
              _ErrorBanner(message: snapshot.error.toString())
            ]);
          }
          final data = snapshot.data!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              if (data.totalReviews == 0)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Aucun avis pour le moment.'),
                )
              else ...[
                Row(
                  children: [
                    Text(data.averageRating.toStringAsFixed(1),
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(width: 8),
                    _Stars(rating: data.averageRating, size: 20),
                    const SizedBox(width: 8),
                    Text('(${data.totalReviews})'),
                  ],
                ),
                const SizedBox(height: 6),
                ...data.reviews.map((review) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          Flexible(
                              child: Text(review.userName.isEmpty
                                  ? 'Apprenant'
                                  : review.userName)),
                          const SizedBox(width: 8),
                          _Stars(rating: review.rating, size: 14),
                        ],
                      ),
                      subtitle: Text([
                        if (review.comment.isNotEmpty) review.comment,
                        _formatDate(review.createdAt),
                      ].join('\n')),
                      trailing: widget.canReview
                          ? IconButton(
                              tooltip: 'Signaler',
                              icon: const Icon(Icons.flag_outlined, size: 20),
                              onPressed: () => _report(review),
                            )
                          : null,
                    )),
              ],
            ],
          );
        },
      );
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.api, required this.courseId});

  final ApiService api;
  final String courseId;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _comment = TextEditingController();
  int _rating = 0;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_rating == 0) {
      setState(() => _error = 'Choisis une note entre 1 et 5 étoiles.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.api
          .submitReview(widget.courseId, _rating, _comment.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ton avis', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Row(
              children: List.generate(
                5,
                (index) => IconButton(
                  tooltip: '${index + 1} étoile(s)',
                  onPressed: () => setState(() => _rating = index + 1),
                  icon: Icon(
                    index < _rating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: const Color(0xFFE5A50A),
                    size: 32,
                  ),
                ),
              ),
            ),
            TextField(
              controller: _comment,
              maxLength: 2000,
              maxLines: 4,
              decoration: const InputDecoration(
                  hintText: 'Qu\u2019as-tu pensé de ce cours ? (optionnel)'),
            ),
            if (_error != null) ...[
              _ErrorBanner(message: _error!),
              const SizedBox(height: 10),
            ],
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Publier'),
            ),
          ],
        ),
      );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({required this.api, this.live, super.key});

  final ApiService api;
  final Stream<AppNotification>? live;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification>? _items;
  String? _error;
  StreamSubscription<AppNotification>? _liveSubscription;

  @override
  void initState() {
    super.initState();
    _load();
    _liveSubscription = widget.live?.listen((notification) {
      if (_items != null &&
          !_items!.any((item) => item.id == notification.id)) {
        setState(() => _items!.insert(0, notification));
      }
    });
  }

  @override
  void dispose() {
    _liveSubscription?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final items = await widget.api.getNotifications();
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _replace(AppNotification updated) {
    final index = _items!.indexWhere((item) => item.id == updated.id);
    if (index >= 0) setState(() => _items![index] = updated);
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.isRead) return;
    _replace(item.markedRead());
    try {
      await widget.api.markNotificationRead(item.id);
    } catch (_) {
      if (mounted) _replace(item);
    }
  }

  Future<void> _markAllRead() async {
    final unread = _items!.where((item) => !item.isRead).toList();
    for (final item in unread) {
      await _markRead(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final hasUnread = items?.any((item) => !item.isRead) ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (hasUnread)
            TextButton(
                onPressed: _markAllRead, child: const Text('Tout marquer lu')),
        ],
      ),
      body: _error != null && items == null
          ? _RetryState(message: _error!, onRetry: _load)
          : items == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: items.isEmpty
                      ? ListView(children: const [
                          _EmptyState(
                            icon: Icons.notifications_none,
                            title: 'Aucune notification',
                            message:
                                'Tu seras prévenu ici des résultats et messages de tes cours.',
                          ),
                        ])
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return ListTile(
                              tileColor:
                                  item.isRead ? null : const Color(0xFFEFF6F1),
                              leading: Icon(
                                item.isRead
                                    ? Icons.notifications_none
                                    : Icons.notifications_active,
                                color: _green,
                              ),
                              title: Text(item.title,
                                  style: TextStyle(
                                      fontWeight: item.isRead
                                          ? FontWeight.w500
                                          : FontWeight.w800)),
                              subtitle: Text(
                                  '${item.message}\n${_formatDate(item.createdAt)}'),
                              isThreeLine: true,
                              onTap: () => _markRead(item),
                            );
                          },
                        ),
                ),
    );
  }
}

/// App bar bell showing the unread count. Pushed notifications increment the badge and
/// show a snackbar; the count is reloaded when the notifications screen closes.
class NotificationBell extends StatefulWidget {
  const NotificationBell({required this.api, this.live, super.key});

  final ApiService api;
  final Stream<AppNotification>? live;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unread = 0;
  StreamSubscription<AppNotification>? _liveSubscription;

  @override
  void initState() {
    super.initState();
    _refresh();
    _liveSubscription = widget.live?.listen((notification) {
      if (!mounted) return;
      setState(() => _unread++);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          notification.message.isEmpty
              ? notification.title
              : '${notification.title} — ${notification.message}',
        ),
      ));
    });
  }

  @override
  void dispose() {
    _liveSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final items = await widget.api.getNotifications();
      if (mounted) {
        setState(() => _unread = items.where((item) => !item.isRead).length);
      }
    } catch (_) {
      // The bell stays usable even if the count cannot be loaded.
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Notifications',
        onPressed: () async {
          await Navigator.of(context).push<void>(MaterialPageRoute(
            builder: (_) =>
                NotificationsScreen(api: widget.api, live: widget.live),
          ));
          _refresh();
        },
        icon: Badge(
          isLabelVisible: _unread > 0,
          label: Text(_unread > 99 ? '99+' : '$_unread'),
          child: const Icon(Icons.notifications_outlined),
        ),
      );
}

class NotificationPreferenceTile extends StatefulWidget {
  const NotificationPreferenceTile({required this.api, super.key});

  final ApiService api;

  @override
  State<NotificationPreferenceTile> createState() =>
      _NotificationPreferenceTileState();
}

class _NotificationPreferenceTileState
    extends State<NotificationPreferenceTile> {
  bool? _enabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    widget.api.getNotificationsEnabled().then((value) {
      if (mounted) setState(() => _enabled = value);
    }).catchError((_) {
      if (mounted) setState(() => _enabled = true);
    });
  }

  Future<void> _toggle(bool value) async {
    final previous = _enabled;
    setState(() {
      _enabled = value;
      _saving = true;
    });
    try {
      final saved = await widget.api.setNotificationsEnabled(value);
      if (mounted) setState(() => _enabled = saved);
    } catch (error) {
      if (mounted) {
        setState(() => _enabled = previous);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.notifications_outlined),
        title: const Text('Notifications'),
        subtitle: const Text('Recevoir les résultats et messages des cours'),
        value: _enabled ?? true,
        onChanged: _enabled == null || _saving ? null : _toggle,
      );
}
