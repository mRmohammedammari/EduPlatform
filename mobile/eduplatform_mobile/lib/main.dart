import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import 'api_service.dart';
import 'notifications_realtime.dart';

part 'activities.dart';
part 'activity_editor.dart';
part 'activity_games.dart';
part 'admin_screens.dart';
part 'course_tools.dart';
part 'instructor_screens.dart';
part 'lesson_html.dart';
part 'management_common.dart';
part 'student_extras.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EduPlatformApp());
}

class EduPlatformApp extends StatefulWidget {
  const EduPlatformApp({super.key});

  @override
  State<EduPlatformApp> createState() => _EduPlatformAppState();
}

class _EduPlatformAppState extends State<EduPlatformApp> {
  final _api = ApiService();
  Map<String, dynamic>? _profile;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      if (await _api.hasSession) _profile = await _api.getProfile();
    } catch (_) {
      // Keep the stored session when the API is temporarily unreachable.
    }
    if (mounted) setState(() => _checkingSession = false);
  }

  void _onAuthenticated(Map<String, dynamic> profile) {
    setState(() => _profile = profile);
  }

  Future<void> _onSignOut() async {
    try {
      await _api.signOut();
    } catch (_) {}
    if (mounted) setState(() => _profile = null);
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF183B35);
    const green = Color(0xFF176B58);
    final baseTextTheme =
      ThemeData(fontFamily: GoogleFonts.manrope().fontFamily).textTheme;
    return MaterialApp(
      title: 'EduPlatform',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F7F2),
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          primary: green,
          secondary: const Color(0xFFE87352),
          surface: const Color(0xFFF7F7F2),
        ),
        textTheme: baseTextTheme.copyWith(
          headlineMedium: GoogleFonts.dmSerifDisplay(
            fontSize: 30,
            color: ink,
            height: 1.05,
          ),
          headlineSmall: GoogleFonts.dmSerifDisplay(
            fontSize: 25,
            color: ink,
          ),
          titleLarge: baseTextTheme.titleLarge?.copyWith(
            color: ink,
            fontWeight: FontWeight.w800,
          ),
          titleMedium: baseTextTheme.titleMedium?.copyWith(
            color: ink,
            fontWeight: FontWeight.w700,
          ),
          bodyMedium: baseTextTheme.bodyMedium?.copyWith(
            color: const Color(0xFF66736F),
            height: 1.45,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          hintStyle: const TextStyle(color: Color(0xFF8A9691)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE6E9E2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: green, width: 1.5),
          ),
        ),
      ),
      home: _checkingSession
          ? const _LoadingScreen()
          : _profile == null
              ? AuthScreen(
                  api: _api,
                  onAuthenticated: _onAuthenticated,
                )
              : HomeScreen(
                  api: _api,
                  profile: _profile!,
                  onSignOut: _onSignOut,
                ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    required this.api,
    required this.onAuthenticated,
    super.key,
  });

  final ApiService api;
  final ValueChanged<Map<String, dynamic>> onAuthenticated;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  bool _registering = false;
  bool _obscurePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final profile = _registering
          ? await widget.api.register(
              email: _email.text.trim(),
              password: _password.text,
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
            )
          : await widget.api.signIn(_email.text.trim(), _password.text);
      if (mounted) widget.onAuthenticated(profile);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _browseCourses() {
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => GuestCatalogScreen(api: widget.api),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 28, 26, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _BrandMark(),
                    const SizedBox(height: 44),
                    Text(
                      _registering ? 'Commence ton\nprochain chapitre.' : 'Ravi de te\nrevoir.',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 38),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _registering
                          ? 'Crée ton compte et trouve ton prochain cours.'
                          : 'Connecte-toi pour reprendre ton apprentissage.',
                    ),
                    const SizedBox(height: 28),
                    if (_registering) ...[
                      Row(
                        children: [
                          Expanded(child: _nameField(_firstName, 'Prénom')),
                          const SizedBox(width: 12),
                          Expanded(child: _nameField(_lastName, 'Nom')),
                        ],
                      ),
                      const SizedBox(height: 13),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Adresse e-mail',
                        prefixIcon: Icon(Icons.mail_outline),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (!email.contains('@') || !email.contains('.')) {
                          return 'Saisis une adresse e-mail valide.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 13),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      autofillHints: _registering
                          ? const [AutofillHints.newPassword]
                          : const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (value) => (value?.length ?? 0) < 6
                          ? '6 caractères minimum.'
                          : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      _ErrorBanner(message: _error!),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _busy
                          ? const SizedBox.square(
                              dimension: 21,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(_registering ? 'Créer mon compte' : 'Se connecter'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _registering = !_registering;
                                _error = null;
                              }),
                      child: Text(_registering
                          ? 'J\u2019ai déjà un compte - Me connecter'
                          : 'Nouveau ici ? Créer un compte'),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _browseCourses,
                      icon: const Icon(Icons.explore_outlined),
                      label: const Text('Explorer les cours'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _nameField(TextEditingController controller, String label) => TextFormField(
        controller: controller,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
        validator: (value) => (value?.trim().isEmpty ?? true) ? 'Obligatoire.' : null,
      );
}

    class GuestCatalogScreen extends StatelessWidget {
      const GuestCatalogScreen({required this.api, super.key});

      final ApiService api;

      @override
      Widget build(BuildContext context) => Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Retour',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text('Catalogue public'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Connexion'),
                ),
              ],
            ),
            body: DiscoverScreen(
              api: api,
              firstName: '',
              onCourseChanged: () {},
              isAuthenticated: false,
              onLoginRequired: () => Navigator.of(context).popUntil((route) => route.isFirst),
            ),
          );
    }

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.api,
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final ApiService api;
  final Map<String, dynamic> profile;
  final Future<void> Function() onSignOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  int _learningRefresh = 0;
  late final NotificationsRealtime _realtime = NotificationsRealtime(widget.api);

  @override
  void initState() {
    super.initState();
    _realtime.start();
  }

  @override
  void dispose() {
    _realtime.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.profile['firstName'] as String? ?? 'Apprenant';
    final role = roleName(widget.profile['role']);
    final canTeach = role == 'Instructor' || role == 'Admin';
    final isAdmin = role == 'Admin';
    final pages = <Widget>[
      DiscoverScreen(
        api: widget.api,
        firstName: name,
        onCourseChanged: () => setState(() => _learningRefresh++),
      ),
      LearningScreen(
        key: ValueKey(_learningRefresh),
        api: widget.api,
      ),
      ActivitiesScreen(api: widget.api, canCreate: canTeach),
      if (canTeach) InstructorDashboardScreen(api: widget.api),
      if (isAdmin) AdminDashboardScreen(api: widget.api),
      AccountScreen(api: widget.api, profile: widget.profile, onSignOut: widget.onSignOut),
    ];
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const _BrandMark(compact: true),
        actions: [
          NotificationBell(api: widget.api, live: _realtime.notifications),
          IconButton(
            tooltip: 'Mon profil',
            onPressed: () => setState(() => _tab = pages.length - 1),
            icon: CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFFDCEBE3),
              child: Text(
                name.isEmpty ? 'E' : name.characters.first.toUpperCase(),
                style: const TextStyle(color: Color(0xFF176B58), fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: IndexedStack(
        index: _tab.clamp(0, pages.length - 1),
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.clamp(0, pages.length - 1),
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Découvrir'),
          const NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Mes cours'),
          const NavigationDestination(icon: Icon(Icons.extension_outlined), selectedIcon: Icon(Icons.extension), label: 'Activités'),
          if (canTeach)
            const NavigationDestination(icon: Icon(Icons.co_present_outlined), selectedIcon: Icon(Icons.co_present), label: 'Enseigner'),
          if (isAdmin)
            const NavigationDestination(icon: Icon(Icons.admin_panel_settings_outlined), selectedIcon: Icon(Icons.admin_panel_settings), label: 'Admin'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Compte'),
        ],
      ),
    );
  }
}

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({
    required this.api,
    required this.firstName,
    required this.onCourseChanged,
    this.isAuthenticated = true,
    this.onLoginRequired,
    super.key,
  });

  final ApiService api;
  final String firstName;
  final VoidCallback onCourseChanged;
  final bool isAuthenticated;
  final VoidCallback? onLoginRequired;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  List<Course> _courses = [];
  List<String> _categories = [];
  String _category = '';
  String? _error;
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    widget.api.getCategories().then((items) {
      if (mounted) setState(() => _categories = items);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
        _hasMore = true;
      });
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      final items = await widget.api.getCourses(
        search: _search.text,
        category: _category,
        page: reset ? 1 : _page + 1,
      );
      if (!mounted) return;
      setState(() {
        _courses = reset ? items : [..._courses, ...items];
        _page = reset ? 1 : _page + 1;
        _hasMore = items.length == 20;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _load(reset: true));
  }

  Future<void> _openCourse(Course course) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => CourseDetailScreen(
        api: widget.api,
        courseId: course.id,
        isAuthenticated: widget.isAuthenticated,
        onLoginRequired: widget.onLoginRequired,
      ),
    ));
    if (changed == true) widget.onCourseChanged();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          if (widget.firstName.isNotEmpty)
            Text('Bonjour ${widget.firstName},', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 7),
          Text(
            widget.firstName.isEmpty ? 'Explore les cours disponibles.' : 'Apprends quelque chose de nouveau.',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 21),
          TextField(
            controller: _search,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Rechercher un cours ou un sujet',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer la recherche',
                      onPressed: () {
                        _search.clear();
                        _load(reset: true);
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 18),
          if (_categories.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _CategoryChip(
                    label: 'Tout',
                    selected: _category.isEmpty,
                    onTap: () => setState(() {
                      _category = '';
                      _load(reset: true);
                    }),
                  ),
                  ..._categories.map((category) => _CategoryChip(
                        label: category,
                        selected: _category == category,
                        onTap: () => setState(() {
                          _category = category;
                          _load(reset: true);
                        }),
                      )),
                ],
              ),
            ),
          const SizedBox(height: 23),
          if (widget.isAuthenticated && _search.text.isEmpty && _category.isEmpty)
            RecommendationsSection(api: widget.api, onOpen: _openCourse),
          Row(
            children: [
              Expanded(child: Text('Cours à découvrir', style: Theme.of(context).textTheme.titleLarge)),
              if (!_loading && _courses.isNotEmpty)
                Text('${_courses.length}+', style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          const SizedBox(height: 13),
          if (_loading && _courses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 54),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null && _courses.isEmpty)
            _RetryState(message: _error!, onRetry: () => _load(reset: true))
          else if (_courses.isEmpty)
            const _EmptyState(
              icon: Icons.search_off,
              title: 'Aucun cours trouvé',
              message: 'Essaie un autre mot-clé ou une autre catégorie.',
            )
          else ...[
            ..._courses.map((course) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: CourseListTile(course: course, onTap: () => _openCourse(course)),
                )),
            if (_hasMore)
              OutlinedButton.icon(
                onPressed: _loadingMore ? null : () => _load(),
                icon: _loadingMore
                    ? const SizedBox.square(dimension: 17, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add),
                label: const Text('Charger plus de cours'),
              ),
          ],
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onTap(),
          showCheckmark: false,
          labelStyle: TextStyle(
            color: selected ? Colors.white : const Color(0xFF51635D),
            fontWeight: FontWeight.w700,
          ),
          selectedColor: const Color(0xFF176B58),
          backgroundColor: Colors.white,
          side: BorderSide(color: selected ? const Color(0xFF176B58) : const Color(0xFFE5E9E2)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      );
}

