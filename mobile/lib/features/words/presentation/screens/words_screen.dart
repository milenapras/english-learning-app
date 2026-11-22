
import 'dart:convert';

import 'package:flutter/material.dart';

import 'words_detail_screen.dart';
import '../../../../core/network/api_service.dart';
import '../../../auth/data/auth_storage.dart';

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController =
    TextEditingController();

  String _searchQuery = '';

  List<dynamic> _words = [];

  Set<String> _studyMeaningIds = {};
  final Set<String> _updatingMeaningIds = {};
  bool _isLoadingStudyWords = true;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWords();
    _loadStudyWords();
  }

  Future<void> _loadWords() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _apiService.get('/words');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        setState(() {
          _words = responseData['data'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Не удалось загрузить слова';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Ошибка подключения к серверу';
        _isLoading = false;
      });

      debugPrint('WORDS ERROR: $e');
    }
  }

  Future<void> _loadStudyWords() async {
    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final response = await _apiService.get(
        '/study-words?page=1&limit=100',
        accessToken: accessToken,
      );

      if (response.statusCode != 200) {
        throw Exception(response.body);
      }

      final data = jsonDecode(response.body);
      final studyWords = data['data'] as List? ?? [];

      final meaningIds = studyWords
          .map((item) => item['meaningId'].toString())
          .toSet();

      if (!mounted) return;

      setState(() {
        _studyMeaningIds = meaningIds;
        _isLoadingStudyWords = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingStudyWords = false;
      });

      debugPrint('STUDY WORDS ERROR: $e');
    }
  }

  Future<void> _toggleStudyWord(
    Map<String, dynamic> meaning,
  ) async {
    final meaningId = meaning['id'].toString();

    if (_isLoadingStudyWords ||
        _updatingMeaningIds.contains(meaningId)) {
      return;
    }

    final isAdded = _studyMeaningIds.contains(meaningId);

    setState(() {
      _updatingMeaningIds.add(meaningId);

      if (isAdded) {
        _studyMeaningIds.remove(meaningId);
      } else {
        _studyMeaningIds.add(meaningId);
      }
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final response = isAdded
          ? await _apiService.delete(
              '/study-words/$meaningId',
              accessToken: accessToken,
            )
          : await _apiService.post(
              '/study-words',
              body: {
                'meaningId': meaning['id'],
              },
              accessToken: accessToken,
            );

      if (response.statusCode != 200 &&
          response.statusCode != 201 &&
          response.statusCode != 204) {
        throw Exception(response.body);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAdded
                ? 'Значение удалено из личного списка'
                : 'Значение добавлено в личный список',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        if (isAdded) {
          _studyMeaningIds.add(meaningId);
        } else {
          _studyMeaningIds.remove(meaningId);
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _updatingMeaningIds.remove(meaningId);
        });
      }
    }
  }

  // Группируем значения по английскому слову.
  Map<String, List<Map<String, dynamic>>> _groupWords() {
    final Map<String, List<Map<String, dynamic>>> groupedWords = {};

    for (final item in _words) {
      final meaning = Map<String, dynamic>.from(item);

      final english = meaning['word']?['english']?.toString() ?? '';

      if (english.isEmpty) continue;

      groupedWords.putIfAbsent(english, () => []);
      groupedWords[english]!.add(meaning);
    }

    return groupedWords;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _apiService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Каталог слов',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(_errorMessage!),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadWords,
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }

    if (_words.isEmpty) {
      return const Center(
        child: Text('В каталоге пока нет слов'),
      );
    }

    final groupedWords = _groupWords();

    final query = _searchQuery.trim().toLowerCase();

    int getTextMatchRank(String text) {
      final normalizedText = text.trim().toLowerCase();

      if (normalizedText == query) return 0;
      if (normalizedText.startsWith(query)) return 1;
      if (normalizedText.contains(query)) return 2;

      return 3;
    }

    int getWordMatchRank(
      MapEntry<String, List<Map<String, dynamic>>> entry,
    ) {
      var bestRank = getTextMatchRank(entry.key);

      for (final meaning in entry.value) {
        final translations =
            meaning['translations'] as List? ?? [];

        for (final translation in translations) {
          final russian =
              (translation['translationRu'] ?? '').toString();

          final rank = getTextMatchRank(russian);

          if (rank < bestRank) {
            bestRank = rank;
          }
        }
      }

      return bestRank;
    }

    final indexedWords =
        groupedWords.entries.toList().asMap().entries.toList();

    if (query.isNotEmpty) {
      indexedWords.sort((a, b) {
        final aRank = getWordMatchRank(a.value);
        final bRank = getWordMatchRank(b.value);

        final rankComparison = aRank.compareTo(bRank);

        if (rankComparison != 0) {
          return rankComparison;
        }

        // При одинаковом совпадении сохраняем исходный порядок.
        return a.key.compareTo(b.key);
      });
    }

    final filteredWords = indexedWords
        .where((item) =>
            query.isEmpty || getWordMatchRank(item.value) < 3)
        .map((item) => item.value)
        .toList();


    return RefreshIndicator(
      onRefresh: _loadWords,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
              });
            },
            decoration: InputDecoration(
              hintText: 'Поиск по словам и переводам',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: Color(0xFFE8ECE9),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: Color(0xFFE8ECE9),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(
                  color: Color(0xFF39836F),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'Найдено слов: ${filteredWords.length}',
            style: const TextStyle(
              fontSize: 15,
              color: Colors.black54,
            ),
          ),

          const SizedBox(height: 16),

          if (filteredWords.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Слова не найдены',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                  ),
                ),
              ),
            )
          else
            ...filteredWords.map((entry) {
              return _buildWordCard(
                english: entry.key,
                meanings: entry.value,
                searchQuery: _searchQuery.trim(),
              );
            }),
        ],
      ),
    );
  }

  // Одна карточка английского слова.

  Widget _buildWordCard({
    required String english,
    required List<Map<String, dynamic>> meanings,
    required String searchQuery,
  }) {
    final query = searchQuery.trim().toLowerCase();

    final sortedMeanings = List<Map<String, dynamic>>.from(meanings);

    int getMeaningMatchRank(Map<String, dynamic> meaning) {
      final translations = meaning['translations'] as List? ?? [];

      var bestRank = 3;

      for (final translation in translations) {
        final russian = (translation['translationRu'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        int rank;

        if (russian == query) {
          rank = 0;
        } else if (russian.startsWith(query)) {
          rank = 1;
        } else if (russian.contains(query)) {
          rank = 2;
        } else {
          rank = 3;
        }

        if (rank < bestRank) {
          bestRank = rank;
        }
      }

      return bestRank;
    }

    if (query.isNotEmpty &&
        !english.toLowerCase().contains(query)) {
      final indexedMeanings = sortedMeanings
          .asMap()
          .entries
          .toList();

      indexedMeanings.sort((a, b) {
        final aRank = getMeaningMatchRank(a.value);
        final bRank = getMeaningMatchRank(b.value);

        if (aRank != bRank) {
          return aRank.compareTo(bRank);
        }

        // При одинаковом приоритете сохраняем исходный порядок.
        return a.key.compareTo(b.key);
      });

      sortedMeanings
        ..clear()
        ..addAll(indexedMeanings.map((item) => item.value));
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
          ),
          child: ExpansionTile(
            backgroundColor: Colors.white,
            collapsedBackgroundColor: Colors.white,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 6,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(
              12,
              0,
              12,
              12,
            ),
            title: Text(
              english,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF202B26),
              ),
            ),
            subtitle: Text(
              '${meanings.length} ${_meaningWord(meanings.length)}',
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black54,
              ),
            ),
            children: sortedMeanings.map((meaning) {
              final translations =
                  meaning['translations'] as List? ?? [];

              final isMatch = query.isNotEmpty &&
                  !english.toLowerCase().contains(query) &&
                  translations.any((translation) {
                    final russian =
                        (translation['translationRu'] ?? '')
                            .toString()
                            .toLowerCase();

                    return russian.contains(query);
                  });

              return _buildMeaningItem(
                meaning,
                isMatch: isMatch,
              );
            }).toList(),
          ),
        ),
      ),
    );
  }


  // Отдельное значение внутри раскрытого списка.

  Widget _buildMeaningItem(
    Map<String, dynamic> meaning, {
    bool isMatch = false,
  }) {
    final translations = meaning['translations'] as List? ?? [];

    final translation = translations.isNotEmpty
        ? translations
            .map((item) => item['translationRu'].toString())
            .join(', ')
        : 'Перевод отсутствует';

    final level = meaning['cefrLevel']?.toString();
    final partOfSpeech = meaning['partOfSpeech']?.toString();

    final meaningId = meaning['id'].toString();
    final isAdded = _studyMeaningIds.contains(meaningId);
    final isUpdating = _updatingMeaningIds.contains(meaningId);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WordDetailScreen(
              meaning: meaning,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isMatch
              ? const Color(0xFFE1F0E9)
              : const Color(0xFFF5F8F6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isMatch) ...[
                    const Text(
                      'Совпадение по поиску',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF39836F),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                  ],
                  Text(
                    translation,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF39836F),
                    ),
                  ),
                  if (partOfSpeech != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      partOfSpeech,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (level != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F0E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  level,
                  style: const TextStyle(
                    color: Color(0xFF39836F),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(width: 4),
            IconButton(
              onPressed: isUpdating || _isLoadingStudyWords
                  ? null
                  : () => _toggleStudyWord(meaning),
              tooltip: isAdded
                  ? 'Удалить из личного списка'
                  : 'Добавить в личный список',
              icon: isUpdating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(
                      isAdded
                          ? Icons.check_circle
                          : Icons.add_circle_outline,
                      color: const Color(0xFF39836F),
                    ),
            ),
            const Icon(
              Icons.chevron_right,
              color: Color(0xFF39836F),
            ),
          ],
        ),
      ),
    );
  }

  // Правильное склонение слова "значение".
  String _meaningWord(int count) {
    if (count % 10 == 1 && count % 100 != 11) {
      return 'значение';
    }

    if (count % 10 >= 2 &&
        count % 10 <= 4 &&
        (count % 100 < 12 || count % 100 > 14)) {
      return 'значения';
    }

    return 'значений';
  }
}
