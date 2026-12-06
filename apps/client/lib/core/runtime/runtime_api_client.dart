import 'dart:convert';

import 'package:http/http.dart' as http;

import 'runtime_models.dart';

class RuntimeApiClient {
  RuntimeApiClient(this.endpoint, {http.Client? client})
    : _client = client ?? http.Client();

  final RuntimeEndpoint endpoint;
  final http.Client _client;

  Map<String, String> _headers({bool hasBody = false}) => {
    'Authorization': 'Bearer ${endpoint.token}',
    if (hasBody) 'Content-Type': 'application/json',
  };

  Future<Map<String, dynamic>> getJson(
    String path, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final response = await _client
        .get(endpoint.baseUri.resolve(path), headers: _headers())
        .timeout(timeout);
    return _decodeMap(response);
  }

  Future<Map<String, dynamic>> postJson(
    String path, [
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 20),
  ]) async {
    final response = await _client
        .post(
          endpoint.baseUri.resolve(path),
          headers: _headers(hasBody: body != null),
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(timeout);
    return _decodeMap(response);
  }

  Future<Map<String, dynamic>> patchJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client
        .patch(
          endpoint.baseUri.resolve(path),
          headers: _headers(hasBody: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _decodeMap(response);
  }

  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _client
        .put(
          endpoint.baseUri.resolve(path),
          headers: _headers(hasBody: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _decodeMap(response);
  }

  Future<void> delete(String path) async {
    final response = await _client
        .delete(endpoint.baseUri.resolve(path), headers: _headers())
        .timeout(const Duration(seconds: 15));
    if (response.statusCode >= 400) {
      _throwResponseError(response);
    }
  }

  Map<String, dynamic> _decodeMap(http.Response response) {
    if (response.statusCode >= 400) {
      _throwResponseError(response);
    }
    if (response.body.isEmpty) return const {};
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Never _throwResponseError(http.Response response) {
    String code = 'http_${response.statusCode}';
    String message = '请求失败（HTTP ${response.statusCode}）';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        code = decoded['error'] as String? ?? code;
        message = decoded['message'] as String? ?? message;
      }
    } catch (_) {
      // Keep fallback message.
    }
    throw RuntimeApiException(
      statusCode: response.statusCode,
      code: code,
      message: message,
    );
  }

  void close() => _client.close();
}