class CourseListTile extends StatelessWidget {
  const CourseListTile({required this.course, required this.onTap, super.key});

  final Course course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              _CourseArtwork(url: course.thumbnailUrl, category: course.category, width: 102, height: 112),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.category.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF176B58),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        )),
                    const SizedBox(height: 5),
                    Text(course.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15, height: 1.2)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _TinyMeta(icon: Icons.schedule, text: '${course.durationMinutes} min'),
                        _TinyMeta(icon: Icons.play_lesson_outlined, text: '${course.moduleCount} leçons'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (course.averageRating > 0) ...[
                          const Icon(Icons.star_rounded, size: 15, color: Color(0xFFE09A35)),
                          const SizedBox(width: 3),
                          Text(course.averageRating.toStringAsFixed(1),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            course.price <= 0 ? 'Gratuit' : '${course.price.toStringAsFixed(0)} DZD',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFE87352),
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_forward_rounded, size: 17, color: Color(0xFF176B58)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LearningScreen extends StatefulWidget {
  const LearningScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends State<LearningScreen> {
  late Future<List<Enrollment>> _enrollments;

  @override
  void initState() {
    super.initState();
    _enrollments = widget.api.getEnrollments();
  }

  Future<void> _reload() async {
    setState(() {
      _enrollments = widget.api.getEnrollments();
    });
    await _enrollments;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Enrollment>>(
        future: _enrollments,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _RetryState(message: snapshot.error.toString(), onRetry: _reload);
          }
          final enrollments = snapshot.data ?? [];
          if (enrollments.isEmpty) {
            return const _EmptyState(
              icon: Icons.auto_stories_outlined,
              title: 'Ton apprentissage commence ici',
              message: 'Les cours auxquels tu t\u2019inscris apparaîtront dans cet espace.',
            );
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              children: [
                Text('Mes cours', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 6),
                const Text('Reprends la où tu en étais.'),
                const SizedBox(height: 20),
                ...enrollments.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _EnrollmentTile(
                        enrollment: item,
                        onTap: () async {
                          await Navigator.of(context).push<void>(MaterialPageRoute(
                            builder: (_) => CourseLearningScreen(
                              api: widget.api,
                              courseId: item.courseId,
                            ),
                          ));
                          if (mounted) _reload();
                        },
                      ),
                    )),
              ],
            ),
          );
        },
      );
}

