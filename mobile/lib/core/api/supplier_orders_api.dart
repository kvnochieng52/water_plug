import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';
import 'orders_api.dart';

class SupplierOrderStats {
  const SupplierOrderStats({
    required this.pending,
    required this.active,
    required this.completed,
    required this.declined,
    required this.revenueKes,
    required this.commissionKes,
    required this.ratingAvg,
    required this.ratingCount,
  });

  final int pending;
  final int active;
  final int completed;
  final int declined;
  final double revenueKes;
  final double commissionKes;
  final double ratingAvg;
  final int ratingCount;

  factory SupplierOrderStats.fromJson(Map<String, dynamic> m) =>
      SupplierOrderStats(
        pending: ((m['pending'] as num?) ?? 0).toInt(),
        active: ((m['active'] as num?) ?? 0).toInt(),
        completed: ((m['completed'] as num?) ?? 0).toInt(),
        declined: ((m['declined'] as num?) ?? 0).toInt(),
        revenueKes: ((m['revenue_kes'] as num?) ?? 0).toDouble(),
        commissionKes: ((m['commission_kes'] as num?) ?? 0).toDouble(),
        ratingAvg: ((m['rating_avg'] as num?) ?? 0).toDouble(),
        ratingCount: ((m['rating_count'] as num?) ?? 0).toInt(),
      );
}

class SupplierOrdersApi {
  SupplierOrdersApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Map<String, String> _headers(String token, {bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<List<RemoteOrder>> fetchOrders({
    required String token,
    bool activeOnly = false,
    String? status,
  }) async {
    final params = <String, String>{};
    if (activeOnly) params['active'] = '1';
    if (status != null) params['status'] = status;
    final uri = Uri.parse('${Env.apiBaseUrl}/supplier/orders')
        .replace(queryParameters: params.isEmpty ? null : params);
    final res = await _client.get(uri, headers: _headers(token, json: false));
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(RemoteOrder.fromJson)
        .toList();
  }

  Future<SupplierOrderStats> fetchStats({required String token}) async {
    final res = await _client.get(
      _u('/supplier/orders/stats'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    return SupplierOrderStats.fromJson(
        jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<RemoteOrder> accept({
    required String token,
    required int orderId,
    int? etaMinutes,
  }) async {
    final res = await _client.post(
      _u('/supplier/orders/$orderId/accept'),
      headers: _headers(token),
      body: jsonEncode({if (etaMinutes != null) 'eta_minutes': etaMinutes}),
    );
    return _parseOrder(res);
  }

  Future<RemoteOrder> decline({
    required String token,
    required int orderId,
    String? reason,
  }) async {
    final res = await _client.post(
      _u('/supplier/orders/$orderId/decline'),
      headers: _headers(token),
      body: jsonEncode(
          {if (reason != null && reason.isNotEmpty) 'reason': reason}),
    );
    return _parseOrder(res);
  }

  Future<RemoteOrder> enRoute({
    required String token,
    required int orderId,
  }) async {
    final res = await _client.post(
      _u('/supplier/orders/$orderId/en-route'),
      headers: _headers(token),
      body: '{}',
    );
    return _parseOrder(res);
  }

  Future<RemoteOrder> delivered({
    required String token,
    required int orderId,
  }) async {
    final res = await _client.post(
      _u('/supplier/orders/$orderId/delivered'),
      headers: _headers(token),
      body: '{}',
    );
    return _parseOrder(res);
  }

  RemoteOrder _parseOrder(http.Response res) {
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final orderJson = body['order'] as Map<String, dynamic>;
    return RemoteOrder.fromJson(orderJson);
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
