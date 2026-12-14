import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_api.dart';

class SupplierApi {
  SupplierApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String path) => Uri.parse('${Env.apiBaseUrl}$path');

  /// Scheme+host origin without the `/api` suffix — used to build absolute
  /// URLs for `/storage/...` files returned by Laravel.
  String get storageBaseUrl {
    final api = Env.apiBaseUrl;
    return api.endsWith('/api')
        ? api.substring(0, api.length - 4)
        : api;
  }

  /// POST /api/supplier/onboarding — save a partial profile update.
  /// Any null/omitted field is left untouched on the server side.
  /// When [logoPath] or [branches] are provided the request is sent as
  /// multipart (matching the register-supplier endpoint's contract).
  Future<Map<String, dynamic>> updateProfile({
    required String token,
    String? businessName,
    String? idNumber,
    String? tagline,
    String? bio,
    List<int>? areaIds,
    Map<int, double>? capacityPrices,
    List<Map<String, dynamic>>? branches,
    String? logoPath,
    String? operatingHoursStart,
    String? operatingHoursEnd,
    bool? operatesSundays,
    bool? onVacation,
    String? vacationUntil,   // ISO yyyy-MM-dd or empty string to clear
    String? vacationMessage, // '' to clear
  }) async {
    final needsMultipart = logoPath != null || branches != null;

    if (!needsMultipart) {
      final payload = <String, dynamic>{};
      if (businessName != null) payload['business_name'] = businessName;
      if (idNumber != null) payload['id_number'] = idNumber;
      if (tagline != null) payload['tagline'] = tagline;
      if (bio != null) payload['bio'] = bio;
      if (areaIds != null) payload['area_ids'] = areaIds;
      if (capacityPrices != null) {
        payload['capacities'] = capacityPrices.entries
            .map((e) => {'capacity_id': e.key, 'price_kes': e.value})
            .toList();
      }
      if (operatingHoursStart != null) {
        payload['operating_hours_start'] =
            operatingHoursStart.isEmpty ? null : operatingHoursStart;
      }
      if (operatingHoursEnd != null) {
        payload['operating_hours_end'] =
            operatingHoursEnd.isEmpty ? null : operatingHoursEnd;
      }
      if (operatesSundays != null) payload['operates_sundays'] = operatesSundays;
      if (onVacation != null) payload['on_vacation'] = onVacation;
      if (vacationUntil != null) {
        payload['vacation_until'] =
            vacationUntil.isEmpty ? null : vacationUntil;
      }
      if (vacationMessage != null) {
        payload['vacation_message'] =
            vacationMessage.isEmpty ? null : vacationMessage;
      }
      final res = await _client.post(
        _u('/supplier/onboarding'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );
      return _parseOrThrow(res);
    }

    final req = http.MultipartRequest('POST', _u('/supplier/onboarding'))
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token';
    if (businessName != null) req.fields['business_name'] = businessName;
    if (idNumber != null) req.fields['id_number'] = idNumber;
    if (tagline != null) req.fields['tagline'] = tagline;
    if (bio != null) req.fields['bio'] = bio;
    if (areaIds != null) {
      for (var i = 0; i < areaIds.length; i++) {
        req.fields['area_ids[$i]'] = '${areaIds[i]}';
      }
    }
    if (capacityPrices != null) {
      var i = 0;
      for (final e in capacityPrices.entries) {
        req.fields['capacities[$i][capacity_id]'] = '${e.key}';
        req.fields['capacities[$i][price_kes]'] = '${e.value}';
        i++;
      }
    }
    if (branches != null) {
      req.fields['branches'] = jsonEncode(branches);
    }
    if (operatingHoursStart != null) {
      req.fields['operating_hours_start'] = operatingHoursStart;
    }
    if (operatingHoursEnd != null) {
      req.fields['operating_hours_end'] = operatingHoursEnd;
    }
    if (operatesSundays != null) {
      req.fields['operates_sundays'] = operatesSundays ? '1' : '0';
    }
    if (onVacation != null) {
      req.fields['on_vacation'] = onVacation ? '1' : '0';
    }
    if (vacationUntil != null) req.fields['vacation_until'] = vacationUntil;
    if (vacationMessage != null) {
      req.fields['vacation_message'] = vacationMessage;
    }
    if (logoPath != null && logoPath.isNotEmpty) {
      req.files.add(await http.MultipartFile.fromPath('logo', logoPath));
    }

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    return _parseOrThrow(res);
  }

  Map<String, dynamic> _parseOrThrow(http.Response res) {
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          _firstValidationError(map) ??
          'Failed to save profile (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
    return body as Map<String, dynamic>;
  }

  /// GET /api/supplier/onboarding — current supplier profile with areas,
  /// capacities, and branches eager-loaded. Used to prefill the edit screen.
  Future<Map<String, dynamic>> fetchProfile({required String token}) async {
    final res = await _client.get(
      _u('/supplier/onboarding'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    return _parseOrThrow(res);
  }

  /// GET /api/areas — area reference list keyed by DB id.
  Future<List<Map<String, dynamic>>> fetchAreas() async {
    final res = await _client.get(_u('/areas'));
    if (res.statusCode != 200) {
      throw AuthApiException('Could not load areas (HTTP ${res.statusCode}).');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  /// GET /api/capacities — capacity reference list keyed by DB id.
  Future<List<Map<String, dynamic>>> fetchCapacities() async {
    final res = await _client.get(_u('/capacities'));
    if (res.statusCode != 200) {
      throw AuthApiException('Could not load capacities (HTTP ${res.statusCode}).');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  /// GET /api/supplier/capacities — returns the signed-in supplier's current
  /// catalog so the manage-products screen can prefill itself.
  Future<List<Map<String, dynamic>>> fetchMyCapacities({
    required String token,
  }) async {
    final res = await _client.get(
      _u('/supplier/capacities'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    if (res.statusCode != 200) {
      final body =
          res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
      final map =
          body is Map<String, dynamic> ? body : const <String, dynamic>{};
      throw AuthApiException(
        (map['message'] as String?) ??
            'Could not load products (HTTP ${res.statusCode}).',
        res.statusCode,
      );
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return (body['data'] as List).cast<Map<String, dynamic>>();
  }

  /// POST /api/supplier/capacities — replaces the supplier's full capacity
  /// list in one call. Supports custom litres (backend upserts the Capacity).
  /// Pass [entries] as a list of maps with keys:
  /// `capacity_id` (int?) | `custom_litres` (int?) | `custom_label` (String?)
  /// `price_kes` (num), `description` (String?), `photo_path` (String?),
  /// `existing_photo` (String?) — opaque server path to keep.
  Future<Map<String, dynamic>> saveCapacities({
    required String token,
    required List<Map<String, dynamic>> entries,
  }) async {
    final req = http.MultipartRequest('POST', _u('/supplier/capacities'))
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer $token';

    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final capId = e['capacity_id'];
      final customL = e['custom_litres'];
      final customLabel = e['custom_label'];
      final price = e['price_kes'];
      final desc = e['description'];
      final photoPath = e['photo_path'] as String?;
      final existingPhoto = e['existing_photo'] as String?;

      if (capId != null) req.fields['entries[$i][capacity_id]'] = '$capId';
      if (customL != null) req.fields['entries[$i][custom_litres]'] = '$customL';
      if (customLabel != null && (customLabel as String).isNotEmpty) {
        req.fields['entries[$i][custom_label]'] = customLabel;
      }
      req.fields['entries[$i][price_kes]'] = '$price';
      if (desc != null && (desc as String).isNotEmpty) {
        req.fields['entries[$i][description]'] = desc;
      }
      if (photoPath != null && photoPath.isNotEmpty) {
        req.files.add(
          await http.MultipartFile.fromPath('entries[$i][photo]', photoPath),
        );
      } else if (existingPhoto != null && existingPhoto.isNotEmpty) {
        // No new upload — ask the backend to keep the previous photo.
        req.fields['entries[$i][existing_photo]'] = existingPhoto;
      }
    }

    final streamed = await req.send();
    final res = await http.Response.fromStream(streamed);
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          _firstValidationError(map) ??
          'Failed to save capacities (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
    return body as Map<String, dynamic>;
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
