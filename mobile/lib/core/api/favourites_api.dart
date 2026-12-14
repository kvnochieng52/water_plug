import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';
import 'directory_api.dart';

class FavouritesApi {
  FavouritesApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Map<String, String> _headers(String token, {bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  /// Full supplier payload for each favourite. Matches /api/suppliers so
  /// the mobile `RemoteSupplier` parser can be reused.
  Future<List<RemoteSupplier>> fetch({required String token}) async {
    final res = await _client.get(
      _u('/favourites'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(RemoteSupplier.fromJson)
        .toList();
  }

  /// Returns just the supplier ids the user has favourited.
  Future<Set<int>> ids({required String token}) async {
    final res = await _client.get(
      _u('/favourites/ids'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['ids'] as List? ?? const [])
        .map((v) => (v as num).toInt())
        .toSet();
  }

  /// Flip favourite state. Returns the new value.
  Future<bool> toggle({required String token, required int supplierId}) async {
    final res = await _client.post(
      _u('/favourites/$supplierId/toggle'),
      headers: _headers(token),
      body: '{}',
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['favourited'] as bool?) ?? false;
  }

  void _throwIfError(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body =
          res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
      final map =
          body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          'Request failed (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
  }
}