class _EnrollmentTile extends StatelessWidget {
  const _EnrollmentTile({required this.enrollment, required this.onTap});

  final Enrollment enrollment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EBE4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_outlined, color: Color(0xFF176B58)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(enrollment.courseTitle, style: Theme.of(context).textTheme.titleMedium)),
                    Text('${enrollment.progressPercent}%',
                        style: const TextStyle(color: Color(0xFF176B58), fontWeight: FontWeight.w800)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, color: Color(0xFF7B8983)),
                  ],
                ),
                const SizedBox(height: 15),
                LinearProgressIndicator(
                  value: enrollment.progressPercent.clamp(0, 100) / 100,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: const Color(0xFFE8EEE9),
                  color: const Color(0xFF176B58),
                ),
                const SizedBox(height: 8),
                Text(enrollment.progressPercent >= 100 ? 'Cours terminé' : 'Progression',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}

class CourseLearningScreen extends StatefulWidget {
  const CourseLearningScreen({required this.api, required this.courseId, super.key});

  final ApiService api;
  final String courseId;

  @override
  State<CourseLearningScreen> createState() => _CourseLearningScreenState();
}

class _CourseLearningScreenState extends State<CourseLearningScreen> {
  late Future<_CourseLearningData> _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_CourseLearningData> _load() async {
    final course = await widget.api.getCourse(widget.courseId);
    final progress = await widget.api.getModuleProgress(widget.courseId);
    return _CourseLearningData(course, progress);
  }

