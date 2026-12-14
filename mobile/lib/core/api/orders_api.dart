import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

/// Full-fat order record returned from /api/orders/{id} (and nested fields
/// from the related supplier/capacity/area).
class RemoteOrder {
  const RemoteOrder({
    required this.id,
    required this.reference,
    required this.status,
    required this.litres,
    this.quantity = 1,
    required this.priceKes,
    required this.commissionKes,
    required this.deliveryAddress,
    this.deliveryContactName,
    this.deliveryContactPhone,
    this.etaMinutes,
    this.notes,
    this.acknowledgementNote,
    this.declineReason,
    this.cancelReason,
    this.createdAt,
    this.acceptedAt,
    this.enRouteAt,
    this.deliveredAt,
    this.acknowledgedAt,
    this.completedAt,
    this.cancelledAt,
    this.supplierId,
    required this.supplierName,
    this.supplierPhone,
    this.capacityId,
    this.capacityLabel,
    this.deliveryLat,
    this.deliveryLng,
    this.areaName,
    this.reviewStars,
    this.reviewComment,
  });

  final int id;
  final String reference;
  final String status;
  final double litres;
  final int quantity;
  final double priceKes;
  final double commissionKes;
  final String deliveryAddress;
  final String? deliveryContactName;
  final String? deliveryContactPhone;
  final int? etaMinutes;
  final String? notes;
  final String? acknowledgementNote;
  final String? declineReason;
  final String? cancelReason;

  final DateTime? createdAt;
  final DateTime? acceptedAt;
  final DateTime? enRouteAt;
  final DateTime? deliveredAt;
  final DateTime? acknowledgedAt;
  final DateTime? completedAt;
  final DateTime? cancelledAt;

  final int? supplierId;
  final String supplierName;
  final String? supplierPhone;
  final int? capacityId;
  final String? capacityLabel;
  final double? deliveryLat;
  final double? deliveryLng;
  final String? areaName;

  final int? reviewStars;
  final String? reviewComment;

  factory RemoteOrder.fromJson(Map<String, dynamic> m) {
    DateTime? parse(dynamic v) =>
        v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
    final supplier = m['supplier'] as Map<String, dynamic>?;
    final supplierUser = supplier?['user'] as Map<String, dynamic>?;
    final capacity = m['capacity'] as Map<String, dynamic>?;
    final area = m['area'] as Map<String, dynamic>?;
    final review = m['review'] as Map<String, dynamic>?;
    return RemoteOrder(
      id: (m['id'] as num).toInt(),
      reference: m['reference'] as String? ?? '—',
      status: m['status'] as String? ?? 'pending',
      litres: ((m['litres'] as num?) ?? 0).toDouble(),
      quantity: ((m['quantity'] as num?) ?? 1).toInt(),
      priceKes: double.tryParse('${m['price_kes']}') ?? 0,
      commissionKes: double.tryParse('${m['commission_kes']}') ?? 0,
      deliveryAddress: m['delivery_address'] as String? ?? '',
      deliveryContactName: m['delivery_contact_name'] as String?,
      deliveryContactPhone: m['delivery_contact_phone'] as String?,
      etaMinutes: (m['eta_minutes'] as num?)?.toInt(),
      notes: m['notes'] as String?,
      acknowledgementNote: m['acknowledgement_note'] as String?,
      declineReason: m['decline_reason'] as String?,
      cancelReason: m['cancel_reason'] as String?,
      createdAt: parse(m['created_at']),
      acceptedAt: parse(m['accepted_at']),
      enRouteAt: parse(m['en_route_at']),
      deliveredAt: parse(m['delivered_at']),
      acknowledgedAt: parse(m['acknowledged_at']),
      completedAt: parse(m['completed_at']),
      cancelledAt: parse(m['cancelled_at']),
      supplierId: (supplier?['id'] as num?)?.toInt() ??
          (m['supplier_id'] as num?)?.toInt(),
      supplierName: supplier?['business_name'] as String? ??
          supplierUser?['name'] as String? ??
          '—',
      supplierPhone: supplierUser?['phone'] as String?,
      capacityId: (capacity?['id'] as num?)?.toInt() ??
          (m['capacity_id'] as num?)?.toInt(),
      capacityLabel: capacity?['label'] as String?,
      deliveryLat: (m['delivery_lat'] as num?)?.toDouble(),
      deliveryLng: (m['delivery_lng'] as num?)?.toDouble(),
      areaName: area?['name'] as String?,
      reviewStars: (review?['stars'] as num?)?.toInt(),
      reviewComment: review?['comment'] as String?,
    );
  }
}

