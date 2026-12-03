import 'dart:convert';

import 'package:http/http.dart' as http;

// ── Helpers (earlier response_parser.dart) ──────────────────

List<Map<String, dynamic>> listOf(dynamic res) {
  final raw = res is List
      ? res
      : (res is Map ? (res['data'] ?? res['items'] ?? const []) : const []);
  return (raw as List).whereType<Map<String, dynamic>>().toList();
}

Map<String, dynamic> objectOf(dynamic res) {
  if (res is Map<String, dynamic>) {
    final d = res['data'];
    return d is Map<String, dynamic> ? d : res;
  }
  return {};
}

String idOf(Map<String, dynamic> j) => (j['_id'] ?? j['id'] ?? '').toString();

String personNameOf(dynamic raw, {bool isArabic = false}) {
  if (raw is Map) {
    final en =
        (raw['fullNameEnglish'] ?? raw['name'] ?? raw['username'] ?? '')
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
