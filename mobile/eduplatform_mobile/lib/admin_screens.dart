part of 'main.dart';

/// "Admin" tab: platform overview and entry points to moderation tools.
class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({required this.api, super.key});

  final ApiService api;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final results =
        await Future.wait([api.getAdminOverview(), api.getAdminAnalytics()]);
    return (results[0], results[1]);
  }

  @override
  Widget build(BuildContext context) =>
      _Loader<(Map<String, dynamic>, Map<String, dynamic>)>(
        load: _load,
        builder: (context, data, reload) {
          final (overview, analytics) = data;
          Future<void> open(Widget screen) async {
            await Navigator.of(context)
                .push<void>(MaterialPageRoute(builder: (_) => screen));
            await reload();
          }

          final topCourses =
              (analytics['topCourses'] as List<dynamic>? ?? const [])
                  .map((item) => Map<String, dynamic>.from(item as Map))
                  .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Text('Administration',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 16),
              _StatGrid(stats: [
                _Stat('Utilisateurs', _num(overview['users']),
                    Icons.people_outline),
                _Stat(
                    'Suspendus', _num(overview['suspendedUsers']), Icons.block),
                _Stat('Étudiants', _num(overview['students']),
                    Icons.school_outlined),
                _Stat('Instructeurs', _num(overview['instructors']),
                    Icons.co_present_outlined),
                _Stat(
                    'Cours publiés',
                    '${_num(overview['publishedCourses'])}/${_num(overview['courses'])}',
                    Icons.library_books_outlined),
                _Stat('En validation', _num(overview['pendingCourses']),
                    Icons.hourglass_top),
                _Stat('Inscriptions (30 j)',
                    _num(overview['recentEnrollments']), Icons.trending_up),
                _Stat('Note moyenne', _num(analytics['averageRating']),
                    Icons.star_outline),
              ]),
              const _SectionTitle('Gestion'),
              _ActionTile(
                icon: Icons.fact_check_outlined,
                title: 'Validation des cours',
                subtitle:
                    '${_num(overview['pendingCourses'])} cours en attente',
                onTap: () => open(PendingCoursesScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.manage_accounts_outlined,
                title: 'Utilisateurs et rôles',
                subtitle: 'Changer un rôle, suspendre, réactiver',
                onTap: () => open(UsersAdminScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.library_books_outlined,
                title: 'Tous les cours',
                subtitle: 'Gérer, archiver, supprimer',
                onTap: () => open(AllCoursesAdminScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.category_outlined,
                title: 'Catégories',
                subtitle: 'Créer, activer, désactiver',
                onTap: () => open(CategoriesAdminScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.gavel_outlined,
                title: 'Modération des avis',
                subtitle: 'Avis signalés et suppression',
                onTap: () => open(ReviewModerationScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.history,
                title: 'Journal d\u2019audit',
                subtitle: 'Actions sensibles récentes',
                onTap: () => open(AuditLogScreen(api: api)),
              ),
              _ActionTile(
                icon: Icons.table_view_outlined,
                title: 'Exporter le rapport des cours',
                subtitle: 'Fichier CSV',
                onTap: () => _saveAndOpen(context, api.downloadCoursesReport,
                    'eduplatform-courses.csv'),
              ),
              _ActionTile(
                icon: Icons.auto_awesome_outlined,
                title: 'Entraîner les recommandations',
                subtitle: 'Recalcule le modèle ML.NET',
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    final message = await api.trainRecommender();
                    messenger.showSnackBar(SnackBar(content: Text(message)));
                  } catch (error) {
                    messenger.showSnackBar(
                        SnackBar(content: Text(error.toString())));
                  }
                },
              ),
              if (topCourses.isNotEmpty) ...[
                const _SectionTitle('Cours les plus suivis'),
                ...topCourses.map((course) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(course['title'] as String? ?? ''),
                      subtitle: Text(
                          '${_num(course['enrollments'])} inscrits · '
                          '${_num(course['reviews'])} avis · ${_num(course['averageRating'])}★'),
                    )),
              ],
            ],
          );
        },
      );
}

class PendingCoursesScreen extends StatelessWidget {
  const PendingCoursesScreen({required this.api, super.key});

