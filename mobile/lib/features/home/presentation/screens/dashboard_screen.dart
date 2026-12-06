
import 'package:flutter/material.dart';
import '../../../words/presentation/screens/words_screen.dart';
import '../../../study-words/presentation/screens/my_words_screen.dart';
import '../../../study-sessions/presentation/screens/study_sessions_screen.dart';
import '../../../progress/presentation/screens/progress_screen.dart';
import '../../../collections/presentation/screens/collections_screen.dart';

class DashboardScreen extends StatelessWidget {
  final String? displayName;

  const DashboardScreen({
    super.key,
    this.displayName,
  });

  @override
  Widget build(BuildContext context) {
    final name = displayName?.trim();

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'English Learning',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF39836F),
                    ),
                  ),
                  CircleAvatar(
                    backgroundColor: const Color(0xFFE1F0E9),
                    child: const Icon(
                      Icons.person_outline,
                      color: Color(0xFF39836F),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              Text(
                name != null && name.isNotEmpty
                    ? 'Привет, $name!'
                    : 'Привет!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF202B26),
                ),
              ),

              const SizedBox(height: 10),

              const Text(
                'Готов продолжить изучение английского?',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 32),

              Container(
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
                      Icons.auto_stories_outlined,
                      color: Colors.white,
                      size: 36,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Каждое слово приближает тебя к цели!',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Добавляй новые слова, проходи уроки '
                      'и отслеживай свой прогресс.',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              const Text(
                'Твои разделы',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF202B26),
                ),
              ),

              const SizedBox(height: 16),

              _buildSection(
                icon: Icons.menu_book_outlined,
                title: 'Каталог слов',
                subtitle: 'Изучай новые английские слова',
                onTap: () {
                    Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => const WordsScreen(),
                    ),
                    );
                },
              ),

              const SizedBox(height: 12),

              _buildSection(
                icon: Icons.collections_bookmark_outlined,
                title: 'Подборки',
                subtitle: 'Изучай слова по тематическим подборкам',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CollectionsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              _buildSection(
                icon: Icons.bookmark_border,
                title: 'Мои слова',
                subtitle: 'Твой личный список слов',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MyWordsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              _buildSection(
                icon: Icons.school_outlined,
                title: 'Уроки',
                subtitle: 'Проверяй свои знания',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const StudySessionsScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),

              _buildSection(
                icon: Icons.bar_chart,
                title: 'Мой прогресс',
                subtitle: 'Посмотреть свою статистику и достижения',
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ProgressScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection({
  required IconData icon,
  required String title,
  required String subtitle,
  VoidCallback? onTap,
  }) {
    return Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: const Color(0xFFE8ECE9),
            ),
            ),
            child: Row(
            children: [
                Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: const Color(0xFFE1F0E9),
                    borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                    icon,
                    color: const Color(0xFF39836F),
                    size: 25,
                ),
                ),
                const SizedBox(width: 16),
                Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Text(
                        title,
                        style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF202B26),
                        ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                        subtitle,
                        style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                        ),
                    ),
                    ],
                ),
                ),
                const Icon(
                Icons.chevron_right,
                color: Colors.black38,
                ),
            ],
            ),
        ),
        ),
    );
  }
}
