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

  /// ⚠️ hr.json-la indha endpoint illa. Backend route confirm pannunga.
  Future<List<Map<String, dynamic>>> fetchAssignmentsForEmployee(
      String employeeId) async {
    final res = await _get('/asset/assign?employeeId=$employeeId');
    return listOf(res).where((r) {
      final emp = r['employeeId'];
      final empId = emp is Map ? (emp['_id'] ?? emp['id']) : emp;
      return empId?.toString() == employeeId;
    }).toList();
  }

  /// GET /asset/:id (hr.json: get_asset_by_id)
  Future<Map<String, dynamic>?> fetchAssetById(String id) async {
    final res = await _get('/asset/$id');
    if (res == null) return null;
    return objectOf(res);
  }
}