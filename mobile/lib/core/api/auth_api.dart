import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/env.dart';
import '../mock/models.dart';

/// Thrown by the auth API when the backend rejects a request. Carries a
/// human-readable message and the HTTP status code.
class AuthApiException implements Exception {
  AuthApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Response from /api/auth/register-supplier (and register-consumer / login).
/// We only need the token + ids here — the UI already builds its local view
/// of the user from the submitted form or the login call.
class AuthResult {
  const AuthResult({
    required this.token,
    required this.remoteUserId,
    this.remoteSupplierId,
    this.role,
    this.name,
  });
  final String token;
  final int remoteUserId;
  final int? remoteSupplierId;
  final String? role;
  final String? name;
}

class AuthApi {
  AuthApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _u(String path) => Uri.parse('${Env.apiBaseUrl}$path');

  Future<AuthResult> registerSupplier({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String businessName,
    required String idNumber,
    required List<SupplierBranch> branches,
    String? logoPath,
  }) async {
    final req = http.MultipartRequest('POST', _u('/auth/register-supplier'))
      ..headers['Accept'] = 'application/json'
      ..fields['name'] = name
      ..fields['email'] = email
      ..fields['phone'] = phone
      ..fields['password'] = password
      ..fields['business_name'] = businessName
      ..fields['id_number'] = idNumber
      ..fields['branches'] = jsonEncode(
        branches
            .map((b) => {
                  'label': b.label,
                  'address': b.address,
                  'lat': b.lat,
                  'lng': b.lng,
                })
            .toList(),
      );

    if (logoPath != null && logoPath.isNotEmpty && File(logoPath).existsSync()) {
      req.files.add(await http.MultipartFile.fromPath('logo', logoPath));
    }

    final streamed = await _client.send(req);
    final res = await http.Response.fromStream(streamed);
    return _parseAuthResponse(res, idKey: 'user');
  }

  Future<AuthResult> registerConsumer({
    required String name,
    required String email,
    required String phone,
    required String password,
    String? referralCode,
  }) async {
    final res = await _client.post(
      _u('/auth/register-consumer'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
        if (referralCode != null && referralCode.isNotEmpty)
          'referral_code': referralCode,
      }),
    );
    return _parseAuthResponse(res, idKey: 'user');
  }

  /// PATCH /api/me — update the signed-in user's name and/or email.
  /// Returns the updated user row as a Map (shape: {id, name, email, phone...}).
  Future<Map<String, dynamic>> updateMe({
    required String token,
    String? name,
    String? email,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (email != null) payload['email'] = email;
    final res = await _client.patch(
      _u('/me'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(payload),
    );
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          _firstValidationError(map) ??
          'Failed to update profile (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
    return (body as Map<String, dynamic>)['user'] as Map<String, dynamic>;
  }

  Future<AuthResult> login({
    required String phone,
    required String password,
  }) async {
    final res = await _client.post(
      _u('/auth/login'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({'phone': phone, 'password': password}),
    );
    return _parseAuthResponse(res, idKey: 'user');
  }

  AuthResult _parseAuthResponse(http.Response res, {required String idKey}) {
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
      final message = (map['message'] as String?) ??
          _firstValidationError(map) ??
          'Request failed (HTTP ${res.statusCode}).';
      throw AuthApiException(message, res.statusCode);
    }
    final map = body as Map<String, dynamic>;
    final token = map['token'] as String?;
    if (token == null) {
      throw AuthApiException('Server did not return a token.', res.statusCode);
    }
    final user = map[idKey] as Map<String, dynamic>?;
    final userId = (user?['id'] as num?)?.toInt() ?? 0;

    // The supplier id lives at the top level on register-supplier and nested
    // under user.supplier on login.
    Map<String, dynamic>? supplier = map['supplier'] as Map<String, dynamic>?;
    supplier ??= user?['supplier'] as Map<String, dynamic>?;
    final supplierId = (supplier?['id'] as num?)?.toInt();

    return AuthResult(
      token: token,
      remoteUserId: userId,
      remoteSupplierId: supplierId,
      role: user?['role'] as String?,
      name: user?['name'] as String?,
    );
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
