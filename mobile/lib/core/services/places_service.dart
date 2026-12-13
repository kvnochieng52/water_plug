import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// A Google Places autocomplete prediction (just the bits we show + resolve).
class PlacePrediction {
  const PlacePrediction({
    required this.placeId,
    required this.primaryText,
    required this.secondaryText,
    required this.description,
  });

  final String placeId;
  final String primaryText;
  final String secondaryText;
  final String description;
}

class PlaceDetails {
  const PlaceDetails({
    required this.lat,
    required this.lng,
    required this.formattedAddress,
  });

  final double lat;
  final double lng;
  final String formattedAddress;
}

/// Thin wrapper around Google Places Autocomplete + Place Details.
/// Uses the legacy JSON endpoints — they only need the Maps API key to have
/// "Places API" enabled in the Google Cloud console.
class PlacesService {
  PlacesService({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  final String apiKey;
  final http.Client _client;

  /// Token that stays the same across autocomplete calls for one session and
  /// is sent once with the Place Details call — unlocks Google's cheaper
  /// per-session billing. Rotated after each successful Details fetch.
  String _sessionToken = _newToken();

  Future<List<PlacePrediction>> autocomplete(
    String input, {
    String? countryBias,
  }) async {
    if (input.trim().isEmpty) return const [];
    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/autocomplete/json',
      {
        'input': input,
        'key': apiKey,
        'sessiontoken': _sessionToken,
        if (countryBias != null) 'components': 'country:$countryBias',
      },
    );

    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Places autocomplete: HTTP ${res.statusCode}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final status = body['status'] as String? ?? 'UNKNOWN';
    if (status != 'OK' && status != 'ZERO_RESULTS') {
      throw Exception('Places autocomplete: $status (${body['error_message']})');
    }

    final predictions = (body['predictions'] as List? ?? const []);
    return predictions.map((raw) {
      final m = raw as Map<String, dynamic>;
      final structured = m['structured_formatting'] as Map<String, dynamic>?;
      return PlacePrediction(
        placeId: m['place_id'] as String? ?? '',
        primaryText: (structured?['main_text'] as String?) ?? (m['description'] as String? ?? ''),
        secondaryText: (structured?['secondary_text'] as String?) ?? '',
        description: m['description'] as String? ?? '',
      );
    }).where((p) => p.placeId.isNotEmpty).toList();
  }

  Future<PlaceDetails> details(String placeId) async {
    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/details/json',
      {
        'place_id': placeId,
        'fields': 'geometry/location,formatted_address',
        'key': apiKey,
        'sessiontoken': _sessionToken,
      },
    );

    final res = await _client.get(uri);
    if (res.statusCode != 200) {
      throw Exception('Place details: HTTP ${res.statusCode}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final status = body['status'] as String? ?? 'UNKNOWN';
    if (status != 'OK') {
      throw Exception('Place details: $status (${body['error_message']})');
    }
    final result = body['result'] as Map<String, dynamic>;
    final loc = (result['geometry'] as Map<String, dynamic>)['location']
        as Map<String, dynamic>;

    // Rotate the session token so the next lookup starts a fresh session.
    _sessionToken = _newToken();

    return PlaceDetails(
      lat: (loc['lat'] as num).toDouble(),
      lng: (loc['lng'] as num).toDouble(),
      formattedAddress: result['formatted_address'] as String? ?? '',
    );
  }

  static String _newToken() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final rand = now ^ (now >> 17) ^ 0x9E3779B97F4A7C15;
    return rand.toRadixString(36);
  }
}