  final ApiService api;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Validation des cours')),
        body: _Loader<List<PendingCourse>>(
          load: api.getPendingCourses,
          builder: (context, courses, reload) => courses.isEmpty
              ? ListView(children: const [
                  _EmptyState(
                    icon: Icons.task_alt,
                    title: 'Rien à valider',
                    message: 'Aucun cours n\u2019est en attente de validation.',
                  ),
                ])
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: courses
                      .map((course) => Card(
                            elevation: 0,
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(course.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const SizedBox(height: 4),
                                  Text(
                                      '${course.category} · ${course.moduleCount} modules'),
                                  Text(
                                      'Par ${course.instructorName} (${course.instructorEmail})'),
                                  const SizedBox(height: 8),
                                  Text(course.description,
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      OutlinedButton(
                                        onPressed: () => Navigator.of(context)
                                            .push<void>(MaterialPageRoute(
                                          builder: (_) =>
                                              InstructorCourseScreen(
                                                  api: api,
                                                  courseId: course.id),
                                        )),
                                        child: const Text('Examiner'),
                                      ),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                            foregroundColor: _danger),
                                        onPressed: () async {
                                          final reason = await _promptText(
                                              context,
                                              title: 'Motif du refus',
                                              hint:
                                                  'Explique à l\u2019instructeur ce qu\u2019il faut corriger',
                                              maxLines: 3,
                                              confirmLabel: 'Refuser');
                                          if (reason == null ||
                                              !context.mounted) {
                                            return;
                                          }
                                          if (await _runAction(
                                              context,
                                              () => api.rejectCourse(
                                                  course.id, reason),
                                              'Cours refusé.')) {
                                            await reload();
                                          }
                                        },
                                        child: const Text('Refuser'),
                                      ),
                                      FilledButton(
                                        onPressed: () async {
                                          if (await _runAction(
                                              context,
                                              () => api.courseAction(
                                                  course.id, 'approve'),
                                              'Cours approuvé et publié.')) {
                                            await reload();
                                          }
                                        },
                                        child: const Text('Approuver'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ))
                      .toList(),
                ),
        ),
      );
}

class UsersAdminScreen extends StatefulWidget {
  const UsersAdminScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<UsersAdminScreen> createState() => _UsersAdminScreenState();
}

class _UsersAdminScreenState extends State<UsersAdminScreen> {
  String _filter = '';

  Future<void> _changeRole(
      AdminUser user, Future<void> Function() reload) async {
    final role = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(
            'Rôle de ${user.fullName.isEmpty ? user.email : user.fullName}'),
        children: ['Student', 'Instructor', 'Admin']
            .map((role) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, role),
                  child: Row(
                    children: [
                      Icon(
                          role == user.role
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: _green),
                      const SizedBox(width: 10),
                      Text(roleLabel(role)),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
    if (role == null || role == user.role || !mounted) return;
    if (await _runAction(context,
        () => widget.api.updateUserRole(user.id, role), 'Rôle mis à jour.')) {
      await reload();
    }
  }

  Future<void> _toggleSuspension(
      AdminUser user, Future<void> Function() reload) async {
    final suspend = !user.isSuspended;
    if (suspend &&
        !await _confirm(context,
            title: 'Suspendre ce compte ?',
            message: '${user.email} ne pourra plus se connecter.',
            confirmLabel: 'Suspendre',
            destructive: true)) {
      return;
    }
    if (!mounted) return;
    if (await _runAction(
        context,
        () => widget.api.setUserSuspended(user.id, suspend),
        suspend ? 'Compte suspendu.' : 'Compte réactivé.')) {
      await reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Utilisateurs')),
        body: _Loader<List<AdminUser>>(
          load: widget.api.getUsers,
          builder: (context, users, reload) {
            final query = _filter.toLowerCase();
            final visible = users
                .where((user) =>
                    query.isEmpty ||
                    user.email.toLowerCase().contains(query) ||
                    user.fullName.toLowerCase().contains(query))
                .toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Rechercher par nom ou e-mail',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _filter = value),
                ),
                const SizedBox(height: 10),
                Text('${visible.length} utilisateur(s)'),
                ...visible.map((user) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: user.isSuspended
                            ? const Color(0xFFFFEEE9)
                            : const Color(0xFFE7F0E9),
                        child: Icon(
                            user.isSuspended
                                ? Icons.block
                                : Icons.person_outline,
                            color: user.isSuspended ? _danger : _green),
                      ),
                      title: Text(
                          user.fullName.isEmpty ? user.email : user.fullName),
                      subtitle: Text('${user.email}\n${roleLabel(user.role)}'
                          '${user.isSuspended ? ' · suspendu' : ''}'),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) => value == 'role'
                            ? _changeRole(user, reload)
                            : _toggleSuspension(user, reload),
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                              value: 'role', child: Text('Changer le rôle')),
                          PopupMenuItem(
                            value: 'suspend',
                            child: Text(
                                user.isSuspended ? 'Réactiver' : 'Suspendre'),
                          ),
                        ],
                      ),
                    )),
              ],
            );
          },
        ),
      );
}

class AllCoursesAdminScreen extends StatelessWidget {
  const AllCoursesAdminScreen({required this.api, super.key});

