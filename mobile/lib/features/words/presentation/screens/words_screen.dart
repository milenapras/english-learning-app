
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/network/api_service.dart';

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  final ApiService _apiService = ApiService();

  List<dynamic> _words = [];

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWords();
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

  @override
  void dispose() {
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

    return RefreshIndicator(
      onRefresh: _loadWords,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Всего слов: ${_words.length}',
            style: const TextStyle(
              fontSize: 15,
              color: Colors.black54,
            ),
          ),

          const SizedBox(height: 16),

          ..._words.map((word) {
            final translations = word['translations'] as List? ?? [];

            final translation = translations.isNotEmpty
                ? translations.first['translationRu'] ?? ''
                : 'Перевод отсутствует';

            return _buildWordCard(
              english: word['english'] ?? '',
              translation: translation.toString(),
              pronunciation: word['pronunciation']?.toString(),
              partOfSpeech: word['partOfSpeech']?.toString(),
              level: word['cefrLevel']?.toString(),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildWordCard({
    required String english,
    required String translation,
    String? pronunciation,
    String? partOfSpeech,
    String? level,
  }) {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  english,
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
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1F0E9),
                    borderRadius: BorderRadius.circular(10),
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

          if (pronunciation != null &&
              pronunciation.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              pronunciation,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 14,
              ),
            ),
          ],

          const SizedBox(height: 10),

          Text(
            translation,
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF39836F),
            ),
          ),

          if (partOfSpeech != null) ...[
            const SizedBox(height: 8),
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
    );
  }
}
