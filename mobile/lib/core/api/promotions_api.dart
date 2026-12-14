import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

class Promotion {
  const Promotion({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    this.supplierLogoUrl,
    required this.title,
    this.description,
    this.discountPct,
    this.imageUrl,
    this.expiresAt,
  });

  final int id;
  final int supplierId;
  final String supplierName;
  final String? supplierLogoUrl;
  final String title;
  final String? description;
  final int? discountPct;
  final String? imageUrl;
  final DateTime? expiresAt;

  factory Promotion.fromJson(Map<String, dynamic> m) => Promotion(
        id: (m['id'] as num).toInt(),
        supplierId: (m['supplier_id'] as num).toInt(),
        supplierName: m['supplier_name'] as String? ?? '—',
        supplierLogoUrl: m['supplier_logo'] as String?,
        title: m['title'] as String? ?? '',
        description: m['description'] as String?,
        discountPct: (m['discount_pct'] as num?)?.toInt(),
        imageUrl: m['image_url'] as String?,
        expiresAt: (m['expires_at'] as String?) != null
            ? DateTime.tryParse(m['expires_at'] as String)
            : null,
      );
}

class PromoCheckResult {
  const PromoCheckResult({
    required this.valid,
    this.discountPct,
    this.description,
    this.message,
  });
  final bool valid;
  final int? discountPct;
  final String? description;
  final String? message;
}

class PromotionsApi {
  PromotionsApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  Future<List<Promotion>> fetchActive({int limit = 20}) async {
    final res = await _client.get(_u('/promotions?limit=$limit'));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AuthApiException('Could not load promotions (HTTP ${res.statusCode}).');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(Promotion.fromJson)
        .toList();
  }

  /// Pre-check a code so the UI can preview the discount before submit.
  Future<PromoCheckResult> validateCode(String code) async {
    final res = await _client.post(
      _u('/promotions/validate'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'code': code}),
    );
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    final m = body is Map<String, dynamic> ? body : <String, dynamic>{};
    if ((m['valid'] as bool?) == true) {
      return PromoCheckResult(
        valid: true,
        discountPct: (m['discount_pct'] as num?)?.toInt(),
        description: m['description'] as String?,
      );
    }
    return PromoCheckResult(
      valid: false,
      message: (m['message'] as String?) ?? 'Invalid promo code.',
    );
  }
}
