import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/loan_models.dart';
import 'auth_service.dart';

class LoanService {
  final String baseUrl;
  final String token;

  LoanService({this.baseUrl = AuthService.baseUrl, required this.token});

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Uri _uri(String path, [Map<String, String>? query]) {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final filtered = <String, String>{};
    query?.forEach((k, v) {
      if (v.trim().isNotEmpty && v.trim() != 'list') {
        filtered[k] = v.trim();
      }
    });
    return Uri.parse('$cleanBase$cleanPath')
        .replace(queryParameters: filtered.isEmpty ? null : filtered);
  }

  dynamic _decodeResponse(http.Response res) {
    dynamic body;
    if (res.body.isNotEmpty) {
      try {
        body = jsonDecode(res.body);
      } catch (_) {
        body = {'message': res.body};
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    String msg = 'Request failed (${res.statusCode})';
    if (body is Map && body['message'] != null) {
      final rawMsg = body['message'];
      msg = rawMsg is List ? rawMsg.join(', ') : rawMsg.toString();
    }
    throw AuthException(msg, statusCode: res.statusCode);
  }

  /// GET /loans/config & GET /loans/request-init
  Future<LoanConfig> fetchLoanConfig() async {
    LoanConfig? cfgResult;
    LoanConfig? initResult;

    try {
      final cfgRes = await http.get(_uri('/loans/config'), headers: _headers);
      if (cfgRes.statusCode >= 200 && cfgRes.statusCode < 300) {
        final decoded = _decodeResponse(cfgRes);
        if (decoded is Map) {
          cfgResult = LoanConfig.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}

    try {
      final initRes = await http.get(
        _uri('/loans/request-init'),
        headers: _headers,
      );
      if (initRes.statusCode >= 200 && initRes.statusCode < 300) {
        final decoded = _decodeResponse(initRes);
        if (decoded is Map) {
          initResult = LoanConfig.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}

    if (cfgResult == null && initResult == null) {
      return const LoanConfig();
    }

    final resolvedCurrency = (initResult?.currency.isNotEmpty ?? false)
        ? initResult!.currency
        : (cfgResult?.currency ?? 'SAR');

    return LoanConfig(
      employee: initResult?.employee ?? cfgResult?.employee,
      requestScreen: cfgResult?.requestScreen ?? initResult?.requestScreen,
      approverScreen: cfgResult?.approverScreen ?? initResult?.approverScreen,
      disbursementScreen:
          cfgResult?.disbursementScreen ?? initResult?.disbursementScreen,
      repaymentScreen:
          cfgResult?.repaymentScreen ?? initResult?.repaymentScreen,
      currency: resolvedCurrency,
    );
  }

  /// POST /upload-files/upload
  Future<LoanAttachment> uploadAttachment(File file) async {
    final request = http.MultipartRequest('POST', _uri('/upload-files/upload'));
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';
    request.files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final decoded = _decodeResponse(response);

    final root = decoded is Map
        ? ((decoded['data'] is Map)
              ? Map<String, dynamic>.from(decoded['data'])
              : Map<String, dynamic>.from(decoded))
        : <String, dynamic>{};

    final fileName = file.path.split(Platform.pathSeparator).last;
    return LoanAttachment(
      fileId: (root['_id'] ?? root['id'] ?? root['fileId'] ?? '').toString(),
      fileUrl:
          (root['fileUrl'] ??
                  root['url'] ??
                  root['gcsPath'] ??
                  root['secure_url'] ??
                  '')
              .toString(),
      fileName: (root['fileName'] ?? root['originalName'] ?? fileName)
          .toString(),
    );
  }

  /// POST /loans/request
  Future<LoanItem> createLoanRequest({
    required String loanType,
    required double requestedAmount,
    required int numberOfInstallments,
    required double requesterMonthlyDeductionAmount,
    required String repaymentMethod,
    required String requesterFirstDeductionMonth,
    String requesterReason = '',
    String bankAccountNumber = '',
    String bankBranch = '',
    String requesterIBAN = '',
    List<LoanAttachment> attachments = const [],
  }) async {
    final payload = <String, dynamic>{
      'loanType': loanType,
      'requestedAmount': requestedAmount,
      'numberOfInstallments': numberOfInstallments,
      'requesterMonthlyDeductionAmount': requesterMonthlyDeductionAmount,
      'repaymentMethod': repaymentMethod,
      'requesterFirstDeductionMonth': requesterFirstDeductionMonth,
      if (requesterReason.trim().isNotEmpty)
        'requesterReason': requesterReason.trim(),
      if (bankAccountNumber.trim().isNotEmpty)
        'bankAccountNumber': bankAccountNumber.trim(),
      if (bankBranch.trim().isNotEmpty) 'bankBranch': bankBranch.trim(),
      if (requesterIBAN.trim().isNotEmpty)
        'requesterIBAN': requesterIBAN.trim(),
      if (attachments.isNotEmpty)
        'requesterAttachment': attachments.map((a) => a.toJson()).toList(),
    };

    final res = await http.post(
      _uri('/loans/request'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    final decoded = _decodeResponse(res);
    final obj = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'])
        : Map<String, dynamic>.from(decoded as Map);
    return LoanItem.fromJson(obj);
  }

  /// GET /loans/my-loans (Used for Employee My Loans & Approver Queue)
  Future<LoanListResponse> fetchLoans({
    String status = '',
    String employeeConsentStatus = '',
    String branchName = '',
    String departmentName = '',
    String loanType = '',
    String fromDate = '',
    String toDate = '',
    String search = '',
    int page = 1,
    int limit = 20,
  }) async {
    final res = await http.get(
      _uri('/loans/my-loans', {
        'status': status,
        'employeeConsentStatus': employeeConsentStatus,
        'branchName': branchName,
        'departmentName': departmentName,
        'loanType': loanType,
        'fromDate': fromDate,
        'toDate': toDate,
        'search': search,
        'page': '$page',
        'limit': '$limit',
      }),
      headers: _headers,
    );
    return LoanListResponse.fromJson(_decodeResponse(res));
  }

  /// PATCH /loans/my-loans/:id/confirm
  Future<void> confirmPartialApproval({
    required String loanId,
    required String decision, // "accepted" | "rejected"
    required String employeeRemark,
  }) async {
    final res = await http.patch(
      _uri('/loans/my-loans/$loanId/confirm'),
      headers: _headers,
      body: jsonEncode({
        'decision': decision,
        'employeeRemark': employeeRemark.trim(),
      }),
    );
    _decodeResponse(res);
  }

  /// GET /loans/approver/:id
  Future<LoanItem> fetchApproverLoanById(String loanId) async {
    final res = await http.get(
      _uri('/loans/approver/$loanId'),
      headers: _headers,
    );
    final decoded = _decodeResponse(res);
    final obj = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'])
        : Map<String, dynamic>.from(decoded as Map);
    return LoanItem.fromJson(obj);
  }

  /// PATCH /loans/approver/:id
  Future<void> submitApproval({
    required String loanId,
    required String status, // "approved" | "partial_approved" | "rejected"
    double? approverFilledAmount,
    int? approverFilledDueMonth,
    String? approverFilledFirstDeductionMonth,
    double? approverFilledMonthlyDeductionAmount,
    String? partialApprovalReason,
    String? rejectionReason,
  }) async {
    final Map<String, dynamic> payload;
    if (status == 'rejected') {
      payload = {
        'status': 'rejected',
        'rejectionReason': (rejectionReason ?? '').trim(),
      };
    } else {
      payload = {
        'status': status,
        'approverFilledAmount': approverFilledAmount,
        'approverFilledDueMonth': approverFilledDueMonth,
        'approverFilledFirstDeductionMonth': approverFilledFirstDeductionMonth,
        'approverFilledMonthlyDeductionAmount':
            approverFilledMonthlyDeductionAmount,
        if (status == 'partial_approved' &&
            partialApprovalReason != null &&
            partialApprovalReason.trim().isNotEmpty)
          'partialApprovalReason': partialApprovalReason.trim(),
      };
    }

    final res = await http.patch(
      _uri('/loans/approver/$loanId'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    _decodeResponse(res);
  }

  /// GET /loans/disbursement/list
  Future<LoanListResponse> fetchDisbursements({
    String status = '',
    String employeeConsentStatus = '',
    String branchName = '',
    String departmentName = '',
    String loanType = '',
    String fromDate = '',
    String toDate = '',
    String search = '',
    int page = 1,
    int limit = 20,
  }) async {
    final res = await http.get(
      _uri('/loans/disbursement/list', {
        'status': status,
        'employeeConsentStatus': employeeConsentStatus,
        'branchName': branchName,
        'departmentName': departmentName,
        'loanType': loanType,
        'fromDate': fromDate,
        'toDate': toDate,
        'search': search,
        'page': '$page',
        'limit': '$limit',
      }),
      headers: _headers,
    );
    return LoanListResponse.fromJson(_decodeResponse(res));
  }

  /// GET /loans/disbursement/:id
  Future<LoanItem> fetchDisbursementById(String loanId) async {
    final res = await http.get(
      _uri('/loans/disbursement/$loanId'),
      headers: _headers,
    );
    final decoded = _decodeResponse(res);
    final obj = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'])
        : Map<String, dynamic>.from(decoded as Map);
    return LoanItem.fromJson(obj);
  }

  /// PATCH /loans/disbursement/:id
  Future<void> submitDisbursement({
    required String loanId,
    required String status, // "paid" | "rejected"
    double? disbursedAmount,
    String? disbursementPaymentMethod,
    String? transactionReference,
    String? rejectionReason,
  }) async {
    final Map<String, dynamic> payload;
    if (status == 'rejected') {
      payload = {
        'status': 'rejected',
        'rejectionReason': (rejectionReason ?? '').trim(),
      };
    } else {
      payload = {
        'status': 'paid',
        'disbursedAmount': disbursedAmount,
        'disbursementPaymentMethod': disbursementPaymentMethod,
        if (transactionReference != null &&
            transactionReference.trim().isNotEmpty)
          'transactionReference': transactionReference.trim(),
      };
    }

    final res = await http.patch(
      _uri('/loans/disbursement/$loanId'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    _decodeResponse(res);
  }

  /// POST /loans/repayment
  Future<void> recordRepayment({
    required String loanId,
    required double amount,
    double? earlySettlementAmount,
    required String paymentMode, // "Cash" | "Bank Transfer"
  }) async {
    final payload = <String, dynamic>{
      'loanId': loanId,
      'amount': amount,
      if (earlySettlementAmount != null && earlySettlementAmount > 0)
        'earlySettlementAmount': earlySettlementAmount,
      'paymentMode': paymentMode,
    };

    final res = await http.post(
      _uri('/loans/repayment'),
      headers: _headers,
      body: jsonEncode(payload),
    );
    _decodeResponse(res);
  }

  /// GET /loans/repayment/list
  Future<List<LoanRepaymentItem>> fetchRepayments() async {
    final res = await http.get(
      _uri('/loans/repayment/list'),
      headers: _headers,
    );
    final decoded = _decodeResponse(res);
    List raw = const [];
    if (decoded is List) {
      raw = decoded;
    } else if (decoded is Map) {
      final d = decoded['data'];
      if (d is List) {
        raw = d;
      } else if (d is Map) {
        raw = (d['repayments'] ?? d['items'] ?? d['docs'] ?? const []) as List;
      } else {
        raw = (decoded['repayments'] ?? decoded['items'] ?? const []) as List;
      }
    }
    return raw
        .whereType()
        .map((e) => LoanRepaymentItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
