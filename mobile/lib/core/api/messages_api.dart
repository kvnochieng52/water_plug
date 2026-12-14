import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

class OrderMessage {
  const OrderMessage({
    required this.id,
    required this.orderId,
    required this.senderId,
    required this.senderRole,
    required this.body,
    required this.kind,
    required this.createdAt,
    this.readAt,
  });

  final int id;
  final int orderId;
  final int senderId;
  final String senderRole; // 'consumer' or 'supplier'
  final String body;
  final String kind; // 'canned' or 'custom'
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isCanned => kind == 'canned';

  factory OrderMessage.fromJson(Map<String, dynamic> m) => OrderMessage(
        id: (m['id'] as num).toInt(),
        orderId: (m['order_id'] as num).toInt(),
        senderId: (m['sender_id'] as num).toInt(),
        senderRole: m['sender_role'] as String? ?? 'consumer',
        body: m['body'] as String? ?? '',
        kind: m['kind'] as String? ?? 'custom',
        createdAt: DateTime.tryParse(m['created_at'] as String? ?? '') ??
            DateTime.now(),
        readAt: (m['read_at'] as String?) != null
            ? DateTime.tryParse(m['read_at'] as String)
            : null,
      );
}

class OrderMessagesResult {
  const OrderMessagesResult({
    required this.messages,
    required this.myRole,
    required this.canned,
  });

  final List<OrderMessage> messages;
  final String myRole;
  final List<String> canned;
}

class MessagesApi {
  MessagesApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Map<String, String> _headers(String token, {bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<OrderMessagesResult> fetch({
    required String token,
    required int orderId,
  }) async {
    final res = await _client.get(
      _u('/orders/$orderId/messages'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return OrderMessagesResult(
      messages: (body['data'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(OrderMessage.fromJson)
          .toList(),
      myRole: body['my_role'] as String? ?? 'consumer',
      canned: ((body['canned'] as List?) ?? const [])
          .map((v) => v.toString())
          .toList(),
    );
  }

  Future<OrderMessage> send({
    required String token,
    required int orderId,
    required String body,
    String kind = 'custom',
  }) async {
    final res = await _client.post(
      _u('/orders/$orderId/messages'),
      headers: _headers(token),
      body: jsonEncode({'body': body, 'kind': kind}),
    );
    _throwIfError(res);
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    return OrderMessage.fromJson(map['message'] as Map<String, dynamic>);
  }

  Future<int> unreadCount({
    required String token,
    required int orderId,
  }) async {
    final res = await _client.get(
      _u('/orders/$orderId/messages/unread'),
      headers: _headers(token, json: false),
    );
    _throwIfError(res);
    final map = jsonDecode(res.body) as Map<String, dynamic>;
    return ((map['count'] as num?) ?? 0).toInt();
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
