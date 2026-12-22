
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../data/collection_service.dart';
import '../../../../core/network/api_service.dart';
import '../../../auth/data/auth_storage.dart';
import '../../../words/presentation/screens/words_detail_screen.dart';

class AddWordsToCollectionScreen extends StatefulWidget {
  final int collectionId;

  const AddWordsToCollectionScreen({
    super.key,
    required this.collectionId,
  });

  @override
  State<AddWordsToCollectionScreen> createState() =>
      _AddWordsToCollectionScreenState();
}

class _AddWordsToCollectionScreenState
    extends State<AddWordsToCollectionScreen> {
  final ApiService _apiService = ApiService();
  final CollectionService _collectionService = CollectionService();

  final TextEditingController _searchController =
      TextEditingController();

  final ScrollController _scrollController = ScrollController();

  Timer? _searchDebounce;

  List<Map<String, dynamic>> _catalogMeanings = [];
  List<Map<String, dynamic>> _studyMeanings = [];

  final Set<String> _addedMeaningIds = {};
  final Set<String> _addingMeaningIds = {};

  String _searchQuery = '';
  String _selectedSource = 'catalog';

  String? _accessToken;
  String? _errorMessage;

  bool _isLoading = true;

  final Map<String, int> _pages = {
    'catalog': 1,
    'study': 1,
  };

  final Map<String, int> _totalPages = {
    'catalog': 1,
    'study': 1,
  };

  final Map<String, int> _totalItems = {
    'catalog': 0,
    'study': 0,
  };

  final Map<String, bool> _isSourceLoading = {
    'catalog': false,
    'study': false,
  };

  final Map<String, bool> _isInitialized = {
    'catalog': false,
    'study': false,
  };

  final Map<String, String?> _sourceErrors = {
    'catalog': null,
    'study': null,
  };

  // Версия запроса защищает от устаревших ответов сервера.
  final Map<String, int> _requestVersions = {
    'catalog': 0,
    'study': 0,
  };

  List<Map<String, dynamic>> get _currentMeanings {
    return _selectedSource == 'catalog'
        ? _catalogMeanings
        : _studyMeanings;
  }

  int get _currentTotal {
    return _totalItems[_selectedSource] ?? 0;
  }

  bool get _hasMore {
    return (_pages[_selectedSource] ?? 1) <
        (_totalPages[_selectedSource] ?? 1);
  }

  bool get _isCurrentSourceLoading {
    return _isSourceLoading[_selectedSource] ?? false;
  }

  String? get _currentSourceError {
    return _sourceErrors[_selectedSource];
  }

  @override
  void initState() {
    super.initState();

    _scrollController.addListener(_onScroll);

    _loadData();
  }

  // Первоначальная загрузка данных.
  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо авторизоваться');
      }

      _accessToken = accessToken;

      final collection = await _collectionService.getCollection(
        widget.collectionId,
      );

      final collectionWords = collection['words'] as List? ?? [];

      final addedIds = collectionWords.map((item) {
        final meaning = item['meaning'];
        return (meaning?['id'] ?? item['meaningId']).toString();
      }).toSet();

      if (!mounted) return;

      setState(() {
        _addedMeaningIds.addAll(addedIds);
      });

      // Первые страницы каталога и личного списка загружаются
      // независимо друг от друга.
      await Future.wait([
        _fetchPage('catalog', reset: true),
        _fetchPage('study', reset: true),
      ]);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error
            .toString()
            .replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Загрузка одной страницы выбранного источника.
  Future<void> _fetchPage(
    String source, {
    bool reset = false,
  }) async {
    if (_isSourceLoading[source] == true) return;

    if (!reset &&
        (_pages[source] ?? 1) >= (_totalPages[source] ?? 1)) {
      return;
    }

    final requestVersion = reset
        ? (_requestVersions[source] ?? 0) + 1
        : (_requestVersions[source] ?? 0);

    if (reset) {
      _requestVersions[source] = requestVersion;
    }

    final page = reset ? 1 : (_pages[source] ?? 1) + 1;

    setState(() {
      _isSourceLoading[source] = true;
      _sourceErrors[source] = null;

      if (reset) {
        _setSourceMeanings(source, []);
        _pages[source] = 1;
        _totalPages[source] = 1;
        _totalItems[source] = 0;
        _isInitialized[source] = false;
      }
    });

    try {
      final encodedSearch = Uri.encodeQueryComponent(
        _searchQuery.trim(),
      );

      final searchParameter = encodedSearch.isEmpty
          ? ''
          : '&search=$encodedSearch';

      final endpoint = source == 'catalog'
          ? '/words?page=$page&limit=20$searchParameter'
          : '/study-words?page=$page&limit=20$searchParameter';

      final response = source == 'catalog'
          ? await _apiService.get(endpoint)
          : await _apiService.get(
              endpoint,
              accessToken: _accessToken!,
            );

      if (response.statusCode != 200) {
        throw Exception(
          source == 'catalog'
              ? 'Не удалось загрузить каталог слов'
              : 'Не удалось загрузить личный список',
        );
      }

      final responseData = jsonDecode(response.body);

      final rawItems = responseData['data'] as List? ?? [];
      final pagination =
          responseData['pagination'] as Map? ?? {};

      final total = pagination['total'] as num? ?? 0;
      final totalPages = pagination['totalPages'] as num? ?? 1;

      final meanings = <Map<String, dynamic>>[];

      for (final item in rawItems) {
        if (item is! Map) continue;

        if (source == 'catalog') {
          meanings.add(Map<String, dynamic>.from(item));
        } else {
          // В личном списке значение находится внутри meaning.
          final rawMeaning = item['meaning'];

          if (rawMeaning is! Map) continue;

          final meaning = Map<String, dynamic>.from(rawMeaning);

          meaning['id'] ??= item['meaningId'];

          if (meaning['id'] != null) {
            meanings.add(meaning);
          }
        }
      }

      if (!mounted ||
          _requestVersions[source] != requestVersion) {
        return;
      }

      setState(() {
        final currentItems = reset
            ? <Map<String, dynamic>>[]
            : List<Map<String, dynamic>>.from(
                _getSourceMeanings(source),
              );

        // Не добавляем повторно уже загруженные значения.
        final existingIds = currentItems
            .map((item) => item['id'].toString())
            .toSet();

        for (final meaning in meanings) {
          final id = meaning['id']?.toString();

          if (id != null && existingIds.add(id)) {
            currentItems.add(meaning);
          }
        }

        _setSourceMeanings(source, currentItems);

        _pages[source] = page;
        _totalPages[source] = totalPages.toInt();
        _totalItems[source] = total.toInt();

        _isInitialized[source] = true;
      });
    } catch (error) {
      if (!mounted ||
          _requestVersions[source] != requestVersion) {
        return;
      }

      setState(() {
        _sourceErrors[source] = error
            .toString()
            .replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted &&
          _requestVersions[source] == requestVersion) {
        setState(() {
          _isSourceLoading[source] = false;
        });
      }
    }
  }

  List<Map<String, dynamic>> _getSourceMeanings(String source) {
    return source == 'catalog'
        ? _catalogMeanings
        : _studyMeanings;
  }

  void _setSourceMeanings(
    String source,
    List<Map<String, dynamic>> meanings,
  ) {
    if (source == 'catalog') {
      _catalogMeanings = meanings;
    } else {
      _studyMeanings = meanings;
    }
  }

  // Поиск с задержкой после последнего введённого символа.
  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });

    _searchDebounce?.cancel();

    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () {
        if (!mounted) return;

        _fetchPage(_selectedSource, reset: true);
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

    _fetchPage(_selectedSource, reset: true);
  }

  // Проверяем, приблизился ли пользователь к концу списка.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    if (position.maxScrollExtent - position.pixels < 300) {
      if (!_isCurrentSourceLoading && _hasMore) {
        _fetchPage(_selectedSource);
      }
    }
  }

  // Добавление значения в подборку.
  Future<void> _addMeaning(
    Map<String, dynamic> meaning,
  ) async {
    final meaningId = meaning['id'].toString();

    if (_addedMeaningIds.contains(meaningId) ||
        _addingMeaningIds.contains(meaningId)) {
      return;
    }

    setState(() {
      _addingMeaningIds.add(meaningId);
    });

    try {
      await _collectionService.addMeaningToCollection(
        collectionId: widget.collectionId,
        meaningId: int.parse(meaningId),
      );

      if (!mounted) return;

      setState(() {
        _addedMeaningIds.add(meaningId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Значение добавлено в подборку!'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось добавить значение: '
            '${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _addingMeaningIds.remove(meaningId);
        });
      }
    }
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
      backgroundColor: const Color(0xFFF8FAF9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8FAF9),
        elevation: 0,
        iconTheme: const IconThemeData(
          color: Color(0xFF202B26),
        ),
        title: const Text(
          'Добавить слова',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF202B26),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF39836F),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 44,
                color: Colors.redAccent,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadData,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    final meanings = _currentMeanings;

    return Column(
      children: [
        // Переключение между каталогом и личным списком.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: _buildSourceTab(
                  title: 'Каталог',
                  source: 'catalog',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSourceTab(
                  title: 'Мои слова',
                  source: 'study',
                ),
              ),
            ],
          ),
        ),

        // Поиск.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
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
        ),

        // Счётчики.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Найдено значений: $_currentTotal',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                  ),
                ),
              ),
              Text(
                'Добавлено: ${_addedMeaningIds.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF39836F),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Список значений.
        Expanded(
          child: _buildMeaningsList(meanings),
        ),
      ],
    );
  }

  Widget _buildMeaningsList(
    List<Map<String, dynamic>> meanings,
  ) {
    if (meanings.isEmpty) {
      if (_isCurrentSourceLoading) {
        return const Center(
          child: CircularProgressIndicator(
            color: Color(0xFF39836F),
          ),
        );
      }

      if (_currentSourceError != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _currentSourceError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    _fetchPage(_selectedSource, reset: true);
                  },
                  child: const Text('Повторить'),
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: Text(
          _searchQuery.isNotEmpty
              ? 'Значения не найдены'
              : _selectedSource == 'catalog'
                  ? 'В каталоге пока нет значений'
                  : 'В личном списке пока нет слов',
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 16,
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      itemCount: meanings.length +
          (_hasMore || _currentSourceError != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == meanings.length) {
          if (_currentSourceError != null) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                children: [
                  Text(
                    _currentSourceError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.black54,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _fetchPage(_selectedSource);
                    },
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

        return _buildMeaningCard(meanings[index]);
      },
    );
  }

  // Кнопка переключения вкладки.
  Widget _buildSourceTab({
    required String title,
    required String source,
  }) {
    final isSelected = _selectedSource == source;

    return Material(
      color: isSelected
          ? const Color(0xFF39836F)
          : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (_selectedSource == source) return;

          _searchDebounce?.cancel();

          setState(() {
            _selectedSource = source;
          });

          if (_isInitialized[source] != true) {
            _fetchPage(source, reset: true);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF39836F)
                  : const Color(0xFFE8ECE9),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : const Color(0xFF202B26),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMeaningCard(Map<String, dynamic> meaning) {
    final word = meaning['word'] as Map? ?? {};
    final english = word['english']?.toString() ?? '';

    final translations = meaning['translations'] as List? ?? [];

    final translation = translations.isNotEmpty
        ? translations
            .map((item) => item['translationRu']?.toString() ?? '')
            .where((item) => item.isNotEmpty)
            .join(', ')
        : 'Перевод отсутствует';

    final meaningId = meaning['id'].toString();

    final isAdded = _addedMeaningIds.contains(meaningId);
    final isAdding = _addingMeaningIds.contains(meaningId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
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
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      english,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF202B26),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      translation,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF39836F),
                      ),
                    ),
                    if (meaning['partOfSpeech'] != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        meaning['partOfSpeech'].toString(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: isAdded
                    ? 'Уже в подборке'
                    : 'Добавить в подборку',
                onPressed: isAdded || isAdding
                    ? null
                    : () => _addMeaning(meaning),
                icon: isAdding
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF39836F),
                        ),
                      )
                    : Icon(
                        isAdded
                            ? Icons.check_circle
                            : Icons.add_circle_outline,
                        color: const Color(0xFF39836F),
                        size: 27,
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