  Future<void> _refresh() async {
    setState(() {
      _data = _load();
    });
    await _data;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mon apprentissage')),
        body: FutureBuilder<_CourseLearningData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData) {
              return _RetryState(
                message: snapshot.error?.toString() ?? 'Impossible de charger ce cours.',
                onRetry: _refresh,
              );
            }
            final course = snapshot.data!.course;
            final progressByModule = {
              for (final item in snapshot.data!.progress) item.moduleId: item,
            };
            final modules = [...course.modules]..sort((a, b) => a.order.compareTo(b.order));
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: [
                  Text(course.title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 7),
                  Text('${modules.length} leçons · ${course.durationMinutes} min'),
                  const SizedBox(height: 20),
                  if (modules.isEmpty)
                    const _EmptyState(
                      icon: Icons.video_library_outlined,
                      title: 'Le programme arrive bientôt',
                      message: 'Aucun module n\u2019est encore disponible pour ce cours.',
                    )
                  else
                    ...modules.asMap().entries.map((entry) {
                      final module = entry.value;
                      final progress = progressByModule[module.id];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            onTap: () async {
                              await Navigator.of(context).push<bool>(MaterialPageRoute(
                                builder: (_) => ModulePlayerScreen(
                                  api: widget.api,
                                  course: course,
                                  module: module,
                                  progress: progress,
                                ),
                              ));
                              if (mounted) _refresh();
                            },
                            leading: CircleAvatar(
                              backgroundColor: progress?.isCompleted == true
                                  ? const Color(0xFF176B58)
                                  : const Color(0xFFE7F0E9),
                              child: progress?.isCompleted == true
                                  ? const Icon(Icons.check, color: Colors.white)
                                  : Text('${entry.key + 1}',
                                      style: const TextStyle(color: Color(0xFF176B58), fontWeight: FontWeight.w800)),
                            ),
                            title: Text(module.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(progress?.isCompleted == true
                                ? 'Terminée'
                                : progress != null && progress.lastPositionSeconds > 0
                                    ? 'Reprendre à ${_formatTime(progress.lastPositionSeconds)}'
                                    : module.durationMinutes > 0
                                        ? '${module.durationMinutes} min'
                                        : 'Leçon vidéo'),
                            trailing: const Icon(Icons.play_circle_outline, color: Color(0xFF176B58)),
                          ),
                        ),
                      );
                    }),
                  CourseToolsSection(api: widget.api, course: course),
                ],
              ),
            );
          },
        ),
      );
}

