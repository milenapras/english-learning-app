
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/network/api_service.dart';
import '../../../auth/data/auth_storage.dart';
import '../../../words/presentation/screens/words_detail_screen.dart';

class MyWordsScreen extends StatefulWidget {
  const MyWordsScreen({super.key});

  @override
  State<MyWordsScreen> createState() => _MyWordsScreenState();
}

class _MyWordsScreenState extends State<MyWordsScreen> {
  final ApiService _apiService = ApiService();

  final TextEditingController _searchController =
      TextEditingController();

  final ScrollController _scrollController = ScrollController();

  final Set<String> _updatingMeaningIds = {};

  List<dynamic> _studyWords = [];

  String _searchQuery = '';

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;

  String? _errorMessage;

  int _currentPage = 0;
  int _totalPages = 1;
  int _totalMeanings = 0;

  static const int _pageSize = 20;

  Timer? _searchDebounce;

  int _requestVersion = 0;

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onScroll);

    _loadStudyWords(refresh: true);
  }

  // Подгрузка следующей страницы при прокрутке.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    if (position.pixels >= position.maxScrollExtent - 300) {
      _loadNextPage();
    }
  }

  // Поиск с задержкой, чтобы не отправлять запрос на каждую букву.
  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });

    _searchDebounce?.cancel();

    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () {
        _loadStudyWords(refresh: true);
      },
    );
  }

  // Загрузка личного списка.
  Future<void> _loadStudyWords({
    bool refresh = false,
  }) async {
    if (_isLoadingMore) return;

    final requestVersion = ++_requestVersion;

    if (refresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _currentPage = 0;
        _totalPages = 1;
        _totalMeanings = 0;
        _hasMore = true;
      });
    }

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final search = _searchQuery.trim();

      final query = StringBuffer(
        '/study-words?page=1&limit=$_pageSize',
      );

      if (search.isNotEmpty) {
        query.write(
          '&search=${Uri.encodeQueryComponent(search)}',
        );
      }

      final response = await _apiService.get(
        query.toString(),
        accessToken: accessToken,
      );

      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      if (response.statusCode != 200) {
        throw Exception(response.body);
      }

      final responseData = jsonDecode(response.body);

      final List<dynamic> newWords =
          responseData['data'] ?? [];

      final pagination =
          responseData['pagination'] as Map<String, dynamic>? ?? {};

      setState(() {
        _studyWords = newWords;

        _currentPage =
            pagination['page'] ?? 1;

        _totalPages =
            pagination['totalPages'] ?? 1;

        _totalMeanings =
            pagination['total'] ?? newWords.length;

        _hasMore = _currentPage < _totalPages;

        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _isLoading = false;
        _errorMessage = 'Не удалось загрузить личный список';
      });

      debugPrint('MY WORDS ERROR: $e');
    }
  }

  // Загрузка следующей страницы.
  Future<void> _loadNextPage() async {
    if (_isLoading ||
        _isLoadingMore ||
        !_hasMore ||
        _errorMessage != null) {
      return;
    }

    final nextPage = _currentPage + 1;
    final requestVersion = _requestVersion;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final search = _searchQuery.trim();

      final query = StringBuffer(
        '/study-words?page=$nextPage&limit=$_pageSize',
      );

      if (search.isNotEmpty) {
        query.write(
          '&search=${Uri.encodeQueryComponent(search)}',
        );
      }

      final response = await _apiService.get(
        query.toString(),
        accessToken: accessToken,
      );

      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      if (response.statusCode != 200) {
        throw Exception(response.body);
      }

      final responseData = jsonDecode(response.body);

      final List<dynamic> newWords =
          responseData['data'] ?? [];

      final pagination =
          responseData['pagination'] as Map<String, dynamic>? ?? {};

      setState(() {
        final existingIds = _studyWords
            .map((item) => item['meaningId'].toString())
            .toSet();

        for (final item in newWords) {
          final id = item['meaningId'].toString();

          if (!existingIds.contains(id)) {
            _studyWords.add(item);
            existingIds.add(id);
          }
        }

        _currentPage =
            pagination['page'] ?? nextPage;

        _totalPages =
            pagination['totalPages'] ?? _totalPages;

        _totalMeanings =
            pagination['total'] ?? _totalMeanings;

        _hasMore = _currentPage < _totalPages;

        _isLoadingMore = false;
      });
    } catch (e) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _isLoadingMore = false;
      });

      debugPrint('MY WORDS NEXT PAGE ERROR: $e');
    }
  }

  // Удаление значения из личного списка.
  Future<void> _removeStudyWord(
    Map<String, dynamic> meaning,
  ) async {
    final meaningId = meaning['id'].toString();

    if (_updatingMeaningIds.contains(meaningId)) return;

    setState(() {
      _updatingMeaningIds.add(meaningId);
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final response = await _apiService.delete(
        '/study-words/$meaningId',
        accessToken: accessToken,
      );

      if (response.statusCode != 200 &&
          response.statusCode != 204) {
        throw Exception(response.body);
      }

      if (!mounted) return;

      setState(() {
        _studyWords.removeWhere((item) {
          final itemMeaning = item['meaning'];

          return itemMeaning['id'].toString() == meaningId;
        });

        _totalMeanings =
            _totalMeanings > 0 ? _totalMeanings - 1 : 0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Значение удалено из личного списка'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;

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

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    _apiService.close();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Мои слова',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _studyWords.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null && _studyWords.isEmpty) {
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
              onPressed: () => _loadStudyWords(refresh: true),
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadStudyWords(refresh: true),
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        itemCount: _studyWords.isEmpty
            ? 2
            : _studyWords.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _buildSearchHeader();
          }

          if (_studyWords.isEmpty) {
            return _buildEmptyState();
          }

          if (index <= _studyWords.length) {
            final item = Map<String, dynamic>.from(
              _studyWords[index - 1],
            );

            return _buildWordCard(item);
          }

          return _buildLoadingFooter();
        },
      ),
    );
  }

  Widget _buildSearchHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Поиск по словам и переводам',
              prefixIcon: const Icon(
                Icons.search,
                color: Color(0xFF39836F),
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: Color(0xFFE8ECE9),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: Color(0xFFE8ECE9),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: Color(0xFF39836F),
                ),
              ),
            ),
          ),
        ),
        Text(
          _searchQuery.isEmpty
              ? 'Всего значений: $_totalMeanings'
              : 'Найдено значений: $_totalMeanings',
          style: const TextStyle(
            fontSize: 15,
            color: Colors.black54,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildEmptyState() {
    if (_searchQuery.isNotEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 50),
        child: Center(
          child: Text(
            'Ничего не найдено',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ),
      );
    }

    return const Padding(
      padding: EdgeInsets.only(top: 100),
      child: Column(
        children: [
          Icon(
            Icons.bookmark_border,
            size: 64,
            color: Colors.black26,
          ),
          SizedBox(height: 16),
          Text(
            'Твой список пока пуст',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF202B26),
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Добавляй интересные слова из каталога',
            style: TextStyle(
              color: Colors.black54,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingFooter() {
    if (_isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: TextButton(
            onPressed: _loadNextPage,
            child: const Text('Загрузить ещё'),
          ),
        ),
      );
    }

    return const SizedBox(height: 12);
  }

  Widget _buildWordCard(Map<String, dynamic> item) {
    final meaning = Map<String, dynamic>.from(
      item['meaning'],
    );

    final english = meaning['word']?['english'] ?? '';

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
    final isUpdating = _updatingMeaningIds.contains(meaningId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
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

                await _loadStudyWords(refresh: true);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            english.toString(),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF202B26),
                            ),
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
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      translation,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF39836F),
                      ),
                    ),
                    if (partOfSpeech != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        partOfSpeech,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Удалить из личного списка',
            onPressed: isUpdating
                ? null
                : () => _removeStudyWord(meaning),
            icon: isUpdating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(
                    Icons.check_circle,
                    color: Color(0xFF39836F),
                  ),
          ),
        ],
      ),
    );
  }
}
