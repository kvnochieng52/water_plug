import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

class ScheduledOrder {
  const ScheduledOrder({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.capacityId,
    required this.capacityLabel,
    required this.quantity,
    required this.deliveryAddress,
    required this.recurrence,
    required this.nextRunAt,
    this.lastRunAt,
    required this.active,
  });

  final int id;
  final int supplierId;
  final String supplierName;
  final int capacityId;
  final String capacityLabel;
  final int quantity;
  final String deliveryAddress;
  final String recurrence; // 'once' or 'weekly'
  final DateTime nextRunAt;
  final DateTime? lastRunAt;
  final bool active;

  factory ScheduledOrder.fromJson(Map<String, dynamic> m) {
    final supplier = m['supplier'] as Map<String, dynamic>?;
    final capacity = m['capacity'] as Map<String, dynamic>?;
    return ScheduledOrder(
      id: (m['id'] as num).toInt(),
      supplierId: (m['supplier_id'] as num).toInt(),
      supplierName: supplier?['business_name'] as String? ?? '—',
      capacityId: (m['capacity_id'] as num).toInt(),
      capacityLabel: capacity?['label'] as String? ?? '—',
      quantity: ((m['quantity'] as num?) ?? 1).toInt(),
      deliveryAddress: m['delivery_address'] as String? ?? '',
      recurrence: m['recurrence'] as String? ?? 'once',
      nextRunAt: DateTime.tryParse(m['next_run_at'] as String? ?? '') ??
          DateTime.now(),
      lastRunAt: (m['last_run_at'] as String?) != null
          ? DateTime.tryParse(m['last_run_at'] as String)
          : null,
      active: (m['active'] as bool?) ?? false,
    );
  }
}

class ScheduledOrdersApi {
  ScheduledOrdersApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Map<String, String> _headers(String token, {bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<List<ScheduledOrder>> fetch({required String token}) async {
    final res = await _client.get(
      _u('/scheduled-orders'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(ScheduledOrder.fromJson)
        .toList();
  }

  Future<ScheduledOrder> create({
    required String token,
    required int supplierId,
    required int capacityId,
    required int quantity,
    required String deliveryAddress,
    double? deliveryLat,
    double? deliveryLng,
    String? deliveryContactName,
    String? deliveryContactPhone,
    String? notes,
    required String recurrence, // 'once' | 'weekly'
    required DateTime nextRunAt,
  }) async {
    final res = await _client.post(
      _u('/scheduled-orders'),
      headers: _headers(token),
      body: jsonEncode({
        'supplier_id': supplierId,
        'capacity_id': capacityId,
        'quantity': quantity,
        'delivery_address': deliveryAddress,
        if (deliveryLat != null) 'delivery_lat': deliveryLat,
        if (deliveryLng != null) 'delivery_lng': deliveryLng,
        if (deliveryContactName != null && deliveryContactName.isNotEmpty)
          'delivery_contact_name': deliveryContactName,
        if (deliveryContactPhone != null && deliveryContactPhone.isNotEmpty)
          'delivery_contact_phone': deliveryContactPhone,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        'recurrence': recurrence,
        'next_run_at': nextRunAt.toUtc().toIso8601String(),
      }),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return ScheduledOrder.fromJson(body['schedule'] as Map<String, dynamic>);
  }

  Future<void> delete({required String token, required int id}) async {
    final res = await _client.delete(
      _u('/scheduled-orders/$id'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
  }

  void _throwIfError(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body =
          res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
      final map =
          body is Map<String, dynamic> ? body : const <String, dynamic>{};
      throw AuthApiException(
        (map['message'] as String?) ??
            'Request failed (HTTP ${res.statusCode}).',
        res.statusCode,
      );
    }
  }
}