class _CourseLearningData {
  const _CourseLearningData(this.course, this.progress);

  final Course course;
  final List<ModuleProgress> progress;
}

class ModulePlayerScreen extends StatefulWidget {
  const ModulePlayerScreen({
    required this.api,
    required this.course,
    required this.module,
    required this.progress,
    super.key,
  });

  final ApiService api;
  final Course course;
  final CourseModule module;
  final ModuleProgress? progress;

  @override
  State<ModulePlayerScreen> createState() => _ModulePlayerScreenState();
}

class _ModulePlayerScreenState extends State<ModulePlayerScreen> with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  Timer? _progressTimer;
  String? _error;
  bool _completed = false;
  bool _saving = false;
  bool _loggingActivity = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _completed = widget.progress?.isCompleted ?? false;
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final videoUrl = widget.module.videoUrl;
    if (videoUrl.isEmpty) {
      setState(() => _error = 'La vidéo de cette leçon n\u2019est pas encore disponible.');
      return;
    }
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
      _controller = controller;
      await controller.initialize();
      final resumeAt = widget.progress?.lastPositionSeconds ?? 0;
      if (resumeAt > 0 && resumeAt < controller.value.duration.inSeconds) {
        await controller.seekTo(Duration(seconds: resumeAt));
      }
      controller.addListener(_onVideoChanged);
      _progressTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        if (controller.value.isPlaying) {
          _saveProgress();
          _logStudyTime();
        }
      });
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) setState(() => _error = 'Lecture impossible: $error');
    }
  }

  void _onVideoChanged() {
    final value = _controller?.value;
    if (value == null || !value.isInitialized || value.duration.inMilliseconds == 0) return;
    if (value.position >= value.duration && !_completed) {
      _saveProgress(markCompleted: true);
    }
  }

  Future<void> _logStudyTime() async {
    if (_loggingActivity) return;
    _loggingActivity = true;
    try {
      await widget.api.logStudyTime(
        courseId: widget.course.id,
        moduleId: widget.module.id,
        durationSeconds: 20,
      );
    } catch (_) {
      // Progress remains available locally in the player and can sync on the next interval.
    } finally {
      _loggingActivity = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _saveProgress();
    }
  }

  Future<void> _saveProgress({bool markCompleted = false}) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _saving) return;
    _saving = true;
    try {
      final duration = controller.value.duration.inMilliseconds;
      final position = controller.value.position;
      final ratio = duration <= 0 ? 0.0 : position.inMilliseconds / duration;
      await widget.api.saveModuleProgress(
        moduleId: widget.module.id,
        positionSeconds: position.inSeconds,
        watchedRatio: ratio.clamp(0.0, 1.0).toDouble(),
        markCompleted: markCompleted,
      );
      if (markCompleted && mounted) setState(() => _completed = true);
    } catch (_) {
      if (mounted && markCompleted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('La progression n\u2019a pas pu être synchronisée.'),
        ));
      }
    } finally {
      _saving = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _progressTimer?.cancel();
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onVideoChanged);
      _saveProgress();
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final ready = controller?.value.isInitialized ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(widget.course.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          AspectRatio(
            aspectRatio: ready ? controller!.value.aspectRatio : 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: const Color(0xFF142520),
                child: _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
                        ),
                      )
                    : ready
                        ? Stack(
                            alignment: Alignment.center,
                            children: [
                              VideoPlayer(controller!),
                              IconButton.filledTonal(
                                tooltip: controller.value.isPlaying ? 'Mettre en pause' : 'Lire la vidéo',
                                onPressed: () => setState(() {
                                  controller.value.isPlaying ? controller.pause() : controller.play();
                                }),
                                iconSize: 34,
                                icon: Icon(controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
                              ),
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: VideoProgressIndicator(controller, allowScrubbing: true),
                              ),
                            ],
                          )
                        : const Center(child: CircularProgressIndicator(color: Colors.white)),
              ),
            ),
          ),
          const SizedBox(height: 21),
          Text(widget.module.title, style: Theme.of(context).textTheme.headlineSmall),
          if (widget.module.description.isNotEmpty) ...[
            const SizedBox(height: 9),
            LessonHtml(widget.module.description),
          ],
          const SizedBox(height: 20),
          if (_completed)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle, color: Color(0xFF176B58)),
              title: Text('Leçon terminée'),
            )
          else
            OutlinedButton.icon(
              onPressed: ready ? () => _saveProgress(markCompleted: true) : null,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Marquer comme terminée'),
            ),
        ],
      ),
    );
  }
}

