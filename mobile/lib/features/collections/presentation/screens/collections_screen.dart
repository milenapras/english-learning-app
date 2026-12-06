
import 'package:flutter/material.dart';

import '../../data/collection_service.dart';

import 'collection_detail_screen.dart';

class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen>
with SingleTickerProviderStateMixin {
  final CollectionService _collectionService = CollectionService();
  late final TabController _tabController;
  int _selectedTabIndex = 0;

  List<Map<String, dynamic>> _collections = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
    void initState() {
    super.initState();

    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_handleTabChange);

    _loadCollections();
    }

    void _handleTabChange() {
    if (_selectedTabIndex != _tabController.index) {
        setState(() {
        _selectedTabIndex = _tabController.index;
        });
    }
    }

    @override
    void dispose() {
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
    }

  Future<void> _loadCollections() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final collections = await _collectionService.getCollections();

      if (!mounted) return;

      setState(() {
        _collections = collections;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }


  
    Future<void> _showCreateCollectionDialog() async {
    final created = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
        return _CreateCollectionDialog(
            onCreate: (name, description) async {
            await _collectionService.createCollection(
                name: name,
                description: description,
            );
            },
        );
        },
    );

    if (!mounted || created != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
        content: Text('Подборка успешно создана!'),
        ),
    );

    await _loadCollections();
    }

    // Открыть окно редактирования подборки.
  Future<void> _showEditCollectionDialog(
    Map<String, dynamic> collection,
  ) async {
    final collectionId = int.parse(
      collection['id'].toString(),
    );

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return _EditCollectionDialog(
          initialName: collection['name']?.toString() ?? '',
          initialDescription:
              collection['description']?.toString() ?? '',
          onSave: (name, description) async {
            await _collectionService.updateCollection(
              collectionId: collectionId,
              name: name,
              description: description,
            );
          },
        );
      },
    );

    if (!mounted || updated != true) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Подборка успешно изменена'),
      ),
    );

    await _loadCollections();
  }

  // Подтверждение удаления подборки.
  Future<void> _confirmDeleteCollection(
    Map<String, dynamic> collection,
  ) async {
    final collectionId = int.parse(
      collection['id'].toString(),
    );

    final name = collection['name']?.toString() ?? '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить подборку?'),
        content: Text(
          'Подборка «$name» будет удалена вместе со своим содержимым. '
          'Это не удалит значения из каталога или личного списка изучения.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _collectionService.deleteCollection(collectionId);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Подборка удалена'),
        ),
      );

      await _loadCollections();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Не удалось удалить подборку: '
            '${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF9),
      appBar: AppBar(
        title: const Text(
            'Подборки',
            style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF202B26),
            ),
        ),
        backgroundColor: const Color(0xFFF8FAF9),
        elevation: 0,
        iconTheme: const IconThemeData(
            color: Color(0xFF202B26),
        ),
        bottom: TabBar(
            controller: _tabController,
            indicatorColor: const Color(0xFF39836F),
            indicatorWeight: 3,
            labelColor: const Color(0xFF39836F),
            unselectedLabelColor: Colors.black54,
            labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            ),
            tabs: const [
            Tab(text: 'От приложения'),
            Tab(text: 'Мои подборки'),
            ],
        ),
      ),
      floatingActionButton: _selectedTabIndex == 1
        ? FloatingActionButton(
            onPressed: _showCreateCollectionDialog,
            backgroundColor: const Color(0xFF39836F),
            foregroundColor: Colors.white,
            child: const Icon(Icons.add),
        )
        : null,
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
    return _buildError();
  }

  final filteredCollections = _collections.where((collection) {
    final isSystem = collection['type'] == 'SYSTEM';

    return _selectedTabIndex == 0 ? isSystem : !isSystem;
  }).toList();

  if (filteredCollections.isEmpty) {
    return Center(
      child: Text(
        _selectedTabIndex == 0
            ? 'Пока нет подборок от приложения'
            : 'У тебя пока нет своих подборок',
        style: const TextStyle(
          fontSize: 16,
          color: Colors.black54,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  return RefreshIndicator(
    color: const Color(0xFF39836F),
    onRefresh: _loadCollections,
    child: ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: filteredCollections.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: 14),
      itemBuilder: (context, index) {
        return _buildCollectionCard(filteredCollections[index]);
      },
    ),
  );
}

  Widget _buildError() {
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
              style: const TextStyle(
                fontSize: 15,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loadCollections,
              child: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCollectionCard(Map<String, dynamic> collection) {
    final isSystem = collection['type'] == 'SYSTEM';
    final name = collection['name']?.toString() ?? 'Без названия';
    final description = collection['description']?.toString();
    final wordsCount = collection['wordsCount'] ?? 0;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
        final collectionId = collection['id'];

        await Navigator.push(
            context,
            MaterialPageRoute(
            builder: (context) => CollectionDetailScreen(
                collectionId: collectionId is int
                    ? collectionId
                    : int.parse(collectionId.toString()),
            ),
            ),
        );

        if (!mounted) return;

        await _loadCollections();
        },
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE8ECE9),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE1F0E9),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.collections_bookmark_outlined,
                      color: Color(0xFF39836F),
                      size: 25,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSystem
                          ? const Color(0xFFE1F0E9)
                          : const Color(0xFFFFF1DC),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isSystem ? 'От приложения' : 'Моя подборка',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSystem
                            ? const Color(0xFF39836F)
                            : const Color(0xFFB7791F),
                      ),
                    ),
                  ),
                                    if (!isSystem)
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert,
                        color: Color(0xFF202B26),
                      ),
                      onSelected: (value) {
                        if (value == 'edit') {
                          _showEditCollectionDialog(collection);
                        } else if (value == 'delete') {
                          _confirmDeleteCollection(collection);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_outlined,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Text('Редактировать'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.redAccent,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Удалить',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                name,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF202B26),
                ),
              ),
              if (description != null && description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                    height: 1.5,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.menu_book_outlined,
                    size: 17,
                    color: Color(0xFF39836F),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$wordsCount значений',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF39836F),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 15,
                    color: Colors.black38,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _CreateCollectionDialog extends StatefulWidget {
  final Future<void> Function(
    String name,
    String? description,
  ) onCreate;

  const _CreateCollectionDialog({
    required this.onCreate,
  });

  @override
  State<_CreateCollectionDialog> createState() =>
      _CreateCollectionDialogState();
}

class _CreateCollectionDialogState
    extends State<_CreateCollectionDialog> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final name = _nameController.text.trim();
      final description = _descriptionController.text.trim();

      await widget.onCreate(
        name,
        description.isEmpty ? null : description,
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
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
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Новая подборка',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Color(0xFF202B26),
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Название',
                  hintText: 'Например, Business English',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введи название подборки';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Описание',
                  hintText: 'Расскажи, какие слова будут в подборке',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF39836F),
            foregroundColor: Colors.white,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Создать'),
        ),
      ],
    );
  }
}

class _EditCollectionDialog extends StatefulWidget {
  final String initialName;
  final String initialDescription;

  final Future<void> Function(
    String name,
    String? description,
  ) onSave;

  const _EditCollectionDialog({
    required this.initialName,
    required this.initialDescription,
    required this.onSave,
  });

  @override
  State<_EditCollectionDialog> createState() =>
      _EditCollectionDialogState();
}

class _EditCollectionDialogState
    extends State<_EditCollectionDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.initialName,
    );

    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final name = _nameController.text.trim();
      final description = _descriptionController.text.trim();

      await widget.onSave(
        name,
        description.isEmpty ? null : description,
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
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
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Редактировать подборку',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Color(0xFF202B26),
        ),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Название',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Введи название подборки';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                enabled: !_isSaving,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Описание',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF39836F),
            foregroundColor: Colors.white,
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Сохранить'),
        ),
      ],
    );
  }
}

