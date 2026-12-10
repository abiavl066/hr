import 'dart:async';
import 'dart:convert';
import 'dart:io'
    show File, InternetAddressType, NetworkInterface, Platform, SocketException;

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, debugPrint;
import 'package:http/http.dart' as http;

import '../models/auth_models.dart';

class AuthException implements Exception {
  final String message;
  final int? statusCode;

  const AuthException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ClientTelemetry {
  final String device;
  final String browser;
  final String ip;

  const ClientTelemetry({
    required this.device,
    required this.browser,
    required this.ip,
  });
}

class LogoutResponse {
  final bool success;
  final String message;
  final int? revokedSessions;

  const LogoutResponse({
    required this.success,
    required this.message,
    this.revokedSessions,
  });

  factory LogoutResponse.fromJson(Map<String, dynamic> json) {
    return LogoutResponse(
      success: json['success'] == true,
      message: (json['message'] ?? '').toString(),
      revokedSessions: (json['revokedSessions'] as num?)?.toInt(),
    );
  }
}

class ChangePasswordResponse {
  final bool success;
  final String message;

  const ChangePasswordResponse({required this.success, required this.message});

  factory ChangePasswordResponse.fromJson(Map<String, dynamic> json) {
    final rawMsg = json['message'];
    final msg = rawMsg is List
        ? rawMsg.map((e) => e.toString()).join('\n')
        : (rawMsg ?? '').toString();
    return ChangePasswordResponse(
      success: json['success'] != false,
      message: msg,
    );
  }
}

class DashboardCounts {
  final int? employees;
  final int? branches;
  final int? departments;
  final int? positions;

  const DashboardCounts({
    this.employees,
    this.branches,
    this.departments,
    this.positions,
  });
}

class AuthService {
  static const String baseUrl = 'https://hr-api.systemstag.com';
  static const String loginEndpoint = '$baseUrl/auth/login';

  final http.Client _client;

  AuthService({http.Client? client}) : _client = client ?? http.Client();

  /// Dynamically resolves the current device OS, runtime client, and local IP address.
  Future<ClientTelemetry> resolveTelemetry() async {
    String deviceName = defaultTargetPlatform.name;
    String clientName = 'Flutter App';
    String ipAddress = '';

    if (!kIsWeb) {
      try {
        final os = Platform.operatingSystem;
        final ver = Platform.operatingSystemVersion;
        deviceName = '$os ($ver)';
        clientName = 'Jcop360 Flutter/${Platform.version.split(" ").first}';
      } catch (_) {}

      try {
        final interfaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLinkLocal: false,
        );
        for (final interface in interfaces) {
          for (final addr in interface.addresses) {
            if (!addr.isLoopback && addr.address.isNotEmpty) {
              ipAddress = addr.address;
              break;
            }
          }
          if (ipAddress.isNotEmpty) break;
        }
      } catch (_) {}
    } else {
      deviceName = '${defaultTargetPlatform.name} Web';
      clientName = 'Flutter Web Client';
    }

    return ClientTelemetry(
      device: deviceName,
      browser: clientName,
      ip: ipAddress,
    );
  }

