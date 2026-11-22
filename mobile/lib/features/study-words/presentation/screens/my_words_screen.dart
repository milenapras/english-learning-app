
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

  List<dynamic> _studyWords = [];
  final Set<String> _updatingMeaningIds = {};

  final TextEditingController _searchController =
    TextEditingController();

    String _searchQuery = '';

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadStudyWords();
  }

  // Загружаем личный список пользователя.
  Future<void> _loadStudyWords() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        setState(() {
          _errorMessage = 'Необходимо войти в аккаунт';
          _isLoading = false;
        });
        return;
      }

      final response = await _apiService.get(
        '/study-words',
        accessToken: accessToken,
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        setState(() {
          _studyWords = responseData['data'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Не удалось загрузить личный список';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Ошибка подключения к серверу';
        _isLoading = false;
      });

      debugPrint('MY WORDS ERROR: $e');
    }
  }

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
    _searchController.dispose();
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
              onPressed: _loadStudyWords,
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }

    if (_studyWords.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadStudyWords,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 150),
            Icon(
              Icons.bookmark_border,
              size: 64,
              color: Colors.black26,
            ),
            SizedBox(height: 16),
            Center(
              child: Text(
                'Твой список пока пуст',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF202B26),
                ),
              ),
            ),
            SizedBox(height: 8),
            Center(
              child: Text(
                'Добавляй интересные слова из каталога',
                style: TextStyle(
                  color: Colors.black54,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadStudyWords,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
            Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                    setState(() {
                        _searchQuery = value;
                    });
                    },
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
                                setState(() {
                                _searchQuery = '';
                                });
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
                ? 'Всего значений: ${_studyWords.length}'
                : 'Найдено значений: ${_studyWords.where((item) {
                    final meaning = item['meaning'] as Map<String, dynamic>;

                    final english = (
                        meaning['word']?['english'] ?? ''
                    ).toString().toLowerCase();

                    final translations =
                        meaning['translations'] as List? ?? [];

                    final russianTranslations = translations
                        .map((translation) =>
                            (translation['translationRu'] ?? '')
                                .toString()
                                .toLowerCase())
                        .join(' ');

                    final query = _searchQuery.trim().toLowerCase();

                    return english.contains(query) ||
                        russianTranslations.contains(query);
                    }).length}',
            style: const TextStyle(
                fontSize: 15,
                color: Colors.black54,
            ),
          ),

          const SizedBox(height: 16),

          if (_studyWords.where((item) {
            final meaning = item['meaning'] as Map<String, dynamic>;

            final english = (
                meaning['word']?['english'] ?? ''
            ).toString().toLowerCase();

            final translations =
                meaning['translations'] as List? ?? [];

            final russianTranslations = translations
                .map((translation) =>
                    (translation['translationRu'] ?? '')
                        .toString()
                        .toLowerCase())
                .join(' ');

            final query = _searchQuery.trim().toLowerCase();

            return english.contains(query) ||
                russianTranslations.contains(query);
            }).isEmpty)
            const Padding(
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
            ),

          ..._studyWords.where((item) {
            final meaning = item['meaning'] as Map<String, dynamic>;

            final english = (
                meaning['word']?['english'] ?? ''
            ).toString().toLowerCase();

            final translations =
                meaning['translations'] as List? ?? [];

            final russianTranslations = translations
                .map((translation) =>
                    (translation['translationRu'] ?? '')
                        .toString()
                        .toLowerCase())
                .join(' ');

            final query = _searchQuery.trim().toLowerCase();

            return english.contains(query) ||
                russianTranslations.contains(query);
            }).map((item) {
            final studyWord =
                Map<String, dynamic>.from(item);

            return _buildWordCard(studyWord);
          }),
        ],
      ),
    );
  }


Widget _buildWordCard(Map<String, dynamic> item) {
  final meaning =
      Map<String, dynamic>.from(item['meaning']);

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

              await _loadStudyWords();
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