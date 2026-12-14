import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

/// A supplier card as returned by the public /api/suppliers endpoint.
class RemoteSupplier {
  const RemoteSupplier({
    required this.id,
    required this.businessName,
    this.tagline,
    this.phone,
    this.logoUrl,
    required this.ratingAvg,
    required this.ratingCount,
    required this.completedOrders,
    required this.available,
    this.waterSource,
    this.vehicleType,
    this.minPriceKes,
    this.baseAddress,
    this.baseLat,
    this.baseLng,
    required this.areaNames,
    required this.branches,
    this.createdAt,
    this.isVerified = false,
    this.isOnVacation = false,
    this.isOpenNow = true,
    this.vacationMessage,
    this.openingHoursStart,
    this.openingHoursEnd,
  });

  final int id;
  final String businessName;
  final String? tagline;
  final String? phone;
  final String? logoUrl;
  final double ratingAvg;
  final int ratingCount;
  final int completedOrders;
  final bool available;
  final String? waterSource;
  final String? vehicleType;
  final double? minPriceKes;
  final String? baseAddress;
  final double? baseLat;
  final double? baseLng;
  final List<String> areaNames;
  final List<RemoteBranch> branches;
  final DateTime? createdAt;

  /// Admin has set verified_at.
  final bool isVerified;

  /// Supplier toggled vacation mode. Hides from orders UI.
  final bool isOnVacation;

  /// False when "now" falls outside operating_hours_start/end or it's a day
  /// of the week the supplier doesn't serve.
  final bool isOpenNow;

  final String? vacationMessage;
  final String? openingHoursStart;
  final String? openingHoursEnd;

