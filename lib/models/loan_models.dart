import 'auth_models.dart';

double? _toDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString().trim());
}

int? _toInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString().trim());
}

DateTime? _toDate(dynamic v) {
  if (v == null) return null;
  return DateTime.tryParse(v.toString().trim());
}

Map<String, dynamic>? _toMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return null;
}

class LoanAccessControl {
  static bool canApproveLoans(AuthUser? user) {
    if (user == null) return false;
    if (user.isAdmin) return true;
    final codes = user.permissionIds.map((e) => e.toLowerCase()).toSet();
    return codes.contains('loan-approve-view') ||
        codes.contains('loan-approve') ||
        codes.contains('loans-approve');
  }

  static bool canDisburseLoans(AuthUser? user) {
    if (user == null) return false;
    if (user.isAdmin) return true;
    final codes = user.permissionIds.map((e) => e.toLowerCase()).toSet();
    return codes.contains('loan-disbursement-view') ||
        codes.contains('loan-disbursement') ||
        codes.contains('loans-disbursement');
  }

  static bool canManageRepayments(AuthUser? user) {
    if (user == null) return false;
    if (user.isAdmin) return true;
    final codes = user.permissionIds.map((e) => e.toLowerCase()).toSet();
    return codes.contains('loan-repayment-view') ||
        codes.contains('loan-repayment') ||
        canDisburseLoans(user);
  }
}

class LoanFieldOption {
  final String key;
  final String nameEnglish;
  final String nameArabic;
  final bool active;

  const LoanFieldOption({
    required this.key,
    required this.nameEnglish,
    required this.nameArabic,
    this.active = true,
  });

  factory LoanFieldOption.fromJson(Map<String, dynamic> j) {
    return LoanFieldOption(
      key: (j['key'] ?? '').toString(),
      nameEnglish: (j['nameEnglish'] ?? j['label'] ?? j['key'] ?? '')
          .toString(),
      nameArabic: (j['nameArabic'] ?? j['nameEnglish'] ?? j['key'] ?? '')
          .toString(),
      active: j['active'] != false,
    );
  }

  String label(bool isAr) =>
      isAr && nameArabic.trim().isNotEmpty ? nameArabic : nameEnglish;
}

class LoanFieldConfig {
  final String key;
  final String label;
  final bool visible;
  final bool requiredField;
  final bool locked;
  final int? minMonths;
  final int? maxMonths;
  final List<LoanFieldOption> options;
  final List<String> allowedStatuses;

  const LoanFieldConfig({
    required this.key,
    required this.label,
    this.visible = true,
    this.requiredField = false,
    this.locked = false,
    this.minMonths,
    this.maxMonths,
    this.options = const [],
    this.allowedStatuses = const [],
  });

  factory LoanFieldConfig.fromJson(Map<String, dynamic> j) {
    final rawOpts = j['options'];
    final opts = rawOpts is List
        ? rawOpts
              .whereType()
              .map(
                (e) => LoanFieldOption.fromJson(Map<String, dynamic>.from(e)),
              )
              .where((o) => o.active)
              .toList()
        : const <LoanFieldOption>[];

    final rawStatuses = j['allowedStatuses'];
    final statuses = rawStatuses is List
        ? rawStatuses.map((e) => e.toString()).toList()
        : const <String>[];

    return LoanFieldConfig(
      key: (j['key'] ?? '').toString(),
      label: (j['label'] ?? j['key'] ?? '').toString(),
      visible: j['visible'] != false,
      requiredField: j['required'] == true,
      locked: j['locked'] == true,
      minMonths: _toInt(j['minMonths']),
      maxMonths: _toInt(j['maxMonths']),
      options: opts,
      allowedStatuses: statuses,
    );
  }
}

class LoanScreenConfig {
  final String screenName;
  final Map<String, LoanFieldConfig> fields;
  final List<LoanFieldConfig> orderedFields;

  const LoanScreenConfig({
    required this.screenName,
    required this.fields,
    this.orderedFields = const [],
  });