  final ApiService api;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tous les cours')),
        body: _Loader<List<Course>>(
          load: api.getMyCourses,
          builder: (context, courses, reload) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: courses
                .map((course) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(course.title),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [_StatusChip(course: course)]),
                      ),
                      onTap: () async {
                        await Navigator.of(context)
                            .push<void>(MaterialPageRoute(
                          builder: (_) => InstructorCourseScreen(
                              api: api, courseId: course.id),
                        ));
                        await reload();
                      },
                      trailing: course.isArchived
                          ? IconButton(
                              tooltip: 'Supprimer définitivement',
                              icon: const Icon(Icons.delete_forever_outlined,
                                  color: _danger),
                              onPressed: () async {
                                if (!await _confirm(context,
                                    title: 'Suppression définitive',
                                    message:
                                        '« ${course.title} » et ses données seront supprimés. '
                                        'Cette action est irréversible.',
                                    confirmLabel: 'Supprimer',
                                    destructive: true)) {
                                  return;
                                }
                                if (context.mounted &&
                                    await _runAction(
                                        context,
                                        () =>
                                            api.deleteArchivedCourse(course.id),
                                        'Cours supprimé.')) {
                                  await reload();
                                }
                              },
                            )
                          : const Icon(Icons.chevron_right),
                    ))
                .toList(),
          ),
        ),
      );
}

class CategoriesAdminScreen extends StatelessWidget {
  const CategoriesAdminScreen({required this.api, super.key});

  final ApiService api;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Catégories')),
        body: _Loader<List<CourseCategory>>(
          load: api.getAdminCategories,
          builder: (context, categories, reload) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Nouvelle catégorie'),
                onPressed: () async {
                  final name = await _promptText(context,
                      title: 'Nouvelle catégorie', hint: 'Nom');
                  if (name == null || !context.mounted) return;
                  if (await _runAction(context, () => api.createCategory(name),
                      'Catégorie créée.')) {
                    await reload();
                  }
                },
              ),
              const SizedBox(height: 8),
              ...categories.map((category) => SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(category.name),
                    subtitle: Text(category.isActive ? 'Active' : 'Désactivée'),
                    value: category.isActive,
                    onChanged: (_) async {
                      if (await _runAction(
                          context,
                          () => api.toggleCategory(category.id),
                          category.isActive
                              ? 'Catégorie désactivée.'
                              : 'Catégorie activée.')) {
                        await reload();
                      }
                    },
                  )),
            ],
          ),
        ),
      );
}

class ReviewModerationScreen extends StatefulWidget {
  const ReviewModerationScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<ReviewModerationScreen> createState() => _ReviewModerationScreenState();
}

class _ReviewModerationScreenState extends State<ReviewModerationScreen> {
  bool _reportedOnly = true;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Modération des avis')),
        body: _Loader<List<AdminReview>>(
          load: widget.api.getAdminReviews,
          builder: (context, reviews, reload) {
            final visible = reviews
                .where((review) =>
                    !_reportedOnly || review.reportReasons.isNotEmpty)
                .toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Uniquement les avis signalés'),
                  value: _reportedOnly,
                  onChanged: (value) => setState(() => _reportedOnly = value),
                ),
                if (visible.isEmpty)
                  const _EmptyState(
                    icon: Icons.verified_outlined,
                    title: 'Rien à modérer',
                    message: 'Aucun avis ne correspond à ce filtre.',
                  ),
                ...visible.map((review) => Card(
                      elevation: 0,
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(review.courseTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                ),
                                _Stars(rating: review.rating, size: 14),
                              ],
                            ),
                            Text('Par ${review.userName}'),
                            if (review.comment.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(review.comment),
                            ],
                            if (review.reportReasons.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              _ErrorBanner(
                                message:
                                    '${review.reportReasons.length} signalement(s) :\n'
                                    '${review.reportReasons.map((reason) => '• $reason').join('\n')}',
                              ),
                            ],
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                    foregroundColor: _danger),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Supprimer'),
                                onPressed: () async {
                                  if (!await _confirm(context,
                                      title: 'Supprimer cet avis ?',
                                      message: review.comment.isEmpty
                                          ? review.courseTitle
                                          : review.comment,
                                      confirmLabel: 'Supprimer',
                                      destructive: true)) {
                                    return;
                                  }
                                  if (context.mounted &&
                                      await _runAction(
                                          context,
                                          () => widget.api
                                              .deleteReview(review.id),
                                          'Avis supprimé.')) {
                                    await reload();
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    )),
              ],
            );
          },
        ),
      );
}

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  int _page = 1;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Journal d\u2019audit')),
        body: _Loader<AuditLogPage>(
          key: ValueKey(_page),
          load: () => widget.api.getAuditLogs(page: _page),
          builder: (context, data, reload) {
            final pages = (data.total / 30).ceil().clamp(1, 1 << 30);
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                if (data.items.isEmpty)
                  const Text('Aucune action enregistrée.'),
                ...data.items.map((entry) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history, color: _green),
                      title: Text(entry.action),
                      subtitle: Text('${entry.actor} · ${entry.entityType}'
                          '${entry.details.isEmpty ? '' : ' · ${entry.details}'}\n'
                          '${_formatDate(entry.createdAt)}'),
                      isThreeLine: true,
                    )),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Page précédente',
                      onPressed:
                          _page > 1 ? () => setState(() => _page--) : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text('Page $_page / $pages'),
                    IconButton(
                      tooltip: 'Page suivante',
                      onPressed:
                          _page < pages ? () => setState(() => _page++) : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
}
