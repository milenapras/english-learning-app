
import 'package:flutter/material.dart';

import '../../data/collection_service.dart';
import '../../../words/presentation/screens/words_detail_screen.dart';
import 'add_words_to_collection_screen.dart';

class CollectionDetailScreen extends StatefulWidget {
  final int collectionId;

  const CollectionDetailScreen({
    super.key,
    required this.collectionId,
  });

  @override
  State<CollectionDetailScreen> createState() =>
      _CollectionDetailScreenState();
}

class _CollectionDetailScreenState
    extends State<CollectionDetailScreen> {
  final CollectionService _collectionService = CollectionService();

  Map<String, dynamic>? _collection;
  bool _isLoading = true;
  bool _isAdding = false;
  String? _errorMessage;
  final Set<int> _deletingMeaningIds = {};

  @override
  void initState() {
    super.initState();
    _loadCollection();
  }

  // Загружаем подборку вместе с её значениями.
  Future<void> _loadCollection() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final collection = await _collectionService.getCollection(
        widget.collectionId,
      );

      if (!mounted) return;

      setState(() {
        _collection = collection;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // Добавляем все значения подборки в личный список.
  Future<void> _addAllToStudyList() async {
    setState(() {
      _isAdding = true;
    });

    try {
      final result =
          await _collectionService.addAllToStudyList(
        widget.collectionId,
      );

      if (!mounted) return;

      final added = result['added'] ?? 0;
      final reactivated = result['reactivated'] ?? 0;
      final alreadyActive = result['alreadyActive'] ?? 0;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Добавлено: $added. '
            'Восстановлено: $reactivated. '
            'Уже в списке: $alreadyActive.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось добавить подборку: '
            '${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAdding = false;
        });
      }
    }
  }

    // Подтверждение удаления значения из подборки.
  Future<void> _confirmRemoveMeaning(int meaningId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить значение?'),
        content: const Text(
          'Это значение будет удалено только из этой подборки. '
          'В каталоге и личном списке оно останется.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    await _removeMeaning(meaningId);
  }

  // Удаление значения из подборки.
  Future<void> _removeMeaning(int meaningId) async {
    setState(() {
      _deletingMeaningIds.add(meaningId);
    });

    try {
      await _collectionService.removeMeaningFromCollection(
        collectionId: widget.collectionId,
        meaningId: meaningId,
      );

      if (!mounted) return;

      final updatedCollection =
          Map<String, dynamic>.from(_collection!);

      final updatedWords =
          List<dynamic>.from(updatedCollection['words'] as List? ?? []);

      updatedWords.removeWhere((item) {
        final meaning = item['meaning'] as Map?;
        return meaning?['id'] == meaningId;
      });

      updatedCollection['words'] = updatedWords;

      setState(() {
        _collection = updatedCollection;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Значение удалено из подборки'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось удалить значение: '
            '${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _deletingMeaningIds.remove(meaningId);
        });
      }
    }
  }

  Future<void> _openAddWordsScreen() async {
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => AddWordsToCollectionScreen(
        collectionId: widget.collectionId,
      ),
    ),
  );

  if (mounted) {
    _loadCollection();
  }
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
          'Подборка',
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
                color: Colors.redAccent,
                size: 44,
              ),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loadCollection,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    }

    final collection = _collection!;
    final words = collection['words'] as List? ?? [];

    final name = collection['name']?.toString() ?? 'Подборка';
    final description =
        collection['description']?.toString() ?? '';

    return RefreshIndicator(
      color: const Color(0xFF39836F),
      onRefresh: _loadCollection,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildCollectionHeader(
            name: name,
            description: description,
            wordsCount: words.length,
          ),

          if (collection['type']?.toString() == 'USER') ...[
            const SizedBox(height: 16),
            SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                onPressed: _openAddWordsScreen,
                icon: const Icon(Icons.add),
                label: const Text('Добавить слова в подборку'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF39836F),
                    side: const BorderSide(
                    color: Color(0xFF39836F),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    ),
                ),
                ),
            ),
          ],

          const SizedBox(height: 24),

          const Text(
            'Слова в подборке',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF202B26),
            ),
          ),

          const SizedBox(height: 14),

          if (words.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text(
                  'В этой подборке пока нет слов',
                  style: TextStyle(
                    color: Colors.black54,
                    fontSize: 15,
                  ),
                ),
              ),
            ),

          ...words.map((item) {
            final meaning = item['meaning'] as Map<String, dynamic>?;

            if (meaning == null) {
              return const SizedBox.shrink();
            }

            final meaningId = int.tryParse(
              meaning['id'].toString(),
            );

            final isUserCollection =
                collection['type']?.toString() == 'USER';

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildMeaningCard(
                meaning,
                canDelete: isUserCollection,
                meaningId: meaningId,
              ),
            );
          }),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: words.isEmpty || _isAdding
                  ? null
                  : _addAllToStudyList,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF39836F),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade400,
                padding: const EdgeInsets.symmetric(vertical: 17),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isAdding
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'Добавить всю подборку в «Мои слова»',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildCollectionHeader({
    required String name,
    required String description,
    required int wordsCount,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE8ECE9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.collections_bookmark_outlined,
            color: Color(0xFF39836F),
            size: 38,
          ),
          const SizedBox(height: 16),
          Text(
            name,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Color(0xFF202B26),
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Colors.black54,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.menu_book_outlined,
                color: Color(0xFF39836F),
                size: 18,
              ),
              const SizedBox(width: 7),
              Text(
                '$wordsCount значений',
                style: const TextStyle(
                  color: Color(0xFF39836F),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

    Widget _buildMeaningCard(
    Map<String, dynamic> meaning, {
    required bool canDelete,
    required int? meaningId,
  }) {
    final word = meaning['word'] as Map? ?? {};
    final english = word['english']?.toString() ?? '';

    final translations = meaning['translations'] as List? ?? [];

    final translation = translations.isNotEmpty
        ? translations.first['translationRu']?.toString() ?? ''
        : '';

    final definition = meaning['definition']?.toString() ?? '';

    final isDeleting = meaningId != null &&
        _deletingMeaningIds.contains(meaningId);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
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
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE8ECE9),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F0E9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.book_outlined,
                  color: Color(0xFF39836F),
                ),
              ),
              const SizedBox(width: 14),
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
                    if (translation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        translation,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF39836F),
                        ),
                      ),
                    ],
                    if (definition.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        definition,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (canDelete && meaningId != null)
                IconButton(
                  onPressed: isDeleting
                      ? null
                      : () => _confirmRemoveMeaning(meaningId),
                  tooltip: 'Удалить из подборки',
                  icon: isDeleting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.redAccent,
                          ),
                        )
                      : const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                        ),
                )
              else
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
