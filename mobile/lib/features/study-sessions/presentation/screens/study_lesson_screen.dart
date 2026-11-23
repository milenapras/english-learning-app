
import 'package:flutter/material.dart';

import '../../data/study_session_service.dart';

class StudyLessonScreen extends StatefulWidget {
  final Map<String, dynamic> session;
  final int initialQuestionIndex;

  const StudyLessonScreen({
    super.key,
    required this.session,
    this.initialQuestionIndex = 0,
  });

  @override
  State<StudyLessonScreen> createState() => _StudyLessonScreenState();
}

class _StudyLessonScreenState extends State<StudyLessonScreen> {
  final StudySessionService _service = StudySessionService();
  final Stopwatch _questionStopwatch = Stopwatch();

  late final List<Map<String, dynamic>> _questions;
  late int _currentQuestionIndex;

  bool _isSubmitting = false;
  bool _isCompleting = false;
  bool? _isCorrect;
  String? _correctTranslation;
  String? _error;

  Map<String, dynamic>? _result;

  String get _sessionId => widget.session['id'].toString();

  Map<String, dynamic> get _currentQuestion =>
      _questions[_currentQuestionIndex];

  @override
  void initState() {
    super.initState();

    final rawQuestions = widget.session['questions'] as List? ?? [];

    _questions = rawQuestions
        .map((question) => Map<String, dynamic>.from(question))
        .toList();

    _currentQuestionIndex = widget.initialQuestionIndex;

    if (_questions.isNotEmpty &&
        _currentQuestionIndex >= 0 &&
        _currentQuestionIndex < _questions.length) {
      _questionStopwatch.start();
    }
  }

  
    Future<void> _submitAnswer(String selectedOptionId) async {
    if (_isSubmitting || _isCorrect != null) return;

    setState(() {
        _isSubmitting = true;
        _error = null;
    });

    try {
        final response = await _service.submitAnswer(
        sessionId: _sessionId,
        questionId: _currentQuestion['id'].toString(),
        selectedOptionId: selectedOptionId,
        responseTimeMs: _questionStopwatch.elapsedMilliseconds,
        );

        if (!mounted) return;

        // Если сервер пропустил вопрос, сразу переходим дальше.
        if (response['isSkipped'] == true) {
        _questionStopwatch.stop();

        setState(() {
            _isSubmitting = false;
        });

        await _goToNextQuestion();
        return;
        }

        final isCorrect = response['isCorrect'] == true;
        final correctOption = response['correctOption'];

        String? correctTranslation;

        if (correctOption is Map) {
        correctTranslation =
            correctOption['translationTextSnapshot']?.toString();
        }

        setState(() {
        _isCorrect = isCorrect;
        _correctTranslation = correctTranslation;
        _isSubmitting = false;
        });

        _questionStopwatch.stop();
    } catch (e) {
        if (!mounted) return;

        setState(() {
        _isSubmitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
        });
    }
    }


  Future<void> _goToNextQuestion() async {
    if (_isSubmitting || _isCompleting) return;

    final nextIndex = _questions.indexWhere(
      (question) => question['answer'] == null,
      _currentQuestionIndex + 1,
    );

    if (nextIndex == -1) {
      await _finishLesson();
      return;
    }

    setState(() {
      _currentQuestionIndex = nextIndex;
      _isCorrect = null;
      _correctTranslation = null;
      _error = null;
      _selectedOptionId = null;
    });

    _questionStopwatch
      ..reset()
      ..start();
  }

