import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

class EarningPoint {
  const EarningPoint({required this.label, required this.net});
  final String label;
  final double net;
}

class EarningsSummary {
  const EarningsSummary({
    required this.totalGross,
    required this.totalCommission,
    required this.totalDiscount,
    required this.totalNet,
    required this.totalPaidOut,
    required this.pendingPayout,
    required this.daily,
    required this.monthly,
    required this.payouts,
  });

  final double totalGross;
  final double totalCommission;
  final double totalDiscount;
  final double totalNet;
  final double totalPaidOut;
  final double pendingPayout;
  final List<EarningPoint> daily;
  final List<EarningPoint> monthly;
  final List<Map<String, dynamic>> payouts;
}

class EarningsApi {
  EarningsApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Uri _u(String p) => Uri.parse('${Env.apiBaseUrl}$p');

  /// Absolute download URL for the CSV export.
  String exportCsvUrl() => '${Env.apiBaseUrl}/supplier/earnings/export.csv';

  Future<EarningsSummary> fetch({required String token}) async {
    final res = await _client.get(
      _u('/supplier/earnings'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw AuthApiException(
        'Could not load earnings (HTTP ${res.statusCode}).',
        res.statusCode,
      );
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;

    List<EarningPoint> parsePoints(dynamic list, String labelKey) {
      if (list is! List) return const [];
      return list
          .cast<Map<String, dynamic>>()
          .map((m) => EarningPoint(
                label: m[labelKey]?.toString() ?? '',
                net: (double.tryParse('${m['net']}') ?? 0),
              ))
          .toList();
    }

    return EarningsSummary(
      totalGross: (body['total_gross_kes'] as num?)?.toDouble() ?? 0,
      totalCommission:
          (body['total_commission_kes'] as num?)?.toDouble() ?? 0,
      totalDiscount: (body['total_discount_kes'] as num?)?.toDouble() ?? 0,
      totalNet: (body['total_net_kes'] as num?)?.toDouble() ?? 0,
      totalPaidOut: (body['total_paid_out_kes'] as num?)?.toDouble() ?? 0,
      pendingPayout: (body['pending_payout_kes'] as num?)?.toDouble() ?? 0,
      daily: parsePoints(body['daily_last_28'], 'day'),
      monthly: parsePoints(body['monthly_last_12'], 'month'),
      payouts: ((body['payouts'] as List?) ?? const [])
          .cast<Map<String, dynamic>>(),
    );
  }
}
