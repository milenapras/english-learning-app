
import 'dart:async';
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

  final ScrollController _scrollController = ScrollController();

  Timer? _searchDebounce;

  static const int _pageSize = 20;

  String _searchQuery = '';

  List<Map<String, dynamic>> _words = [];

  Set<String> _studyMeaningIds = {};
  final Set<String> _updatingMeaningIds = {};

  bool _isLoadingStudyWords = true;
  bool _isLoading = true;
  bool _isLoadingMore = false;

  String? _errorMessage;
  String? _loadMoreError;

  int _currentPage = 0;
  int _totalPages = 1;
  int _totalMeanings = 0;

  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onScroll);

    _loadWords();
    _loadStudyWords();
  }

  // Загрузка каталога.
  Future<void> _loadWords({bool refresh = false}) async {
    if (_isLoadingMore) return;

    final requestVersion = ++_requestVersion;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _loadMoreError = null;

      if (refresh) {
        _words = [];
        _currentPage = 0;
        _totalPages = 1;
        _totalMeanings = 0;
      }
    });

    try {
      final encodedSearch = Uri.encodeQueryComponent(
        _searchQuery.trim(),
      );

      final searchParameter = encodedSearch.isEmpty
          ? ''
          : '&search=$encodedSearch';

      final response = await _apiService.get(
        '/words?page=1&limit=$_pageSize$searchParameter',
      );

      if (response.statusCode != 200) {
        throw Exception('Не удалось загрузить каталог');
      }

      final responseData = jsonDecode(response.body);

      final items = List<dynamic>.from(
        responseData['data'] ?? [],
      );

      final pagination =
          responseData['pagination'] as Map? ?? {};

      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _words = items
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

        _currentPage = 1;
        _totalPages =
            (pagination['totalPages'] as num?)?.toInt() ?? 1;
        _totalMeanings =
            (pagination['total'] as num?)?.toInt() ?? 0;

        _isLoading = false;
      });

      debugPrint(
        'WORDS LOADED: ${_words.length} meanings, '
        'page $_currentPage of $_totalPages',
      );
    } catch (e) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _errorMessage = 'Не удалось загрузить каталог';
        _isLoading = false;
      });

      debugPrint('WORDS ERROR: $e');
    }
  }

  // Загрузка следующей страницы при прокрутке.
  Future<void> _loadNextPage() async {
    if (_isLoading ||
        _isLoadingMore ||
        _currentPage >= _totalPages) {
      return;
    }

    final requestVersion = _requestVersion;
    final nextPage = _currentPage + 1;

    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });

    try {
      final encodedSearch = Uri.encodeQueryComponent(
        _searchQuery.trim(),
      );

      final searchParameter = encodedSearch.isEmpty
          ? ''
          : '&search=$encodedSearch';

      final response = await _apiService.get(
        '/words?page=$nextPage&limit=$_pageSize$searchParameter',
      );

      if (response.statusCode != 200) {
        throw Exception('Не удалось загрузить страницу');
      }

      final responseData = jsonDecode(response.body);

      final items = List<dynamic>.from(
        responseData['data'] ?? [],
      );

      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        final existingIds = _words
            .map((item) => item['id'].toString())
            .toSet();

        for (final item in items) {
          final meaning = Map<String, dynamic>.from(item as Map);
          final id = meaning['id']?.toString();

          if (id != null && existingIds.add(id)) {
            _words.add(meaning);
          }
        }

        _currentPage = nextPage;
        _isLoadingMore = false;
      });

      debugPrint(
        'WORDS PAGE LOADED: $nextPage / $_totalPages',
      );
    } catch (e) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _loadMoreError = 'Не удалось загрузить следующие слова';
        _isLoadingMore = false;
      });

      debugPrint('WORDS NEXT PAGE ERROR: $e');
    }
  }

  // Проверка приближения к концу списка.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    if (position.maxScrollExtent - position.pixels < 400) {
      _loadNextPage();
    }
  }

  // Поиск на сервере с задержкой.
  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });

    _searchDebounce?.cancel();

    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () {
        if (!mounted) return;

        _loadWords(refresh: true);
      },
    );
  }

  // Очистка поиска.
  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();

    setState(() {
      _searchQuery = '';
    });

    _loadWords(refresh: true);
  }

  // Загружаем ID значений из личного списка.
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

  // Добавление или удаление значения из личного списка.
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

  // Группируем загруженные значения по английскому слову.
  Map<String, List<Map<String, dynamic>>> _groupWords() {
    final Map<String, List<Map<String, dynamic>>> groupedWords = {};

    for (final meaning in _words) {
      final english =
          meaning['word']?['english']?.toString() ?? '';

      if (english.isEmpty) continue;

      groupedWords.putIfAbsent(english, () => []);
      groupedWords[english]!.add(meaning);
    }

    return groupedWords;
  }

  int _getTextMatchRank(String text, String query) {
    final normalizedText = text.trim().toLowerCase();

    if (normalizedText == query) return 0;
    if (normalizedText.startsWith(query)) return 1;
    if (normalizedText.contains(query)) return 2;

    return 3;
  }

  int _getWordMatchRank(
    MapEntry<String, List<Map<String, dynamic>>> entry,
    String query,
  ) {
    var bestRank = _getTextMatchRank(entry.key, query);

    for (final meaning in entry.value) {
      final translations =
          meaning['translations'] as List? ?? [];

      for (final translation in translations) {
        final russian =
            (translation['translationRu'] ?? '').toString();

        final rank = _getTextMatchRank(russian, query);

        if (rank < bestRank) {
          bestRank = rank;
        }
      }
    }

    return bestRank;
  }

  // Подготовка карточек и сортировка результатов.
  List<MapEntry<String, List<Map<String, dynamic>>>>
      _getFilteredWords() {
    final groupedWords = _groupWords();
    final query = _searchQuery.trim().toLowerCase();

    final entries = groupedWords.entries.toList();

    if (query.isNotEmpty) {
      entries.sort((a, b) {
        final aRank = _getWordMatchRank(a, query);
        final bRank = _getWordMatchRank(b, query);

        return aRank.compareTo(bRank);
      });

      return entries
          .where((entry) => _getWordMatchRank(entry, query) < 3)
          .toList();
    }

    return entries;
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();

    _scrollController
      ..removeListener(_onScroll)
      ..dispose();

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
              onPressed: () => _loadWords(refresh: true),
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }

    final filteredWords = _getFilteredWords();

    return RefreshIndicator(
      onRefresh: () => _loadWords(refresh: true),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        itemCount: 2 +
            filteredWords.length +
            (_isLoadingMore || _loadMoreError != null ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildSearchField();
          }

          if (index == 1) {
            return _buildCounter(filteredWords.length);
          }

          final wordIndex = index - 2;

          if (wordIndex < filteredWords.length) {
            final entry = filteredWords[wordIndex];

            return _buildWordCard(
              english: entry.key,
              meanings: entry.value,
              searchQuery: _searchQuery.trim(),
            );
          }

          return _buildLoadingFooter();
        },
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Поиск по словам и переводам',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _clearSearch,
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
    );
  }

  Widget _buildCounter(int loadedWords) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Найдено значений: $_totalMeanings',
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),
          ),
          Text(
            'Загружено слов: $loadedWords',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingFooter() {
    if (_loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Text(
              _loadMoreError!,
              style: const TextStyle(
                color: Colors.black54,
              ),
            ),
            TextButton(
              onPressed: _loadNextPage,
              child: const Text('Повторить загрузку'),
            ),
          ],
        ),
      );
    }

    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: CircularProgressIndicator(
          color: Color(0xFF39836F),
        ),
      ),
    );
  }

  // Карточка английского слова.
  Widget _buildWordCard({
    required String english,
    required List<Map<String, dynamic>> meanings,
    required String searchQuery,
  }) {
    final query = searchQuery.trim().toLowerCase();

    final sortedMeanings = List<Map<String, dynamic>>.from(meanings);

    int getMeaningMatchRank(Map<String, dynamic> meaning) {
      final translations =
          meaning['translations'] as List? ?? [];

      var bestRank = 3;

      for (final translation in translations) {
        final russian = (translation['translationRu'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        final rank = _getTextMatchRank(russian, query);

        if (rank < bestRank) {
          bestRank = rank;
        }
      }

      return bestRank;
    }

    if (query.isNotEmpty &&
        !english.toLowerCase().contains(query)) {
      sortedMeanings.sort((a, b) {
        return getMeaningMatchRank(a)
            .compareTo(getMeaningMatchRank(b));
      });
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

  // Отдельное значение внутри карточки.
  Widget _buildMeaningItem(
    Map<String, dynamic> meaning, {
    bool isMatch = false,
  }) {
    final translations =
        meaning['translations'] as List? ?? [];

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
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => WordDetailScreen(
              meaning: meaning,
            ),
          ),
        );

        if (!mounted) return;

        await _loadStudyWords();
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

  // Склонение слова «значение».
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