String _formatTime(int seconds) {
  final minutes = seconds ~/ 60;
  final remainingSeconds = seconds % 60;
  return '${minutes}m ${remainingSeconds.toString().padLeft(2, '0')}s';
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({
    required this.api,
    required this.profile,
    required this.onSignOut,
    super.key,
  });

  final ApiService api;
  final Map<String, dynamic> profile;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final firstName = profile['firstName'] as String? ?? '';
    final lastName = profile['lastName'] as String? ?? '';
    final fullName = '$firstName $lastName'.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      children: [
        Text('Mon compte', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFE7F0E9),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 27,
                backgroundColor: const Color(0xFF176B58),
                child: Text(
                  firstName.isEmpty ? 'E' : firstName.characters.first.toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fullName.isEmpty ? 'Apprenant' : fullName,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(profile['email'] as String? ?? ''),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.badge_outlined),
          title: const Text('Rôle'),
          trailing: Text(roleLabel(roleName(profile['role']))),
        ),
        NotificationPreferenceTile(api: api),
        const Divider(height: 24),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.logout, color: Color(0xFFB44F3B)),
          title: const Text('Se déconnecter', style: TextStyle(color: Color(0xFFB44F3B))),
          onTap: onSignOut,
        ),
      ],
    );
  }
}

class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({
    required this.api,
    required this.courseId,
    this.isAuthenticated = true,
    this.onLoginRequired,
    super.key,
  });

  final ApiService api;
  final String courseId;
  final bool isAuthenticated;
  final VoidCallback? onLoginRequired;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late Future<Course> _course;
  bool _isEnrolled = false;
  bool _checkingEnrollment = true;
  bool _enrolling = false;

  @override
  void initState() {
    super.initState();
    _course = widget.api.getCourse(widget.courseId);
    _checkEnrollment();
  }

  Future<void> _checkEnrollment() async {
    if (!widget.isAuthenticated) {
      _checkingEnrollment = false;
      return;
    }
    try {
      final enrollments = await widget.api.getEnrollments();
      if (mounted) setState(() => _isEnrolled = enrollments.any((item) => item.courseId == widget.courseId));
    } catch (_) {
      // The course description remains available if progress data cannot be loaded.
    } finally {
      if (mounted) setState(() => _checkingEnrollment = false);
    }
  }

  Future<void> _enroll(Course course) async {
    if (!widget.isAuthenticated) {
      widget.onLoginRequired?.call();
      return;
    }
    if (course.price > 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Le paiement de ce cours se fait actuellement depuis la plateforme web.'),
      ));
      return;
    }
    setState(() => _enrolling = true);
    try {
      await widget.api.enrollFreeCourse(course.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Détail du cours')),
        body: FutureBuilder<Course>(
          future: _course,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return _RetryState(
                message: snapshot.error?.toString() ?? 'Cours introuvable.',
                onRetry: () => setState(() {
                  _course = widget.api.getCourse(widget.courseId);
                }),
              );
            }
            final course = snapshot.data!;
            final modules = [...course.modules]..sort((a, b) => a.order.compareTo(b.order));
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 30),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _CourseArtwork(
                    url: course.thumbnailUrl,
                    category: course.category,
                    width: double.infinity,
                    height: 220,
                  ),
                ),
                const SizedBox(height: 20),
                Text(course.category.toUpperCase(),
                    style: const TextStyle(color: Color(0xFF176B58), fontSize: 11, fontWeight: FontWeight.w800)),
                const SizedBox(height: 7),
                Text(course.title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 15,
                  runSpacing: 8,
                  children: [
                    _TinyMeta(icon: Icons.signal_cellular_alt, text: course.level),
                    _TinyMeta(icon: Icons.schedule, text: '${course.durationMinutes} min'),
                    _TinyMeta(icon: Icons.play_lesson_outlined, text: '${course.moduleCount} leçons'),
                    if (course.averageRating > 0)
                      _TinyMeta(icon: Icons.star_rounded, text: course.averageRating.toStringAsFixed(1)),
                  ],
                ),
                const SizedBox(height: 21),
                Text('À propos du cours', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(course.description, style: Theme.of(context).textTheme.bodyLarge),
                if (course.modules.isNotEmpty) ...[
                  const SizedBox(height: 25),
                  Text('Programme', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  ...modules.asMap().entries.map((entry) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 17,
                          backgroundColor: const Color(0xFFE7F0E9),
                          child: Text('${entry.key + 1}',
                              style: const TextStyle(color: Color(0xFF176B58), fontWeight: FontWeight.w800)),
                        ),
                        title: Text(entry.value.title),
                        subtitle: entry.value.durationMinutes > 0
                            ? Text('${entry.value.durationMinutes} min')
                            : null,
                      )),
                ],
                const SizedBox(height: 25),
                if (!_checkingEnrollment)
                  ReviewsSection(
                    api: widget.api,
                    courseId: course.id,
                    canReview: widget.isAuthenticated && _isEnrolled,
                  ),
              ],
            );
          },
        ),
        bottomNavigationBar: FutureBuilder<Course>(
          future: _course,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();
            final course = snapshot.data!;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PRIX', style: TextStyle(fontSize: 10, color: Color(0xFF7C8984), fontWeight: FontWeight.w800)),
                          Text(course.price <= 0 ? 'Gratuit' : '${course.price.toStringAsFixed(0)} DZD',
                              style: Theme.of(context).textTheme.titleMedium),
                        ],
                      ),
                    ),
                    if (_checkingEnrollment)
                      const SizedBox.square(dimension: 23, child: CircularProgressIndicator(strokeWidth: 2))
                    else
                      FilledButton(
                        onPressed: _isEnrolled || _enrolling ? null : () => _enroll(course),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(170, 50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                        ),
                        child: _enrolling
                            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(!widget.isAuthenticated
                            ? 'Se connecter'
                            : _isEnrolled
                                ? 'Déjà inscrit'
                                : course.price > 0
                                  ? 'Paiement sur le web'
                                    : 'Commencer'),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _CourseArtwork extends StatelessWidget {
  const _CourseArtwork({required this.url, required this.category, required this.width, required this.height});

  final String url;
  final String category;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    return _placeholder();
  }

  Widget _placeholder() {
    final colors = switch (category.hashCode.abs() % 3) {
      0 => const [Color(0xFFD9E8DC), Color(0xFFB9D2C0)],
      1 => const [Color(0xFFF5E1C9), Color(0xFFEBC4A5)],
      _ => const [Color(0xFFD9E6EA), Color(0xFFB6CFD3)],
    };
    return Container(
      width: width,
      height: height,
      color: colors.first,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -15,
            bottom: -15,
            child: Container(
              width: height * .63,
              height: height * .63,
              decoration: BoxDecoration(color: colors.last, shape: BoxShape.circle),
            ),
          ),
          Center(child: Icon(Icons.auto_stories_outlined, color: const Color(0xFF345D50), size: height * .30)),
        ],
      ),
    );
  }
}

class _TinyMeta extends StatelessWidget {
  const _TinyMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF7B8983)),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11, color: Color(0xFF697771))),
        ],
      );
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 30 : 38,
            height: compact ? 30 : 38,
            decoration: BoxDecoration(color: const Color(0xFF176B58), borderRadius: BorderRadius.circular(11)),
            child: Icon(Icons.menu_book_rounded, color: Colors.white, size: compact ? 17 : 22),
          ),
          const SizedBox(width: 9),
          Text('edu', style: GoogleFonts.dmSerifDisplay(fontSize: compact ? 21 : 26, color: const Color(0xFF183B35))),
          Text('platform', style: TextStyle(fontSize: compact ? 15 : 17, color: const Color(0xFF176B58), fontWeight: FontWeight.w800)),
        ],
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 18),
        child: Column(
          children: [
            Icon(icon, size: 38, color: const Color(0xFF176B58)),
            const SizedBox(height: 13),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      );
}

class _RetryState extends StatelessWidget {
  const _RetryState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 36, color: Color(0xFFB44F3B)),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
            ],
          ),
        ),
      );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFEEE9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF0C7BB)),
        ),
        child: Text(message, style: const TextStyle(color: Color(0xFF9B4331))),
      );
}