  factory LoanScreenConfig.fromJson(Map<String, dynamic> j) {
    final map = <String, LoanFieldConfig>{};
    final ordered = <LoanFieldConfig>[];
    final rawFields = j['fields'];
    if (rawFields is List) {
      for (final item in rawFields.whereType()) {
        final cfg = LoanFieldConfig.fromJson(Map<String, dynamic>.from(item));
        if (cfg.key.isNotEmpty) {
          map[cfg.key] = cfg;
          ordered.add(cfg);
        }
      }
    }
    return LoanScreenConfig(
      screenName: (j['screenName'] ?? '').toString(),
      fields: map,
      orderedFields: ordered,
    );
  }

  bool isVisible(String key, {bool fallback = true}) =>
      fields[key]?.visible ?? fallback;

  bool isRequired(String key, {bool fallback = false}) =>
      fields[key]?.requiredField ?? fallback;

  LoanFieldConfig? field(String key) => fields[key];
}

class LoanRequestEmployee {
  final String employeeId;
  final String employeeNumber;
  final String employeeCode;
  final String fullNameEnglish;
  final String fullNameArabic;
  final String branchId;
  final String departmentNameEnglish;
  final String departmentNameArabic;
  final String bankName;
  final String accountNumber;
  final String iban;
  final String currency;

  const LoanRequestEmployee({
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeCode = '',
    this.fullNameEnglish = '',
    this.fullNameArabic = '',
    this.branchId = '',
    this.departmentNameEnglish = '',
    this.departmentNameArabic = '',
    this.bankName = '',
    this.accountNumber = '',
    this.iban = '',
    this.currency = 'SAR',
  });

  factory LoanRequestEmployee.fromJson(Map<String, dynamic> j) {
    final dept = _toMap(j['department']);
    return LoanRequestEmployee(
      employeeId: (j['employeeId'] ?? j['_id'] ?? j['id'] ?? '').toString(),
      employeeNumber: (j['employeeNumber'] ?? '').toString(),
      employeeCode: (j['employeeCode'] ?? '').toString(),
      fullNameEnglish: (j['fullNameEnglish'] ?? '').toString(),
      fullNameArabic: (j['fullNameArabic'] ?? '').toString(),
      branchId: (j['branchId'] ?? '').toString(),
      departmentNameEnglish: (dept?['departmentNameEnglish'] ?? '').toString(),
      departmentNameArabic: (dept?['departmentNameArabic'] ?? '').toString(),
      bankName: (j['bankName'] ?? '').toString(),
      accountNumber: (j['accountNumber'] ?? '').toString(),
      iban: (j['IBAN'] ?? j['iban'] ?? '').toString(),
      currency: (j['currency'] ?? 'SAR').toString(),
    );
  }

  String displayName(bool isAr) {
    if (isAr && fullNameArabic.trim().isNotEmpty) return fullNameArabic.trim();
    if (fullNameEnglish.trim().isNotEmpty) return fullNameEnglish.trim();
    return fullNameArabic.trim();
  }

  String departmentName(bool isAr) {
    if (isAr && departmentNameArabic.trim().isNotEmpty) {
      return departmentNameArabic.trim();
    }
    if (departmentNameEnglish.trim().isNotEmpty) {
      return departmentNameEnglish.trim();
    }
    return departmentNameArabic.trim();
  }
}

class LoanConfig {
  final LoanRequestEmployee? employee;
  final LoanScreenConfig? requestScreen;
  final LoanScreenConfig? approverScreen;
  final LoanScreenConfig? disbursementScreen;
  final LoanScreenConfig? repaymentScreen;
  final String currency;

  const LoanConfig({
    this.employee,
    this.requestScreen,
    this.approverScreen,
    this.disbursementScreen,
    this.repaymentScreen,
    this.currency = 'SAR',
  });

