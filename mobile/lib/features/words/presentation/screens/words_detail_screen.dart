
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/network/api_service.dart';
import '../../../auth/data/auth_storage.dart';

class WordDetailScreen extends StatefulWidget {
  final Map<String, dynamic> meaning;

  const WordDetailScreen({
    super.key,
    required this.meaning,
  });

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  final ApiService _apiService = ApiService();

  bool _isAdding = false;
  bool _isAdded = false;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkIfAdded();
  }

  // Проверяем, находится ли значение в личном списке
  Future<void> _checkIfAdded() async {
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

      final currentMeaningId = widget.meaning['id'].toString();

      final isAlreadyAdded = studyWords.any((studyWord) {
        return studyWord['meaningId'].toString() == currentMeaningId;
      });

      if (!mounted) return;

      setState(() {
        _isAdded = isAlreadyAdded;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось проверить список: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _addToStudyList() async {
    setState(() {
      _isAdding = true;
    });

    try {
      final accessToken = await AuthStorage.getAccessToken();

      if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
      }

      final response = await _apiService.post(
        '/study-words',
        body: {
          'meaningId': widget.meaning['id'],
        },
        accessToken: accessToken,
      );

      if (response.statusCode == 200 ||
          response.statusCode == 201) {
        if (!mounted) return;

        setState(() {
          _isAdded = true;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Слово добавлено в мой список!'),
          ),
        );
      } else {
        throw Exception(response.body);
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAdding = false;
        });
      }
    }
  }


    Future<void> _removeFromStudyList() async {
    setState(() {
        _isAdding = true;
    });

    try {
        final accessToken = await AuthStorage.getAccessToken();

        if (accessToken == null) {
        throw Exception('Необходимо войти в аккаунт');
        }

        final response = await _apiService.delete(
        '/study-words/${widget.meaning['id']}',
        accessToken: accessToken,
        );

        if (response.statusCode == 200 ||
            response.statusCode == 204) {
        if (!mounted) return;

        setState(() {
            _isAdded = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
            content: Text('Слово удалено из моего списка'),
            ),
        );
        } else {
        throw Exception(response.body);
        }
    } catch (e) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
        );
    } finally {
        if (mounted) {
        setState(() {
            _isAdding = false;
        });
        }
    }
    }


  @override
  void dispose() {
    _apiService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final meaning = widget.meaning;

    final english = meaning['word']?['english'] ?? '';
    final level = meaning['cefrLevel'] ?? '';
    final partOfSpeech = meaning['partOfSpeech'] ?? '';
    final pronunciation = meaning['pronunciation'];
    final definition = meaning['definition'] ?? '';

    final translations =
        meaning['translations'] as List? ?? [];

    final examples = meaning['examples'] as List? ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Карточка слова'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    english.toString(),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF202B26),
                    ),
                  ),
                ),
                if (level.toString().isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE1F0E9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      level.toString(),
                      style: const TextStyle(
                        color: Color(0xFF39836F),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              partOfSpeech.toString(),
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),

            if (pronunciation != null &&
                pronunciation.toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                pronunciation.toString(),
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black54,
                ),
              ),
            ],

            const SizedBox(height: 28),

            _buildSectionTitle('Перевод'),
            const SizedBox(height: 12),

            ...translations.map((translation) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '• ${translation['translationRu'] ?? ''}',
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF39836F),
                  ),
                ),
              );
            }),

            const SizedBox(height: 24),

            _buildSectionTitle('Определение'),
            const SizedBox(height: 10),

            Text(
              definition.toString().isNotEmpty
                  ? definition.toString()
                  : 'Определение пока отсутствует',
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: Color(0xFF202B26),
              ),
            ),

            const SizedBox(height: 24),

            _buildSectionTitle('Примеры использования'),
            const SizedBox(height: 10),

            if (examples.isEmpty)
              const Text(
                'Примеры пока не добавлены',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.black54,
                ),
              )
            else
              ...examples.map((example) {
                final sentenceEn = example['sentenceEn'] ?? '';
                final sentenceRu = example['sentenceRu'];

                return Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F8F6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sentenceEn.toString(),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: Color(0xFF202B26),
                        ),
                      ),
                      if (sentenceRu != null &&
                          sentenceRu.toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          sentenceRu.toString(),
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }),

            const SizedBox(height: 36),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isChecking || _isAdding
                    ? null
                    : (_isAdded
                        ? _removeFromStudyList
                        : _addToStudyList),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isAdded
                    ? Colors.grey.shade400
                    : const Color(0xFF39836F),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isChecking || _isAdding
                    ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                    : Text(
                        _isAdded
                            ? 'Добавлено в мой список ✓'
                            : '+ Добавить в мой список',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: Color(0xFF202B26),
      ),
    );
  }
}
