
import 'dart:convert';

import '../../auth/data/auth_storage.dart';
import '../../../core/network/api_service.dart';

class ProgressService {
  final ApiService _apiService = ApiService();

  Future<Map<String, dynamic>> getStats() async {
    final accessToken = await AuthStorage.getAccessToken();

    if (accessToken == null) {
      throw Exception('Необходимо авторизоваться');
    }

    final response = await _apiService.get(
      '/study-sessions/stats',
      accessToken: accessToken,
    );

    final decoded = jsonDecode(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return Map<String, dynamic>.from(decoded as Map);
    }

    throw Exception(
      decoded is Map
          ? decoded['message'] ?? 'Не удалось загрузить статистику'
          : 'Не удалось загрузить статистику',
    );
  }
}