  factory LoanConfig.fromJson(Map<String, dynamic> json) {
    final root = _toMap(json['data']) ?? json;
    final screens = _toMap(root['screens']) ?? root;
    final empMap = _toMap(root['employee']);
    final emp = empMap != null ? LoanRequestEmployee.fromJson(empMap) : null;

    // Support both /loans/request-init (`data.config`) and /loans/config/ (`data.screens.request`)
    final reqMap = _toMap(root['config']) ?? _toMap(screens['request']);
    final rawCurrency = (root['currency'] ?? emp?.currency ?? 'SAR').toString();

    return LoanConfig(
      employee: emp,
      requestScreen: reqMap != null ? LoanScreenConfig.fromJson(reqMap) : null,
      approverScreen: _toMap(screens['approver']) != null
          ? LoanScreenConfig.fromJson(_toMap(screens['approver'])!)
          : null,
      disbursementScreen: _toMap(screens['disbursement']) != null
          ? LoanScreenConfig.fromJson(_toMap(screens['disbursement'])!)
          : null,
      repaymentScreen: _toMap(screens['repayment']) != null
          ? LoanScreenConfig.fromJson(_toMap(screens['repayment'])!)
          : null,
      currency: rawCurrency.trim().isEmpty ? 'SAR' : rawCurrency.trim(),
    );
  }

  List<LoanFieldOption> get loanTypes {
    final opts = requestScreen?.field('loanType')?.options ?? const [];
    if (opts.isNotEmpty) return opts;
    return const [
      LoanFieldOption(
        key: 'personal_loan',
        nameEnglish: 'Personal Loan',
        nameArabic: 'قرض شخصي',
      ),
      LoanFieldOption(
        key: 'emergency_loan',
        nameEnglish: 'Emergency Loan',
        nameArabic: 'قرض طارئ',
      ),
      LoanFieldOption(
        key: 'medical_loan',
        nameEnglish: 'Medical Loan',
        nameArabic: 'قرض طبي',
      ),
      LoanFieldOption(
        key: 'education_loan',
        nameEnglish: 'Education Loan',
        nameArabic: 'قرض تعليمي',
      ),
      LoanFieldOption(
        key: 'housing_loan',
        nameEnglish: 'Housing Loan',
        nameArabic: 'قرض سكني',
      ),
    ];
  }

  List<LoanFieldOption> get repaymentMethods {
    final opts = requestScreen?.field('repaymentMethod')?.options ?? const [];
    if (opts.isNotEmpty) return opts;
    return const [
      LoanFieldOption(
        key: 'salary_deduction',
        nameEnglish: 'Salary Deduction',
        nameArabic: 'خصم من الراتب',
      ),
      LoanFieldOption(
        key: 'bank_transfer',
        nameEnglish: 'Bank Transfer',
        nameArabic: 'تحويل بنكي',
      ),
      LoanFieldOption(key: 'cash', nameEnglish: 'Cash', nameArabic: 'نقدي'),
    ];
  }

  List<LoanFieldOption> get disbursementMethods {
    final opts =
        disbursementScreen?.field('disbursementPaymentMethod')?.options ??
        const [];
    if (opts.isNotEmpty) return opts;
    return const [
      LoanFieldOption(
        key: 'bank_transfer',
        nameEnglish: 'Bank Transfer',
        nameArabic: 'تحويل بنكي',
      ),
      LoanFieldOption(key: 'cash', nameEnglish: 'Cash', nameArabic: 'نقدي'),
      LoanFieldOption(key: 'cheque', nameEnglish: 'Cheque', nameArabic: 'شيك'),
    ];
  }

  bool get allowPartialApproval =>
      approverScreen?.isVisible('partialApprovalReason', fallback: true) ??
      true;
}

class LoanAttachment {
  final String fileId;
  final String fileUrl;
  final String fileName;

  const LoanAttachment({
    required this.fileId,
    required this.fileUrl,
    required this.fileName,
  });

