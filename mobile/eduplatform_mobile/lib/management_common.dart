part of 'main.dart';

const _levels = {
  'Debutant': 'Débutant',
  'Intermediaire': 'Intermédiaire',
  'Avance': 'Avancé',
};

String _statusLabel(Course course) {
  if (course.isArchived) return 'Archivé';
  if (course.isPublished) return 'Publié';
  return switch (course.status) {
    'PendingReview' => 'En validation',
    'Approved' => 'Validé',
    'Rejected' => 'Refusé',
    _ => 'Brouillon',
  };
}

Color _statusColor(Course course) {
  if (course.isArchived) return const Color(0xFF7B8983);
  if (course.isPublished) return _green;
  return switch (course.status) {
    'PendingReview' => const Color(0xFFC98A1B),
    'Approved' => const Color(0xFF2F6FA8),
    'Rejected' => _danger,
    _ => const Color(0xFF66736F),
  };
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(course);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(_statusLabel(course),
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: _danger)
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> _promptText(
  BuildContext context, {
  required String title,
  String hint = '',
  String initial = '',
  int maxLines = 1,
  String confirmLabel = 'Valider',
}) async {
  final controller = TextEditingController(text: initial);
  final value = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: maxLines,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  controller.dispose();
  return value == null || value.isEmpty ? null : value;
}

/// Runs a mutating API call and reports the outcome; returns true on success.
Future<bool> _runAction(
  BuildContext context,
  Future<void> Function() action,
  String successMessage,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    return false;
  }
}

Future<String?> _pickFile(List<String> extensions) async {
  final file = await openFile(acceptedTypeGroups: [
    XTypeGroup(label: 'Fichiers', extensions: extensions),
  ]);
  return file?.path;
}

/// Loads data once, with pull-to-refresh, retry on error and a reload callback for children.
class _Loader<T> extends StatefulWidget {
  const _Loader({required this.load, required this.builder, super.key});

  final Future<T> Function() load;
  final Widget Function(
      BuildContext context, T data, Future<void> Function() reload) builder;

  @override
  State<_Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<_Loader<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  Future<void> _reload() async {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } catch (_) {
      // Rendered by the FutureBuilder error state.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _RetryState(
                message: snapshot.error.toString(), onRetry: _reload);
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: widget.builder(context, snapshot.data as T, _reload),
          );
        },
      );
}

class _Stat {
  const _Stat(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: stats
                .map((stat) => Container(
                      width: width,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE8EBE4)),
                      ),
                      child: Row(
                        children: [
                          Icon(stat.icon, color: _green),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(stat.value,
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                Text(stat.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ))
                .toList(),
          );
        },
      );
}

String _num(Object? value) {
  if (value is num) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }
  return value?.toString() ?? '0';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Row(
          children: [
            Expanded(
                child:
                    Text(text, style: Theme.of(context).textTheme.titleLarge)),
            if (action != null) action!,
          ],
        ),
      );
}