  Future<LoginResponse> login(LoginRequest request) async {
    final uri = Uri.parse(loginEndpoint);
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final loginResponse = LoginResponse.fromJson(decoded);
        if (!loginResponse.success && decoded.containsKey('success')) {
          throw AuthException(
            loginResponse.message.isNotEmpty
                ? loginResponse.message
                : 'Authentication failed. Please check your credentials.',
            statusCode: response.statusCode,
          );
        }
        return loginResponse;
      } else {
        final serverMsg =
            decoded['message'] ??
            decoded['error'] ??
            'Server returned HTTP ${response.statusCode}';
        throw AuthException(
          serverMsg.toString(),
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'Connection to hr-api.systemstag.com timed out. Please verify your internet connection.',
      );
    } on FormatException catch (e) {
      debugPrint('Login FormatException: $e');
      throw const AuthException(
        'Received an unexpected response format from the server.',
      );
    } on SocketException catch (e) {
      debugPrint('Login SocketException: $e');
      throw const AuthException(
        'Unable to reach $baseUrl. Please check your internet connection.',
      );
    } on http.ClientException catch (e) {
      debugPrint('Login ClientException: $e');
      throw AuthException(
        'Unable to reach $baseUrl (${e.message}). Please check your network connection.',
      );
    } catch (e, st) {
      debugPrint('Login unexpected error (${e.runtimeType}): $e\n$st');
      throw AuthException(
        'Login failed while processing server response (${e.runtimeType}): $e',
      );
    }
  }

  /// Calls POST {{url}}/auth/{userId}/logout-all with body {"refreshToken": accessToken}
  Future<LogoutResponse> logoutAll({
    required String userId,
    required String accessToken,
    String? refreshToken,
  }) async {
    final uri = Uri.parse('$baseUrl/auth/$userId/logout-all');
    final tokenValue = accessToken.isNotEmpty
        ? accessToken
        : (refreshToken ?? '');

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (accessToken.isNotEmpty) 'Authorization': 'Bearer $accessToken',
    };

    try {
      var response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode({'refreshToken': tokenValue}),
          )
          .timeout(const Duration(seconds: 15));

      // If server expects the refreshToken value when accessToken was sent, retry with refreshToken
      if (response.statusCode >= 400 &&
          refreshToken != null &&
          refreshToken.isNotEmpty &&
          refreshToken != tokenValue) {
        response = await _client
            .post(
              uri,
              headers: headers,
              body: jsonEncode({'refreshToken': refreshToken}),
            )
            .timeout(const Duration(seconds: 15));
      }

      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          return LogoutResponse.fromJson(raw);
        }
      }

      return LogoutResponse(
        success: response.statusCode >= 200 && response.statusCode < 300,
        message: '',
      );
    } catch (e) {
      throw AuthException('Logout request failed: $e');
    }
  }

  /// Calls PATCH {{url}}/users/change-password with Bearer token
  Future<ChangePasswordResponse> changePassword({
    required String accessToken,
    required String currentPassword,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$baseUrl/users/change-password');
    try {
      final response = await _client
          .patch(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }

      String extractMessage(Map<String, dynamic> data, String fallback) {
        final rawMsg = data['message'];
        if (rawMsg is List && rawMsg.isNotEmpty) {
          return rawMsg
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .join('\n');
        }
        if (rawMsg != null && rawMsg.toString().trim().isNotEmpty) {
          return rawMsg.toString().trim();
        }
        final err = data['error'];
        if (err != null && err.toString().trim().isNotEmpty) {
          return err.toString().trim();
        }
        return fallback;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final result = ChangePasswordResponse.fromJson(decoded);
        if (!result.success) {
          throw AuthException(
            extractMessage(
              decoded,
              'Unable to change your password. Please try again.',
            ),
            statusCode: response.statusCode,
          );
        }
        return ChangePasswordResponse(
          success: true,
          message: result.message.isNotEmpty
              ? result.message
              : 'Password changed successfully. Please login again.',
        );
      } else {
        throw AuthException(
          extractMessage(
            decoded,
            'Unable to change password (HTTP ${response.statusCode}).',
          ),
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Please check your internet connection and try again.',
      );
    } on SocketException {
      throw const AuthException(
        'Unable to reach the server. Please check your internet connection.',
      );
    } on http.ClientException catch (e) {
      throw AuthException(
        'Network error while updating password (${e.message}). Please try again.',
      );
    } on FormatException {
      throw const AuthException(
        'Received an unexpected response from the server. Please try again.',
      );
    } catch (e, st) {
      debugPrint(
        'Change password unexpected error (${e.runtimeType}): $e\n$st',
      );
      throw AuthException(
        'Something went wrong while updating your password. Please try again.',
      );
    }
  }

  /// Extracts the reset token from a full reset URL (e.g.
  /// `http://undefined/pages/auth/reset-password/3e4c...%3Ab326...%3A171f...`)
  /// or a raw token string, and URL-decodes percent-encoded characters like `%3A` -> `:`.
  static String extractAndDecodeResetToken(String rawInput) {
    var value = rawInput.trim();
    if (value.isEmpty) return '';

    // Remove surrounding quotes or whitespace if pasted from JSON/email
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))) {
      value = value.substring(1, value.length - 1).trim();
    }

    // Extract path segment after `/reset-password/` if a full URL or path was pasted
    const marker = '/reset-password/';
    final markerIdx = value.toLowerCase().indexOf(marker);
    if (markerIdx != -1) {
      value = value.substring(markerIdx + marker.length);
    } else if (value.contains('token=')) {
      final parsed = Uri.tryParse(value);
      final qToken = parsed?.queryParameters['token'];
      if (qToken != null && qToken.trim().isNotEmpty) {
        value = qToken.trim();
      }
    }

    // Strip any trailing query string, hash fragment, or trailing slash
    final qIdx = value.indexOf('?');
    if (qIdx != -1) value = value.substring(0, qIdx);
    final hashIdx = value.indexOf('#');
    if (hashIdx != -1) value = value.substring(0, hashIdx);
    value = value.replaceAll(RegExp(r'/+$'), '').trim();

    // URL-decode (e.g., %3A -> :, including double-encoded %253A) safely
    for (int i = 0; i < 2; i++) {
      if (!value.contains('%')) break;
      try {
        final decoded = Uri.decodeComponent(value);
        if (decoded == value) break;
        value = decoded;
      } catch (_) {
        value = value.replaceAll('%3A', ':').replaceAll('%3a', ':');
        break;
      }
    }

    return value.trim();
  }

  String _extractApiMessage(Map<String, dynamic> data, String fallback) {
    final rawMsg = data['message'];
    if (rawMsg is List && rawMsg.isNotEmpty) {
      return rawMsg
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .join('\n');
    }
    if (rawMsg != null && rawMsg.toString().trim().isNotEmpty) {
      return rawMsg.toString().trim();
    }
    final err = data['error'];
    if (err != null && err.toString().trim().isNotEmpty) {
      return err.toString().trim();
    }
    return fallback;
  }

  /// Calls POST {{url}}/auth/forgot-password with body {"email": email}
  Future<ChangePasswordResponse> forgotPassword({required String email}) async {
    final uri = Uri.parse('$baseUrl/auth/forgot-password');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'email': email.trim()}),
          )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ChangePasswordResponse(
          success: true,
          message: _extractApiMessage(decoded, 'Reset link sent to your email'),
        );
      } else {
        throw AuthException(
          _extractApiMessage(
            decoded,
            'Unable to send reset link (HTTP ${response.statusCode}).',
          ),
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Please check your internet connection and try again.',
      );
    } on SocketException {
      throw const AuthException(
        'Unable to reach the server. Please check your internet connection.',
      );
    } on http.ClientException catch (e) {
      throw AuthException(
        'Network error while sending reset link (${e.message}). Please try again.',
      );
    } on FormatException {
      throw const AuthException(
        'Received an unexpected response from the server. Please try again.',
      );
    } catch (e, st) {
      debugPrint(
        'Forgot password unexpected error (${e.runtimeType}): $e\n$st',
      );
      throw const AuthException(
        'Something went wrong while requesting the reset link. Please try again.',
      );
    }
  }

  /// Calls POST {{url}}/auth/reset-password with body {"token": decodedToken, "newPassword": newPassword}
  Future<ChangePasswordResponse> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final decodedToken = extractAndDecodeResetToken(token);
    if (decodedToken.isEmpty) {
      throw const AuthException(
        'Reset token is missing or invalid. Please paste the reset link or token from your email.',
      );
    }

    final uri = Uri.parse('$baseUrl/auth/reset-password');
    try {
      final response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'token': decodedToken,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic> decoded = {};
      if (response.body.isNotEmpty) {
        final raw = jsonDecode(response.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final result = ChangePasswordResponse.fromJson(decoded);
        if (!result.success) {
          throw AuthException(
            _extractApiMessage(
              decoded,
              'Unable to reset your password. Please request a new reset link.',
            ),
            statusCode: response.statusCode,
          );
        }
        return ChangePasswordResponse(
          success: true,
          message: result.message.isNotEmpty ? result.message : 'Password reset successfully. You can now sign in with your new password.',
        );
      } else {
        throw AuthException(
          _extractApiMessage(
            decoded,
            'Unable to reset password (HTTP ${response.statusCode}).',
          ),
          statusCode: response.statusCode,
        );
      }
    } on AuthException {
      rethrow;
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Please check your internet connection and try again.',
      );
    } on SocketException {
      throw const AuthException(
        'Unable to reach the server. Please check your internet connection.',
      );
    } on http.ClientException catch (e) {
      throw AuthException(
        'Network error while resetting password (${e.message}). Please try again.',
      );
    } on FormatException {
      throw const AuthException(
        'Received an unexpected response from the server. Please try again.',
      );
    } catch (e, st) {
      debugPrint('Reset password unexpected error (${e.runtimeType}): $e\n$st');
      throw const AuthException(
        'Something went wrong while resetting your password. Please try again.',
      );
    }
  }

  Future<int?> _fetchSingleCount(String path, String accessToken) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = response.body.trim();
        final directInt = int.tryParse(body);
        if (directInt != null) return directInt;

        final decoded = jsonDecode(body);
        if (decoded is num) return decoded.toInt();
        if (decoded is String) {
          final parsed = int.tryParse(decoded);
          if (parsed != null) return parsed;
        }
        if (decoded is Map<String, dynamic>) {
          for (final key in [
            'count',
            'total',
            'data',
            'value',
            'result',
            'counts',
          ]) {
            final v = decoded[key];
            if (v is num) return v.toInt();
            if (v is String) {
              final parsed = int.tryParse(v);
              if (parsed != null) return parsed;
            }
            if (v is Map<String, dynamic>) {
              for (final subKey in [
                'count',
                'total',
                'value',
                'totalEmployees',
                'totalBranches',
                'totalDepartments',
                'totalPositions',
              ]) {
                final subVal = v[subKey];
                if (subVal is num) return subVal.toInt();
                if (subVal is String) {
                  final parsed = int.tryParse(subVal);
                  if (parsed != null) return parsed;
                }
              }
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches live counts from the 4 dashboard endpoints in parallel:
  /// - GET /employees/count-employees (returns 54)
  /// - GET /branches/count-branches (returns 5)
  /// - GET /departments/count-departments (returns 6)
  /// - GET /positions/count-positions (returns 9)
  Future<DashboardCounts> fetchDashboardCounts({
    required String accessToken,
  }) async {
    final results = await Future.wait<int?>([
      _fetchSingleCount('/employees/count-employees', accessToken),
      _fetchSingleCount('/branches/count-branches', accessToken),
      _fetchSingleCount('/departments/count-departments', accessToken),
      _fetchSingleCount('/positions/count-positions', accessToken),
    ]);

    return DashboardCounts(
      employees: results[0],
      branches: results[1],
      departments: results[2],
      positions: results[3],
    );
  }

  /// Fetches comprehensive employee details by employee ID:
  /// GET /employees/{employeeId}
  Future<EmployeeDetails?> fetchEmployeeById(
    String employeeId, {
    required String accessToken,
  }) async {
    if (employeeId.trim().isEmpty) return null;
    final uri = Uri.parse('$baseUrl/employees/${employeeId.trim()}');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is Map<String, dynamic>) {
            return EmployeeDetails.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return EmployeeDetails.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated company employees list:
  /// GET /employees?page=1&limit=100
  Future<EmployeesListResponse> fetchEmployeesList({
    required String accessToken,
    int page = 1,
    int limit = 100,
  }) async {
    final uri = Uri.parse('$baseUrl/employees?page=$page&limit=$limit');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return EmployeesListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const EmployeesListResponse();
  }

  /// Fetches workforce country distribution:
  /// GET /employees/country-distribution?companyId={companyId}
  Future<CountryDistributionResponse?> fetchCountryDistribution({
    required String companyId,
    required String accessToken,
  }) async {
    final cId = companyId.trim();
    final query = cId.isNotEmpty ? '?companyId=$cId' : '';
    final uri = Uri.parse('$baseUrl/employees/country-distribution$query');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return CountryDistributionResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Calculates / fetches employee profile completeness:
  /// POST /employees/{employeeId}/profile-completeness?companyId={companyId}
  Future<ProfileCompletenessResponse?> fetchProfileCompleteness({
    required String employeeId,
    required String companyId,
    required String accessToken,
  }) async {
    final eId = employeeId.trim();
    if (eId.isEmpty) return null;
    final cId = companyId.trim();
    final query = cId.isNotEmpty ? '?companyId=$cId' : '';
    final uri = Uri.parse('$baseUrl/employees/$eId/profile-completeness$query');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return ProfileCompletenessResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated or filtered list of companies:
  /// GET /companies?page={page}&limit={limit}&country={country}&city={city}&status={status}&order={order}&sortBy={sortBy}
  Future<CompaniesListResponse?> fetchCompanies({
    int page = 1,
    int limit = 10,
    String? country,
    String? city,
    String? status,
    String? order,
    String? sortBy,
    required String accessToken,
  }) async {
    final queryParams = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (country != null && country.trim().isNotEmpty)
        'country': country.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
    };
    final uri = Uri.parse('$baseUrl/companies')
        .replace(queryParameters: queryParams);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return CompaniesListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches single company details by ID:
  /// GET /companies/{companyId}
  Future<CompanyDetails?> fetchCompanyById(
    String companyId, {
    required String accessToken,
  }) async {
    final cId = companyId.trim();
    if (cId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/companies/$cId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return CompanyDetails.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return CompanyDetails.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated branches list or searches branches:
  /// GET /branches?page={page}&limit={limit}&search={search}...
  Future<BranchesListResponse> fetchBranches({
    int page = 1,
    int limit = 10,
    String? search,
    String? companyId,
    String? managerId,
    String? country,
    String? city,
    String? email,
    String? status,
    String? sortBy,
    String? order,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (companyId != null && companyId.trim().isNotEmpty)
        'companyId': companyId.trim(),
      if (managerId != null && managerId.trim().isNotEmpty)
        'managerId': managerId.trim(),
      if (country != null && country.trim().isNotEmpty)
        'country': country.trim(),
      if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
      if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
    };

    final uri = Uri.parse('$baseUrl/branches').replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return BranchesListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const BranchesListResponse(success: false);
  }

  /// Fetches single branch details by ID:
  /// GET /branches/{branchId}
  Future<BranchDetails?> fetchBranchById(
    String branchId, {
    required String accessToken,
  }) async {
    final bId = branchId.trim();
    if (bId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/branches/$bId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return BranchDetails.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return BranchDetails.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated departments list or searches departments:
  /// GET /departments?page={page}&limit={limit}&search={search}&companyId={companyId}...
  Future<DepartmentsListResponse> fetchDepartments({
    int page = 1,
    int limit = 10,
    String? search,
    String? companyId,
    String? branchId,
    String? managerId,
    String? status,
    String? sortBy,
    String? order,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (companyId != null && companyId.trim().isNotEmpty)
        'companyId': companyId.trim(),
      if (branchId != null && branchId.trim().isNotEmpty)
        'branchId': branchId.trim(),
      if (managerId != null && managerId.trim().isNotEmpty)
        'managerId': managerId.trim(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
      if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
    };

    final uri = Uri.parse('$baseUrl/departments')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return DepartmentsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const DepartmentsListResponse(success: false);
  }

  /// Fetches single department details by ID:
  /// GET /departments/{departmentId}
  Future<DepartmentInfo?> fetchDepartmentById(
    String departmentId, {
    required String accessToken,
  }) async {
    final dId = departmentId.trim();
    if (dId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/departments/$dId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return DepartmentInfo.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return DepartmentInfo.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated positions list or searches positions:
  /// GET /positions?page={page}&limit={limit}&search={search}&companyId={companyId}...
  Future<PositionsListResponse> fetchPositions({
    int page = 1,
    int limit = 10,
    String? search,
    String? companyId,
    String? branchId,
    String? departmentId,
    String? grade,
    String? status,
    String? sortBy,
    String? order,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (companyId != null && companyId.trim().isNotEmpty)
        'companyId': companyId.trim(),
      if (branchId != null && branchId.trim().isNotEmpty)
        'branchId': branchId.trim(),
      if (departmentId != null && departmentId.trim().isNotEmpty)
        'departmentId': departmentId.trim(),
      if (grade != null && grade.trim().isNotEmpty) 'grade': grade.trim(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
      if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
    };

    final uri = Uri.parse('$baseUrl/positions').replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return PositionsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const PositionsListResponse(success: false);
  }

  /// Fetches single position details by ID:
  /// GET /positions/{positionId}
  Future<PositionInfo?> fetchPositionById(
    String positionId, {
    required String accessToken,
  }) async {
    final pId = positionId.trim();
    if (pId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/positions/$pId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return PositionInfo.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return PositionInfo.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated shifts list or searches shifts:
  /// GET /shifts?page={page}&limit={limit}&search={search}&isNightShift={bool}&status={status}...
  Future<ShiftsListResponse> fetchShifts({
    int page = 1,
    int limit = 10,
    String? search,
    String? companyId,
    bool? isNightShift,
    bool? isRemotely,
    String? status,
    String? sortBy,
    String? order,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      // Note: companyId query param returns empty [] on live backend due to schema population; omitted to return full company shifts
      if (isNightShift != null) 'isNightShift': isNightShift.toString(),
      if (isRemotely != null) 'isRemotly': isRemotely.toString(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
      if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
      if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
    };

    final uri = Uri.parse('$baseUrl/shifts').replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return ShiftsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const ShiftsListResponse(
      success: false,
      message: 'Failed to fetch shifts',
    );
  }

  /// Fetches a single shift by ID:
  /// GET /shifts/:id
  Future<ShiftDetails?> fetchShiftById({
    required String shiftId,
    required String accessToken,
  }) async {
    final sId = shiftId.trim();
    if (sId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/shifts/$sId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return ShiftDetails.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return ShiftDetails.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Registers / Adds a new employee:
  /// POST /employees
  Future<CreateEmployeeResult> createEmployee(
    Map<String, dynamic> data, {
    required String accessToken,
  }) async {
    final uri = Uri.parse('$baseUrl/employees');
    try {
      debugPrint('[AuthService] POST $uri payload: ${jsonEncode(data)}');
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 20));

      final bodyStr = response.body;
      debugPrint(
        '[AuthService] POST $uri response (${response.statusCode}): $bodyStr',
      );
      dynamic decoded;
      try {
        decoded = jsonDecode(bodyStr);
      } catch (_) {
        decoded = null;
      }

      final isStatusSuccess =
          response.statusCode >= 200 && response.statusCode < 300;

      if (decoded is Map<String, dynamic>) {
        final successField = decoded['success'];
        final isSuccess =
            isStatusSuccess && (successField == null || successField == true);

        EmployeeDetails? emp;
        if (decoded['data'] is Map<String, dynamic>) {
          emp = EmployeeDetails.fromJson(
            decoded['data'] as Map<String, dynamic>,
          );
        } else if (decoded['employee'] is Map<String, dynamic>) {
          emp = EmployeeDetails.fromJson(
            decoded['employee'] as Map<String, dynamic>,
          );
        } else if (isSuccess && decoded.containsKey('employeeNumber')) {
          emp = EmployeeDetails.fromJson(decoded);
        }

        String msg = (decoded['message'] ?? decoded['error'] ?? '').toString();
        if (msg.isEmpty && decoded['errors'] != null) {
          msg = decoded['errors'].toString();
        }
        if (msg.isEmpty || msg.toLowerCase() == 'internal server error') {
          if (decoded['detail'] != null) {
            msg = decoded['detail'].toString();
          } else if (response.statusCode == 500) {
            msg = 'Server Error (500): Check if employee number or email already exists, or position ID is valid.';
          }
        }
        if (msg.isEmpty) {
          msg = isSuccess
              ? 'Employee created successfully'
              : 'Failed to create employee (Code ${response.statusCode})';
        }

        return CreateEmployeeResult(
          success: isSuccess,
          message: msg,
          statusCode: response.statusCode,
          employee: emp,
          raw: decoded,
        );
      }

      return CreateEmployeeResult(
        success: isStatusSuccess,
        message: isStatusSuccess
            ? 'Employee created'
            : 'Request failed with status ${response.statusCode}: $bodyStr',
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('[AuthService] createEmployee network exception: $e');
      return CreateEmployeeResult(
        success: false,
        message: 'Network error creating employee: $e',
        statusCode: 500,
      );
    }
  }

  // ─── ATTENDANCE & TIME TRACKING ENDPOINTS ─────────────────────────────────────

  /// Fetches paginated attendance list or searches attendance records:
  /// GET /attendance?page=...&limit=...&date=...&fromDate=...&toDate=...&employeeId=...
  Future<AttendanceListResponse> fetchAttendanceList({
    int page = 1,
    int limit = 20,
    String? date,
    String? fromDate,
    String? toDate,
    String? employeeId,
    String? companyId,
    String? branchId,
    String? departmentId,
    String? shiftId,
    String? approvedBy,
    String? attendanceStatus,
    String? device,
    String? ipAddress,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (date != null && date.trim().isNotEmpty) 'date': date.trim(),
      if (fromDate != null && fromDate.trim().isNotEmpty)
        'fromDate': fromDate.trim(),
      if (toDate != null && toDate.trim().isNotEmpty) 'toDate': toDate.trim(),
      if (employeeId != null && employeeId.trim().isNotEmpty)
        'employeeId': employeeId.trim(),
      if (companyId != null && companyId.trim().isNotEmpty)
        'companyId': companyId.trim(),
      if (branchId != null && branchId.trim().isNotEmpty)
        'branchId': branchId.trim(),
      if (departmentId != null && departmentId.trim().isNotEmpty)
        'departmentId': departmentId.trim(),
      if (shiftId != null && shiftId.trim().isNotEmpty)
        'shiftId': shiftId.trim(),
      if (approvedBy != null && approvedBy.trim().isNotEmpty)
        'approvedBy': approvedBy.trim(),
      if (attendanceStatus != null && attendanceStatus.trim().isNotEmpty)
        'attendanceStatus': attendanceStatus.trim(),
      if (device != null && device.trim().isNotEmpty) 'device': device.trim(),
      if (ipAddress != null && ipAddress.trim().isNotEmpty)
        'ipAddress': ipAddress.trim(),
    };

    final uri = Uri.parse('$baseUrl/attendance')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return AttendanceListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const AttendanceListResponse(success: false);
  }

  /// Fetches attendance by ID:
  /// GET /attendance/{attendanceId}
  Future<AttendanceRecord?> fetchAttendanceById(
    String attendanceId, {
    required String accessToken,
  }) async {
    final aId = attendanceId.trim();
    if (aId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/attendance/$aId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return AttendanceRecord.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return AttendanceRecord.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Records attendance check-in:
  /// POST /attendance
  Future<AttendanceActionResult> recordCheckIn(
    Map<String, dynamic> data, {
    required String accessToken,
  }) async {
    final uri = Uri.parse('$baseUrl/attendance');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body);
      final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
      final msg = decoded is Map<String, dynamic>
          ? (decoded['message'] ??
                    (isSuccess
                        ? 'Checked in successfully'
                        : 'Failed to check in'))
                .toString()
          : (isSuccess ? 'Checked in successfully' : 'Failed to check in');

      AttendanceRecord? rec;
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('data') &&
            decoded['data'] is Map<String, dynamic>) {
          rec = AttendanceRecord.fromJson(
            decoded['data'] as Map<String, dynamic>,
          );
        } else if (decoded.containsKey('_id')) {
          rec = AttendanceRecord.fromJson(decoded);
        }
      }

      return AttendanceActionResult(
        success: isSuccess,
        message: msg,
        statusCode: response.statusCode,
        record: rec,
        raw: decoded is Map<String, dynamic> ? decoded : {},
      );
    } catch (e) {
      return AttendanceActionResult(
        success: false,
        message: e.toString(),
        statusCode: 500,
      );
    }
  }

  /// Records attendance check-out:
  /// PATCH /attendance/{attendanceId}/check-out
  Future<AttendanceActionResult> recordCheckOut(
    String attendanceId,
    Map<String, dynamic> data, {
    required String accessToken,
  }) async {
    final aId = attendanceId.trim();
    if (aId.isEmpty) {
      return const AttendanceActionResult(
        success: false,
        message: 'Invalid attendance ID',
        statusCode: 400,
      );
    }
    final uri = Uri.parse('$baseUrl/attendance/$aId/check-out');
    try {
      final response = await _client
          .patch(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 15));

      final decoded = jsonDecode(response.body);
      final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
      final msg = decoded is Map<String, dynamic>
          ? (decoded['message'] ??
                    (isSuccess
                        ? 'Checked out successfully'
                        : 'Failed to check out'))
                .toString()
          : (isSuccess ? 'Checked out successfully' : 'Failed to check out');

      AttendanceRecord? rec;
      if (decoded is Map<String, dynamic>) {
        if (decoded.containsKey('data') &&
            decoded['data'] is Map<String, dynamic>) {
          rec = AttendanceRecord.fromJson(
            decoded['data'] as Map<String, dynamic>,
          );
        } else if (decoded.containsKey('_id')) {
          rec = AttendanceRecord.fromJson(decoded);
        }
      }

      return AttendanceActionResult(
        success: isSuccess,
        message: msg,
        statusCode: response.statusCode,
        record: rec,
        raw: decoded is Map<String, dynamic> ? decoded : {},
      );
    } catch (e) {
      return AttendanceActionResult(
        success: false,
        message: e.toString(),
        statusCode: 500,
      );
    }
  }

  /// Fetches attendance analytics summary:
  /// GET /attendance/analytics?companyId=...&startDate=...&endDate=...
  Future<AttendanceAnalyticsResponse> fetchAttendanceAnalytics({
    required String companyId,
    String? startDate,
    String? endDate,
    String? employeeId,
    String? branchId,
    String? departmentId,
    String? shiftId,
    String? attendanceStatus,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'companyId': companyId.trim(),
      if (startDate != null && startDate.trim().isNotEmpty)
        'startDate': startDate.trim(),
      if (endDate != null && endDate.trim().isNotEmpty)
        'endDate': endDate.trim(),
      if (employeeId != null && employeeId.trim().isNotEmpty)
        'employeeId': employeeId.trim(),
      if (branchId != null && branchId.trim().isNotEmpty)
        'branchId': branchId.trim(),
      if (departmentId != null && departmentId.trim().isNotEmpty)
        'departmentId': departmentId.trim(),
      if (shiftId != null && shiftId.trim().isNotEmpty)
        'shiftId': shiftId.trim(),
      if (attendanceStatus != null && attendanceStatus.trim().isNotEmpty)
        'attendanceStatus': attendanceStatus.trim(),
    };

    final uri = Uri.parse('$baseUrl/attendance/analytics')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return AttendanceAnalyticsResponse.fromJson(decoded);
        }
      }
    } catch (_) {}
    return const AttendanceAnalyticsResponse(success: false);
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // LEAVE MANAGEMENT APIS (LEAVE TYPES, BALANCES, REQUESTS)
  // ─────────────────────────────────────────────────────────────────────────────

  /// Fetches paginated leave types list:
  /// GET /leave-types?page={page}&limit={limit}&search={search}&isPaid={bool}...
  Future<LeaveTypesListResponse> fetchLeaveTypes({
    int page = 1,
    int limit = 50,
    String? search,
    String? companyId,
    bool? isPaid,
    String? status,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (companyId != null && companyId.trim().isNotEmpty)
        'companyId': companyId.trim(),
      if (isPaid != null) 'isPaid': isPaid.toString(),
      if (status != null && status.trim().isNotEmpty) 'status': status.trim(),
    };

    final uri = Uri.parse('$baseUrl/leave-types')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final res = LeaveTypesListResponse.fromJson(decoded);
          if (res.data.isNotEmpty || (companyId == null && status == null)) {
            return res;
          }
        }
      }
    } catch (_) {}

    // Fallback if companyId or filters resulted in empty/non-200 response
    if (companyId != null || status != null) {
      try {
        final fallbackUri = Uri.parse('$baseUrl/leave-types?page=1&limit=50');
        final response = await _client
            .get(
              fallbackUri,
              headers: {
                'Accept': 'application/json',
                if (accessToken.isNotEmpty)
                  'Authorization': 'Bearer $accessToken',
              },
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            return LeaveTypesListResponse.fromJson(decoded);
          }
        }
      } catch (_) {}
    }

    return const LeaveTypesListResponse(success: false);
  }

  /// Fetches single leave type details by ID:
  /// GET /leave-types/:id
  Future<LeaveType?> fetchLeaveTypeById({
    required String leaveTypeId,
    required String accessToken,
  }) async {
    final ltId = leaveTypeId.trim();
    if (ltId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/leave-types/$ltId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return LeaveType.fromJson(decoded['data'] as Map<String, dynamic>);
          }
          return LeaveType.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated leave balances:
  /// GET /leave-balances?page={page}&limit={limit}&employeeId={employeeId}...
  Future<LeaveBalancesListResponse> fetchLeaveBalances({
    int page = 1,
    int limit = 50,
    String? employeeId,
    String? leaveTypeId,
    int? year,
    required String accessToken,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (employeeId != null && employeeId.trim().isNotEmpty)
        'employeeId': employeeId.trim(),
      if (leaveTypeId != null && leaveTypeId.trim().isNotEmpty)
        'leaveTypeId': leaveTypeId.trim(),
      if (year != null) 'year': year.toString(),
    };

    final uri = Uri.parse('$baseUrl/leave-balances')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          var res = LeaveBalancesListResponse.fromJson(decoded);
          final cleanEmp = employeeId?.trim() ?? '';
          if (cleanEmp.isNotEmpty && res.data.isNotEmpty) {
            final filtered = res.data
                .where((b) => b.employeeId == cleanEmp)
                .toList();
            if (filtered.isNotEmpty ||
                res.data.any(
                  (b) => b.employeeId.isNotEmpty && b.employeeId != cleanEmp,
                )) {
              res = LeaveBalancesListResponse(
                success: res.success,
                total: filtered.length,
                page: res.page,
                limit: res.limit,
                totalPages: (filtered.length / limit).ceil().clamp(1, 999),
                count: filtered.length,
                data: filtered,
                raw: res.raw,
              );
            }
          }
          return res;
        }
      }
    } catch (_) {}

    return const LeaveBalancesListResponse(success: false);
  }

  /// Fetches single leave balance by ID:
  /// GET /leave-balances/:id
  Future<LeaveBalance?> fetchLeaveBalanceById({
    required String balanceId,
    required String accessToken,
  }) async {
    final bId = balanceId.trim();
    if (bId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/leave-balances/$bId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return LeaveBalance.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return LeaveBalance.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches paginated leave requests:
  /// Primary route: GET /leave-requests?page={page}&limit={limit}&employeeId={employeeId}...
  /// Fallback route: GET /leave-requests/employee/{employeeId}
  Future<LeaveRequestsListResponse> fetchLeaveRequests({
    int page = 1,
    int limit = 50,
    String? employeeId,
    String? companyId,
    String? leaveTypeId,
    String? status,
    required String accessToken,
  }) async {
    final cleanEmpId = employeeId?.trim() ?? '';
    final cleanCompId = companyId?.trim() ?? '';
    final cleanLtId = leaveTypeId?.trim() ?? '';
    final cleanStatus = status?.trim() ?? '';

    final query = <String, String>{
      'page': page.toString(),
      'limit': limit.toString(),
      if (cleanEmpId.isNotEmpty) 'employeeId': cleanEmpId,
      if (cleanCompId.isNotEmpty) 'companyId': cleanCompId,
      if (cleanLtId.isNotEmpty) 'leaveTypeId': cleanLtId,
      if (cleanStatus.isNotEmpty) 'status': cleanStatus,
    };

    final uri = Uri.parse('$baseUrl/leave-requests')
        .replace(queryParameters: query);
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          var res = LeaveRequestsListResponse.fromJson(decoded);
          // If a specific employeeId is requested, ensure employee-level filtering
          // so even if the backend returns unfiltered company-wide requests,
          // only the targeted employee's leave requests are returned.
          if (cleanEmpId.isNotEmpty && res.data.isNotEmpty) {
            final filtered = res.data
                .where((r) => r.employeeId == cleanEmpId)
                .toList();
            if (filtered.isNotEmpty ||
                res.data.any(
                  (r) => r.employeeId.isNotEmpty && r.employeeId != cleanEmpId,
                )) {
              res = LeaveRequestsListResponse(
                success: res.success,
                message: res.message,
                total: filtered.length,
                page: res.page,
                limit: res.limit,
                totalPages: (filtered.length / limit).ceil().clamp(1, 999),
                data: filtered,
                raw: res.raw,
              );
            }
          }
          return res;
        }
      }
    } catch (_) {}

    // Secondary attempt if employeeId was requested and primary query returned error:
    // Try: GET /leave-requests/employee/:employeeId
    if (cleanEmpId.isNotEmpty) {
      try {
        final altUri = Uri.parse('$baseUrl/leave-requests/employee/$cleanEmpId')
            .replace(
              queryParameters: {
                'page': page.toString(),
                'limit': limit.toString(),
              },
            );
        final altResponse = await _client
            .get(
              altUri,
              headers: {
                'Accept': 'application/json',
                if (accessToken.isNotEmpty)
                  'Authorization': 'Bearer $accessToken',
              },
            )
            .timeout(const Duration(seconds: 15));

        if (altResponse.statusCode >= 200 && altResponse.statusCode < 300) {
          final decoded = jsonDecode(altResponse.body);
          if (decoded is Map<String, dynamic>) {
            return LeaveRequestsListResponse.fromJson(decoded);
          }
        }
      } catch (_) {}
    }

    return const LeaveRequestsListResponse(success: false);
  }

  /// Fetches single leave request by ID:
  /// GET /leave-requests/:id
  Future<LeaveRequest?> fetchLeaveRequestById({
    required String requestId,
    required String accessToken,
  }) async {
    final rId = requestId.trim();
    if (rId.isEmpty) return null;
    final uri = Uri.parse('$baseUrl/leave-requests/$rId');
    try {
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return LeaveRequest.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          return LeaveRequest.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  /// Creates a new leave request:
  /// POST /leave-requests
  Future<CreateLeaveRequestResult> createLeaveRequest(
    Map<String, dynamic> payload, {
    required String accessToken,
  }) async {
    final uri = Uri.parse('$baseUrl/leave-requests');
    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final isSuccess =
            response.statusCode >= 200 &&
            response.statusCode < 300 &&
            decoded['success'] != false;
        LeaveRequest? req;
        if (decoded['data'] is Map<String, dynamic>) {
          req = LeaveRequest.fromJson(decoded['data'] as Map<String, dynamic>);
        }
        return CreateLeaveRequestResult(
          success: isSuccess,
          message:
              (decoded['message'] ??
                      (isSuccess
                          ? 'Leave request created successfully.'
                          : 'Failed to create leave request.'))
                  .toString(),
          statusCode: response.statusCode,
          request: req,
          raw: decoded,
        );
      }
    } catch (e) {
      return CreateLeaveRequestResult(
        success: false,
        message: 'Network error creating leave request: $e',
        statusCode: 500,
      );
    }
    return const CreateLeaveRequestResult(
      success: false,
      message: 'Failed to create leave request',
      statusCode: 500,
    );
  }

  /// Upload a single proof file via `POST /upload-files/upload`
  /// Form-Data key: `file`
  /// Extracts and returns the uploaded Google Cloud Storage URL string.
  Future<String?> uploadFile({
    required String accessToken,
    String? filePath,
    List<int>? bytes,
    required String fileName,
  }) async {
    final uri = Uri.parse('$baseUrl/upload-files/upload');
    try {
      final request = http.MultipartRequest('POST', uri);
      if (accessToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $accessToken';
      }
      request.headers['Accept'] = 'application/json';

      if (filePath != null &&
          filePath.isNotEmpty &&
          File(filePath).existsSync()) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            filePath,
            filename: fileName,
          ),
        );
      } else if (bytes != null && bytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: fileName),
        );
      } else {
        return null;
      }

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 40),
      );
      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        return null;
      }
      final responseBody = await streamedResponse.stream.bytesToString();
      final decoded = jsonDecode(responseBody);

      String? extractUrl(dynamic obj) {
        if (obj == null) return null;
        if (obj is String && obj.trim().isNotEmpty) return obj.trim();
        if (obj is Map) {
          if (obj['gcsPath'] is String &&
              (obj['gcsPath'] as String).trim().isNotEmpty) {
            return (obj['gcsPath'] as String).trim();
          }
          for (final k in [
            'url',
            'fileUrl',
            'downloadUrl',
            'secure_url',
            'publicUrl',
            'location',
            'gcs_path',
            'gcsUrl',
          ]) {
            final v = obj[k];
            if (v is String && v.trim().isNotEmpty) {
              return v.trim();
            }
          }
          final bucket = obj['bucket']?.toString() ?? 'systems-tag';
          final fName =
              obj['fileName']?.toString() ?? obj['filename']?.toString();
          if (fName != null && fName.isNotEmpty) {
            return 'https://storage.googleapis.com/$bucket/$fName';
          }
          if (obj['data'] != null) {
            final nested = extractUrl(obj['data']);
            if (nested != null) return nested;
          }
          if (obj['files'] is List && (obj['files'] as List).isNotEmpty) {
            final nested = extractUrl((obj['files'] as List).first);
            if (nested != null) return nested;
          }
        }
        if (obj is List && obj.isNotEmpty) {
          return extractUrl(obj.first);
        }
        return null;
      }

      final rawUrl = extractUrl(decoded);
      if (rawUrl != null && rawUrl.isNotEmpty) {
        if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
          return rawUrl;
        }
        final clean = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
        return '$baseUrl$clean';
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // NOTIFICATIONS APIS
  // ─────────────────────────────────────────────────────────────────────────

  /// GET /notifications?page={page}&limit={limit}...
  Future<NotificationsListResponse> fetchNotifications({
    required String accessToken,
    int page = 1,
    int limit = 15,
    String? type,
    String? priority,
    bool? isRead,
    String? relatedModule,
    String? search,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        if (type != null && type.isNotEmpty && type != 'all') 'type': type,
        if (priority != null && priority.isNotEmpty && priority != 'all')
          'priority': priority,
        if (isRead != null) 'isRead': isRead.toString(),
        if (relatedModule != null &&
            relatedModule.isNotEmpty &&
            relatedModule != 'all')
          'relatedModule': relatedModule,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      };

      final uri = Uri.parse('$baseUrl/notifications')
          .replace(queryParameters: query);
      final response = await _client
          .get(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return NotificationsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const NotificationsListResponse(
      success: false,
      message: 'Failed to retrieve notifications',
    );
  }

  /// GET /notifications/:id
  Future<NotificationDetailResponse> getNotificationById(
    String notificationId, {
    required String accessToken,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications/$notificationId');
      final response = await _client
          .get(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return NotificationDetailResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const NotificationDetailResponse(
      success: false,
      message: 'Failed to fetch notification details',
    );
  }

  /// PATCH /notifications/:id/read
  Future<NotificationDetailResponse> markNotificationAsRead(
    String notificationId, {
    required String accessToken,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications/$notificationId/read');
      final response = await _client
          .patch(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return NotificationDetailResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const NotificationDetailResponse(
      success: false,
      message: 'Failed to mark notification as read',
    );
  }

  /// PATCH /notifications/user/:userId/read-all
  Future<MarkAllNotificationsResponse> markAllNotificationsAsRead(
    String userId, {
    required String accessToken,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/notifications/user/$userId/read-all');
      final response = await _client
          .patch(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return MarkAllNotificationsResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const MarkAllNotificationsResponse(
      success: false,
      message: 'Failed to mark all notifications as read',
    );
  }

  /// POST /notifications
  Future<bool> createNotification({
    required String accessToken,
    required String title,
    required String message,
    String companyId = '',
    String? recipientId,
    String? senderId,
    String relatedModule = 'loan',
    String? relatedId,
    String type = 'system',
    String priority = 'high',
    String? source,
  }) async {
    Future<http.Response> postPayload(Map<String, dynamic> payload) {
      final uri = Uri.parse('$baseUrl/notifications');
      return _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
    }

    final cleanCompany = companyId.trim();
    final cleanRecipient =
        (recipientId != null && recipientId.trim().isNotEmpty)
        ? recipientId.trim()
        : null;
    final cleanSender = (senderId != null && senderId.trim().isNotEmpty)
        ? senderId.trim()
        : null;
    final cleanRelated = (relatedId != null && relatedId.trim().isNotEmpty)
        ? relatedId.trim()
        : null;

    final candidates = <Map<String, dynamic>>[
      // 1. Exact Postman Create Notification DTO with requested module/type/priority
      <String, dynamic>{
        if (cleanCompany.isNotEmpty) 'companyId': cleanCompany,
        'recipientId': cleanRecipient,
        'senderId': cleanSender,
        'type': type.trim(),
        'title': title,
        'message': message,
        'relatedModule': relatedModule.trim().toLowerCase(),
        'relatedId': cleanRelated,
        'isRead': false,
        'readAt': null,
        'priority': priority.trim(),
        if (source != null && source.trim().isNotEmpty) 'source': source.trim(),
      },
      // 2. Fallback matching exact Postman Create Notification enums ('system' / 'high', without source)
      <String, dynamic>{
        if (cleanCompany.isNotEmpty) 'companyId': cleanCompany,
        'recipientId': ?cleanRecipient,
        'senderId': ?cleanSender,
        'type': 'system',
        'title': title,
        'message': message,
        'relatedModule': relatedModule.trim().toLowerCase(),
        'relatedId': cleanRelated,
        'isRead': false,
        'readAt': null,
        'priority': 'high',
      },
      // 3. Fallback with relatedModule: 'system' and relatedId: null
      <String, dynamic>{
        if (cleanCompany.isNotEmpty) 'companyId': cleanCompany,
        'recipientId': ?cleanRecipient,
        'senderId': ?cleanSender,
        'type': 'system',
        'title': title,
        'message': message,
        'relatedModule': 'system',
        'relatedId': null,
        'isRead': false,
        'readAt': null,
        'priority': 'high',
      },
    ];

    try {
      for (var i = 0; i < candidates.length; i++) {
        final response = await postPayload(candidates[i]);
        debugPrint(
          'POST /notifications [attempt ${i + 1}] -> ${response.statusCode}: ${response.body}',
        );
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
        if (response.statusCode != 400 && response.statusCode != 422) {
          return false;
        }
      }
      return false;
    } catch (e) {
      debugPrint('POST /notifications exception: $e');
      return false;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // ROLES APIS
  // ─────────────────────────────────────────────────────────────────────────

  /// GET /roles?page={page}&limit={limit}&search=...&companyId=...&roleName=...&status=...&isSystem=...&createdBy=...&updatedBy=...&createdFrom=...&createdTo=...&updatedFrom=...&updatedTo=...
  Future<RolesListResponse> fetchRoles({
    required String accessToken,
    int page = 1,
    int limit = 20,
    String? search,
    String? companyId,
    String? roleName,
    String? status,
    bool? isSystem,
    String? createdBy,
    String? updatedBy,
    String? createdFrom,
    String? createdTo,
    String? updatedFrom,
    String? updatedTo,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (companyId != null && companyId.trim().isNotEmpty)
          'companyId': companyId.trim(),
        if (roleName != null && roleName.trim().isNotEmpty)
          'roleName': roleName.trim(),
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
        if (isSystem != null) 'isSystem': isSystem.toString(),
        if (createdBy != null && createdBy.trim().isNotEmpty)
          'createdBy': createdBy.trim(),
        if (updatedBy != null && updatedBy.trim().isNotEmpty)
          'updatedBy': updatedBy.trim(),
        if (createdFrom != null && createdFrom.trim().isNotEmpty)
          'createdFrom': createdFrom.trim(),
        if (createdTo != null && createdTo.trim().isNotEmpty)
          'createdTo': createdTo.trim(),
        if (updatedFrom != null && updatedFrom.trim().isNotEmpty)
          'updatedFrom': updatedFrom.trim(),
        if (updatedTo != null && updatedTo.trim().isNotEmpty)
          'updatedTo': updatedTo.trim(),
      };

      final uri = Uri.parse('$baseUrl/roles').replace(queryParameters: query);
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return RolesListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const RolesListResponse(
      success: false,
      message: 'Failed to retrieve roles',
    );
  }

  /// GET /roles/:id
  Future<RoleItem?> fetchRoleById({
    required String roleId,
    required String accessToken,
  }) async {
    final rId = roleId.trim();
    if (rId.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/roles/$rId');
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is Map<String, dynamic>) {
            return RoleItem.fromJson(decoded['data'] as Map<String, dynamic>);
          }
          if (decoded['_id'] != null) {
            return RoleItem.fromJson(decoded);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // GOALS APIS
  // ─────────────────────────────────────────────────────────────────────────

  /// GET /goals?page=1&limit=10&search=...&employeeId=...&title=...&status=...&minProgress=...&maxProgress=...
  Future<GoalsListResponse> fetchGoals({
    required String accessToken,
    int page = 1,
    int limit = 20,
    String? search,
    String? companyId,
    String? employeeId,
    String? title,
    String? status,
    int? minProgress,
    int? maxProgress,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (companyId != null && companyId.trim().isNotEmpty)
          'companyId': companyId.trim(),
        if (employeeId != null && employeeId.trim().isNotEmpty)
          'employeeId': employeeId.trim(),
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
        if (minProgress != null) 'minProgress': minProgress.toString(),
        if (maxProgress != null) 'maxProgress': maxProgress.toString(),
      };

      final uri = Uri.parse('$baseUrl/goals').replace(queryParameters: query);
      debugPrint('[AuthService] GET $uri');
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      final bodyStr = response.body;
      debugPrint(
        '[AuthService] GET $uri response (${response.statusCode}): $bodyStr',
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(bodyStr);
        if (decoded is Map<String, dynamic>) {
          return GoalsListResponse.fromJson(decoded);
        }
      }
    } catch (e) {
      debugPrint('[AuthService] fetchGoals error: $e');
    }

    return const GoalsListResponse(
      success: false,
      message: 'Failed to retrieve goals',
    );
  }

  /// GET /goals/:id
  Future<GoalItem?> fetchGoalById({
    required String goalId,
    required String accessToken,
  }) async {
    final gId = goalId.trim();
    if (gId.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/goals/$gId');
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is Map<String, dynamic>) {
            return GoalItem.fromJson(decoded['data'] as Map<String, dynamic>);
          }
          if (decoded['_id'] != null) {
            return GoalItem.fromJson(decoded);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CONTRACTS APIS
  // ─────────────────────────────────────────────────────────────────────────

  /// GET /contracts?page=1&limit=10&search=...&employeeId=...&contractNumber=...&contractType=...&status=...&minBasicSalary=...&maxBasicSalary=...&minProbationMonths=...&maxProbationMonths=...&startDateFrom=...&startDateTo=...&endDateFrom=...&sortBy=createdAt&order=asc
  Future<ContractsListResponse> fetchContracts({
    required String accessToken,
    int page = 1,
    int limit = 20,
    String? search,
    String? employeeId,
    String? contractNumber,
    String? contractType,
    String? status,
    num? minBasicSalary,
    num? maxBasicSalary,
    int? minProbationMonths,
    int? maxProbationMonths,
    String? startDateFrom,
    String? startDateTo,
    String? endDateFrom,
    String? sortBy,
    String? order,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (employeeId != null && employeeId.trim().isNotEmpty)
          'employeeId': employeeId.trim(),
        if (contractNumber != null && contractNumber.trim().isNotEmpty)
          'contractNumber': contractNumber.trim(),
        if (contractType != null &&
            contractType.isNotEmpty &&
            contractType != 'all')
          'contractType': contractType,
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
        if (minBasicSalary != null) 'minBasicSalary': minBasicSalary.toString(),
        if (maxBasicSalary != null) 'maxBasicSalary': maxBasicSalary.toString(),
        if (minProbationMonths != null)
          'minProbationMonths': minProbationMonths.toString(),
        if (maxProbationMonths != null)
          'maxProbationMonths': maxProbationMonths.toString(),
        if (startDateFrom != null && startDateFrom.trim().isNotEmpty)
          'startDateFrom': startDateFrom.trim(),
        if (startDateTo != null && startDateTo.trim().isNotEmpty)
          'startDateTo': startDateTo.trim(),
        if (endDateFrom != null && endDateFrom.trim().isNotEmpty)
          'endDateFrom': endDateFrom.trim(),
        if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
        if (order != null && order.trim().isNotEmpty) 'order': order.trim(),
      };

      final uri = Uri.parse('$baseUrl/contracts')
          .replace(queryParameters: query);
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return ContractsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const ContractsListResponse(success: false);
  }

  /// GET /contracts/:id
  Future<ContractDetails?> fetchContractById({
    required String contractId,
    required String accessToken,
  }) async {
    final cId = contractId.trim();
    if (cId.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/contracts/$cId');
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is Map<String, dynamic>) {
            return ContractDetails.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          if (decoded['_id'] != null) {
            return ContractDetails.fromJson(decoded);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // DOCUMENTS APIS
  // ─────────────────────────────────────────────────────────────────────────

  /// GET /documents?page=1&limit=10&search=...&employeeId=...&documentType=...&documentNumber=...&fileId=...&verified=...&verifiedBy=...&status=...&minReminderDays=...&maxReminderDays=...&issueDateFrom=...&issueDateTo=...&expiryDateFrom=...&expiryDateTo=...&sortBy=...&includeDeleted=...
  Future<DocumentsListResponse> fetchDocuments({
    required String accessToken,
    int page = 1,
    int limit = 20,
    String? search,
    String? employeeId,
    String? documentType,
    String? documentNumber,
    String? fileId,
    bool? verified,
    String? verifiedBy,
    String? status,
    int? minReminderDays,
    int? maxReminderDays,
    String? issueDateFrom,
    String? issueDateTo,
    String? expiryDateFrom,
    String? expiryDateTo,
    String? sortBy,
    bool? includeDeleted,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        if (employeeId != null && employeeId.trim().isNotEmpty)
          'employeeId': employeeId.trim(),
        if (documentType != null &&
            documentType.isNotEmpty &&
            documentType != 'all')
          'documentType': documentType,
        if (documentNumber != null && documentNumber.trim().isNotEmpty)
          'documentNumber': documentNumber.trim(),
        if (fileId != null && fileId.trim().isNotEmpty) 'fileId': fileId.trim(),
        if (verified != null) 'verified': verified.toString(),
        if (verifiedBy != null && verifiedBy.trim().isNotEmpty)
          'verifiedBy': verifiedBy.trim(),
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
        if (minReminderDays != null)
          'minReminderDays': minReminderDays.toString(),
        if (maxReminderDays != null)
          'maxReminderDays': maxReminderDays.toString(),
        if (issueDateFrom != null && issueDateFrom.trim().isNotEmpty)
          'issueDateFrom': issueDateFrom.trim(),
        if (issueDateTo != null && issueDateTo.trim().isNotEmpty)
          'issueDateTo': issueDateTo.trim(),
        if (expiryDateFrom != null && expiryDateFrom.trim().isNotEmpty)
          'expiryDateFrom': expiryDateFrom.trim(),
        if (expiryDateTo != null && expiryDateTo.trim().isNotEmpty)
          'expiryDateTo': expiryDateTo.trim(),
        if (sortBy != null && sortBy.trim().isNotEmpty) 'sortBy': sortBy.trim(),
        if (includeDeleted != null) 'includeDeleted': includeDeleted.toString(),
      };

      final uri = Uri.parse('$baseUrl/documents')
          .replace(queryParameters: query);
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return DocumentsListResponse.fromJson(decoded);
        }
      }
    } catch (_) {}

    return const DocumentsListResponse(
      success: false,
      message: 'Failed to retrieve documents',
    );
  }

  /// GET /documents/:id
  Future<DocumentItem?> fetchDocumentById({
    required String documentId,
    required String accessToken,
  }) async {
    final dId = documentId.trim();
    if (dId.isEmpty) return null;
    try {
      final uri = Uri.parse('$baseUrl/documents/$dId');
      final response = await _client
          .get(
            uri,
            headers: {
              'Accept': 'application/json',
              if (accessToken.isNotEmpty)
                'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is Map<String, dynamic>) {
            return DocumentItem.fromJson(
              decoded['data'] as Map<String, dynamic>,
            );
          }
          if (decoded['_id'] != null) {
            return DocumentItem.fromJson(decoded);
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