  factory LoanAttachment.fromJson(Map<String, dynamic> j) {
    return LoanAttachment(
      fileId: (j['fileId'] ?? j['_id'] ?? j['id'] ?? '').toString(),
      fileUrl: (j['fileUrl'] ?? j['url'] ?? '').toString(),
      fileName: (j['fileName'] ?? j['name'] ?? 'Attachment').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    if (fileId.isNotEmpty) 'fileId': fileId,
    'fileUrl': fileUrl,
    'fileName': fileName,
  };
}

class LoanItem {
  final String id;
  final String loanCode;
  final String employeeId;
  final String employeeCode;
  final String employeeNameEnglish;
  final String employeeNameArabic;
  final String branchNameEnglish;
  final String branchNameArabic;
  final String departmentNameEnglish;
  final String departmentNameArabic;
  final String loanType;
  final double requestedAmount;
  final int numberOfInstallments;
  final double requesterMonthlyDeductionAmount;
  final String repaymentMethod;
  final DateTime? requesterFirstDeductionMonth;
  final String requesterReason;
  final String bankAccountNumber;
  final String bankBranch;
  final String requesterIBAN;
  final String status; // pending | approved | partial_approved | rejected | paid | partial_paid
  final String
  employeeConsentStatus; // not_required | pending | accepted | rejected
  final String employeeRemark;
  final double? approverFilledAmount;
  final int? approverFilledDueMonth;
  final DateTime? approverFilledFirstDeductionMonth;
  final double? approverFilledMonthlyDeductionAmount;
  final String partialApprovalReason;
  final String rejectionReason;
  final DateTime? approverActionDate;
  final double? disbursedAmount;
  final String disbursementPaymentMethod;
  final String transactionReference;
  final DateTime? disbursementActionAt;
  final double? outstandingBalance;
  final double? totalPaidAmount;
  final String currency;
  final DateTime? createdAt;
  final List<LoanAttachment> attachments;
  final Map<String, dynamic> raw;

  const LoanItem({
    required this.id,
    this.loanCode = '',
    this.employeeId = '',
    this.employeeCode = '',
    this.employeeNameEnglish = '',
    this.employeeNameArabic = '',
    this.branchNameEnglish = '',
    this.branchNameArabic = '',
    this.departmentNameEnglish = '',
    this.departmentNameArabic = '',
    required this.loanType,
    required this.requestedAmount,
    required this.numberOfInstallments,
    required this.requesterMonthlyDeductionAmount,
    required this.repaymentMethod,
    this.requesterFirstDeductionMonth,
    this.requesterReason = '',
    this.bankAccountNumber = '',
    this.bankBranch = '',
    this.requesterIBAN = '',
    required this.status,
    this.employeeConsentStatus = 'not_required',
    this.employeeRemark = '',
    this.approverFilledAmount,
    this.approverFilledDueMonth,
    this.approverFilledFirstDeductionMonth,
    this.approverFilledMonthlyDeductionAmount,
    this.partialApprovalReason = '',
    this.rejectionReason = '',
    this.approverActionDate,
    this.disbursedAmount,
    this.disbursementPaymentMethod = '',
    this.transactionReference = '',
    this.disbursementActionAt,
    this.outstandingBalance,
    this.totalPaidAmount,
    this.currency = 'SAR',
    this.createdAt,
    this.attachments = const [],
    this.raw = const {},
  });