/// Response from /api/orders/{id}: the order plus three UI-friendly flags.
class RemoteOrderDetail {
  const RemoteOrderDetail({
    required this.order,
    required this.canAcknowledge,
    required this.canCancel,
    required this.canReview,
  });

  final RemoteOrder order;
  final bool canAcknowledge;
  final bool canCancel;
  final bool canReview;
}

class OrdersApi {
  OrdersApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Map<String, String> _headers(String token, {bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Future<RemoteOrder> placeOrder({
    required String token,
    required int supplierId,
    required int capacityId,
    required String deliveryAddress,
    int quantity = 1,
    double? deliveryLat,
    double? deliveryLng,
    String? deliveryContactName,
    String? deliveryContactPhone,
    String? notes,
    String? promoCode,
  }) async {
    final res = await _client.post(
      _u('/orders'),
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
        if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
      }),
    );
    return _parseOrder(res, extractKey: 'order');
  }

  Future<RemoteOrderDetail> fetchOrder({
    required String token,
    required int orderId,
  }) async {
    final res = await _client.get(
      _u('/orders/$orderId'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return RemoteOrderDetail(
      order: RemoteOrder.fromJson(body['order'] as Map<String, dynamic>),
      canAcknowledge: (body['can_acknowledge'] as bool?) ?? false,
      canCancel: (body['can_cancel'] as bool?) ?? false,
      canReview: (body['can_review'] as bool?) ?? false,
    );
  }

  /// Returns the signed-in consumer's orders (newest first). `activeOnly=true`
  /// filters down to orders not yet in a terminal state.
  Future<List<RemoteOrder>> fetchMyOrders({
    required String token,
    bool activeOnly = false,
    String? status,
  }) async {
    final params = <String, String>{};
    if (activeOnly) params['active'] = '1';
    if (status != null) params['status'] = status;
    final uri = Uri.parse('${Env.apiBaseUrl}/orders')
        .replace(queryParameters: params.isEmpty ? null : params);
    final res = await _client.get(uri, headers: _headers(token, json: false));
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    // Laravel paginator — the orders sit under `data`.
    final list = (body['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(RemoteOrder.fromJson)
        .toList();
    return list;
  }

  Future<RemoteOrder> acknowledge({
    required String token,
    required int orderId,
    String? note,
  }) async {
    final res = await _client.post(
      _u('/orders/$orderId/acknowledge'),
      headers: _headers(token),
      body: jsonEncode({if (note != null && note.isNotEmpty) 'note': note}),
    );
    return _parseOrder(res, extractKey: 'order');
  }

  Future<RemoteOrder> cancel({
    required String token,
    required int orderId,
    String? reason,
  }) async {
    final res = await _client.post(
      _u('/orders/$orderId/cancel'),
      headers: _headers(token),
      body: jsonEncode(
          {if (reason != null && reason.isNotEmpty) 'reason': reason}),
    );
    return _parseOrder(res, extractKey: 'order');
  }

  Future<void> review({
    required String token,
    required int orderId,
    required int stars,
    String? comment,
    List<String>? photoPaths,
  }) async {
    if (photoPaths == null || photoPaths.isEmpty) {
      final res = await _client.post(
        _u('/orders/$orderId/review'),
        headers: _headers(token),
        body: jsonEncode({
          'stars': stars,
          if (comment != null && comment.isNotEmpty) 'comment': comment,
        }),
      );
      _throwIfError(res);
      return;
    }
    final req = http.MultipartRequest('POST', _u('/orders/$orderId/review'))
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token'
      ..fields['stars'] = '$stars';
    if (comment != null && comment.isNotEmpty) req.fields['comment'] = comment;
    for (var i = 0; i < photoPaths.length && i < 3; i++) {
      req.files.add(await http.MultipartFile.fromPath(
        'photos[$i]', photoPaths[i],
      ));
    }
    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    _throwIfError(res);
  }

  void _throwIfError(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
      final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          _firstValidationError(map) ??
          'Request failed (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
  }

  RemoteOrder _parseOrder(http.Response res, {required String extractKey}) {
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final orderJson = body[extractKey] as Map<String, dynamic>;
    return RemoteOrder.fromJson(orderJson);
  }

  String? _firstValidationError(Map<String, dynamic> body) {
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }
    return null;
  }
}
