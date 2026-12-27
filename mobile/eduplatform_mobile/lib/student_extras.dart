part of 'main.dart';

/// Personalised course suggestions shown at the top of the discover tab.
/// Hides itself when there is nothing to recommend or the service is unavailable.
class RecommendationsSection extends StatefulWidget {
  const RecommendationsSection(
      {required this.api, required this.onOpen, super.key});

  final ApiService api;
  final ValueChanged<Course> onOpen;

  @override
  State<RecommendationsSection> createState() => _RecommendationsSectionState();
}

class _RecommendationsSectionState extends State<RecommendationsSection> {
  List<Recommendation> _items = const [];

  @override
  void initState() {
    super.initState();
    widget.api.getRecommendations().then((items) {
      if (mounted) setState(() => _items = items);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recommandé pour toi',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        SizedBox(
          height: 196,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = _items[index];
              return SizedBox(
                width: 230,
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.onOpen(item.course),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _CourseArtwork(
                          url: item.course.thumbnailUrl,
                          category: item.course.category,
                          width: 230,
                          height: 92,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.course.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(item.reason,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 23),
      ],
    );
  }
}

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({required this.api, this.course, super.key});

  final ApiService api;

  /// When set, questions are answered in the context of this course.
  final Course? course;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  // Keeps one conversation per course for the lifetime of the app.
  static final Map<String, String> _sessions = {};

  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatEntry> _messages = [];
  late final String _sessionId;
  bool _sending = false;
  bool _loadingHistory = true;

  @override
  void initState() {
    super.initState();
    _sessionId = _sessions.putIfAbsent(
      widget.course?.id ?? '',
      widget.api.newChatSessionId,
    );
    widget.api
        .getChatHistory(_sessionId)
        .then((history) {
          if (mounted) setState(() => _messages.insertAll(0, history));
        })
        .catchError((_) {})
        .whenComplete(() {
          if (mounted) setState(() => _loadingHistory = false);
          _scrollToEnd();
        });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _messages.add(ChatEntry(role: 'user', content: text));
      _sending = true;
      _input.clear();
    });
    _scrollToEnd();
    try {
      final reply = await widget.api.sendChatMessage(
        sessionId: _sessionId,
        message: text,
        courseId: widget.course?.id,
      );
      if (mounted) {
        setState(
            () => _messages.add(ChatEntry(role: 'assistant', content: reply)));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _messages.add(ChatEntry(
              role: 'assistant',
              content: 'Je n\u2019ai pas pu répondre : $error',
            )));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.course == null
              ? 'Assistant IA'
              : 'Assistant · ${widget.course!.title}'),
        ),
        body: Column(
          children: [
            Expanded(
              child: _loadingHistory
                  ? const Center(child: CircularProgressIndicator())
                  : _messages.isEmpty
                      ? const _EmptyState(
                          icon: Icons.smart_toy_outlined,
                          title: 'Pose ta question',
                          message:
                              'L\u2019assistant t\u2019aide à comprendre le cours et à réviser.',
                        )
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          itemCount: _messages.length + (_sending ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _messages.length) {
                              return const Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: EdgeInsets.all(8),
                                  child: SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2)),
                                ),
                              );
                            }
                            final message = _messages[index];
                            return Align(
                              alignment: message.isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                            0.8),
                                decoration: BoxDecoration(
                                  color: message.isUser ? _green : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: SelectableText(
                                  message.content,
                                  style: TextStyle(
                                    color: message.isUser
                                        ? Colors.white
                                        : const Color(0xFF183B35),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                            hintText: 'Écris ton message…'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Envoyer',
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
