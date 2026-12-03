import 'dart:convert';
import 'dart:io';

import 'package:i_stock_mobile/models/movements.dart';
import 'package:i_stock_mobile/models/stock_item.dart';

class UnauthorizedException implements Exception {}

class Api {
  Api(this.token, this.apiUrl);
  final String token;
  final String apiUrl;

  Future<List<StockItem>> pastilles() async =>
      (await request('/pastilles') as List)
          .map((json) => StockItem.fromJson(json as Map<String, dynamic>))
          .toList();

  Future<List<Movement>> movements() async =>
      (await request('/movement') as List)
          .map((json) => Movement.fromJson(json as Map<String, dynamic>))
          .toList();

  Future<dynamic> request(String path, {Map<String, dynamic>? body}) async {
    final client = HttpClient();
    try {
      final request = await client
          .openUrl(body == null ? 'GET' : 'POST', Uri.parse('$apiUrl$path'))
          .timeout(const Duration(seconds: 10));
      request.headers.contentType = ContentType.json;
      if (token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode == 401) throw UnauthorizedException();
      final text = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 10));
      final data = text.isEmpty ? null : jsonDecode(text);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          data is Map
              ? (data['message'] ?? 'Erro ${response.statusCode}')
              : 'Erro ${response.statusCode}',
        );
      }
      return data;
    } finally {
      client.close();
    }
  }
}
