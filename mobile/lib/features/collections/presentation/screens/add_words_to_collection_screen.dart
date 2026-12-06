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

  List<Map<String, dynamic>> _catalogMeanings = [];
  List<Map<String, dynamic>> _studyMeanings = [];

  Set<String> _addedMeaningIds = {};
  final Set<String> _addingMeaningIds = {};

  String _searchQuery = '';
  String _selectedSource = 'catalog';

  bool _isLoading = true;
  String? _errorMessage;

  // Получаем список значений текущей вкладки.
  List<Map<String, dynamic>> get _currentMeanings {
    return _selectedSource == 'catalog'
        ? _catalogMeanings
        : _studyMeanings;
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  // Загружаем каталог, личный список и значения подборки.
  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Загружаем общий каталог.
      final wordsResponse = await _apiService.get('/words');

      if (wordsResponse.statusCode != 200) {
        throw Exception('Не удалось загрузить каталог слов');
      }

      final wordsData = jsonDecode(wordsResponse.body);
      final words = wordsData['data'] as List? ?? [];

      final catalogMeanings = words
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      // Загружаем личный список пользователя.
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо авторизоваться');
      }

      final studyResponse = await _apiService.get(
        '/study-words?page=1&limit=100',
        accessToken: accessToken,
      );

      if (studyResponse.statusCode != 200) {
        throw Exception('Не удалось загрузить личный список');
      }

      final studyData = jsonDecode(studyResponse.body);
      final studyWords = studyData['data'] as List? ?? [];

      // Извлекаем значение из каждого элемента личного списка.
      final studyMeanings = <Map<String, dynamic>>[];

      for (final item in studyWords) {
        if (item is! Map) continue;

        final rawMeaning = item['meaning'];

        if (rawMeaning is! Map) continue;

        final meaning = Map<String, dynamic>.from(rawMeaning);

        // На случай, если ID отсутствует во вложенном объекте.
        meaning['id'] ??= item['meaningId'];

        if (meaning['id'] != null) {
          studyMeanings.add(meaning);
        }
      }

      // Загружаем значения, которые уже находятся в подборке.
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
        _catalogMeanings = catalogMeanings;
        _studyMeanings = studyMeanings;
        _addedMeaningIds = addedIds;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error
            .toString()
            .replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Добавляем одно значение в подборку.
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

  // Фильтруем значения по английскому слову и переводу.
  List<Map<String, dynamic>> get _filteredMeanings {
    final query = _searchQuery.trim().toLowerCase();

    if (query.isEmpty) return _currentMeanings;

    return _currentMeanings.where((meaning) {
      final word = meaning['word'] as Map? ?? {};

      final english =
          word['english']?.toString().toLowerCase() ?? '';

      final translations = meaning['translations'] as List? ?? [];

      final translationMatches = translations.any((translation) {
        final russian =
            translation['translationRu']?.toString().toLowerCase() ?? '';

        return russian.contains(query);
      });

      return english.contains(query) || translationMatches;
    }).toList();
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

    final filteredMeanings = _filteredMeanings;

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
                  'Найдено значений: ${filteredMeanings.length}',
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
          child: filteredMeanings.isEmpty
              ? Center(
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
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: filteredMeanings.length,
                  itemBuilder: (context, index) {
                    return _buildMeaningCard(
                      filteredMeanings[index],
                    );
                  },
                ),
        ),
      ],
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
          setState(() {
            _selectedSource = source;
          });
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