  Future<void> _finishLesson() async {
    setState(() {
      _isCompleting = true;
      _error = null;
    });

    try {
      final result = await _service.completeSession(_sessionId);

      if (!mounted) return;

      setState(() {
        _result = result;
        _isCompleting = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isCompleting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_result != null) {
      return _buildResultScreen();
    }

    if (_questions.isEmpty ||
        _currentQuestionIndex < 0 ||
        _currentQuestionIndex >= _questions.length) {
      return Scaffold(
        appBar: AppBar(title: const Text('Урок')),
        body: const Center(
          child: Text('В этом уроке нет вопросов'),
        ),
      );
    }

    final question = _currentQuestion;
    final word = question['word'] as Map? ?? {};
    final options = (question['options'] as List? ?? [])
        .map((option) => Map<String, dynamic>.from(option))
        .toList();

    final answeredCount = _questions
        .where((question) => question['answer'] != null)
        .length;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAF9),
        elevation: 0,
        title: const Text(
          'Урок',
          style: TextStyle(
            color: Color(0xFF202B26),
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(
          color: Color(0xFF202B26),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Вопрос ${_currentQuestionIndex + 1} из ${_questions.length}',
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: answeredCount / _questions.length,
                minHeight: 8,
                backgroundColor: const Color(0xFFE8ECE9),
                color: const Color(0xFF39836F),
              ),
            ),
            const SizedBox(height: 36),
            const Text(
              'Выбери правильный перевод:',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: const Color(0xFFE8ECE9),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    word['english']?.toString() ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF39836F),
                    ),
                  ),
                  if (word['partOfSpeech'] != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      word['partOfSpeech'].toString().toLowerCase(),
                      style: const TextStyle(
                        color: Colors.black45,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),
            ...options.map(_buildOption),
            if (_isCorrect != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _isCorrect!
                      ? const Color(0xFFE1F0E9)
                      : const Color(0xFFFFE9E7),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isCorrect!
                          ? 'Правильно! Отличная работа!'
                          : 'Неправильно',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: _isCorrect!
                            ? const Color(0xFF39836F)
                            : Colors.redAccent,
                      ),
                    ),
                    if (!_isCorrect! &&
                        _correctTranslation != null) ...[
                      const SizedBox(height: 6),
                      Text('Правильный ответ: $_correctTranslation'),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCompleting ? null : _goToNextQuestion,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF39836F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isCompleting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          _currentQuestionIndex == _questions.length - 1
                              ? 'Завершить урок'
                              : 'Следующий вопрос',
                        ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent),
                textAlign: TextAlign.center,
              ),
              if (_isCorrect == null)
                TextButton(
                  onPressed: _selectedOptionId == null
                    ? null
                    : () => _submitAnswer(_selectedOptionId!),
                  child: const Text('Повторить'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  
    Widget _buildOption(Map<String, dynamic> option) {
    final isSelected =
        option['id'].toString() == _selectedOptionId;

    final isWrongSelected =
        isSelected && _isCorrect == false;

    final isCorrectOption =
        _isCorrect == false &&
        _correctTranslation != null &&
        option['translationTextSnapshot']?.toString() ==
            _correctTranslation;

    final isGreen = (isSelected && _isCorrect == true) ||
        isCorrectOption;

    Color backgroundColor = Colors.white;
    Color borderColor = const Color(0xFFE8ECE9);
    Color textColor = const Color(0xFF202B26);

    if (isWrongSelected) {
        backgroundColor = const Color(0xFFFFE9E7);
        borderColor = Colors.redAccent;
        textColor = Colors.redAccent;
    } else if (isGreen) {
        backgroundColor = const Color(0xFFE1F0E9);
        borderColor = const Color(0xFF39836F);
        textColor = const Color(0xFF39836F);
    }

    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
            onPressed: _isCorrect != null || _isSubmitting
                ? null
                : () {
                    _selectedOptionId = option['id'].toString();
                    _submitAnswer(_selectedOptionId!);
                },
            style: OutlinedButton.styleFrom(
            backgroundColor: backgroundColor,
            foregroundColor: textColor,
            side: BorderSide(
                color: borderColor,
                width: isSelected || isCorrectOption ? 2 : 1,
            ),
            padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 17,
            ),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
            ),
            ),
            child: _isSubmitting && isSelected
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                    strokeWidth: 2,
                    ),
                )
                : Text(
                    option['translationTextSnapshot']?.toString() ?? '',
                    style: TextStyle(
                    fontSize: 15,
                    color: textColor,
                    ),
                ),
        ),
        ),
    );
    }


  String? _selectedOptionId;

  Widget _buildResultScreen() {
    final result = _result!;

    final correctCount =
        (result['correctCount'] as num?)?.toInt() ?? 0;

    final questionCount =
        (result['questionCount'] as num?)?.toInt() ?? _questions.length;

    final accuracy = questionCount > 0
        ? (correctCount / questionCount * 100).round()
        : 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF9),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF8FAF9),
        elevation: 0,
        title: const Text('Результат урока'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                size: 76,
                color: Color(0xFF39836F),
              ),
              const SizedBox(height: 20),
              const Text(
                'Урок завершён!',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF202B26),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                '$correctCount из $questionCount',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF39836F),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'правильных ответов',
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 12),
              Text(
                'Точность: $accuracy%',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF39836F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Вернуться к урокам'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
