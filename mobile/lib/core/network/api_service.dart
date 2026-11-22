
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = 'http://172.20.10.2:3000';

  final http.Client _client = http.Client();

  // GET-запрос
  Future<http.Response> get(
    String endpoint, {
    String? accessToken,
  }) async {
    final response = await _client.get(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Accept': 'application/json',
        if (accessToken != null)
          'Authorization': 'Bearer $accessToken',
      },
    );

    return response;
  }

  // POST-запрос
  Future<http.Response> post(
    String endpoint, {
    required Map<String, dynamic> body,
    String? accessToken,
  }) async {
    final response = await _client.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (accessToken != null)
          'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode(body),
    );

    return response;
  }

  // DELETE-запрос
  Future<http.Response> delete(
    String endpoint, {
    String? accessToken,
  }) async {
    final response = await _client.delete(
      Uri.parse('$baseUrl$endpoint'),
      headers: {
        'Accept': 'application/json',
        if (accessToken != null)
          'Authorization': 'Bearer $accessToken',
      },
    );

    return response;
  }

  void close() {
    _client.close();
  }
}
