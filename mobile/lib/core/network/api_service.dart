
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/auth/data/auth_storage.dart';
class ApiService {
  static const String baseUrl = 'http://172.20.10.2:3000';
  //172.20.10.2 – mobile
  //10.80.156.44 – kubsu

  final http.Client _client = http.Client();

  // Не допускаем одновременного обновления токена
  // при нескольких запросах, получивших 401.
  static Future<String?>? _refreshFuture;

  // GET
  Future<http.Response> get(
    String endpoint, {
    String? accessToken,
  }) async {
    return _sendWithRefresh(
      method: 'GET',
      endpoint: endpoint,
      accessToken: accessToken,
    );
  }

  // POST
  Future<http.Response> post(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accessToken,
  }) async {
    return _sendWithRefresh(
      method: 'POST',
      endpoint: endpoint,
      accessToken: accessToken,
      body: body,
    );
  }

  // PATCH
  Future<http.Response> patch(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accessToken,
  }) async {
    return _sendWithRefresh(
      method: 'PATCH',
      endpoint: endpoint,
      accessToken: accessToken,
      body: body,
    );
  }

  // DELETE
  Future<http.Response> delete(
    String endpoint, {
    String? accessToken,
  }) async {
    return _sendWithRefresh(
      method: 'DELETE',
      endpoint: endpoint,
      accessToken: accessToken,
    );
  }

  // Отправка запроса с автоматическим обновлением токена
  Future<http.Response> _sendWithRefresh({
    required String method,
    required String endpoint,
    String? accessToken,
    Map<String, dynamic>? body,
  }) async {
    final token = accessToken;

    var response = await _sendRequest(
      method: method,
      endpoint: endpoint,
      accessToken: token,
      body: body,
    );

    // Обновляем токен только для авторизованных запросов.
    if (response.statusCode != 401 ||
        token == null ||
        endpoint == '/auth/refresh') {
      return response;
    }

    final newAccessToken = await _refreshAccessToken();

    // Refresh не удался.
    if (newAccessToken == null) {
      return response;
    }

    // Повторяем первоначальный запрос один раз.
    response = await _sendRequest(
      method: method,
      endpoint: endpoint,
      accessToken: newAccessToken,
      body: body,
    );

    return response;
  }

  // Универсальная отправка HTTP-запроса
  Future<http.Response> _sendRequest({
    required String method,
    required String endpoint,
    String? accessToken,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$endpoint');

    final headers = {
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (accessToken != null)
        'Authorization': 'Bearer $accessToken',
    };

    switch (method) {
      case 'GET':
        return _client.get(uri, headers: headers);

      case 'POST':
        return _client.post(
          uri,
          headers: headers,
          body: jsonEncode(body),
        );

      case 'PATCH':
        return _client.patch(
          uri,
          headers: headers,
          body: jsonEncode(body),
        );

      case 'DELETE':
        return _client.delete(uri, headers: headers);

      default:
        throw Exception('Неподдерживаемый HTTP-метод: $method');
    }
  }

  // Обновление пары токенов
  Future<String?> _refreshAccessToken() async {
    if (_refreshFuture != null) {
      return _refreshFuture!;
    }

    final future = _performRefresh();
    _refreshFuture = future;

    try {
      return await future;
    } finally {
      _refreshFuture = null;
    }
  }

  Future<String?> _performRefresh() async {
    try {
      final refreshToken = await AuthStorage.getRefreshToken();

      if (refreshToken == null) {
        await AuthStorage.clearTokens();
        return null;
      }

      final response = await _client.post(
        Uri.parse('$baseUrl/auth/refresh'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'refreshToken': refreshToken,
        }),
      );

      if (response.statusCode != 200) {
        await AuthStorage.clearTokens();
        return null;
      }

      final data = jsonDecode(response.body);

      final newAccessToken = data['accessToken'];
      final newRefreshToken = data['refreshToken'];

      if (newAccessToken is! String ||
          newRefreshToken is! String) {
        await AuthStorage.clearTokens();
        return null;
      }

      await AuthStorage.saveTokens(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      );

      return newAccessToken;
    } catch (e) {
      return null;
    }
  }

  void close() {
    _client.close();
  }
}
