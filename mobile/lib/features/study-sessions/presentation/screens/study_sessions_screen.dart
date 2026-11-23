
import 'package:flutter/material.dart';

import '../../data/study_session_service.dart';
import 'study_lesson_screen.dart';

class StudySessionsScreen extends StatefulWidget {
  const StudySessionsScreen({super.key});

  @override
  State<StudySessionsScreen> createState() => _StudySessionsScreenState();
}

class _StudySessionsScreenState extends State<StudySessionsScreen> {
  final StudySessionService _service = StudySessionService();

  List<Map<String, dynamic>> _sessions = [];

  bool _isLoading = true;
  bool _isCreating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final sessions = await _service.getSessions();

      if (!mounted) return;

      setState(() {
        _sessions = sessions;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _startNewSession() async {
    if (_isCreating) return;

    setState(() {
      _isCreating = true;
    });

    try {
      final session = await _service.createSession();

      if (!mounted) return;

      setState(() {
        _isCreating = false;
      });

      await _continueSession(session['id'].toString());
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isCreating = false;
      });

      _showSessionCreationError(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void _showSessionCreationError(String message) {
    String title = 'Не удалось создать урок';
    String description = message;

    if (message.contains('Сначала добавь слова')) {
      title = 'Пока нет слов для урока';
      description =
          'Добавь слова в свой личный список, '
          'чтобы мы могли подготовить для тебя урок.';
    } else if (message.contains('Все слова пока повторены')) {
      title = 'Ты всё повторил!';
      description =
          'На данный момент новых слов нет, а остальные '
          'пока не готовы к повторению. Загляни позже '
          'или добавь новые слова в свой список.';
    } else if (message.contains('Это слово пока рано повторять')) {
      title = 'Пока рано повторять';
      description =
          'Срок следующего повторения этого слова ещё не наступил. '
          'Попробуй продолжить урок позже.';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                    tooltip: 'Закрыть',
                  ),
                ),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F3EF),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.menu_book_rounded,
                    size: 38,
                    color: Color(0xFF39836F),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF202B26),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: Color(0xFF68736E),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF39836F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Понятно',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _continueSession(String sessionId) async {
    try {
      // Сначала пропускаем слова, которые пока нельзя повторять.
      await _service.skipUnavailableQuestions(sessionId);

      // Затем загружаем обновлённое состояние урока.
      final session = await _service.getSession(sessionId);

      if (!mounted) return;

      final questions = session['questions'];

      if (questions is! List || questions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('В этом уроке нет вопросов'),
          ),
        );
        return;
      }

      final nextQuestionIndex = questions.indexWhere(
        (question) => question['answer'] == null,
      );

      if (nextQuestionIndex == -1) {
        await _service.completeSession(sessionId);

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Все вопросы отвечены. Урок завершён!'),
          ),
        );

        await _loadSessions();
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => StudyLessonScreen(
            session: session,
            initialQuestionIndex: nextQuestionIndex,
          ),
        ),
      );

      if (!mounted) return;

      await _loadSessions();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSessions = _sessions
        .where((session) => session['status'] == 'IN_PROGRESS')
        .toList();

    final completedSessions = _sessions
        .where((session) => session['status'] == 'COMPLETED')
        .toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF9),
      appBar: AppBar(
        title: const Text(
          'Уроки',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF202B26),
          ),
        ),
        backgroundColor: const Color(0xFFF8FAF9),
        elevation: 0,
        iconTheme: const IconThemeData(
          color: Color(0xFF202B26),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadSessions,
        color: const Color(0xFF39836F),
        child: _buildBody(activeSessions, completedSessions),
      ),
    );
  }

  Widget _buildBody(
    List<Map<String, dynamic>> activeSessions,
    List<Map<String, dynamic>> completedSessions,
  ) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF39836F),
        ),
      );
    }

    if (_error != null && _sessions.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 100),
          const Icon(
            Icons.error_outline,
            size: 48,
            color: Colors.redAccent,
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              _error!,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: ElevatedButton(
              onPressed: _loadSessions,
              child: const Text('Повторить'),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        _buildStartCard(),

        const SizedBox(height: 32),

        if (activeSessions.isNotEmpty) ...[
          _buildSectionTitle('Продолжить обучение'),
          const SizedBox(height: 14),
          ...activeSessions.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildSessionCard(
                session,
                isActive: true,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],

        _buildSectionTitle('История занятий'),
        const SizedBox(height: 14),

        if (completedSessions.isEmpty)
          _buildEmptyHistory()
        else
          ...completedSessions.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildSessionCard(
                session,
                isActive: false,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStartCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF39836F),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.school_outlined,
            color: Colors.white,
            size: 36,
          ),
          const SizedBox(height: 18),
          const Text(
            'Время учиться!',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Пройди небольшой урок и закрепи '
            'слова из своего личного списка.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isCreating ? null : _startNewSession,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF39836F),
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isCreating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Начать новый урок',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Color(0xFF202B26),
      ),
    );
  }

  Widget _buildSessionCard(
    Map<String, dynamic> session, {
    required bool isActive,
  }) {
    final questionCount = session['questionCount'] ?? 0;
    final answeredCount = session['answeredCount'] ?? 0;
    final correctCount = session['correctCount'] ?? 0;
    final accuracy = session['accuracy'] ?? 0;

    final startedAt = DateTime.tryParse(
      session['startedAt']?.toString() ?? '',
    );

    final dateText = startedAt != null
        ? '${startedAt.day.toString().padLeft(2, '0')}.'
            '${startedAt.month.toString().padLeft(2, '0')}.'
            '${startedAt.year}'
        : '';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: isActive
            ? () => _continueSession(session['id'].toString())
            : null,
        borderRadius: BorderRadius.circular(18),
        child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F0E9),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  isActive
                      ? Icons.play_circle_outline
                      : Icons.check_circle_outline,
                  color: const Color(0xFF39836F),
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Урок от $dateText',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF202B26),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$questionCount вопросов',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: Colors.black38,
              ),
            ],
          ),

          const SizedBox(height: 14),

          if (isActive) ...[
            Text(
              'Отвечено: $answeredCount из $questionCount',
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: questionCount > 0
                    ? answeredCount / questionCount
                    : 0,
                minHeight: 7,
                backgroundColor: const Color(0xFFE8ECE9),
                color: const Color(0xFF39836F),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Нажми, чтобы продолжить',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF39836F),
              ),
            ),
          ] else ...[
            Row(
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  color: Color(0xFF39836F),
                  size: 18,
                ),
                const SizedBox(width: 6),
                Text(
                  '$correctCount правильных',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
                const Spacer(),
                Text(
                  '$accuracy%',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF39836F),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      ),
    ),
  );
  }

  Widget _buildEmptyHistory() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.history,
            size: 38,
            color: Colors.black38,
          ),
          SizedBox(height: 12),
          Text(
            'Здесь пока нет завершённых уроков',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Твои результаты появятся после первого занятия.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Colors.black38,
            ),
          ),
        ],
      ),
    );
  }
}
