
import 'dart:convert';

import '../../auth/data/auth_storage.dart';
import '../../../core/network/api_service.dart';

class CollectionService {
  final ApiService _apiService = ApiService();

  // Получение токена авторизации.
  Future<String> _getAccessToken() async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null) {
      throw Exception('Необходимо авторизоваться');
    }

    return accessToken;
  }

  // Обработка ошибки сервера.
  Never _throwResponseError(
    String body, {
    required String defaultError,
  }) {
    try {
      final decoded = jsonDecode(body);

      if (decoded is Map && decoded.containsKey('message')) {
        final message = decoded['message'];

        if (message is List) {
          throw Exception(message.join(', '));
        }

        if (message is String) {
          throw Exception(message);
        }
      }
    } catch (error) {
      if (error is Exception) {
        rethrow;
      }
    }

    throw Exception(defaultError);
  }

  // Создать личную подборку.
    Future<Map<String, dynamic>> createCollection({
    required String name,
    String? description,
    }) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.post(
        '/collections',
        body: {
        'name': name,
        if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
        accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
        final decoded = jsonDecode(response.body);

        return Map<String, dynamic>.from(decoded as Map);
    }

    _throwResponseError(
        response.body,
        defaultError: 'Не удалось создать подборку',
    );
    }

  // Получить все доступные подборки.
  Future<List<Map<String, dynamic>>> getCollections() async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.get(
      '/collections',
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      if (decoded is! List) {
        throw Exception('Некорректный ответ сервера');
      }

      return decoded
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось загрузить подборки',
    );
  }

  // Получить одну подборку вместе с её содержимым.
  Future<Map<String, dynamic>> getCollection(int id) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.get(
      '/collections/$id',
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      return Map<String, dynamic>.from(decoded as Map);
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось загрузить подборку',
    );
  }

    // Добавить отдельное значение в подборку.
  Future<void> addMeaningToCollection({
    required int collectionId,
    required int meaningId,
  }) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.post(
      '/collections/$collectionId/words',
      body: {
        'meaningId': meaningId,
      },
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      return;
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось добавить слово в подборку',
    );
  }

    // Удалить отдельное значение из личной подборки.
  Future<void> removeMeaningFromCollection({
    required int collectionId,
    required int meaningId,
  }) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.delete(
      '/collections/$collectionId/words/$meaningId',
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      return;
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось удалить слово из подборки',
    );
  }

  // Добавить всю подборку в личный список изучения.
  Future<Map<String, dynamic>> addAllToStudyList(
    int collectionId,
  ) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.post(
      '/collections/$collectionId/add-all-to-study-list',
      body: {},
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      return Map<String, dynamic>.from(decoded as Map);
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось добавить подборку в личный список',
    );
  }

    // Редактировать личную подборку.
  Future<Map<String, dynamic>> updateCollection({
    required int collectionId,
    required String name,
    String? description,
  }) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.patch(
      '/collections/$collectionId',
      body: {
        'name': name,
        'description': description,
      },
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      final decoded = jsonDecode(response.body);

      return Map<String, dynamic>.from(decoded as Map);
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось изменить подборку',
    );
  }

  // Удалить личную подборку.
  Future<void> deleteCollection(int collectionId) async {
    final accessToken = await _getAccessToken();

    final response = await _apiService.delete(
      '/collections/$collectionId',
      accessToken: accessToken,
    );

    if (response.statusCode >= 200 &&
        response.statusCode < 300) {
      return;
    }

    _throwResponseError(
      response.body,
      defaultError: 'Не удалось удалить подборку',
    );
  }
}
