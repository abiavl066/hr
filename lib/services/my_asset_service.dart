import 'dart:convert';

import 'package:http/http.dart' as http;

// ── Helpers (earlier response_parser.dart) ──────────────────

List<Map<String, dynamic>> listOf(dynamic res) {
  dynamic raw;
  if (res is List) {
    raw = res;
  } else if (res is Map) {
    final data = res['data'];
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      raw =
          data['assignments'] ??
          data['assets'] ??
          data['items'] ??
          data['docs'] ??
          data['records'] ??
          data['results'] ??
          const [];
    } else {
      raw =
          res['assignments'] ??
          res['assets'] ??
          res['items'] ??
          res['docs'] ??
          res['records'] ??
          const [];
    }
  }
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

Map<String, dynamic> objectOf(dynamic res) {
  if (res is Map) {
    final map = Map<String, dynamic>.from(res);
    final d = map['data'];
    if (d is Map) return Map<String, dynamic>.from(d);
    return map;
  }
  return {};
}

String idOf(Map<String, dynamic> j) => (j['_id'] ?? j['id'] ?? '').toString();

String personNameOf(dynamic raw, {bool isArabic = false}) {
  if (raw is Map) {
    final en = (raw['fullNameEnglish'] ?? raw['name'] ?? raw['username'] ?? '')
        .toString()
        .trim();
    final ar =
        (raw['fullNameArabic'] ??
                raw['fullNameEnglish'] ??
                raw['name'] ??
                raw['username'] ??
                '')
            .toString()
            .trim();
    return isArabic ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar);
  }
  return '';
}

// ── Service ─────────────────────────────────────────────────

class MyAssetService {
  final String baseUrl;
  final String token;

  MyAssetService({required this.baseUrl, required this.token});

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Future<dynamic> _get(String path) async {
    final res = await http.get(Uri.parse('$baseUrl$path'), headers: _headers);
    final body = res.body.isEmpty ? null : jsonDecode(res.body);

    if (res.statusCode == 404) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = body is Map ? body['message']?.toString() : null;
      throw Exception(msg ?? 'Request failed (${res.statusCode})');
    }
    return body;
  }

  /// GET /asset/assign/my-assets
  Future<List<Map<String, dynamic>>> fetchMyAssignments() async {
    final res = await _get('/asset/assign/my-assets');
    return listOf(res);
  }

  /// GET /asset/:id (hr.json: get_asset_by_id)
  Future<Map<String, dynamic>?> fetchAssetById(String id) async {
    final res = await _get('/asset/$id');
    if (res == null) return null;
    return objectOf(res);
  }
}