  factory LoanItem.fromJson(Map<String, dynamic> j) {
    final emp =
        _toMap(j['employeeId']) ??
        _toMap(j['employeeDetails']) ??
        _toMap(j['employee']);
    final branch = _toMap(j['branchId']) ?? _toMap(j['branch']);
    final dept = _toMap(j['departmentId']) ?? _toMap(j['department']);

    final rawAtt = j['requesterAttachment'];
    final attachments = rawAtt is List
        ? rawAtt
              .whereType()
              .map((e) => LoanAttachment.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <LoanAttachment>[];

    final reqAmt = _toDouble(j['requestedAmount']) ?? 0;
    final months =
        _toInt(j['numberOfInstallments'] ?? j['totalDueMonths']) ?? 1;
    final reqMonthly =
        _toDouble(j['requesterMonthlyDeductionAmount']) ??
        (months > 0 ? reqAmt / months : reqAmt);

    return LoanItem(
      id: (j['_id'] ?? j['id'] ?? '').toString(),
      loanCode: (j['loanCode'] ?? j['code'] ?? '').toString(),
      employeeId: emp != null
          ? (emp['_id'] ?? emp['id'] ?? emp['employeeId'] ?? '').toString()
          : (j['employeeId'] ?? '').toString(),
      employeeCode:
          (j['employeeCode'] ??
                  emp?['employeeCode'] ??
                  emp?['systemTagId'] ??
                  '')
              .toString(),
      employeeNameEnglish:
          (j['employeeNameEnglish'] ??
                  emp?['fullNameEnglish'] ??
                  emp?['name'] ??
                  j['employeeName'] ??
                  '')
              .toString(),
      employeeNameArabic:
          (j['employeeNameArabic'] ??
                  emp?['fullNameArabic'] ??
                  j['employeeNameEnglish'] ??
                  emp?['fullNameEnglish'] ??
                  '')
              .toString(),
      branchNameEnglish:
          (j['branchNameEnglish'] ??
                  branch?['nameEnglish'] ??
                  j['branchName'] ??
                  '')
              .toString(),
      branchNameArabic:
          (j['branchNameArabic'] ??
                  branch?['nameArabic'] ??
                  j['branchNameEnglish'] ??
                  '')
              .toString(),
      departmentNameEnglish:
          (j['departmentNameEnglish'] ??
                  dept?['nameEnglish'] ??
                  j['departmentName'] ??
                  '')
              .toString(),
      departmentNameArabic:
          (j['departmentNameArabic'] ??
                  dept?['nameArabic'] ??
                  j['departmentNameEnglish'] ??
                  '')
              .toString(),
      loanType: (j['loanType'] ?? 'Personal Loan').toString(),
      requestedAmount: reqAmt,
      numberOfInstallments: months,
      requesterMonthlyDeductionAmount: reqMonthly,
      repaymentMethod: (j['repaymentMethod'] ?? 'Salary Deduction').toString(),
      requesterFirstDeductionMonth: _toDate(j['requesterFirstDeductionMonth']),
      requesterReason: (j['requesterReason'] ?? '').toString(),
      bankAccountNumber: (j['bankAccountNumber'] ?? '').toString(),
      bankBranch: (j['bankBranch'] ?? '').toString(),
      requesterIBAN: (j['requesterIBAN'] ?? '').toString(),
      status: (j['status'] ?? 'pending').toString(),
      employeeConsentStatus: (j['employeeConsentStatus'] ?? 'not_required')
          .toString(),
      employeeRemark: (j['employeeRemark'] ?? '').toString(),
      approverFilledAmount: _toDouble(j['approverFilledAmount']),
      approverFilledDueMonth: _toInt(j['approverFilledDueMonth']),
      approverFilledFirstDeductionMonth: _toDate(
        j['approverFilledFirstDeductionMonth'],
      ),
      approverFilledMonthlyDeductionAmount: _toDouble(
        j['approverFilledMonthlyDeductionAmount'],
      ),
      partialApprovalReason: (j['partialApprovalReason'] ?? '').toString(),
      rejectionReason: (j['rejectionReason'] ?? '').toString(),
      approverActionDate: _toDate(j['approverActionDate']),
      disbursedAmount: _toDouble(j['disbursedAmount']),
      disbursementPaymentMethod: (j['disbursementPaymentMethod'] ?? '')
          .toString(),
      transactionReference: (j['transactionReference'] ?? '').toString(),
      disbursementActionAt: _toDate(j['disbursementActionAt']),
      outstandingBalance: _toDouble(
        j['outstandingBalance'] ?? j['remainingBalance'],
      ),
      totalPaidAmount: _toDouble(j['totalPaidAmount'] ?? j['paidAmount']),
      currency: (j['currency'] ?? 'SAR').toString(),
      createdAt: _toDate(j['createdAt'] ?? j['requestDate']),
      attachments: attachments,
      raw: j,
    );
  }

  String employeeName(bool isAr) => isAr && employeeNameArabic.trim().isNotEmpty
      ? employeeNameArabic
      : (employeeNameEnglish.isNotEmpty
            ? employeeNameEnglish
            : employeeNameArabic);

  String branchName(bool isAr) => isAr && branchNameArabic.trim().isNotEmpty
      ? branchNameArabic
      : branchNameEnglish;

  String departmentName(bool isAr) =>
      isAr && departmentNameArabic.trim().isNotEmpty
      ? departmentNameArabic
      : departmentNameEnglish;

  double get effectiveApprovedAmount => approverFilledAmount ?? requestedAmount;
  int get effectiveMonths => approverFilledDueMonth ?? numberOfInstallments;
  double get effectiveMonthlyDeduction =>
      approverFilledMonthlyDeductionAmount ?? requesterMonthlyDeductionAmount;

  bool get needsEmployeeConsent =>
      status.toLowerCase() == 'partial_approved' &&
      employeeConsentStatus.toLowerCase() == 'pending';

  bool get isReadyForDisbursement {
    final st = status.toLowerCase();
    final consent = employeeConsentStatus.toLowerCase();
    if (st == 'approved') return true;
    if (st == 'partial_approved' &&
        (consent == 'accepted' || consent == 'not_required')) {
      return true;
    }
    return false;
  }

  bool get isActiveRepayable {
    final st = status.toLowerCase();
    return st == 'paid' || st == 'partial_paid';
  }
}

class LoanRepaymentItem {
  final String id;
  final String loanId;
  final String employeeNameEnglish;
  final String employeeNameArabic;
  final String loanType;
  final double amount;
  final double? earlySettlementAmount;
  final double? outstandingBalance;
  final String paymentMode;
  final DateTime? paymentDate;
  final String currency;

