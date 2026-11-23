
import 'dart:convert';

import '../../auth/data/auth_storage.dart';
import '../../../core/network/api_service.dart';

class StudySessionService {
  final ApiService _apiService = ApiService();

  // Получение истории занятий
  Future<List<Map<String, dynamic>>> getSessions() async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.get(
      '/study-sessions',
      accessToken: accessToken,
    );

    if (response.statusCode != 200) {
      throw Exception(_getErrorMessage(response.body));
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! List) {
      throw Exception('Некорректный ответ сервера');
    }

    return decoded
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> getSession(String sessionId) async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
        throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.get(
        '/study-sessions/$sessionId',
        accessToken: accessToken,
    );

    if (response.statusCode != 200) {
        throw Exception(_getErrorMessage(response.body));
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
        throw Exception('Некорректный ответ сервера');
    }

    return decoded;
  }

  // Создание нового занятия
  Future<Map<String, dynamic>> createSession({
    int questionCount = 10,
  }) async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.post(
      '/study-sessions',
      body: {
        'questionCount': questionCount,
      },
      accessToken: accessToken,
    );

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception(_getErrorMessage(response.body));
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Некорректный ответ сервера');
    }

    return decoded;
  }

  // Получение сообщения об ошибке от backend
  String _getErrorMessage(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);

      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];

        if (message is List) {
          return message.join(', ');
        }

        if (message is String) {
          return message;
        }
      }
    } catch (_) {
      // Если ответ не JSON, используем стандартное сообщение.
    }

    return 'Произошла ошибка при обращении к серверу';
  }

  Future<Map<String, dynamic>> submitAnswer({
    required String sessionId,
    required String questionId,
    required String selectedOptionId,
    int responseTimeMs = 0,
  }) async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.post(
      '/study-sessions/$sessionId/answers',
      body: {
        'questionId': questionId,
        'selectedOptionId': selectedOptionId,
        'responseTimeMs': responseTimeMs,
      },
      accessToken: accessToken,
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(_getErrorMessage(response.body));
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Некорректный ответ сервера');
    }

    return decoded;
  }

  Future<Map<String, dynamic>> completeSession(String sessionId) async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.post(
      '/study-sessions/$sessionId/complete',
      body: {},
      accessToken: accessToken,
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(_getErrorMessage(response.body));
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Некорректный ответ сервера');
    }

    return decoded;
  }
}