  factory RemoteSupplier.fromJson(Map<String, dynamic> m) => RemoteSupplier(
        id: (m['id'] as num).toInt(),
        businessName: m['business_name'] as String? ?? '—',
        tagline: m['tagline'] as String?,
        phone: m['phone'] as String?,
        logoUrl: m['logo_url'] as String?,
        ratingAvg: ((m['rating_avg'] as num?) ?? 0).toDouble(),
        ratingCount: ((m['rating_count'] as num?) ?? 0).toInt(),
        completedOrders: ((m['completed_orders'] as num?) ?? 0).toInt(),
        available: (m['available'] as bool?) ?? false,
        waterSource: m['water_source'] as String?,
        vehicleType: m['vehicle_type'] as String?,
        minPriceKes: (m['min_price_kes'] as num?)?.toDouble(),
        baseAddress: m['base_address'] as String?,
        baseLat: (m['base_lat'] as num?)?.toDouble(),
        baseLng: (m['base_lng'] as num?)?.toDouble(),
        areaNames: ((m['areas'] as List?) ?? const [])
            .map((a) => (a as Map)['name'] as String? ?? '')
            .where((s) => s.isNotEmpty)
            .toList(),
        branches: ((m['branches'] as List?) ?? const [])
            .map((b) => RemoteBranch.fromJson(b as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.tryParse(m['created_at'] as String? ?? ''),
        isVerified: (m['is_verified'] as bool?) ?? false,
        isOnVacation: (m['is_on_vacation'] as bool?) ?? false,
        isOpenNow: (m['is_open_now'] as bool?) ?? true,
        vacationMessage: m['vacation_message'] as String?,
        openingHoursStart: m['operating_hours_start'] as String?,
        openingHoursEnd: m['operating_hours_end'] as String?,
      );
}

/// A single "product" (supplier_capacity row) — one capacity offering by one
/// supplier, with its photo, price and description.
class RemoteProduct {
  const RemoteProduct({
    required this.capacityId,
    required this.capacityLabel,
    required this.litres,
    required this.priceKes,
    this.description,
    this.photoUrl,
    this.distanceKm,
    required this.supplierId,
    required this.supplierName,
    this.supplierLogoUrl,
    required this.supplierRating,
    required this.supplierAvailable,
    this.supplierAddress,
  });

  final int capacityId;
  final String capacityLabel;
  final double litres;
  final double priceKes;
  final String? description;
  final String? photoUrl;
  final double? distanceKm;

  final int supplierId;
  final String supplierName;
  final String? supplierLogoUrl;
  final double supplierRating;
  final bool supplierAvailable;
  final String? supplierAddress;

  // --- rating helpers for the upcoming star filter on home ---
  factory RemoteProduct.fromJson(Map<String, dynamic> m) {
    final s = (m['supplier'] as Map).cast<String, dynamic>();
    return RemoteProduct(
      capacityId: ((m['capacity_id'] as num?) ?? 0).toInt(),
      capacityLabel: m['capacity_label'] as String? ?? '—',
      litres: ((m['litres'] as num?) ?? 0).toDouble(),
      priceKes: ((m['price_kes'] as num?) ?? 0).toDouble(),
      description: m['description'] as String?,
      photoUrl: m['photo_url'] as String?,
      distanceKm: (m['distance_km'] as num?)?.toDouble(),
      supplierId: (s['id'] as num).toInt(),
      supplierName: s['business_name'] as String? ?? '—',
      supplierLogoUrl: s['logo_url'] as String?,
      supplierRating: ((s['rating_avg'] as num?) ?? 0).toDouble(),
      supplierAvailable: (s['available'] as bool?) ?? false,
      supplierAddress: s['base_address'] as String?,
    );
  }
}

/// Canonical "500 mL / 5 L / 5,000 L" formatter — anything < 1 L renders as
/// millilitres, whole numbers drop the decimal, otherwise up to 3 dp.
String formatLitres(double l) {
  if (l < 1) {
    final ml = (l * 1000).round();
    return '$ml mL';
  }
  final whole = l.truncateToDouble() == l;
  final n = whole ? l.toInt().toString() : l.toStringAsFixed(3);
  // Thousands separator only for whole numbers so "5,000" but not "1,500.5".
  if (whole) {
    final i = l.toInt();
    final s = i.toString();
    // Insert commas from the right.
    final buf = StringBuffer();
    for (var k = 0; k < s.length; k++) {
      if (k > 0 && (s.length - k) % 3 == 0) buf.write(',');
      buf.write(s[k]);
    }
    return '${buf.toString()} L';
  }
  return '$n L';
}

/// Builds the `/order?…` query string used to launch the Place Order screen
/// from any product card (home rail, all-products grid, search results).
String orderRouteFor(
  RemoteProduct p, {
  String? address,
  double? lat,
  double? lng,
}) {
  final q = <String, String>{
    'supplier': '${p.supplierId}',
    'sname': p.supplierName,
    if (p.supplierLogoUrl != null) 'slogo': p.supplierLogoUrl!,
    'cap': '${p.capacityId}',
    'clabel': p.capacityLabel,
    'litres': '${p.litres}',
    'price': '${p.priceKes}',
    if (p.photoUrl != null) 'photo': p.photoUrl!,
    if (p.description != null) 'desc': p.description!,
    if (address != null && address.isNotEmpty) 'addr': address,
    if (lat != null) 'lat': '$lat',
    if (lng != null) 'lng': '$lng',
  };
  return '/order?${q.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
}

/// Build a reorder route from a past [RemoteOrder]. Returns null if the
/// order is missing the supplier / capacity ids we need to re-place it.
String? reorderRouteFor(dynamic order) {
  final int? supplierId = order.supplierId as int?;
  final int? capacityId = order.capacityId as int?;
  if (supplierId == null || capacityId == null) return null;

  final int quantity =
      (order.quantity as int?) == null || (order.quantity as int) <= 0
          ? 1
          : order.quantity as int;
  final double totalLitres = (order.litres as double?) ?? 0;
  final double totalPrice = (order.priceKes as double?) ?? 0;
  final double unitLitres = totalLitres / quantity;
  final double unitPrice = totalPrice / quantity;

  final q = <String, String>{
    'supplier': '$supplierId',
    'sname': (order.supplierName as String?) ?? 'Supplier',
    'cap': '$capacityId',
    'clabel': (order.capacityLabel as String?) ?? '${unitLitres}L',
    'litres': '$unitLitres',
    'price': '$unitPrice',
    'qty': '$quantity',
    if ((order.deliveryAddress as String?)?.isNotEmpty ?? false)
      'addr': order.deliveryAddress as String,
    if ((order.deliveryLat as double?) != null) 'lat': '${order.deliveryLat}',
    if ((order.deliveryLng as double?) != null) 'lng': '${order.deliveryLng}',
  };
  return '/order?${q.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';
}

class RemoteBranch {
  const RemoteBranch({
    required this.id,
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
  });

  final int id;
  final String label;
  final String address;
  final double lat;
  final double lng;

  factory RemoteBranch.fromJson(Map<String, dynamic> m) => RemoteBranch(
        id: (m['id'] as num).toInt(),
        label: m['label'] as String? ?? 'Branch',
        address: m['address'] as String? ?? '',
        lat: ((m['lat'] as num?) ?? 0).toDouble(),
        lng: ((m['lng'] as num?) ?? 0).toDouble(),
      );
}

/// Public read-only endpoints the consumer home needs.
class DirectoryApi {
  DirectoryApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<RemoteSupplier>> fetchRecentSuppliers({
    int limit = 20,
    double? minRating,
  }) async {
    final params = <String, String>{'limit': '$limit'};
    if (minRating != null) params['min_rating'] = '$minRating';
    final uri =
        Uri.parse('${Env.apiBaseUrl}/suppliers').replace(queryParameters: params);
    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw AuthApiException(
        'Could not load suppliers (HTTP ${res.statusCode}).',
        res.statusCode,
      );
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(RemoteSupplier.fromJson)
        .toList();
  }

  Future<List<RemoteProduct>> fetchRandomProducts({int limit = 20}) async {
    return _fetchProducts({'limit': '$limit'});
  }

  /// Search for products with optional filters. Results are sorted by
  /// distance (nearest first) when lat/lng are provided, otherwise
  /// newest-first.
  Future<List<RemoteProduct>> searchProducts({
    double? litres,
    double? lat,
    double? lng,
    int? supplierId,
    double? priceMin,
    double? priceMax,
    int limit = 40,
  }) async {
    final params = <String, String>{'limit': '$limit'};
    if (litres != null) params['litres'] = '$litres';
    if (lat != null) params['lat'] = '$lat';
    if (lng != null) params['lng'] = '$lng';
    if (supplierId != null) params['supplier_id'] = '$supplierId';
    if (priceMin != null) params['price_min'] = '$priceMin';
    if (priceMax != null) params['price_max'] = '$priceMax';
    return _fetchProducts(params);
  }

  Future<List<RemoteProduct>> _fetchProducts(Map<String, String> params) async {
    final uri = Uri.parse('${Env.apiBaseUrl}/products')
        .replace(queryParameters: params);
    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw AuthApiException(
        'Could not load products (HTTP ${res.statusCode}).',
        res.statusCode,
      );
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(RemoteProduct.fromJson)
        .toList();
  }
}