  const LoanRepaymentItem({
    required this.id,
    required this.loanId,
    this.employeeNameEnglish = '',
    this.employeeNameArabic = '',
    this.loanType = '',
    required this.amount,
    this.earlySettlementAmount,
    this.outstandingBalance,
    required this.paymentMode,
    this.paymentDate,
    this.currency = 'SAR',
  });

  factory LoanRepaymentItem.fromJson(Map<String, dynamic> j) {
    final loanMap = _toMap(j['loanId']);
    final empMap = _toMap(loanMap?['employeeId']) ?? _toMap(j['employeeId']);
    return LoanRepaymentItem(
      id: (j['_id'] ?? j['id'] ?? '').toString(),
      loanId: loanMap != null
          ? (loanMap['_id'] ?? loanMap['id'] ?? '').toString()
          : (j['loanId'] ?? '').toString(),
      employeeNameEnglish:
          (j['employeeNameEnglish'] ?? empMap?['fullNameEnglish'] ?? '')
              .toString(),
      employeeNameArabic:
          (j['employeeNameArabic'] ?? empMap?['fullNameArabic'] ?? '')
              .toString(),
      loanType: (j['loanType'] ?? loanMap?['loanType'] ?? '').toString(),
      amount: _toDouble(j['amount']) ?? 0,
      earlySettlementAmount: _toDouble(j['earlySettlementAmount']),
      outstandingBalance: _toDouble(j['outstandingBalance']),
      paymentMode: (j['paymentMode'] ?? 'Cash').toString(),
      paymentDate: _toDate(j['createdAt'] ?? j['paymentDate']),
      currency: (j['currency'] ?? loanMap?['currency'] ?? 'SAR').toString(),
    );
  }

  String employeeName(bool isAr) => isAr && employeeNameArabic.trim().isNotEmpty
      ? employeeNameArabic
      : employeeNameEnglish;
}

class LoanListResponse {
  final List<LoanItem> items;
  final int total;
  final int page;
  final int totalPages;

  const LoanListResponse({
    required this.items,
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
  });

  factory LoanListResponse.fromJson(dynamic decoded) {
    if (decoded is List) {
      final list = decoded
          .whereType()
          .map((e) => LoanItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return LoanListResponse(items: list, total: list.length);
    }
    if (decoded is Map) {
      final map = Map<String, dynamic>.from(decoded);
      final data = map['data'];
      List rawList = const [];
      Map<String, dynamic>? pagination;

      if (data is List) {
        rawList = data;
      } else if (data is Map) {
        final dMap = Map<String, dynamic>.from(data);
        rawList =
            (dMap['loans'] ??
                    dMap['items'] ??
                    dMap['docs'] ??
                    dMap['records'] ??
                    const [])
                as List;
        pagination = _toMap(dMap['pagination']);
      } else {
        rawList = (map['loans'] ?? map['items'] ?? const []) as List;
      }
      pagination ??= _toMap(map['pagination']);

      final items = rawList
          .whereType()
          .map((e) => LoanItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      return LoanListResponse(
        items: items,
        total: _toInt(pagination?['total'] ?? map['total']) ?? items.length,
        page: _toInt(pagination?['page'] ?? map['page']) ?? 1,
        totalPages: _toInt(pagination?['totalPages'] ?? map['totalPages']) ?? 1,
      );
    }
    return const LoanListResponse(items: []);
  }
}
