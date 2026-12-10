import 'dart:ui' show Color;

num? _asNum(dynamic value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim());
  return null;
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final trimmed = value.trim();
    return int.tryParse(trimmed) ?? num.tryParse(trimmed)?.toInt();
  }
  return null;
}

List<String> _asStringList(dynamic value) {
  if (value is List) {
    return value.map((e) => e.toString()).toList();
  }
  if (value is String && value.trim().isNotEmpty) {
    return [value.trim()];
  }
  return const [];
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

class LoginRequest {
  final String email;
  final String password;
  final String device;
  final String browser;
  final String ip;

  const LoginRequest({
    required this.email,
    required this.password,
    required this.device,
    required this.browser,
    required this.ip,
  });

  Map<String, dynamic> toJson() => {
        'email': email.trim(),
        'password': password,
        'device': device.trim(),
        'browser': browser.trim(),
        'ip': ip.trim(),
      };
}

class LoginResponse {
  final bool success;
  final String message;
  final AuthUser? user;
  final BranchDetails? branch;
  final ShiftDetails? shift;
  final AuthTokens? tokens;
  final Map<String, dynamic> rawJson;

  const LoginResponse({
    required this.success,
    required this.message,
    this.user,
    this.branch,
    this.shift,
    this.tokens,
    this.rawJson = const {},
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) {
    final root = _asMap(json['data']) ?? json;

    AuthUser? parsedUser;
    final userMap = _asMap(root['user']) ?? _asMap(json['user']);
    if (userMap != null) {
      parsedUser = AuthUser.fromJson(userMap);
    }

    final empMap = _asMap(root['employee']) ??
        _asMap(root['employeeId']) ??
        _asMap(json['employee']) ??
        _asMap(json['employeeId']);
    if (empMap != null && parsedUser != null && parsedUser.employee == null) {
      final parsedEmp = EmployeeDetails.fromJson(empMap);
      parsedUser = parsedUser.copyWith(employee: parsedEmp);
    }

    final branchMap = _asMap(root['branchId']) ?? _asMap(json['branchId']);
    final shiftMap = _asMap(root['shiftId']) ?? _asMap(json['shiftId']);
    final tokensMap = _asMap(root['tokens']) ?? _asMap(json['tokens']);

    return LoginResponse(
      success: json['success'] == true || root['success'] == true,
      message: (json['message'] ?? root['message'] ?? '').toString(),
      user: parsedUser,
      branch: branchMap != null ? BranchDetails.fromJson(branchMap) : null,
      shift: shiftMap != null ? ShiftDetails.fromJson(shiftMap) : null,
      tokens: tokensMap != null ? AuthTokens.fromJson(tokensMap) : null,
      rawJson: json,
    );
  }
}

class AuthUser {
  final String id;
  final String companyId;
  final String username;
  final String email;
  final String status;
  final bool isTwoFactor;
  final int? loginAttempts;
  final List<String> roleIds;
  final List<String> permissionIds;
  final String employeeId;
  final EmployeeDetails? employee;
  final Map<String, dynamic> raw;

  bool get isAdmin => UserAccessControl.isAdminUser(this);
  bool get isRegularEmployee => !isAdmin;

  const AuthUser({
    required this.id,
    required this.companyId,
    required this.username,
    required this.email,
    required this.status,
    required this.isTwoFactor,
    this.loginAttempts,
    required this.roleIds,
    required this.permissionIds,
    this.employeeId = '',
    this.employee,
    this.raw = const {},
  });

  AuthUser copyWith({
    String? id,
    String? companyId,
    String? username,
    String? email,
    String? status,
    bool? isTwoFactor,
    int? loginAttempts,
    List<String>? roleIds,
    List<String>? permissionIds,
    String? employeeId,
    EmployeeDetails? employee,
    Map<String, dynamic>? raw,
  }) {
    return AuthUser(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      username: username ?? this.username,
      email: email ?? this.email,
      status: status ?? this.status,
      isTwoFactor: isTwoFactor ?? this.isTwoFactor,
      loginAttempts: loginAttempts ?? this.loginAttempts,
      roleIds: roleIds ?? this.roleIds,
      permissionIds: permissionIds ?? this.permissionIds,
      employeeId: employeeId ?? this.employeeId,
      employee: employee ?? this.employee,
      raw: raw ?? this.raw,
    );
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    String empIdStr = '';
    if (json['employeeId'] is String) {
      empIdStr = json['employeeId'].toString().trim();
    } else if (json['employeeId'] is Map) {
      empIdStr = (json['employeeId']['_id'] ?? json['employeeId']['id'] ?? '').toString().trim();
    } else if (json['employee'] is String) {
      empIdStr = json['employee'].toString().trim();
    } else if (json['employee'] is Map) {
      empIdStr = (json['employee']['_id'] ?? json['employee']['id'] ?? '').toString().trim();
    } else if (json['employee_id'] is String) {
      empIdStr = json['employee_id'].toString().trim();
    } else if (json['employee_id'] is Map) {
      empIdStr = (json['employee_id']['_id'] ?? json['employee_id']['id'] ?? '').toString().trim();
    } else if (json['empId'] is String) {
      empIdStr = json['empId'].toString().trim();
    }

    EmployeeDetails? empObj;
    final empMap = _asMap(json['employeeId']) ??
        _asMap(json['employee']) ??
        _asMap(json['employee_id']);
    if (empMap != null) {
      empObj = EmployeeDetails.fromJson(empMap);
    }

    final companyMap = _asMap(json['companyId']) ?? _asMap(json['company']);
    final resolvedCompanyId = companyMap != null
        ? (companyMap['_id'] ?? companyMap['id'] ?? '').toString()
        : (json['companyId'] ?? '').toString();

    return AuthUser(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: resolvedCompanyId,
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      isTwoFactor: json['isTwoFactor'] == true,
      loginAttempts: _asInt(json['loginAttempts']),
      roleIds: _asStringList(json['roleIds']),
      permissionIds: _asStringList(json['permissionIds']),
      employeeId: empIdStr,
      employee: empObj,
      raw: json,
    );
  }
}

class EmployeeDetails {
  final String id;
  final String employeeNumber;
  final String employeeCode;
  final String firstName;
  final String middleName;
  final String lastName;
  final String fullNameArabic;
  final String fullNameEnglish;
  final String email;
  final String secondEmail;
  final String phone;
  final String mobile;
  final String department;
  final String jobTitle;
  final String position;
  final String bio;
  final String employmentStatus;
  final String employmentType;
  final String status;
  final num? basicSalary;
  final String currency;
  final String country;
  final String city;
  final String office;
  final String address;
  final String postalCode;
  final String nationality;
  final String gender;
  final String maritalStatus;
  final String religion;
  final String bloodGroup;
  final String workTiming;
  final String workWeek;
  final String reportsTo;
  final String bankName;
  final String iban;
  final String accountNumber;
  final String iqamaNumber;
  final String iqamaExpiry;
  final String nationalId;
  final String passportNumber;
  final String passportExpiry;
  final String visaNumber;
  final String visaExpiry;
  final String drivingLicense;
  final String drivingExpiry;
  final String insuranceCompany;
  final String insuranceNumber;
  final String emergencyContact;
  final String emergencyPhone;
  final String emergencyRelation;
  final String medicalNotes;
  final String allergies;
  final String photo;
  final int? profileCompleteness;
  final String joiningDate;
  final String probationEnd;
  final String birthDate;
  final String facebook;
  final String instagram;
  final String linkedin;
  final String xcom;
  final String systemTagUserId;
  final CompanyDetails? company;
  final ContractDetails? contract;
  final DepartmentInfo? departmentInfo;
  final PositionInfo? positionInfo;
  final BranchDetails? branch;
  final ShiftDetails? shift;
  final Map<String, dynamic> raw;

  String get shiftId {
    if (shift?.id.isNotEmpty == true) return shift!.id;
    final s = raw['shiftId'];
    if (s is String) return s;
    if (s is Map) return (s['_id'] ?? s['id'] ?? '').toString();
    return '';
  }

  const EmployeeDetails({
    required this.id,
    required this.employeeNumber,
    required this.employeeCode,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.fullNameArabic,
    required this.fullNameEnglish,
    required this.email,
    required this.secondEmail,
    required this.phone,
    required this.mobile,
    required this.department,
    required this.jobTitle,
    required this.position,
    required this.bio,
    required this.employmentStatus,
    required this.employmentType,
    required this.status,
    this.basicSalary,
    required this.currency,
    required this.country,
    required this.city,
    required this.office,
    required this.address,
    required this.postalCode,
    required this.nationality,
    required this.gender,
    required this.maritalStatus,
    required this.religion,
    required this.bloodGroup,
    required this.workTiming,
    required this.workWeek,
    required this.reportsTo,
    required this.bankName,
    required this.iban,
    required this.accountNumber,
    required this.iqamaNumber,
    required this.iqamaExpiry,
    required this.nationalId,
    required this.passportNumber,
    required this.passportExpiry,
    required this.visaNumber,
    required this.visaExpiry,
    required this.drivingLicense,
    required this.drivingExpiry,
    required this.insuranceCompany,
    required this.insuranceNumber,
    required this.emergencyContact,
    required this.emergencyPhone,
    required this.emergencyRelation,
    required this.medicalNotes,
    required this.allergies,
    required this.photo,
    this.profileCompleteness,
    required this.joiningDate,
    required this.probationEnd,
    required this.birthDate,
    required this.facebook,
    required this.instagram,
    required this.linkedin,
    required this.xcom,
    required this.systemTagUserId,
    this.company,
    this.contract,
    this.departmentInfo,
    this.positionInfo,
    this.branch,
    this.shift,
    this.raw = const {},
  });

  String get branchId => branch?.id ?? (raw['branchId'] ?? raw['branch'] ?? '').toString();

  /// Whether the employee has resigned.
  bool get isResigned {
    final s = status.trim().toLowerCase();
    final es = employmentStatus.trim().toLowerCase();
    if (s == 'resigned' || s == 'مستقيل' || s.contains('resign')) return true;
    if (es == 'resigned' || es == 'مستقيل' || es.contains('resign')) return true;
    if (raw['isResigned'] == true || raw['resigned'] == true) return true;
    final rDate = raw['resignationDate'];
    if (rDate != null && rDate.toString().isNotEmpty && rDate.toString() != 'null') return true;
    final rStatus = raw['status']?.toString().trim().toLowerCase() ?? '';
    if (rStatus == 'resigned' || rStatus == 'مستقيل' || rStatus.contains('resign')) return true;
    final rEmpStatus = raw['employmentStatus']?.toString().trim().toLowerCase() ?? '';
    if (rEmpStatus == 'resigned' || rEmpStatus == 'مستقيل' || rEmpStatus.contains('resign')) return true;
    return false;
  }

  /// Whether the employee is terminated.
  bool get isTerminated {
    final s = status.trim().toLowerCase();
    final es = employmentStatus.trim().toLowerCase();
    if (s == 'terminated' || s == 'منتهي' || s == 'مفصول' || s.contains('terminat')) return true;
    if (es == 'terminated' || es == 'منتهي' || es == 'مفصول' || es.contains('terminat')) return true;
    if (raw['isTerminated'] == true || raw['terminated'] == true) return true;
    final tDate = raw['terminationDate'];
    if (tDate != null && tDate.toString().isNotEmpty && tDate.toString() != 'null') return true;
    return false;
  }

  /// Whether the employee is inactive or suspended.
  bool get isInactive {
    if (isResigned || isTerminated) return true;
    final s = status.trim().toLowerCase();
    final es = employmentStatus.trim().toLowerCase();
    if (s == 'inactive' || s == 'غير نشط' || s == 'suspended' || s == 'معلق' || s == 'disabled' || s == 'deleted') return true;
    if (es == 'inactive' || es == 'غير نشط' || es == 'suspended' || es == 'معلق' || es == 'disabled' || es == 'deleted') return true;
    final delAt = raw['deletedAt'];
    if (delAt != null && delAt.toString().isNotEmpty && delAt.toString() != 'null') return true;
    if (raw['isActive'] == false || raw['active'] == false) return true;
    final rStatus = raw['status']?.toString().trim().toLowerCase() ?? '';
    if (rStatus == 'inactive' || rStatus == 'غير نشط' || rStatus == 'suspended') return true;
    final rEmpStatus = raw['employmentStatus']?.toString().trim().toLowerCase() ?? '';
    if (rEmpStatus == 'inactive' || rEmpStatus == 'غير نشط' || rEmpStatus == 'suspended') return true;
    return false;
  }

  /// Whether the employee is actively employed.
  bool get isActive {
    if (isResigned || isTerminated || isInactive) return false;
    final s = status.trim().toLowerCase();
    final es = employmentStatus.trim().toLowerCase();
    final sActive = s == 'active' || s == 'نشط' || s.isEmpty;
    final esActive = es == 'active' || es == 'نشط' || es.isEmpty;
    return sActive && esActive;
  }

  /// Localized user-facing status label (e.g. "ACTIVE", "RESIGNED", "INACTIVE", "TERMINATED").
  String statusDisplayName(bool isArabic) {
    if (isResigned) {
      return isArabic ? 'مستقيل' : 'RESIGNED';
    }
    if (isTerminated) {
      return isArabic ? 'منتهي الخدمة' : 'TERMINATED';
    }
    if (isActive) {
      return isArabic ? 'نشط' : 'ACTIVE';
    }
    return isArabic ? 'غير نشط' : 'INACTIVE';
  }

  /// Status badge container color.
  Color get statusBadgeColor {
    if (isResigned) {
      return const Color(0xFFF59E0B); // Amber / Warning
    }
    if (isTerminated) {
      return const Color(0xFFEF4444); // Red
    }
    if (isActive) {
      return const Color(0xFF10B981); // Emerald Green
    }
    return const Color(0xFF94A3B8); // Slate Grey
  }

  /// Status badge text color.
  Color get statusTextColor {
    if (isResigned) {
      return const Color(0xFFD97706); // Dark Amber
    }
    if (isTerminated) {
      return const Color(0xFFDC2626); // Dark Red
    }
    if (isActive) {
      return const Color(0xFF059669); // Dark Green
    }
    return const Color(0xFF64748B); // Slate Grey
  }

  String get displayName => displayNameFor(isArabic: false);

  String displayNameFor({bool isArabic = false}) {
    if (isArabic) {
      if (RegExp(r'[\u0600-\u06FF]').hasMatch(fullNameArabic)) {
        return fullNameArabic.trim();
      }
      final en = fullNameEnglish.toLowerCase();
      final ar = fullNameArabic.toLowerCase();
      final fn = firstName.toLowerCase();
      final ln = lastName.toLowerCase();
      if ((en.contains('mohammed') || ar.contains('mohammed') || fn.contains('mohammed')) &&
          (en.contains('emad') || ar.contains('emad') || ln.contains('emad'))) {
        return 'محمد عماد';
      }
      if (fullNameArabic.trim().isNotEmpty) return fullNameArabic.trim();
    }
    if (fullNameEnglish.trim().isNotEmpty) return fullNameEnglish.trim();
    if (fullNameArabic.trim().isNotEmpty) return fullNameArabic.trim();
    final combined = '$firstName $lastName'.trim();
    return combined.isNotEmpty ? combined : email;
  }

  factory EmployeeDetails.fromJson(Map<String, dynamic> json) {
    // Determine company
    CompanyDetails? comp;
    if (json['companyId'] is Map<String, dynamic>) {
      comp = CompanyDetails.fromJson(json['companyId'] as Map<String, dynamic>);
    }

    // Determine contract
    ContractDetails? cont;
    if (json['contractId'] is Map<String, dynamic>) {
      cont = ContractDetails.fromJson(json['contractId'] as Map<String, dynamic>);
    }

    // Determine departmentInfo
    DepartmentInfo? deptInfo;
    if (json['departmentId'] is Map<String, dynamic>) {
      deptInfo = DepartmentInfo.fromJson(json['departmentId'] as Map<String, dynamic>);
    }

    // Determine positionInfo
    PositionInfo? posInfo;
    if (json['positionId'] is Map<String, dynamic>) {
      posInfo = PositionInfo.fromJson(json['positionId'] as Map<String, dynamic>);
    }

    // Determine branch
    BranchDetails? br;
    if (json['branchId'] is Map) {
      br = BranchDetails.fromJson(Map<String, dynamic>.from(json['branchId'] as Map));
    }

    // Determine shift
    ShiftDetails? sh;
    if (json['shiftId'] is Map) {
      sh = ShiftDetails.fromJson(Map<String, dynamic>.from(json['shiftId'] as Map));
    }

    String resolvedReportsTo = (json['reportsTo'] ?? '').toString();
    if (resolvedReportsTo.isEmpty && json['managerId'] is Map<String, dynamic>) {
      final mgr = json['managerId'] as Map<String, dynamic>;
      final mName = (mgr['fullNameArabic'] ?? mgr['fullNameEnglish'] ?? mgr['firstName'] ?? '').toString().trim();
      final mEmail = (mgr['email'] ?? '').toString().trim();
      if (mName.isNotEmpty && mEmail.isNotEmpty) {
        resolvedReportsTo = '$mName ($mEmail)';
      } else if (mName.isNotEmpty) {
        resolvedReportsTo = mName;
      }
    }

    return EmployeeDetails(
      id: (json['_id'] ?? '').toString(),
      employeeNumber: (json['employeeNumber'] ?? '').toString(),
      employeeCode: (json['employeeCode'] ?? '').toString(),
      firstName: (json['firstName'] ?? '').toString(),
      middleName: (json['middleName'] ?? '').toString(),
      lastName: (json['lastName'] ?? '').toString(),
      fullNameArabic: (json['fullNameArabic'] ?? '').toString(),
      fullNameEnglish: (json['fullNameEnglish'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      secondEmail:
          (json['secoundEmail'] ?? json['secondEmail'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      mobile: (json['mobile'] ?? '').toString(),
      department: (json['department'] ?? deptInfo?.departmentNameEnglish ?? '').toString(),
      jobTitle: (json['jobTitle'] ?? posInfo?.titleEnglish ?? '').toString(),
      position: (json['position'] ?? posInfo?.titleArabic ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      employmentStatus: (json['employmentStatus'] ?? json['status'] ?? '').toString(),
      employmentType: (json['employmentType'] ?? cont?.contractType ?? '').toString(),
      status: (json['status'] ?? json['employmentStatus'] ?? '').toString(),
      basicSalary: _asNum(json['basicSalary']) ?? cont?.basicSalary,
      currency: (json['currency'] ?? comp?.currency ?? 'SAR').toString(),
      country: (json['country'] ?? comp?.country ?? '').toString(),
      city: (json['city'] ?? comp?.city ?? '').toString(),
      office: (json['office'] ?? br?.branchNameArabic ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      postalCode: (json['postalCode'] ?? '').toString(),
      nationality: (json['nationality'] ?? '').toString(),
      gender: (json['gender'] ?? '').toString(),
      maritalStatus: (json['maritalStatus'] ?? '').toString(),
      religion: (json['religion'] ?? '').toString(),
      bloodGroup: (json['bloodGroup'] ?? '').toString(),
      workTiming: (json['workTiming'] ?? '').toString(),
      workWeek: (json['workWeek'] ?? '').toString(),
      reportsTo: resolvedReportsTo,
      bankName: (json['bankName'] ?? '').toString(),
      iban: (json['IBAN'] ?? json['iban'] ?? '').toString(),
      accountNumber: (json['accountNumber'] ?? '').toString(),
      iqamaNumber: (json['iqamaNumber'] ?? '').toString(),
      iqamaExpiry: (json['iqamaExpiry'] ?? '').toString(),
      nationalId: (json['nationalId'] ?? '').toString(),
      passportNumber: (json['passportNumber'] ?? '').toString(),
      passportExpiry: (json['passportExpiry'] ?? '').toString(),
      visaNumber: (json['visaNumber'] ?? '').toString(),
      visaExpiry: (json['visaExpiry'] ?? '').toString(),
      drivingLicense: (json['drivingLicense'] ?? '').toString(),
      drivingExpiry: (json['drivingExpiry'] ?? '').toString(),
      insuranceCompany: (json['insuranceCompany'] ?? '').toString(),
      insuranceNumber: (json['insuranceNumber'] ?? '').toString(),
      emergencyContact: (json['emergencyContact'] ?? '').toString(),
      emergencyPhone: (json['emergencyPhone'] ?? '').toString(),
      emergencyRelation: (json['emergencyRelation'] ?? '').toString(),
      medicalNotes: (json['medicalNotes'] ?? '').toString(),
      allergies: (json['allergies'] ?? '').toString(),
      photo: (json['photo'] ?? '').toString(),
      profileCompleteness: _asInt(json['profileCompleteness']),
      joiningDate: (json['joiningDate'] ?? cont?.startDate ?? '').toString(),
      probationEnd: (json['probationEnd'] ?? '').toString(),
      birthDate: (json['birthDate'] ?? '').toString(),
      facebook: (json['facebook'] ?? '').toString(),
      instagram: (json['instagram'] ?? '').toString(),
      linkedin: (json['linkedin'] ?? '').toString(),
      xcom: (json['xcom'] ?? '').toString(),
      systemTagUserId: (json['systemTagUserId'] ?? '').toString(),
      company: comp,
      contract: cont,
      departmentInfo: deptInfo,
      positionInfo: posInfo,
      branch: br,
      shift: sh,
      raw: json,
    );
  }
}

class BranchDetails {
  final String id;
  final String branchCode;
  final String branchNameArabic;
  final String branchNameEnglish;
  final String country;
  final String city;
  final String address;
  final String phone;
  final String email;
  final String status;
  final String gps;
  final double? longitude;
  final double? latitude;
  final int? radiusInMeters;
  final Map<String, dynamic> raw;

  const BranchDetails({
    required this.id,
    required this.branchCode,
    required this.branchNameArabic,
    required this.branchNameEnglish,
    required this.country,
    required this.city,
    required this.address,
    required this.phone,
    required this.email,
    required this.status,
    required this.gps,
    this.longitude,
    this.latitude,
    this.radiusInMeters,
    this.raw = const {},
  });

  String displayName(bool isArabic) {
    if (isArabic) {
      return branchNameArabic.isNotEmpty ? branchNameArabic : branchNameEnglish;
    }
    return branchNameEnglish.isNotEmpty ? branchNameEnglish : branchNameArabic;
  }

  factory BranchDetails.fromJson(Map<String, dynamic> json) {
    double? lon;
    double? lat;
    int? radius;
    final locRange = json['locationRange'];
    if (locRange is Map) {
      final coords = locRange['coordinates'];
      if (coords is List && coords.length >= 2) {
        lon = double.tryParse(coords[0].toString());
        lat = double.tryParse(coords[1].toString());
      }
      final r = locRange['radiusInMeters'] ?? locRange['radius'];
      if (r != null) {
        radius = _asInt(r);
      }
    }

    if (radius == null) {
      final directR = json['radiusInMeters'] ?? json['radius'] ?? json['geofenceRadius'];
      if (directR != null) {
        radius = _asInt(directR);
      }
    }

    final gpsStr = (json['gps'] ?? '').toString().trim();
    if ((lon == null || lat == null) && gpsStr.isNotEmpty) {
      final match = RegExp(r'(-?\d+\.\d+)\s*[, ]\s*(-?\d+\.\d+)').firstMatch(gpsStr);
      if (match != null) {
        try {
          var p1 = double.parse(match.group(1)!);
          var p2 = double.parse(match.group(2)!);
          if (p1 > 34 && p2 < 34) {
            lon = p1;
            lat = p2;
          } else {
            lat = p1;
            lon = p2;
          }
        } catch (_) {}
      }
    }

    if (lat != null && lon != null && lat > 34 && lon < 34) {
      final tmp = lat;
      lat = lon;
      lon = tmp;
    }

    return BranchDetails(
      id: (json['_id'] ?? '').toString(),
      branchCode: (json['branchId'] ?? '').toString(),
      branchNameArabic: (json['branchNameArabic'] ?? '').toString(),
      branchNameEnglish: (json['branchNameEnglish'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      gps: gpsStr,
      longitude: lon,
      latitude: lat,
      radiusInMeters: radius,
      raw: json,
    );
  }
}

class BranchesListResponse {
  final bool success;
  final int total;
  final int count;
  final int page;
  final int limit;
  final int totalPages;
  final List<BranchDetails> data;
  final Map<String, dynamic> raw;

  const BranchesListResponse({
    this.success = true,
    this.total = 0,
    this.count = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory BranchesListResponse.fromJson(Map<String, dynamic> json) {
    final list = <BranchDetails>[];
    if (json['data'] is List) {
      for (final item in json['data']) {
        if (item is Map<String, dynamic>) {
          list.add(BranchDetails.fromJson(item));
        }
      }
    }
    final rawTotal = json['total'];
    final total = rawTotal is num
        ? rawTotal.toInt()
        : (int.tryParse(rawTotal?.toString() ?? '') ?? list.length);

    final rawCount = json['count'];
    final count = rawCount is num
        ? rawCount.toInt()
        : (int.tryParse(rawCount?.toString() ?? '') ?? list.length);

    final rawPage = json['page'];
    final page = rawPage is num
        ? rawPage.toInt()
        : (int.tryParse(rawPage?.toString() ?? '') ?? 1);

    final rawLimit = json['limit'];
    final limit = rawLimit is num
        ? rawLimit.toInt()
        : (int.tryParse(rawLimit?.toString() ?? '') ?? 10);

    final rawTotalPages = json['totalPages'];
    final totalPages = rawTotalPages is num
        ? rawTotalPages.toInt()
        : (int.tryParse(rawTotalPages?.toString() ?? '') ?? 1);

    return BranchesListResponse(
      success: json['success'] != false,
      total: total,
      count: count,
      page: page,
      limit: limit,
      totalPages: totalPages,
      data: list,
      raw: json,
    );
  }
}

class ShiftDetails {
  final String id;
  final String shiftName;
  final String startTime;
  final String endTime;
  final int? breakMinutes;
  final int? gracePeriod;
  final num? workingHours;
  final List<String> weekend;
  final bool isNightShift;
  final bool isRemotely;
  final String status;
  final String companyId;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String createdByUsername;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const ShiftDetails({
    required this.id,
    required this.shiftName,
    required this.startTime,
    required this.endTime,
    this.breakMinutes,
    this.gracePeriod,
    this.workingHours,
    required this.weekend,
    required this.isNightShift,
    required this.isRemotely,
    required this.status,
    this.companyId = '',
    this.companyNameArabic = '',
    this.companyNameEnglish = '',
    this.createdByUsername = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String displayName(bool isArabic) {
    if (isArabic) {
      return shiftName.isNotEmpty ? shiftName : 'دوام صباحي';
    }

    final enRaw = (raw['shiftNameEnglish'] ??
            raw['nameEn'] ??
            raw['nameEnglish'] ??
            raw['titleEn'] ??
            '')
        .toString()
        .trim();
    if (enRaw.isNotEmpty) return enRaw;

    if (shiftName.isNotEmpty &&
        !RegExp(r'[\u0600-\u06FF]').hasMatch(shiftName)) {
      return shiftName;
    }

    final trimmed = shiftName.trim();
    const knownMap = <String, String>{
      'يوم السبت من 1 م الى 6 م': 'Saturday Shift (1:00 PM – 6:00 PM)',
      'يوم السبت من 1 م إلى 6 م': 'Saturday Shift (1:00 PM – 6:00 PM)',
      'شفت مسائي من 3:00 م الى 11 م': 'Evening Shift (3:00 PM – 11:00 PM)',
      'شفت مسائي من 3:00 م إلى 11 م': 'Evening Shift (3:00 PM – 11:00 PM)',
      'شفت مسائي من 5:30 م الى 12م': 'Evening Shift (5:30 PM – 12:00 AM)',
      'شفت مسائي من 5:30 م إلى 12م': 'Evening Shift (5:30 PM – 12:00 AM)',
      'شفت مسائي من 5:30 م الى 12 م': 'Evening Shift (5:30 PM – 12:00 AM)',
      'شفت مسائي من 5:30 م إلى 12 م': 'Evening Shift (5:30 PM – 12:00 AM)',
      'دوام من 9 ص الى 6 م خارجي': 'Field Shift (9:00 AM – 6:00 PM)',
      'دوام من 9 ص إلى 6 م خارجي': 'Field Shift (9:00 AM – 6:00 PM)',
      'دوام من 9 ص الى 6 م مكتبي': 'Office Shift (9:00 AM – 6:00 PM)',
      'دوام من 9 ص إلى 6 م مكتبي': 'Office Shift (9:00 AM – 6:00 PM)',
      'دوام صباحي': 'Morning Shift',
      'شفت صباحي': 'Morning Shift',
      'دوام مسائي': 'Evening Shift',
      'شفت مسائي': 'Evening Shift',
      'دوام ليلي': 'Night Shift',
      'شفت ليلي': 'Night Shift',
      'دوام عن بعد': 'Remote Shift',
      'دوام مكتبي': 'Office Shift',
      'دوام خارجي': 'Field Shift',
    };

    if (knownMap.containsKey(trimmed)) {
      return knownMap[trimmed]!;
    }

    String translated = trimmed;
    translated = translated.replaceAll('يوم السبت', 'Saturday Shift');
    translated = translated.replaceAll('السبت', 'Saturday');
    translated = translated.replaceAll('الأحد', 'Sunday');
    translated = translated.replaceAll('الاحد', 'Sunday');
    translated = translated.replaceAll('الإثنين', 'Monday');
    translated = translated.replaceAll('الاثنين', 'Monday');
    translated = translated.replaceAll('الثلاثاء', 'Tuesday');
    translated = translated.replaceAll('الأربعاء', 'Wednesday');
    translated = translated.replaceAll('الاربعاء', 'Wednesday');
    translated = translated.replaceAll('الخميس', 'Thursday');
    translated = translated.replaceAll('الجمعة', 'Friday');
    translated = translated.replaceAll('شفت مسائي', 'Evening Shift');
    translated = translated.replaceAll('دوام مسائي', 'Evening Shift');
    translated = translated.replaceAll('شفت صباحي', 'Morning Shift');
    translated = translated.replaceAll('دوام صباحي', 'Morning Shift');
    translated = translated.replaceAll('شفت ليلي', 'Night Shift');
    translated = translated.replaceAll('دوام ليلي', 'Night Shift');
    translated = translated.replaceAll('دوام', 'Shift');
    translated = translated.replaceAll('شفت', 'Shift');
    translated = translated.replaceAll('خارجي', 'Field');
    translated = translated.replaceAll('مكتبي', 'Office');
    translated = translated.replaceAll('عن بعد', 'Remote');
    translated = translated.replaceAll('عن بُعد', 'Remote');
    translated = translated.replaceAll('من', 'from');
    translated = translated.replaceAll('الى', 'to');
    translated = translated.replaceAll('إلى', 'to');
    translated = translated.replaceAll('ص', 'AM');
    translated = translated.replaceAll('م', 'PM');

    if (!RegExp(r'[\u0600-\u06FF]').hasMatch(translated)) {
      return translated.trim();
    }

    if (isNightShift) {
      return startTime.isNotEmpty && endTime.isNotEmpty
          ? 'Night Shift ($startTime – $endTime)'
          : 'Night Shift';
    }
    if (isRemotely) {
      return startTime.isNotEmpty && endTime.isNotEmpty
          ? 'Remote Shift ($startTime – $endTime)'
          : 'Remote Shift';
    }
    if (startTime.isNotEmpty && endTime.isNotEmpty) {
      return 'Standard Shift ($startTime – $endTime)';
    }
    return 'Standard Shift';
  }

  String companyDisplayName(bool isArabic) {
    if (isArabic && companyNameArabic.isNotEmpty) return companyNameArabic;
    if (!isArabic && companyNameEnglish.isNotEmpty) return companyNameEnglish;
    return companyNameArabic.isNotEmpty ? companyNameArabic : companyNameEnglish;
  }

  bool get isRemote => isRemotely;
  int? get gracePeriodMinutes => gracePeriod;

  factory ShiftDetails.fromJson(Map<String, dynamic> json) {
    String cId = '';
    String cNameAr = '';
    String cNameEn = '';
    if (json['companyId'] is Map<String, dynamic>) {
      final c = json['companyId'] as Map<String, dynamic>;
      cId = (c['_id'] ?? '').toString();
      cNameAr = (c['companyNameArabic'] ?? '').toString();
      cNameEn = (c['companyNameEnglish'] ?? '').toString();
    } else if (json['companyId'] is String) {
      cId = json['companyId'] as String;
    }

    String createdBy = '';
    if (json['createdBy'] is Map<String, dynamic>) {
      createdBy =
          ((json['createdBy'] as Map<String, dynamic>)['username'] ?? '')
              .toString();
    } else if (json['createdBy'] is String) {
      createdBy = json['createdBy'] as String;
    }

    return ShiftDetails(
      id: (json['_id'] ?? '').toString(),
      shiftName: (json['shiftName'] ?? '').toString(),
      startTime: (json['startTime'] ?? '').toString(),
      endTime: (json['endTime'] ?? '').toString(),
      breakMinutes: _asInt(json['breakMinutes']),
      gracePeriod: _asInt(json['gracePeriod']),
      workingHours: _asNum(json['workingHours']),
      weekend: _asStringList(json['weekend']),
      isNightShift: json['isNightShift'] == true,
      isRemotely: json['isRemotly'] == true ||
          json['isRemotely'] == true ||
          json['isRemotly']?.toString().toLowerCase() == 'true' ||
          json['isRemotely']?.toString().toLowerCase() == 'true',
      status: (json['status'] ?? '').toString(),
      companyId: cId,
      companyNameArabic: cNameAr,
      companyNameEnglish: cNameEn,
      createdByUsername: createdBy,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class ShiftsListResponse {
  final bool success;
  final String message;
  final int total;
  final int count;
  final int page;
  final int limit;
  final int totalPages;
  final List<ShiftDetails> data;
  final Map<String, dynamic> raw;

  const ShiftsListResponse({
    this.success = true,
    this.message = '',
    this.total = 0,
    this.count = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory ShiftsListResponse.fromJson(Map<String, dynamic> json) {
    final list = json['data'];
    final items = <ShiftDetails>[];
    if (list is List) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          items.add(ShiftDetails.fromJson(item));
        }
      }
    }
    return ShiftsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      total: (json['total'] as num?)?.toInt() ?? items.length,
      count: (json['count'] as num?)?.toInt() ?? items.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 10,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      data: items,
      raw: json,
    );
  }
}

class AuthTokens {
  final String accessToken;
  final String refreshToken;
  final int? expiresIn;
  final Map<String, dynamic> raw;

  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    this.expiresIn,
    this.raw = const {},
  });

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    return AuthTokens(
      accessToken: (json['accessToken'] ?? '').toString(),
      refreshToken: (json['refreshToken'] ?? '').toString(),
      expiresIn: _asInt(json['expiresIn']),
      raw: json,
    );
  }
}

class CompanyDetails {
  final String id;
  final String companyCode;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String commercialRegistration;
  final String email;
  final String taxNumber;
  final String logo;
  final String phone;
  final String website;
  final String country;
  final String city;
  final String address;
  final String postalCode;
  final String timezone;
  final String currency;
  final String language;
  final String status;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const CompanyDetails({
    required this.id,
    required this.companyCode,
    required this.companyNameArabic,
    required this.companyNameEnglish,
    required this.commercialRegistration,
    required this.email,
    required this.taxNumber,
    required this.logo,
    required this.phone,
    required this.website,
    required this.country,
    required this.city,
    required this.address,
    required this.postalCode,
    required this.timezone,
    required this.currency,
    required this.language,
    required this.status,
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  factory CompanyDetails.fromJson(Map<String, dynamic> json) {
    return CompanyDetails(
      id: (json['_id'] ?? '').toString(),
      companyCode: (json['companyCode'] ?? '').toString(),
      companyNameArabic: (json['companyNameArabic'] ?? '').toString(),
      companyNameEnglish: (json['companyNameEnglish'] ?? '').toString(),
      commercialRegistration:
          (json['commercialRegistration'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      taxNumber: (json['taxNumber'] ?? '').toString(),
      logo: (json['logo'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      website: (json['website'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      postalCode: (json['postalCode'] ?? '').toString(),
      timezone: (json['timezone'] ?? '').toString(),
      currency: (json['currency'] ?? '').toString(),
      language: (json['language'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class CompaniesListResponse {
  final bool success;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final int count;
  final List<CompanyDetails> data;
  final Map<String, dynamic> raw;

  const CompaniesListResponse({
    this.success = true,
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 0,
    this.count = 0,
    this.data = const [],
    this.raw = const {},
  });

  factory CompaniesListResponse.fromJson(Map<String, dynamic> json) {
    final list = <CompanyDetails>[];
    if (json['data'] is List) {
      for (final item in json['data']) {
        if (item is Map<String, dynamic>) {
          list.add(CompanyDetails.fromJson(item));
        }
      }
    }
    return CompaniesListResponse(
      success: json['success'] != false,
      total: (json['total'] as num?)?.toInt() ?? list.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 10,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      count: (json['count'] as num?)?.toInt() ?? list.length,
      data: list,
      raw: json,
    );
  }
}

class ContractDetails {
  final String id;
  final String companyId;
  final String employeeId;
  final String employeeNumber;
  final String employeeFirstName;
  final String employeeLastName;
  final String employeeFullNameArabic;
  final String employeeFullNameEnglish;
  final String contractNumber;
  final String contractType;
  final String startDate;
  final String endDate;
  final String renewalDate;
  final num? basicSalary;
  final List<String> benefits;
  final int? probationMonths;
  final String status;
  final String createdById;
  final String updatedById;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const ContractDetails({
    required this.id,
    this.companyId = '',
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeFirstName = '',
    this.employeeLastName = '',
    this.employeeFullNameArabic = '',
    this.employeeFullNameEnglish = '',
    required this.contractNumber,
    required this.contractType,
    required this.startDate,
    required this.endDate,
    required this.renewalDate,
    this.basicSalary,
    required this.benefits,
    this.probationMonths,
    required this.status,
    this.createdById = '',
    this.updatedById = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String employeeDisplayName(bool isArabic) {
    final fullAr = employeeFullNameArabic.trim();
    final fullEn = employeeFullNameEnglish.trim();
    final combined = '$employeeFirstName $employeeLastName'.trim();

    if (isArabic) {
      if (fullAr.isNotEmpty && HrBilingualLocalizer.hasArabic(fullAr)) {
        return HrBilingualLocalizer.employeeName(fullAr, true);
      }
      if (combined.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(combined, true);
      }
      if (fullAr.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(fullAr, true);
      }
      if (fullEn.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(fullEn, true);
      }
    } else {
      if (fullEn.isNotEmpty && !HrBilingualLocalizer.hasArabic(fullEn)) {
        return HrBilingualLocalizer.employeeName(fullEn, false);
      }
      if (combined.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(combined, false);
      }
      if (fullAr.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(fullAr, false);
      }
      if (fullEn.isNotEmpty) {
        return HrBilingualLocalizer.employeeName(fullEn, false);
      }
    }
    return employeeNumber;
  }

  String contractTypeLocalized(bool isArabic) {
    return HrBilingualLocalizer.contractType(contractType, isArabic);
  }

  String statusLocalized(bool isArabic) {
    return HrBilingualLocalizer.statusLabel(status, isArabic);
  }

  List<String> localizedBenefits(bool isArabic) {
    return benefits
        .map((b) => HrBilingualLocalizer.benefit(b, isArabic))
        .where((b) => b.trim().isNotEmpty)
        .toList();
  }

  factory ContractDetails.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empFn = '';
    String empLn = '';
    String empFullAr = '';
    String empFullEn = '';

    if (json['employeeId'] is Map<String, dynamic>) {
      final empMap = json['employeeId'] as Map<String, dynamic>;
      empId = (empMap['_id'] ?? empMap['id'] ?? '').toString();
      empNum = (empMap['employeeNumber'] ?? '').toString();
      empFn = (empMap['firstName'] ?? '').toString();
      empLn = (empMap['lastName'] ?? '').toString();
      empFullAr = (empMap['fullNameArabic'] ?? '').toString();
      empFullEn = (empMap['fullNameEnglish'] ?? '').toString();
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    String compId = '';
    if (json['companyId'] is Map<String, dynamic>) {
      compId = ((json['companyId'] as Map)['_id'] ?? '').toString();
    } else if (json['companyId'] != null) {
      compId = json['companyId'].toString();
    }

    String cById = '';
    if (json['createdBy'] is Map<String, dynamic>) {
      cById = ((json['createdBy'] as Map)['_id'] ?? '').toString();
    } else if (json['createdBy'] != null) {
      cById = json['createdBy'].toString();
    }

    String uById = '';
    if (json['updatedBy'] is Map<String, dynamic>) {
      uById = ((json['updatedBy'] as Map)['_id'] ?? '').toString();
    } else if (json['updatedBy'] != null) {
      uById = json['updatedBy'].toString();
    }

    return ContractDetails(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: compId,
      employeeId: empId,
      employeeNumber: empNum,
      employeeFirstName: empFn,
      employeeLastName: empLn,
      employeeFullNameArabic: empFullAr,
      employeeFullNameEnglish: empFullEn,
      contractNumber: (json['contractNumber'] ?? '').toString(),
      contractType: (json['contractType'] ?? '').toString(),
      startDate: (json['startDate'] ?? '').toString(),
      endDate: (json['endDate'] ?? '').toString(),
      renewalDate: (json['renewalDate'] ?? '').toString(),
      basicSalary: _asNum(json['basicSalary']),
      benefits: _asStringList(json['benefits']),
      probationMonths: _asInt(json['probationMonths']),
      status: (json['status'] ?? '').toString(),
      createdById: cById,
      updatedById: uById,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class DepartmentInfo {
  final String id;
  final String departmentCode;
  final String departmentNameArabic;
  final String departmentNameEnglish;
  final String description;
  final String status;
  final String managerId;
  final String branchId;
  final String branchNameArabic;
  final String branchNameEnglish;
  final String companyId;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const DepartmentInfo({
    required this.id,
    required this.departmentCode,
    required this.departmentNameArabic,
    required this.departmentNameEnglish,
    required this.description,
    required this.status,
    this.managerId = '',
    this.branchId = '',
    this.branchNameArabic = '',
    this.branchNameEnglish = '',
    this.companyId = '',
    this.companyNameArabic = '',
    this.companyNameEnglish = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String displayName(bool isArabic) {
    if (isArabic) {
      return departmentNameArabic.isNotEmpty
          ? departmentNameArabic
          : departmentNameEnglish;
    }
    return departmentNameEnglish.isNotEmpty
        ? departmentNameEnglish
        : departmentNameArabic;
  }

  String branchDisplayName(bool isArabic) {
    if (isArabic) {
      return branchNameArabic.isNotEmpty
          ? branchNameArabic
          : branchNameEnglish;
    }
    return branchNameEnglish.isNotEmpty
        ? branchNameEnglish
        : branchNameArabic;
  }

  String companyDisplayName(bool isArabic) {
    if (isArabic) {
      return companyNameArabic.isNotEmpty
          ? companyNameArabic
          : companyNameEnglish;
    }
    return companyNameEnglish.isNotEmpty
        ? companyNameEnglish
        : companyNameArabic;
  }

  factory DepartmentInfo.fromJson(Map<String, dynamic> json) {
    String bId = '';
    String bNameAr = '';
    String bNameEn = '';
    final branchRaw = json['branchId'];
    if (branchRaw is Map<String, dynamic>) {
      bId = (branchRaw['_id'] ?? '').toString();
      bNameAr = (branchRaw['branchNameArabic'] ?? '').toString();
      bNameEn = (branchRaw['branchNameEnglish'] ?? '').toString();
    } else if (branchRaw != null) {
      bId = branchRaw.toString();
    }

    String cId = '';
    String cNameAr = '';
    String cNameEn = '';
    final companyRaw = json['companyId'];
    if (companyRaw is Map<String, dynamic>) {
      cId = (companyRaw['_id'] ?? '').toString();
      cNameAr = (companyRaw['companyNameArabic'] ?? '').toString();
      cNameEn = (companyRaw['companyNameEnglish'] ?? '').toString();
    } else if (companyRaw != null) {
      cId = companyRaw.toString();
    }

    return DepartmentInfo(
      id: (json['_id'] ?? '').toString(),
      departmentCode:
          (json['departmentId'] ?? json['departmentCode'] ?? '').toString(),
      departmentNameArabic: (json['departmentNameArabic'] ?? '').toString(),
      departmentNameEnglish: (json['departmentNameEnglish'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      managerId: (json['managerId'] ?? '').toString(),
      branchId: bId,
      branchNameArabic: bNameAr,
      branchNameEnglish: bNameEn,
      companyId: cId,
      companyNameArabic: cNameAr,
      companyNameEnglish: cNameEn,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class DepartmentsListResponse {
  final bool success;
  final String message;
  final int total;
  final int count;
  final int page;
  final int limit;
  final int totalPages;
  final List<DepartmentInfo> data;
  final Map<String, dynamic> raw;

  const DepartmentsListResponse({
    this.success = true,
    this.message = '',
    this.total = 0,
    this.count = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory DepartmentsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <DepartmentInfo>[];
    if (json['data'] is List) {
      for (final item in json['data']) {
        if (item is Map<String, dynamic>) {
          list.add(DepartmentInfo.fromJson(item));
        }
      }
    }

    final rawTotal = json['total'] ?? json['counts']?['total'];
    final total = rawTotal is num
        ? rawTotal.toInt()
        : (int.tryParse(rawTotal?.toString() ?? '') ?? list.length);

    final rawCount = json['count'];
    final count = rawCount is num
        ? rawCount.toInt()
        : (int.tryParse(rawCount?.toString() ?? '') ?? list.length);

    final rawPage = json['page'] ?? json['pagination']?['page'];
    final page = rawPage is num
        ? rawPage.toInt()
        : (int.tryParse(rawPage?.toString() ?? '') ?? 1);

    final rawLimit = json['limit'] ?? json['pagination']?['limit'];
    final limit = rawLimit is num
        ? rawLimit.toInt()
        : (int.tryParse(rawLimit?.toString() ?? '') ?? 10);

    final rawTotalPages = json['totalPages'] ?? json['pagination']?['totalPages'];
    final totalPages = rawTotalPages is num
        ? rawTotalPages.toInt()
        : (int.tryParse(rawTotalPages?.toString() ?? '') ?? 1);

    return DepartmentsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      total: total,
      count: count,
      page: page,
      limit: limit,
      totalPages: totalPages,
      data: list,
      raw: json,
    );
  }
}

class PositionInfo {
  final String id;
  final String positionCode;
  final String titleArabic;
  final String titleEnglish;
  final String grade;
  final String salaryScale;
  final String description;
  final String status;
  final String branchId;
  final String branchNameArabic;
  final String branchNameEnglish;
  final String departmentId;
  final String departmentNameArabic;
  final String departmentNameEnglish;
  final String companyId;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const PositionInfo({
    required this.id,
    required this.positionCode,
    required this.titleArabic,
    required this.titleEnglish,
    required this.grade,
    required this.salaryScale,
    required this.description,
    required this.status,
    this.branchId = '',
    this.branchNameArabic = '',
    this.branchNameEnglish = '',
    this.departmentId = '',
    this.departmentNameArabic = '',
    this.departmentNameEnglish = '',
    this.companyId = '',
    this.companyNameArabic = '',
    this.companyNameEnglish = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String displayName(bool isArabic) {
    if (isArabic) {
      return titleArabic.isNotEmpty ? titleArabic : titleEnglish;
    }
    return titleEnglish.isNotEmpty ? titleEnglish : titleArabic;
  }

  String branchName(bool isArabic) {
    if (isArabic) {
      return branchNameArabic.isNotEmpty ? branchNameArabic : branchNameEnglish;
    }
    return branchNameEnglish.isNotEmpty ? branchNameEnglish : branchNameArabic;
  }

  String departmentName(bool isArabic) {
    if (isArabic) {
      return departmentNameArabic.isNotEmpty ? departmentNameArabic : departmentNameEnglish;
    }
    return departmentNameEnglish.isNotEmpty ? departmentNameEnglish : departmentNameArabic;
  }

  factory PositionInfo.fromJson(Map<String, dynamic> json) {
    String bId = '';
    String bNameAr = '';
    String bNameEn = '';
    if (json['branchId'] is Map<String, dynamic>) {
      final m = json['branchId'] as Map<String, dynamic>;
      bId = (m['_id'] ?? '').toString();
      bNameAr = (m['branchNameArabic'] ?? '').toString();
      bNameEn = (m['branchNameEnglish'] ?? '').toString();
    } else if (json['branchId'] != null) {
      bId = json['branchId'].toString();
    }

    String dId = '';
    String dNameAr = '';
    String dNameEn = '';
    if (json['departmentId'] is Map<String, dynamic>) {
      final m = json['departmentId'] as Map<String, dynamic>;
      dId = (m['_id'] ?? '').toString();
      dNameAr = (m['departmentNameArabic'] ?? '').toString();
      dNameEn = (m['departmentNameEnglish'] ?? '').toString();
    } else if (json['departmentId'] != null) {
      dId = json['departmentId'].toString();
    }

    String cId = '';
    String cNameAr = '';
    String cNameEn = '';
    if (json['companyId'] is Map<String, dynamic>) {
      final m = json['companyId'] as Map<String, dynamic>;
      cId = (m['_id'] ?? '').toString();
      cNameAr = (m['companyNameArabic'] ?? '').toString();
      cNameEn = (m['companyNameEnglish'] ?? '').toString();
    } else if (json['companyId'] != null) {
      cId = json['companyId'].toString();
    }

    return PositionInfo(
      id: (json['_id'] ?? '').toString(),
      positionCode: (json['positionCode'] ?? '').toString(),
      titleArabic: (json['titleArabic'] ?? '').toString(),
      titleEnglish: (json['titleEnglish'] ?? '').toString(),
      grade: (json['grade'] ?? '').toString(),
      salaryScale: (json['salaryScale'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      branchId: bId,
      branchNameArabic: bNameAr,
      branchNameEnglish: bNameEn,
      departmentId: dId,
      departmentNameArabic: dNameAr,
      departmentNameEnglish: dNameEn,
      companyId: cId,
      companyNameArabic: cNameAr,
      companyNameEnglish: cNameEn,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class PositionsListResponse {
  final bool success;
  final String message;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;
  final List<PositionInfo> data;
  final Map<String, dynamic> raw;

  const PositionsListResponse({
    this.success = true,
    this.message = '',
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.hasNextPage = false,
    this.hasPreviousPage = false,
    this.data = const [],
    this.raw = const {},
  });

  factory PositionsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <PositionInfo>[];
    if (json['data'] is List) {
      for (final item in json['data']) {
        if (item is Map<String, dynamic>) {
          list.add(PositionInfo.fromJson(item));
        }
      }
    }
    final countsMap = json['counts'] is Map<String, dynamic>
        ? json['counts'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final paginationMap = json['pagination'] is Map<String, dynamic>
        ? json['pagination'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawTotal = countsMap['total'];
    final total = rawTotal is num
        ? rawTotal.toInt()
        : (int.tryParse(rawTotal?.toString() ?? '') ?? list.length);

    final rawPage = paginationMap['page'];
    final page = rawPage is num
        ? rawPage.toInt()
        : (int.tryParse(rawPage?.toString() ?? '') ?? 1);

    final rawLimit = paginationMap['limit'];
    final limit = rawLimit is num
        ? rawLimit.toInt()
        : (int.tryParse(rawLimit?.toString() ?? '') ?? 10);

    final rawTotalPages = paginationMap['totalPages'];
    final totalPages = rawTotalPages is num
        ? rawTotalPages.toInt()
        : (int.tryParse(rawTotalPages?.toString() ?? '') ?? 1);
    final hasNext = paginationMap['hasNextPage'] == true;
    final hasPrev = paginationMap['hasPreviousPage'] == true;

    return PositionsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      total: total,
      page: page,
      limit: limit,
      totalPages: totalPages,
      hasNextPage: hasNext,
      hasPreviousPage: hasPrev,
      data: list,
      raw: json,
    );
  }
}

class EmployeeCounts {
  final int total;
  final int active;
  final int inactive;
  final int deleted;
  final int systemEmployees;

  const EmployeeCounts({
    this.total = 0,
    this.active = 0,
    this.inactive = 0,
    this.deleted = 0,
    this.systemEmployees = 0,
  });

  factory EmployeeCounts.fromJson(Map<String, dynamic> json) {
    return EmployeeCounts(
      total: (json['total'] as num?)?.toInt() ?? 0,
      active: (json['active'] as num?)?.toInt() ?? 0,
      inactive: (json['inactive'] as num?)?.toInt() ?? 0,
      deleted: (json['deleted'] as num?)?.toInt() ?? 0,
      systemEmployees: (json['systemEmployees'] as num?)?.toInt() ?? 0,
    );
  }
}

class EmployeesListResponse {
  final bool success;
  final String message;
  final EmployeeCounts counts;
  final List<EmployeeDetails> employees;
  final int page;
  final int limit;
  final int totalPages;
  final Map<String, dynamic> raw;

  const EmployeesListResponse({
    this.success = true,
    this.message = '',
    this.counts = const EmployeeCounts(),
    this.employees = const [],
    this.page = 1,
    this.limit = 100,
    this.totalPages = 1,
    this.raw = const {},
  });

  int get total => counts.total > 0 ? counts.total : employees.length;

  factory EmployeesListResponse.fromJson(Map<String, dynamic> json) {
    final list = <EmployeeDetails>[];
    final rawList = json['data'] ?? json['employees'];
    if (rawList is List) {
      for (final item in rawList) {
        if (item is Map<String, dynamic>) {
          list.add(EmployeeDetails.fromJson(item));
        }
      }
    }

    final countsJson = json['counts'] is Map<String, dynamic>
        ? json['counts'] as Map<String, dynamic>
        : <String, dynamic>{};

    final pagination = json['pagination'] is Map<String, dynamic>
        ? json['pagination'] as Map<String, dynamic>
        : <String, dynamic>{};

    return EmployeesListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      counts: EmployeeCounts.fromJson(countsJson),
      employees: list,
      page: int.tryParse(pagination['page']?.toString() ?? '1') ?? 1,
      limit: int.tryParse(pagination['limit']?.toString() ?? '100') ?? 100,
      totalPages: (pagination['totalPages'] as num?)?.toInt() ?? 1,
      raw: json,
    );
  }
}

class CountryDistributionItem {
  final String country;
  final String countryCode;
  final int employeeCount;
  final double percentage;
  final double? latitude;
  final double? longitude;
  final Map<String, dynamic> raw;

  const CountryDistributionItem({
    required this.country,
    required this.countryCode,
    required this.employeeCount,
    required this.percentage,
    this.latitude,
    this.longitude,
    this.raw = const {},
  });

  /// Normalized percentage on a 0-100 scale (e.g. 83.33 for 83.33%).
  /// Handles both formats gracefully: already scaled (83.33) or fraction (0.8333).
  double get displayPercentage {
    if (percentage > 1.0) {
      return percentage;
    }
    return percentage * 100;
  }

  String get flagEmoji {
    final code = countryCode.trim().toUpperCase();
    if (code.length == 2) {
      final first = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
      final second = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
      return String.fromCharCode(first) + String.fromCharCode(second);
    }
    final cLower = country.toLowerCase();
    if (cLower.contains('saudi')) return '🇸🇦';
    if (cLower.contains('egypt')) return '🇪🇬';
    if (cLower.contains('sudan')) return '🇸🇩';
    if (cLower.contains('india')) return '🇮🇳';
    if (cLower.contains('bangladesh')) return '🇧🇩';
    if (cLower.contains('syria')) return '🇸🇾';
    if (cLower.contains('yemen')) return '🇾🇪';
    return '🌐';
  }

  factory CountryDistributionItem.fromJson(Map<String, dynamic> json) {
    double? lat;
    double? lng;
    final coords = json['coordinates'];
    if (coords is List && coords.length >= 2) {
      lat = (coords[0] as num?)?.toDouble();
      lng = (coords[1] as num?)?.toDouble();
    }
    return CountryDistributionItem(
      country: (json['country'] ?? '').toString(),
      countryCode: (json['countryCode'] ?? '').toString(),
      employeeCount: (json['employeeCount'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
      latitude: lat,
      longitude: lng,
      raw: json,
    );
  }
}

class CountryDistributionResponse {
  final bool success;
  final String message;
  final int totalEmployees;
  final int totalCountries;
  final List<CountryDistributionItem> data;
  final Map<String, dynamic> raw;

  const CountryDistributionResponse({
    this.success = true,
    this.message = '',
    this.totalEmployees = 0,
    this.totalCountries = 0,
    this.data = const [],
    this.raw = const {},
  });

  factory CountryDistributionResponse.fromJson(Map<String, dynamic> json) {
    final items = <CountryDistributionItem>[];
    final list = json['data'];
    if (list is List) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          items.add(CountryDistributionItem.fromJson(item));
        }
      }
    }
    return CountryDistributionResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      totalEmployees: (json['totalEmployees'] as num?)?.toInt() ?? 0,
      totalCountries: (json['totalCountries'] as num?)?.toInt() ?? 0,
      data: items,
      raw: json,
    );
  }
}

class ProfileCompletenessData {
  final String employeeId;
  final String employeeNumber;
  final String companyId;
  final int profileCompleteness;
  final int totalFields;
  final int completedFields;
  final int missingFieldsCount;
  final int invalidFieldsCount;
  final List<String> missingFields;
  final List<String> invalidFields;
  final Map<String, dynamic> raw;

  const ProfileCompletenessData({
    required this.employeeId,
    required this.employeeNumber,
    required this.companyId,
    required this.profileCompleteness,
    required this.totalFields,
    required this.completedFields,
    required this.missingFieldsCount,
    required this.invalidFieldsCount,
    this.missingFields = const [],
    this.invalidFields = const [],
    this.raw = const {},
  });

  factory ProfileCompletenessData.fromJson(Map<String, dynamic> json) {
    final missing = <String>[];
    if (json['missingFields'] is List) {
      for (final item in json['missingFields']) {
        if (item != null) missing.add(item.toString());
      }
    }
    final invalid = <String>[];
    if (json['invalidFields'] is List) {
      for (final item in json['invalidFields']) {
        if (item != null) invalid.add(item.toString());
      }
    }

    return ProfileCompletenessData(
      employeeId: (json['employeeId'] ?? '').toString(),
      employeeNumber: (json['employeeNumber'] ?? '').toString(),
      companyId: (json['companyId'] ?? '').toString(),
      profileCompleteness: (json['profileCompleteness'] as num?)?.toInt() ?? 0,
      totalFields: (json['totalFields'] as num?)?.toInt() ?? 0,
      completedFields: (json['completedFields'] as num?)?.toInt() ?? 0,
      missingFieldsCount: (json['missingFieldsCount'] as num?)?.toInt() ?? 0,
      invalidFieldsCount: (json['invalidFieldsCount'] as num?)?.toInt() ?? 0,
      missingFields: missing,
      invalidFields: invalid,
      raw: json,
    );
  }
}

class ProfileCompletenessResponse {
  final bool success;
  final String message;
  final ProfileCompletenessData? data;
  final Map<String, dynamic> raw;

  const ProfileCompletenessResponse({
    this.success = true,
    this.message = '',
    this.data,
    this.raw = const {},
  });

  factory ProfileCompletenessResponse.fromJson(Map<String, dynamic> json) {
    return ProfileCompletenessResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      data: json['data'] is Map<String, dynamic>
          ? ProfileCompletenessData.fromJson(
              json['data'] as Map<String, dynamic>,
            )
          : null,
      raw: json,
    );
  }
}

// ─── ATTENDANCE & TIME TRACKING MODELS ─────────────────────────────────────────

class AttendanceRecord {
  final String id;
  final String attendanceId;
  final String employeeId;
  final String employeeNumber;
  final String employeeCode;
  final String employeeFullNameArabic;
  final String employeeFullNameEnglish;
  final String companyId;
  final String companyCode;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String branchId;
  final String branchNameArabic;
  final String branchNameEnglish;
  final String departmentId;
  final String departmentNameArabic;
  final String departmentNameEnglish;
  final String date;
  final String shiftId;
  final String checkIn;
  final String? checkOut;
  final num lateMinutes;
  final num earlyLeaveMinutes;
  final num breakMinutes;
  final num workedHours;
  final String workedHoursInText;
  final num overtimeHours;
  final bool isDelay;
  final num numberOfHoursOfDelay;
  final num numberOfExcessHours;
  final String attendanceStatus;
  final String device;
  final String ipAddress;
  final String gps;
  final String notes;
  final String? approvedBy;
  final String? createdBy;
  final String? updatedBy;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const AttendanceRecord({
    required this.id,
    required this.attendanceId,
    required this.employeeId,
    this.employeeNumber = '',
    this.employeeCode = '',
    this.employeeFullNameArabic = '',
    this.employeeFullNameEnglish = '',
    this.companyId = '',
    this.companyCode = '',
    this.companyNameArabic = '',
    this.companyNameEnglish = '',
    this.branchId = '',
    this.branchNameArabic = '',
    this.branchNameEnglish = '',
    this.departmentId = '',
    this.departmentNameArabic = '',
    this.departmentNameEnglish = '',
    required this.date,
    this.shiftId = '',
    required this.checkIn,
    this.checkOut,
    this.lateMinutes = 0,
    this.earlyLeaveMinutes = 0,
    this.breakMinutes = 0,
    this.workedHours = 0,
    this.workedHoursInText = '',
    this.overtimeHours = 0,
    this.isDelay = false,
    this.numberOfHoursOfDelay = 0,
    this.numberOfExcessHours = 0,
    this.attendanceStatus = 'present',
    this.device = 'Mobile Application',
    this.ipAddress = '',
    this.gps = '',
    this.notes = '',
    this.approvedBy,
    this.createdBy,
    this.updatedBy,
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  bool get isCheckedIn => checkIn.isNotEmpty;
  bool get isCheckedOut => checkOut != null && checkOut!.isNotEmpty;
  bool get isLate => isDelay || lateMinutes > 0 || numberOfHoursOfDelay > 0;
  bool get isEarlyLeave => earlyLeaveMinutes > 0;
  bool get hasOvertime => overtimeHours > 0 || numberOfExcessHours > 0;

  AttendanceRecord copyWith({
    String? id,
    String? attendanceId,
    String? employeeId,
    String? employeeNumber,
    String? employeeCode,
    String? employeeFullNameArabic,
    String? employeeFullNameEnglish,
    String? companyId,
    String? companyCode,
    String? companyNameArabic,
    String? companyNameEnglish,
    String? branchId,
    String? branchNameArabic,
    String? branchNameEnglish,
    String? departmentId,
    String? departmentNameArabic,
    String? departmentNameEnglish,
    String? date,
    String? shiftId,
    String? checkIn,
    String? checkOut,
    num? lateMinutes,
    num? earlyLeaveMinutes,
    num? breakMinutes,
    num? workedHours,
    String? workedHoursInText,
    num? overtimeHours,
    bool? isDelay,
    num? numberOfHoursOfDelay,
    num? numberOfExcessHours,
    String? attendanceStatus,
    String? device,
    String? ipAddress,
    String? gps,
    String? notes,
    String? approvedBy,
    String? createdBy,
    String? updatedBy,
    String? createdAt,
    String? updatedAt,
    Map<String, dynamic>? raw,
  }) {
    return AttendanceRecord(
      id: id ?? this.id,
      attendanceId: attendanceId ?? this.attendanceId,
      employeeId: employeeId ?? this.employeeId,
      employeeNumber: employeeNumber ?? this.employeeNumber,
      employeeCode: employeeCode ?? this.employeeCode,
      employeeFullNameArabic:
          employeeFullNameArabic ?? this.employeeFullNameArabic,
      employeeFullNameEnglish:
          employeeFullNameEnglish ?? this.employeeFullNameEnglish,
      companyId: companyId ?? this.companyId,
      companyCode: companyCode ?? this.companyCode,
      companyNameArabic: companyNameArabic ?? this.companyNameArabic,
      companyNameEnglish: companyNameEnglish ?? this.companyNameEnglish,
      branchId: branchId ?? this.branchId,
      branchNameArabic: branchNameArabic ?? this.branchNameArabic,
      branchNameEnglish: branchNameEnglish ?? this.branchNameEnglish,
      departmentId: departmentId ?? this.departmentId,
      departmentNameArabic: departmentNameArabic ?? this.departmentNameArabic,
      departmentNameEnglish:
          departmentNameEnglish ?? this.departmentNameEnglish,
      date: date ?? this.date,
      shiftId: shiftId ?? this.shiftId,
      checkIn: checkIn ?? this.checkIn,
      checkOut: checkOut ?? this.checkOut,
      lateMinutes: lateMinutes ?? this.lateMinutes,
      earlyLeaveMinutes: earlyLeaveMinutes ?? this.earlyLeaveMinutes,
      breakMinutes: breakMinutes ?? this.breakMinutes,
      workedHours: workedHours ?? this.workedHours,
      workedHoursInText:workedHoursInText ?? this.workedHoursInText,
      overtimeHours: overtimeHours ?? this.overtimeHours,
      isDelay: isDelay ?? this.isDelay,
      numberOfHoursOfDelay: numberOfHoursOfDelay ?? this.numberOfHoursOfDelay,
      numberOfExcessHours: numberOfExcessHours ?? this.numberOfExcessHours,
      attendanceStatus: attendanceStatus ?? this.attendanceStatus,
      device: device ?? this.device,
      ipAddress: ipAddress ?? this.ipAddress,
      gps: gps ?? this.gps,
      notes: notes ?? this.notes,
      approvedBy: approvedBy ?? this.approvedBy,
      createdBy: createdBy ?? this.createdBy,
      updatedBy: updatedBy ?? this.updatedBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      raw: raw ?? this.raw,
    );
  }

  String employeeDisplayName(bool isArabic) {
    if (isArabic) {
      return employeeFullNameArabic.isNotEmpty
          ? employeeFullNameArabic
          : employeeFullNameEnglish;
    }
    return employeeFullNameEnglish.isNotEmpty
        ? employeeFullNameEnglish
        : employeeFullNameArabic;
  }

  String branchDisplayName(bool isArabic) {
    if (isArabic) {
      return branchNameArabic.isNotEmpty
          ? branchNameArabic
          : branchNameEnglish;
    }
    return branchNameEnglish.isNotEmpty
        ? branchNameEnglish
        : branchNameArabic;
  }

  String departmentDisplayName(bool isArabic) {
    if (isArabic) {
      return departmentNameArabic.isNotEmpty
          ? departmentNameArabic
          : departmentNameEnglish;
    }
    return departmentNameEnglish.isNotEmpty
        ? departmentNameEnglish
        : departmentNameArabic;
  }

  String statusDisplayName(bool isArabic) {
    final s = attendanceStatus.toLowerCase().trim();
    switch (s) {
      case 'present':
        return isArabic ? 'حاضر' : 'Present';
      case 'business-trip':
      case 'businesstrip':
        return isArabic ? 'مهمة عمل' : 'Business Trip';
      case 'absent':
        return isArabic ? 'غائب' : 'Absent';
      case 'late':
        return isArabic ? 'متأخر' : 'Late';
      case 'leave':
        return isArabic ? 'إجازة' : 'Leave';
      default:
        return attendanceStatus.isNotEmpty
            ? attendanceStatus
            : (isArabic ? 'حاضر' : 'Present');
    }
  }

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empCode = '';
    String empNameAr = '';
    String empNameEn = '';
    final empRaw = json['employeeId'];
    if (empRaw is Map) {
      empId = (empRaw['_id'] ?? empRaw['id'] ?? '').toString();
      empNum = (empRaw['employeeNumber'] ?? '').toString();
      empCode = (empRaw['employeeCode'] ?? '').toString();
      empNameAr = (empRaw['fullNameArabic'] ?? '').toString();
      empNameEn = (empRaw['fullNameEnglish'] ?? '').toString();
    } else if (empRaw != null) {
      empId = empRaw.toString();
    }

    String compId = '';
    String compCode = '';
    String compNameAr = '';
    String compNameEn = '';
    final compRaw = json['companyId'];
    if (compRaw is Map) {
      compId = (compRaw['_id'] ?? compRaw['id'] ?? '').toString();
      compCode = (compRaw['companyCode'] ?? '').toString();
      compNameAr = (compRaw['companyNameArabic'] ?? '').toString();
      compNameEn = (compRaw['companyNameEnglish'] ?? '').toString();
    } else if (compRaw != null) {
      compId = compRaw.toString();
    }

    String brId = '';
    String brNameAr = '';
    String brNameEn = '';
    final brRaw = json['branchId'];
    if (brRaw is Map) {
      brId = (brRaw['_id'] ?? brRaw['id'] ?? '').toString();
      brNameAr = (brRaw['branchNameArabic'] ?? '').toString();
      brNameEn = (brRaw['branchNameEnglish'] ?? '').toString();
    } else if (brRaw != null) {
      brId = brRaw.toString();
    }

    String depId = '';
    String depNameAr = '';
    String depNameEn = '';
    final depRaw = json['departmentId'];
    if (depRaw is Map) {
      depId = (depRaw['_id'] ?? depRaw['id'] ?? '').toString();
      depNameAr = (depRaw['departmentNameArabic'] ?? '').toString();
      depNameEn = (depRaw['departmentNameEnglish'] ?? '').toString();
    } else if (depRaw != null) {
      depId = depRaw.toString();
    }

    String shId = '';
    final shRaw = json['shiftId'];
    if (shRaw is Map) {
      shId = (shRaw['_id'] ?? shRaw['id'] ?? '').toString();
    } else if (shRaw != null) {
      shId = shRaw.toString();
    }

    num parseNum(dynamic val) {
      if (val is num) return val;
      if (val != null) return num.tryParse(val.toString()) ?? 0;
      return 0;
    }

    final lateMins = parseNum(json['lateMinutes']);
    final isDelayVal = json['is_delay'] == true || lateMins > 0;
    final delayHours = parseNum(json['number_of_hours_of_delay']);

    return AttendanceRecord(
      id: (json['_id'] ?? '').toString(),
      attendanceId: (json['attendanceId'] ?? '').toString(),
      employeeId: empId,
      employeeNumber: empNum,
      employeeCode: empCode,
      employeeFullNameArabic: empNameAr,
      employeeFullNameEnglish: empNameEn,
      companyId: compId,
      companyCode: compCode,
      companyNameArabic: compNameAr,
      companyNameEnglish: compNameEn,
      branchId: brId,
      branchNameArabic: brNameAr,
      branchNameEnglish: brNameEn,
      departmentId: depId,
      departmentNameArabic: depNameAr,
      departmentNameEnglish: depNameEn,
      date: (json['date'] ?? '').toString(),
      shiftId: shId,
      checkIn: (json['checkIn'] ?? '').toString(),
      checkOut: json['checkOut']?.toString(),
      lateMinutes: lateMins,
      earlyLeaveMinutes: parseNum(json['earlyLeaveMinutes']),
      breakMinutes: parseNum(json['breakMinutes']),
      workedHours: parseNum(json['workedHours']),
      workedHoursInText: (json['workedHoursInText'] ?? '').toString().trim(),
      overtimeHours: parseNum(json['overtimeHours']),
      isDelay: isDelayVal,
      numberOfHoursOfDelay: delayHours > 0
          ? delayHours
          : (lateMins > 0 ? double.parse((lateMins / 60.0).toStringAsFixed(2)) : 0),
      numberOfExcessHours: parseNum(json['number_of_excess_hours']),
      attendanceStatus: (json['attendanceStatus'] ?? 'present').toString(),
      device: (json['device'] ?? 'Mobile Application').toString(),
      ipAddress: (json['ipAddress'] ?? '').toString(),
      gps: (json['gps'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      approvedBy: json['approvedBy']?.toString(),
      createdBy: json['createdBy']?.toString(),
      updatedBy: json['updatedBy']?.toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class AttendanceListResponse {
  final bool success;
  final int total;
  final int count;
  final int page;
  final int limit;
  final int totalPages;
  final List<AttendanceRecord> data;
  final Map<String, dynamic> raw;

  const AttendanceListResponse({
    this.success = true,
    this.total = 0,
    this.count = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory AttendanceListResponse.fromJson(Map<String, dynamic> json) {
    final list = <AttendanceRecord>[]; 
    if (json['data'] is List) {
      for (final item in json['data']) {
        if (item is Map<String, dynamic>) {
          list.add(AttendanceRecord.fromJson(item));
        }
      }
    }

    return AttendanceListResponse(
      success: json['success'] != false,
      total: (json['total'] as num?)?.toInt() ?? list.length,
      count: (json['count'] as num?)?.toInt() ?? list.length,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 10,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
      data: list,
      raw: json,
    );
  }
}

class AttendanceAnalyticsSummary {
  final int totalRecords;
  final int presentRecords;
  final int absentRecords;
  final int lateRecords;
  final int delayedRecords;
  final int recordsMissingCheckIn;
  final int recordsMissingCheckOut;
  final int approvedRecords;
  final num totalLateMinutes;
  final num totalEarlyLeaveMinutes;
  final num totalBreakMinutes;
  final num totalWorkedHours;
  final num totalOvertimeHours;
  final num totalDelayHours;
  final num totalExcessHours;
  final int totalEmployees;
  final num averageWorkedHours;

  const AttendanceAnalyticsSummary({
    this.totalRecords = 0,
    this.presentRecords = 0,
    this.absentRecords = 0,
    this.lateRecords = 0,
    this.delayedRecords = 0,
    this.recordsMissingCheckIn = 0,
    this.recordsMissingCheckOut = 0,
    this.approvedRecords = 0,
    this.totalLateMinutes = 0,
    this.totalEarlyLeaveMinutes = 0,
    this.totalBreakMinutes = 0,
    this.totalWorkedHours = 0,
    this.totalOvertimeHours = 0,
    this.totalDelayHours = 0,
    this.totalExcessHours = 0,
    this.totalEmployees = 0,
    this.averageWorkedHours = 0,
  });

  factory AttendanceAnalyticsSummary.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsSummary(
      totalRecords: (json['totalRecords'] as num?)?.toInt() ?? 0,
      presentRecords: (json['presentRecords'] as num?)?.toInt() ?? 0,
      absentRecords: (json['absentRecords'] as num?)?.toInt() ?? 0,
      lateRecords: (json['lateRecords'] as num?)?.toInt() ?? 0,
      delayedRecords: (json['delayedRecords'] as num?)?.toInt() ?? 0,
      recordsMissingCheckIn:
          (json['recordsMissingCheckIn'] as num?)?.toInt() ?? 0,
      recordsMissingCheckOut:
          (json['recordsMissingCheckOut'] as num?)?.toInt() ?? 0,
      approvedRecords: (json['approvedRecords'] as num?)?.toInt() ?? 0,
      totalLateMinutes: (json['totalLateMinutes'] as num?) ?? 0,
      totalEarlyLeaveMinutes: (json['totalEarlyLeaveMinutes'] as num?) ?? 0,
      totalBreakMinutes: (json['totalBreakMinutes'] as num?) ?? 0,
      totalWorkedHours: (json['totalWorkedHours'] as num?) ?? 0,
      totalOvertimeHours: (json['totalOvertimeHours'] as num?) ?? 0,
      totalDelayHours: (json['totalDelayHours'] as num?) ?? 0,
      totalExcessHours: (json['totalExcessHours'] as num?) ?? 0,
      totalEmployees: (json['totalEmployees'] as num?)?.toInt() ?? 0,
      averageWorkedHours: (json['averageWorkedHours'] as num?) ?? 0,
    );
  }
}

class AttendanceStatusBreakdown {
  final int count;
  final String status;

  const AttendanceStatusBreakdown({this.count = 0, this.status = ''});

  factory AttendanceStatusBreakdown.fromJson(Map<String, dynamic> json) {
    return AttendanceStatusBreakdown(
      count: (json['count'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? '').toString(),
    );
  }
}

class AttendanceAnalyticsDailyTrend {
  final int totalRecords;
  final num workedHours;
  final num overtimeHours;
  final num lateMinutes;
  final int present;
  final int absent;
  final int late;
  final String date;

  const AttendanceAnalyticsDailyTrend({
    this.totalRecords = 0,
    this.workedHours = 0,
    this.overtimeHours = 0,
    this.lateMinutes = 0,
    this.present = 0,
    this.absent = 0,
    this.late = 0,
    this.date = '',
  });

  factory AttendanceAnalyticsDailyTrend.fromJson(Map<String, dynamic> json) {
    return AttendanceAnalyticsDailyTrend(
      totalRecords: (json['totalRecords'] as num?)?.toInt() ?? 0,
      workedHours: (json['workedHours'] as num?) ?? 0,
      overtimeHours: (json['overtimeHours'] as num?) ?? 0,
      lateMinutes: (json['lateMinutes'] as num?) ?? 0,
      present: (json['present'] as num?)?.toInt() ?? 0,
      absent: (json['absent'] as num?)?.toInt() ?? 0,
      late: (json['late'] as num?)?.toInt() ?? 0,
      date: (json['date'] ?? '').toString(),
    );
  }
}

class AttendanceAnalyticsResponse {
  final bool success;
  final String message;
  final AttendanceAnalyticsSummary summary;
  final List<AttendanceStatusBreakdown> statusBreakdown;
  final List<AttendanceAnalyticsDailyTrend> dailyTrend;
  final List<AttendanceRecord> data;
  final Map<String, dynamic> raw;

  const AttendanceAnalyticsResponse({
    this.success = true,
    this.message = '',
    this.summary = const AttendanceAnalyticsSummary(),
    this.statusBreakdown = const [],
    this.dailyTrend = const [],
    this.data = const [],
    this.raw = const {},
  });

  factory AttendanceAnalyticsResponse.fromJson(Map<String, dynamic> json) {
    final statusList = <AttendanceStatusBreakdown>[];
    if (json['statusBreakdown'] is List) {
      for (final s in json['statusBreakdown']) {
        if (s is Map<String, dynamic>) {
          statusList.add(AttendanceStatusBreakdown.fromJson(s));
        }
      }
    }

    final trendList = <AttendanceAnalyticsDailyTrend>[];
    if (json['dailyTrend'] is List) {
      for (final t in json['dailyTrend']) {
        if (t is Map<String, dynamic>) {
          trendList.add(AttendanceAnalyticsDailyTrend.fromJson(t));
        }
      }
    }

    final dataList = <AttendanceRecord>[];
    if (json['data'] is List) {
      for (final d in json['data']) {
        if (d is Map<String, dynamic>) {
          dataList.add(AttendanceRecord.fromJson(d));
        }
      }
    }

    return AttendanceAnalyticsResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      summary: json['summary'] is Map<String, dynamic>
          ? AttendanceAnalyticsSummary.fromJson(
              json['summary'] as Map<String, dynamic>,
            )
          : const AttendanceAnalyticsSummary(),
      statusBreakdown: statusList,
      dailyTrend: trendList,
      data: dataList,
      raw: json,
    );
  }
}

class AttendanceActionResult {
  final bool success;
  final String message;
  final int statusCode;
  final AttendanceRecord? record;
  final Map<String, dynamic> raw;

  const AttendanceActionResult({
    required this.success,
    required this.message,
    this.statusCode = 200,
    this.record,
    this.raw = const {},
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// LEAVE MANAGEMENT MODELS (LEAVE TYPES, BALANCES, REQUESTS)
// ─────────────────────────────────────────────────────────────────────────────

String resolveLeaveName({
  required String nameAr,
  required String nameEn,
  String code = '',
  required bool isArabic,
}) {
  if (isArabic) {
    if (nameAr.trim().isNotEmpty) return nameAr.trim();
    final combined = '$nameAr $nameEn $code'.toLowerCase();
    if (code == '1' || combined.contains('annual') || combined.contains('سنو')) return 'إجازة سنوية';
    if (code == '2' || combined.contains('sick') || combined.contains('مرض')) return 'إجازة مرضية';
    if (code == '4' || combined.contains('marr') || combined.contains('زواج')) return 'إجازة زواج';
    if (code == '5' || combined.contains('patern') || combined.contains('ابو')) return 'إجازة أبوة';
    if (combined.contains('matern') || combined.contains('اموم')) return 'إجازة أمومة';
    if (code == '6' || combined.contains('hajj') || combined.contains('حج')) return 'إجازة حج';
    if (combined.contains('umrah') || combined.contains('عمر')) return 'إجازة عمرة';
    if (code == '3' || combined.contains('bereav') || combined.contains('death') || combined.contains('وفا')) return 'إجازة وفاة';
    return nameEn.isNotEmpty ? nameEn : 'إجازة';
  }

  // English requested:
  final hasLatin = RegExp(r'[a-zA-Z]').hasMatch(nameEn);
  if (hasLatin && nameEn.trim().isNotEmpty) {
    return nameEn.trim();
  }

  final combined = '$nameAr $nameEn $code'.replaceAll('إ', 'ا').replaceAll('أ', 'ا').replaceAll('آ', 'ا').toLowerCase();
  if (code == '1' || combined.contains('سنو') || combined.contains('annual')) {
    return 'Annual Leave';
  }
  if (code == '2' || combined.contains('مرض') || combined.contains('sick')) {
    return 'Sick Leave';
  }
  if (code == '4' || combined.contains('زواج') || combined.contains('marr')) {
    return 'Marriage Leave';
  }
  if (code == '5' || combined.contains('ابو') || combined.contains('patern')) {
    return 'Paternity Leave';
  }
  if (combined.contains('اموم') || combined.contains('matern')) {
    return 'Maternity Leave';
  }
  if (code == '6' || combined.contains('حج') || combined.contains('hajj')) {
    return 'Hajj Leave';
  }
  if (combined.contains('عمر') || combined.contains('umrah')) {
    return 'Umrah Leave';
  }
  if (code == '3' || combined.contains('وفا') || combined.contains('bereav') || combined.contains('death')) {
    return 'Bereavement Leave';
  }
  if (combined.contains('بدون') || combined.contains('unpaid')) {
    return 'Unpaid Leave';
  }

  return nameAr.isNotEmpty ? nameAr : (nameEn.isNotEmpty ? nameEn : 'Leave');
}

class LeaveType {
  final String id;
  final String companyId;
  final String nameArabic;
  final String nameEnglish;
  final String code;
  final bool isPaid;
  final int maxDays;
  final bool requiresAttachment;
  final String genderRestriction; // 'both', 'male', 'female'
  final bool carryForward;
  final String status;
  final String createdBy;
  final String updatedBy;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const LeaveType({
    required this.id,
    this.companyId = '',
    required this.nameArabic,
    required this.nameEnglish,
    this.code = '',
    this.isPaid = true,
    this.maxDays = 0,
    this.requiresAttachment = false,
    this.genderRestriction = 'both',
    this.carryForward = false,
    this.status = 'active',
    this.createdBy = '',
    this.updatedBy = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String displayName(bool isArabic) {
    return resolveLeaveName(
      nameAr: nameArabic,
      nameEn: nameEnglish,
      code: code,
      isArabic: isArabic,
    );
  }

  factory LeaveType.fromJson(Map<String, dynamic> json) {
    String cId = '';
    if (json['companyId'] is Map) {
      cId = ((json['companyId'] as Map)['_id'] ?? (json['companyId'] as Map)['id'] ?? '').toString();
    } else if (json['companyId'] != null) {
      cId = json['companyId'].toString();
    }

    return LeaveType(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: cId,
      nameArabic: (json['nameArabic'] ?? '').toString(),
      nameEnglish: (json['nameEnglish'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      isPaid: json['isPaid'] != false,
      maxDays: (json['maxDays'] as num?)?.toInt() ?? 0,
      requiresAttachment: json['requiresAttachment'] == true,
      genderRestriction: (json['genderRestriction'] ?? 'both').toString(),
      carryForward: json['carryForward'] == true,
      status: (json['status'] ?? 'active').toString(),
      createdBy: (json['createdBy'] ?? '').toString(),
      updatedBy: (json['updatedBy'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class LeaveTypesListResponse {
  final bool success;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final List<LeaveType> data;
  final Map<String, dynamic> raw;

  const LeaveTypesListResponse({
    this.success = true,
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory LeaveTypesListResponse.fromJson(Map<String, dynamic> json) {
    final list = json['data'];
    final items = <LeaveType>[];
    if (list is List) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          items.add(LeaveType.fromJson(item));
        }
      }
    }

    int totalVal = items.length;
    if (json['counts'] is Map && json['counts']['total'] != null) {
      totalVal = (json['counts']['total'] as num).toInt();
    } else if (json['total'] != null) {
      totalVal = (json['total'] as num).toInt();
    }

    int pageVal = 1;
    int limitVal = 10;
    int totalPagesVal = 1;
    if (json['pagination'] is Map) {
      final p = json['pagination'] as Map;
      pageVal = int.tryParse(p['page']?.toString() ?? '1') ?? 1;
      limitVal = int.tryParse(p['limit']?.toString() ?? '10') ?? 10;
      totalPagesVal = int.tryParse(p['totalPages']?.toString() ?? '1') ?? 1;
    }

    return LeaveTypesListResponse(
      success: json['success'] != false,
      total: totalVal,
      page: pageVal,
      limit: limitVal,
      totalPages: totalPagesVal,
      data: items,
      raw: json,
    );
  }
}

class LeaveBalance {
  final String id;
  final String employeeId;
  final String employeeNumber;
  final String employeeFirstName;
  final String employeeLastName;
  final String leaveTypeId;
  final String leaveTypeNameArabic;
  final String leaveTypeNameEnglish;
  final String leaveTypeCode;
  final int year;
  final num allocated;
  final num used;
  final num remaining;
  final num carriedForward;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const LeaveBalance({
    required this.id,
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeFirstName = '',
    this.employeeLastName = '',
    this.leaveTypeId = '',
    this.leaveTypeNameArabic = '',
    this.leaveTypeNameEnglish = '',
    this.leaveTypeCode = '',
    this.year = 2026,
    this.allocated = 0,
    this.used = 0,
    this.remaining = 0,
    this.carriedForward = 0,
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String leaveTypeDisplayName(bool isArabic) {
    return resolveLeaveName(
      nameAr: leaveTypeNameArabic,
      nameEn: leaveTypeNameEnglish,
      code: leaveTypeCode,
      isArabic: isArabic,
    );
  }

  String employeeFullName() {
    final name = '$employeeFirstName $employeeLastName'.trim();
    return name.isNotEmpty ? name : employeeNumber;
  }

  factory LeaveBalance.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empFirst = '';
    String empLast = '';
    if (json['employeeId'] is Map) {
      final emp = json['employeeId'] as Map;
      empId = (emp['_id'] ?? emp['id'] ?? '').toString();
      empNum = (emp['employeeNumber'] ?? '').toString();
      empFirst = (emp['firstName'] ?? '').toString();
      empLast = (emp['lastName'] ?? '').toString();
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    String ltId = '';
    String ltNameAr = '';
    String ltNameEn = '';
    String ltCode = '';
    if (json['leaveTypeId'] is Map) {
      final lt = json['leaveTypeId'] as Map;
      ltId = (lt['_id'] ?? lt['id'] ?? '').toString();
      ltNameAr = (lt['nameArabic'] ?? '').toString();
      ltNameEn = (lt['nameEnglish'] ?? '').toString();
      ltCode = (lt['code'] ?? '').toString();
    } else if (json['leaveTypeId'] != null) {
      ltId = json['leaveTypeId'].toString();
    }

    return LeaveBalance(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      employeeId: empId,
      employeeNumber: empNum,
      employeeFirstName: empFirst,
      employeeLastName: empLast,
      leaveTypeId: ltId,
      leaveTypeNameArabic: ltNameAr,
      leaveTypeNameEnglish: ltNameEn,
      leaveTypeCode: ltCode,
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      allocated: (json['allocated'] as num?)?.toDouble() ?? 0.0,
      used: (json['used'] as num?)?.toDouble() ?? 0.0,
      remaining: (json['remaining'] as num?)?.toDouble() ?? 0.0,
      carriedForward: (json['carriedForward'] as num?)?.toDouble() ?? 0.0,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class LeaveBalancesListResponse {
  final bool success;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final int count;
  final List<LeaveBalance> data;
  final Map<String, dynamic> raw;

  const LeaveBalancesListResponse({
    this.success = true,
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.count = 0,
    this.data = const [],
    this.raw = const {},
  });

  factory LeaveBalancesListResponse.fromJson(Map<String, dynamic> json) {
    final list = json['data'];
    final items = <LeaveBalance>[];
    if (list is List) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          items.add(LeaveBalance.fromJson(item));
        }
      }
    }

    return LeaveBalancesListResponse(
      success: json['success'] != false,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      page: int.tryParse(json['page']?.toString() ?? '1') ?? 1,
      limit: int.tryParse(json['limit']?.toString() ?? '10') ?? 10,
      totalPages: int.tryParse(json['totalPages']?.toString() ?? '1') ?? 1,
      count: (json['count'] as num?)?.toInt() ?? items.length,
      data: items,
      raw: json,
    );
  }
}

class LeaveRequest {
  final String id;
  final String employeeId;
  final String employeeNumber;
  final String employeeFullName;
  final String companyId;
  final String leaveTypeId;
  final String leaveTypeNameArabic;
  final String leaveTypeNameEnglish;
  final String leaveTypeCode;
  final String startDate;
  final String endDate;
  final int days;
  final String reason;
  final String attachment;
  final String approverId;
  final String approverName;
  final String approvalDate;
  final String comments;
  final String status; // 'pending', 'approved', 'rejected', 'cancelled'
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const LeaveRequest({
    required this.id,
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeFullName = '',
    this.companyId = '',
    this.leaveTypeId = '',
    this.leaveTypeNameArabic = '',
    this.leaveTypeNameEnglish = '',
    this.leaveTypeCode = '',
    required this.startDate,
    required this.endDate,
    this.days = 1,
    this.reason = '',
    this.attachment = '',
    this.approverId = '',
    this.approverName = '',
    this.approvalDate = '',
    this.comments = '',
    this.status = 'pending',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String leaveTypeDisplayName(bool isArabic) {
    return resolveLeaveName(
      nameAr: leaveTypeNameArabic,
      nameEn: leaveTypeNameEnglish,
      code: leaveTypeCode,
      isArabic: isArabic,
    );
  }

  String statusDisplayName(bool isArabic) {
    switch (status.toLowerCase()) {
      case 'approved':
        return isArabic ? 'مقبول' : 'Approved';
      case 'rejected':
        return isArabic ? 'مرفوض' : 'Rejected';
      case 'cancelled':
        return isArabic ? 'ملغي' : 'Cancelled';
      case 'pending':
      default:
        return isArabic ? 'قيد الانتظار' : 'Pending';
    }
  }

  factory LeaveRequest.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empName = '';
    if (json['employeeId'] is Map) {
      final emp = json['employeeId'] as Map;
      empId = (emp['_id'] ?? emp['id'] ?? '').toString();
      empNum = (emp['employeeNumber'] ?? '').toString();
      final fullAr = (emp['fullNameArabic'] ?? '').toString();
      final fullEn = (emp['fullNameEnglish'] ?? '').toString();
      final first = (emp['firstName'] ?? '').toString();
      final last = (emp['lastName'] ?? '').toString();
      if (fullAr.isNotEmpty) {
        empName = fullAr;
      } else if (fullEn.isNotEmpty) {
        empName = fullEn;
      } else {
        empName = '$first $last'.trim();
      }
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    String cId = '';
    if (json['companyId'] is Map) {
      cId = ((json['companyId'] as Map)['_id'] ?? (json['companyId'] as Map)['id'] ?? '').toString();
    } else if (json['companyId'] != null) {
      cId = json['companyId'].toString();
    }

    String ltId = '';
    String ltNameAr = '';
    String ltNameEn = '';
    String ltCode = '';
    if (json['leaveTypeId'] is Map) {
      final lt = json['leaveTypeId'] as Map;
      ltId = (lt['_id'] ?? lt['id'] ?? '').toString();
      ltNameAr = (lt['nameArabic'] ?? '').toString();
      ltNameEn = (lt['nameEnglish'] ?? '').toString();
      ltCode = (lt['code'] ?? '').toString();
    } else if (json['leaveTypeId'] != null) {
      ltId = json['leaveTypeId'].toString();
    }

    String apId = '';
    String apName = '';
    if (json['approverId'] is Map) {
      final ap = json['approverId'] as Map;
      apId = (ap['_id'] ?? ap['id'] ?? '').toString();
      final ar = (ap['fullNameArabic'] ?? '').toString();
      final en = (ap['fullNameEnglish'] ?? '').toString();
      final first = (ap['firstName'] ?? '').toString();
      final last = (ap['lastName'] ?? '').toString();
      apName = ar.isNotEmpty ? ar : (en.isNotEmpty ? en : '$first $last'.trim());
    } else if (json['approverId'] != null) {
      apId = json['approverId'].toString();
    }

    return LeaveRequest(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      employeeId: empId,
      employeeNumber: empNum,
      employeeFullName: empName,
      companyId: cId,
      leaveTypeId: ltId,
      leaveTypeNameArabic: ltNameAr,
      leaveTypeNameEnglish: ltNameEn,
      leaveTypeCode: ltCode,
      startDate: (json['startDate'] ?? '').toString(),
      endDate: (json['endDate'] ?? '').toString(),
      days: (json['days'] as num?)?.toInt() ?? 1,
      reason: (json['reason'] ?? '').toString(),
      attachment: (json['attachment'] ?? '').toString(),
      approverId: apId,
      approverName: apName,
      approvalDate: (json['approvalDate'] ?? '').toString(),
      comments: (json['comments'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class LeaveRequestsListResponse {
  final bool success;
  final String message;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final List<LeaveRequest> data;
  final Map<String, dynamic> raw;

  const LeaveRequestsListResponse({
    this.success = true,
    this.message = '',
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.data = const [],
    this.raw = const {},
  });

  factory LeaveRequestsListResponse.fromJson(Map<String, dynamic> json) {
    final list = json['data'];
    final items = <LeaveRequest>[];
    if (list is List) {
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          items.add(LeaveRequest.fromJson(item));
        }
      }
    }

    int totalVal = items.length;
    int pageVal = 1;
    int limitVal = 10;
    int totalPagesVal = 1;
    if (json['pagination'] is Map) {
      final p = json['pagination'] as Map;
      totalVal = (p['total'] as num?)?.toInt() ?? totalVal;
      pageVal = int.tryParse(p['page']?.toString() ?? '1') ?? 1;
      limitVal = int.tryParse(p['limit']?.toString() ?? '10') ?? 10;
      totalPagesVal = int.tryParse(p['totalPages']?.toString() ?? '1') ?? 1;
    } else if (json['counts'] is Map && json['counts']['total'] != null) {
      totalVal = (json['counts']['total'] as num).toInt();
    } else if (json['total'] != null) {
      totalVal = (json['total'] as num).toInt();
    }

    return LeaveRequestsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      total: totalVal,
      page: pageVal,
      limit: limitVal,
      totalPages: totalPagesVal,
      data: items,
      raw: json,
    );
  }
}

class CreateLeaveRequestResult {
  final bool success;
  final String message;
  final int statusCode;
  final LeaveRequest? request;
  final Map<String, dynamic> raw;

  const CreateLeaveRequestResult({
    required this.success,
    required this.message,
    this.statusCode = 200,
    this.request,
    this.raw = const {},
  });
}

class CreateEmployeeResult {
  final bool success;
  final String message;
  final int statusCode;
  final EmployeeDetails? employee;
  final Map<String, dynamic> raw;

  const CreateEmployeeResult({
    required this.success,
    required this.message,
    this.statusCode = 200,
    this.employee,
    this.raw = const {},
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// NOTIFICATIONS MODELS
// ─────────────────────────────────────────────────────────────────────────────

class NotificationCounts {
  final int total;
  final int unread;
  final int read;

  const NotificationCounts({
    this.total = 0,
    this.unread = 0,
    this.read = 0,
  });

  factory NotificationCounts.fromJson(Map<String, dynamic> json) {
    return NotificationCounts(
      total: int.tryParse(json['total']?.toString() ?? '') ?? 0,
      unread: int.tryParse(json['unread']?.toString() ?? '') ?? 0,
      read: int.tryParse(json['read']?.toString() ?? '') ?? 0,
    );
  }
}

class NotificationPagination {
  final int page;
  final int limit;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;

  const NotificationPagination({
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.hasNextPage = false,
    this.hasPreviousPage = false,
  });

  factory NotificationPagination.fromJson(Map<String, dynamic> json) {
    return NotificationPagination(
      page: int.tryParse(json['page']?.toString() ?? '1') ?? 1,
      limit: int.tryParse(json['limit']?.toString() ?? '10') ?? 10,
      totalPages: int.tryParse(json['totalPages']?.toString() ?? '1') ?? 1,
      hasNextPage: json['hasNextPage'] == true,
      hasPreviousPage: json['hasPreviousPage'] == true,
    );
  }
}

class NotificationItem {
  final String id;
  final String companyId;
  final String employeeId;
  final String employeeName;
  final String employeeEmail;
  final String userId;
  final String recipientId;
  final String recipientEmail;
  final String title;
  final String message;
  final String relatedModule;
  final String relatedId;
  final bool isRead;
  final String? readAt;
  final String type;
  final String referenceType;
  final String priority; // 'NORMAL', 'HIGH', 'URGENT', 'LOW'
  final String actionUrl;
  final String source;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const NotificationItem({
    required this.id,
    this.companyId = '',
    this.employeeId = '',
    this.employeeName = '',
    this.employeeEmail = '',
    this.userId = '',
    this.recipientId = '',
    this.recipientEmail = '',
    required this.title,
    required this.message,
    this.relatedModule = 'general',
    this.relatedId = '',
    this.isRead = false,
    this.readAt,
    this.type = 'GENERAL',
    this.referenceType = '',
    this.priority = 'NORMAL',
    this.actionUrl = '',
    this.source = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empName = '';
    String empEmail = '';
    if (json['employeeId'] is Map<String, dynamic>) {
      final empObj = json['employeeId'] as Map<String, dynamic>;
      empId = (empObj['_id'] ?? empObj['id'] ?? '').toString();
      empEmail = (empObj['email'] ?? '').toString();
      final fn = (empObj['firstName'] ?? '').toString();
      final ln = (empObj['lastName'] ?? '').toString();
      empName = '$fn $ln'.trim();
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    String rId = '';
    String rEmail = '';
    if (json['recipientId'] is Map<String, dynamic>) {
      final rObj = json['recipientId'] as Map<String, dynamic>;
      rId = (rObj['_id'] ?? rObj['id'] ?? '').toString();
      rEmail = (rObj['email'] ?? '').toString();
    } else if (json['recipientId'] != null) {
      rId = json['recipientId'].toString();
    }

    return NotificationItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: (json['companyId'] ?? '').toString(),
      employeeId: empId,
      employeeName: empName,
      employeeEmail: empEmail,
      userId: (json['userId'] ?? '').toString(),
      recipientId: rId,
      recipientEmail: rEmail,
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      relatedModule: (json['relatedModule'] ?? '').toString().toLowerCase(),
      relatedId: (json['relatedId'] ?? json['referenceId'] ?? '').toString(),
      isRead: json['isRead'] == true,
      readAt: json['readAt']?.toString(),
      type: (json['type'] ?? '').toString().toUpperCase(),
      referenceType: (json['referenceType'] ?? '').toString(),
      priority: (json['priority'] ?? 'NORMAL').toString().toUpperCase(),
      actionUrl: (json['actionUrl'] ?? '').toString(),
      source: (json['source'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }

  NotificationItem copyWith({
    bool? isRead,
    String? readAt,
  }) {
    return NotificationItem(
      id: id,
      companyId: companyId,
      employeeId: employeeId,
      employeeName: employeeName,
      employeeEmail: employeeEmail,
      userId: userId,
      recipientId: recipientId,
      recipientEmail: recipientEmail,
      title: title,
      message: message,
      relatedModule: relatedModule,
      relatedId: relatedId,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
      type: type,
      referenceType: referenceType,
      priority: priority,
      actionUrl: actionUrl,
      source: source,
      createdAt: createdAt,
      updatedAt: updatedAt,
      raw: raw,
    );
  }

  String timeAgo(bool isArabic) {
    if (createdAt.isEmpty) return '';
    try {
      final date = DateTime.parse(createdAt);
      final diff = DateTime.now().difference(date);

      if (diff.inSeconds < 60) {
        return isArabic ? 'الآن' : 'Just now';
      } else if (diff.inMinutes < 60) {
        final m = diff.inMinutes;
        return isArabic ? 'منذ $m د' : '${m}m ago';
      } else if (diff.inHours < 24) {
        final h = diff.inHours;
        return isArabic ? 'منذ $h س' : '${h}h ago';
      } else if (diff.inDays < 7) {
        final d = diff.inDays;
        return isArabic ? 'منذ $d ي' : '${d}d ago';
      } else {
        return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      }
    } catch (_) {
      return '';
    }
  }

  String localizedTitle(bool isArabic) {
    if (!isArabic) return title;
    final lower = title.toLowerCase();
    if (lower.contains('profile updated') || lower.contains('employee profile updated')) {
      return 'تم تحديث الملف الشخصي';
    }
    if (lower.contains('employee updated')) {
      return 'تم تحديث بيانات الموظف';
    }
    if (lower.contains('leave request')) {
      return 'طلب إجازة';
    }
    if (lower.contains('attendance')) {
      return 'تنبيه الحضور والانصراف';
    }
    if (lower.contains('contract')) {
      return 'تحديث العقد';
    }
    return title;
  }

  String localizedMessage(bool isArabic) {
    if (!isArabic) return message;
    final lower = message.toLowerCase();
    if (lower.contains('your employee profile has been updated')) {
      return 'تم تحديث ملفك الوظيفي بنجاح.';
    }
    if (lower.contains('profile for') && lower.contains('has been updated')) {
      return 'تم تحديث ملف الموظف في النظام.';
    }
    return message;
  }

  String moduleLabel(bool isArabic) {
    switch (relatedModule) {
      case 'employee':
        return isArabic ? 'الموظفين' : 'Employee';
      case 'leave':
        return isArabic ? 'الإجازات' : 'Leave';
      case 'attendance':
        return isArabic ? 'الحضور' : 'Attendance';
      case 'company':
        return isArabic ? 'المنشأة' : 'Company';
      case 'contract':
        return isArabic ? 'العقود' : 'Contract';
      case 'loan':
        return isArabic ? 'القروض' : 'Loan';
      case 'system':
      default:
        return isArabic ? 'النظام' : 'System';
    }
  }
}

class NotificationsListResponse {
  final bool success;
  final String message;
  final NotificationCounts counts;
  final NotificationPagination pagination;
  final List<NotificationItem> data;
  final Map<String, dynamic> raw;

  List<NotificationItem> get notifications => data;

  const NotificationsListResponse({
    this.success = true,
    this.message = '',
    this.counts = const NotificationCounts(),
    this.pagination = const NotificationPagination(),
    this.data = const [],
    this.raw = const {},
  });

  factory NotificationsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <NotificationItem>[];
    if (json['data'] is List) {
      for (final item in json['data'] as List) {
        if (item is Map<String, dynamic>) {
          list.add(NotificationItem.fromJson(item));
        }
      }
    }

    final c = json['counts'] is Map<String, dynamic>
        ? NotificationCounts.fromJson(json['counts'] as Map<String, dynamic>)
        : NotificationCounts(total: list.length, unread: list.where((n) => !n.isRead).length, read: list.where((n) => n.isRead).length);

    final p = json['pagination'] is Map<String, dynamic>
        ? NotificationPagination.fromJson(json['pagination'] as Map<String, dynamic>)
        : const NotificationPagination();

    return NotificationsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      counts: c,
      pagination: p,
      data: list,
      raw: json,
    );
  }
}

class NotificationDetailResponse {
  final bool success;
  final String message;
  final NotificationItem? data;
  final Map<String, dynamic> raw;

  const NotificationDetailResponse({
    this.success = true,
    this.message = '',
    this.data,
    this.raw = const {},
  });

  factory NotificationDetailResponse.fromJson(Map<String, dynamic> json) {
    NotificationItem? item;
    if (json['data'] is Map<String, dynamic>) {
      item = NotificationItem.fromJson(json['data'] as Map<String, dynamic>);
    } else if (json['_id'] != null) {
      item = NotificationItem.fromJson(json);
    }
    return NotificationDetailResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      data: item,
      raw: json,
    );
  }
}

class MarkAllNotificationsResponse {
  final bool success;
  final String message;
  final String userId;
  final int modifiedCount;
  final Map<String, dynamic> raw;

  const MarkAllNotificationsResponse({
    this.success = true,
    this.message = '',
    this.userId = '',
    this.modifiedCount = 0,
    this.raw = const {},
  });

  factory MarkAllNotificationsResponse.fromJson(Map<String, dynamic> json) {
    return MarkAllNotificationsResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      modifiedCount: int.tryParse(json['modifiedCount']?.toString() ?? '') ?? 0,
      raw: json,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// BILINGUAL LOCALIZATION & TRANSLITERATION ENGINE (ARABIC ↔ ENGLISH)
// ─────────────────────────────────────────────────────────────────────────────

class HrBilingualLocalizer {
  static final RegExp _arabicRegex = RegExp(r'[\u0600-\u06FF]');
  static final RegExp _latinRegex = RegExp(r'[A-Za-z]');

  static bool hasArabic(String text) => _arabicRegex.hasMatch(text);
  static bool hasLatin(String text) => _latinRegex.hasMatch(text);

  static const Map<String, String> _arNameToEn = {
    'ارون ارون': 'Arun Arun',
    'أرون أرون': 'Arun Arun',
    'ارون': 'Arun',
    'أرون': 'Arun',
    'محمد عثمان': 'Mohammed Othman',
    'تهاني المحيميد': 'Tahani Al-Muhaimid',
    'محمد فايز': 'Mohammed Fayez',
    'شريف محمد': 'Sharif Mohammed',
    'آية العطايا': 'Aya Al-Ataya',
    'اية العطايا': 'Aya Al-Ataya',
    'هاشم عبدالله': 'Hashem Abdullah',
    'هاشم عبد الله': 'Hashem Abdullah',
    'وليد احمد': 'Waleed Ahmed',
    'وليد أحمد': 'Waleed Ahmed',
    'الحاج قمر': 'Al-Hajj Qamar',
    'لجين كساب': 'Lujain Kassab',
    'محمد عماد عمر': 'Mohammed Emad Omer',
    'محمد عماد': 'Mohammed Emad',
    'عبد الرحمن عماد': 'Abdulrahman Emad',
    'عبدالرحمن عماد': 'Abdulrahman Emad',
    'رياض جضيع': 'Riad Judai',
    'الإعداد الأولي': 'Initial Setup',
    'الإعداد الأولي ١': 'Initial Setup 1',
    'خرائط التتبع': 'Tracking Maps',
    'محمد': 'Mohammed',
    'عثمان': 'Othman',
    'تهاني': 'Tahani',
    'المحيميد': 'Al-Muhaimid',
    'فايز': 'Fayez',
    'شريف': 'Sharif',
    'آية': 'Aya',
    'اية': 'Aya',
    'العطايا': 'Al-Ataya',
    'هاشم': 'Hashem',
    'عبدالله': 'Abdullah',
    'وليد': 'Waleed',
    'احمد': 'Ahmed',
    'أحمد': 'Ahmed',
    'الحاج': 'Al-Hajj',
    'قمر': 'Qamar',
    'لجين': 'Lujain',
    'كساب': 'Kassab',
    'رياض': 'Riad',
    'جضيع': 'Judai',
    'عماد': 'Emad',
    'عمر': 'Omer',
    'عبدالرحمن': 'Abdulrahman',
    'سارة': 'Sarah',
    'خالد': 'Khaled',
    'فهد': 'Fahad',
    'سلطان': 'Sultan',
    'نورة': 'Noura',
    'ريم': 'Reem',
    'علي': 'Ali',
    'حسن': 'Hassan',
    'حسين': 'Hussein',
    'إبراهيم': 'Ibrahim',
    'ابراهيم': 'Ibrahim',
    'يوسف': 'Youssef',
    'مصطفى': 'Mustafa',
    'محمود': 'Mahmoud',
    'سعيد': 'Saeed',
    'طارق': 'Tariq',
    'ماجد': 'Majed',
    'تركي': 'Turki',
    'بندر': 'Bandar',
    'فيصل': 'Faisal',
    'سلمان': 'Salman',
    'نايف': 'Naif',
    'نواف': 'Nawaf',
    'مشعل': 'Meshal',
    'منصور': 'Mansour',
    'ناصر': 'Nasser',
    'ياسر': 'Yasser',
    'عمار': 'Ammar',
    'بلال': 'Bilal',
    'حمزة': 'Hamza',
    'أنس': 'Anas',
    'انس': 'Anas',
    'معاذ': 'Muath',
    'زياد': 'Ziyad',
    'رامي': 'Rami',
    'سامي': 'Sami',
    'هاني': 'Hani',
    'وائل': 'Wael',
    'تامر': 'Tamer',
    'عمرو': 'Amr',
    'كريم': 'Karim',
    'أيمن': 'Ayman',
    'ايمن': 'Ayman',
    'إيهاب': 'Ehab',
    'ايهاب': 'Ehab',
    'عادل': 'Adel',
    'صالح': 'Saleh',
    'فاطمة': 'Fatimah',
    'عائشة': 'Aisha',
    'مريم': 'Maryam',
    'زينب': 'Zainab',
    'هند': 'Hind',
    'مها': 'Maha',
    'منى': 'Mona',
    'هدى': 'Huda',
    'نهى': 'Noha',
    'رنا': 'Rana',
    'روان': 'Rawan',
    'بيان': 'Bayan',
    'حنان': 'Hanan',
    'إيمان': 'Iman',
    'ايمان': 'Iman',
    'أمل': 'Amal',
    'امل': 'Amal',
    'دانة': 'Dana',
    'غادة': 'Ghada',
    'لمى': 'Lama',
    'جنات': 'Jannat',
    'نوف': 'Nouf',
    'العنود': 'Al-Anoud',
    'الجوهرة': 'Al-Jawhara',
    'مشاعل': 'Mashael',
    'خلود': 'Kholoud',
    'عبير': 'Abeer',
    'سمية': 'Sumayyah',
    'شيماء': 'Shaimaa',
    'أسماء': 'Asmaa',
    'اسماء': 'Asmaa',
    'دعاء': 'Doaa',
    'ولاء': 'Walaa',
    'آلاء': 'Alaa',
    'الاء': 'Alaa',
  };

  static const Map<String, String> _enNameToAr = {
    'arun arun': 'أرون أرون',
    'arun': 'أرون',
    'mohammed othman': 'محمد عثمان',
    'tahani al-muhaimid': 'تهاني المحيميد',
    'tahani': 'تهاني',
    'mohammed fayez': 'محمد فايز',
    'sharif mohammed': 'شريف محمد',
    'aya al-ataya': 'آية العطايا',
    'hashem abdullah': 'هاشم عبدالله',
    'waleed ahmed': 'وليد أحمد',
    'al-hajj qamar': 'الحاج قمر',
    'lujain kassab': 'لجين كساب',
    'mohammed emad omer': 'محمد عماد عمر',
    'mohammed emad': 'محمد عماد',
    'abdulrahman emad': 'عبد الرحمن عماد',
    'riad judai': 'رياض جضيع',
    'initial setup 1': 'الإعداد الأولي ١',
    'initial setup': 'الإعداد الأولي',
    'tracking maps': 'خرائط التتبع',
    'initial setup tracking maps': 'الإعداد الأولي - خرائط التتبع',
    'mohammed': 'محمد',
    'othman': 'عثمان',
    'fayez': 'فايز',
    'sharif': 'شريف',
    'aya': 'آية',
    'hashem': 'هاشم',
    'abdullah': 'عبدالله',
    'waleed': 'وليد',
    'ahmed': 'أحمد',
    'qamar': 'قمر',
    'lujain': 'لجين',
    'kassab': 'كساب',
    'riad': 'رياض',
    'judai': 'جضيع',
    'emad': 'عماد',
    'omer': 'عمر',
  };

  /// Converts an employee name strictly into Arabic (when isArabic == true)
  /// or strictly into English (when isArabic == false).
  static String employeeName(String rawName, bool isArabic) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return '';

    if (isArabic) {
      if (!hasLatin(trimmed)) return trimmed;
      final lower = trimmed.toLowerCase();
      if (_enNameToAr.containsKey(lower)) {
        return _enNameToAr[lower]!;
      }
      final parts = trimmed.split(RegExp(r'\s+'));
      final converted = parts.map((w) {
        final lw = w.toLowerCase();
        if (_enNameToAr.containsKey(lw)) return _enNameToAr[lw]!;
        if (hasArabic(w)) return w;
        return _transliterateEnWordToAr(lw);
      }).toList();
      return converted.join(' ');
    } else {
      if (!hasArabic(trimmed)) return trimmed;
      if (_arNameToEn.containsKey(trimmed)) {
        return _arNameToEn[trimmed]!;
      }
      final parts = trimmed.split(RegExp(r'\s+'));
      final converted = parts.map((w) {
        if (_arNameToEn.containsKey(w)) return _arNameToEn[w]!;
        if (!hasArabic(w)) return w;
        return _transliterateArWordToEn(w);
      }).toList();
      return converted.join(' ');
    }
  }

  static String _transliterateArWordToEn(String word) {
    var w = word;
    if (w.startsWith('ال') && w.length > 3) {
      return 'Al-${_transliterateArWordToEn(w.substring(2))}';
    }
    const charMap = {
      'أ': 'a',
      'إ': 'i',
      'آ': 'a',
      'ا': 'a',
      'ب': 'b',
      'ت': 't',
      'ث': 'th',
      'ج': 'j',
      'ح': 'h',
      'خ': 'kh',
      'د': 'd',
      'ذ': 'dh',
      'ر': 'r',
      'ز': 'z',
      'س': 's',
      'ش': 'sh',
      'ص': 's',
      'ض': 'd',
      'ط': 't',
      'ظ': 'z',
      'ع': 'a',
      'غ': 'gh',
      'ف': 'f',
      'ق': 'q',
      'ك': 'k',
      'ل': 'l',
      'م': 'm',
      'ن': 'n',
      'ه': 'h',
      'ة': 'a',
      'و': 'w',
      'ي': 'y',
      'ى': 'a',
      'ئ': 'e',
      'ؤ': 'o',
      'ء': '',
    };
    final buf = StringBuffer();
    for (var i = 0; i < w.length; i++) {
      final ch = w[i];
      if (charMap.containsKey(ch)) {
        buf.write(charMap[ch]);
      } else if (!_arabicRegex.hasMatch(ch)) {
        buf.write(ch);
      }
    }
    final res = buf.toString();
    if (res.isEmpty) return 'Employee';
    return res[0].toUpperCase() + res.substring(1);
  }

  static String _transliterateEnWordToAr(String word) {
    if (RegExp(r'^\d+$').hasMatch(word)) return word;
    const charMap = {
      'a': 'ا',
      'b': 'ب',
      'c': 'ك',
      'd': 'د',
      'e': 'ي',
      'f': 'ف',
      'g': 'ج',
      'h': 'ه',
      'i': 'ي',
      'j': 'ج',
      'k': 'ك',
      'l': 'ل',
      'm': 'م',
      'n': 'ن',
      'o': 'و',
      'p': 'ب',
      'q': 'ق',
      'r': 'ر',
      's': 'س',
      't': 'ت',
      'u': 'و',
      'v': 'ف',
      'w': 'و',
      'x': 'كس',
      'y': 'ي',
      'z': 'ز',
    };
    final buf = StringBuffer();
    for (var i = 0; i < word.length; i++) {
      final ch = word[i].toLowerCase();
      buf.write(charMap[ch] ?? ch);
    }
    return buf.toString();
  }

  static String roleName(String raw, bool isArabic) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (isArabic) {
      if (lower == 'admin' || lower == 'administrator') return 'مدير النظام';
      if (lower == 'hr manager' || lower == 'hr') return 'مدير الموارد البشرية';
      if (lower == 'manager') return 'مدير';
      if (lower == 'employee' || lower == 'standard employee') {
        return 'موظف عادي';
      }
      if (lower == 'system') return 'النظام';
      if (hasArabic(trimmed)) return trimmed;
      return employeeName(trimmed, true);
    } else {
      if (trimmed == 'موظف عادي') return 'Standard Employee';
      if (trimmed == 'مدير النظام' || lower == 'admin') {
        return 'System Administrator';
      }
      if (trimmed == 'مدير الموارد البشرية' || lower == 'hr manager') {
        return 'HR Manager';
      }
      if (!hasArabic(trimmed)) {
        return trimmed.isNotEmpty
            ? trimmed[0].toUpperCase() + trimmed.substring(1)
            : 'Role';
      }
      return employeeName(trimmed, false);
    }
  }

  static String roleDescription(String raw, bool isArabic) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (trimmed.isEmpty) return '';
    if (isArabic) {
      if (lower == 'responsible for the system') {
        return 'المسؤول عن إدارة النظام بالكامل والصلاحيات';
      }
      if (hasArabic(trimmed)) return trimmed;
      return 'وصف صلاحيات ومهام الدور الوظيفي في المنظومة';
    } else {
      if (trimmed.contains('موظف عادي يمكنه فقط تحديث ملفه')) {
        return 'Standard employee who can only update their profile and view their information';
      }
      if (!hasArabic(trimmed)) return trimmed;
      return 'Authorized enterprise role with assigned module permissions';
    }
  }

  static String permissionName(String name, String code, bool isArabic) {
    final n = name.trim();
    final c = code.trim().toLowerCase();
    final nLower = n.toLowerCase();

    if (isArabic) {
      if (n == 'تعديل الملف الشخصي' || c == 'update-profile') {
        return 'تعديل الملف الشخصي';
      }
      if (nLower == 'system' || c == 'system') {
        return 'إدارة النظام الشاملة';
      }
      if (hasArabic(n)) return n;
      return 'صلاحية الوصول للنظام';
    } else {
      if (n == 'تعديل الملف الشخصي' || c == 'update-profile') {
        return 'Update Personal Profile';
      }
      if (nLower == 'system' || c == 'system') {
        return 'Full System Administration';
      }
      if (!hasArabic(n) && n.isNotEmpty) return n;
      if (c.isNotEmpty) {
        return c
            .split('-')
            .map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1) : '')
            .join(' ');
      }
      return 'Module Access Permission';
    }
  }

  static String permissionDescription(String raw, bool isArabic) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (isArabic) {
      if (hasArabic(trimmed)) return trimmed;
      return 'صلاحية معتمدة لتنفيذ العمليات المحددة في النظام';
    } else {
      if (trimmed.contains('فقط بإمكانه تعديل معلومات ملفه الخاص')) {
        return 'Can only update their own personal profile information';
      }
      if (!hasArabic(trimmed)) return trimmed;
      return 'Authorized permission to perform designated module operations';
    }
  }

  static String permissionModule(String raw, bool isArabic) {
    final lower = raw.trim().toLowerCase();
    if (isArabic) {
      switch (lower) {
        case 'employees':
          return 'الموظفون';
        case 'system':
          return 'النظام';
        case 'roles':
          return 'الأدوار';
        case 'contracts':
          return 'العقود';
        case 'documents':
          return 'الوثائق';
        case 'goals':
          return 'الأهداف';
        case 'leaves':
          return 'الإجازات';
        case 'attendance':
          return 'الحضور';
        default:
          return hasArabic(raw) ? raw : 'النظام';
      }
    } else {
      switch (lower) {
        case 'employees':
        case 'الموظفون':
        case 'الموظفين':
          return 'EMPLOYEES';
        case 'system':
        case 'النظام':
          return 'SYSTEM';
        default:
          return !hasArabic(raw) && raw.isNotEmpty
              ? raw.toUpperCase()
              : 'MODULE';
      }
    }
  }

  static String permissionCodeLabel(String code, bool isArabic) {
    final c = code.trim().toLowerCase();
    if (isArabic) {
      if (c == 'update-profile') return 'تحديث-الملف-الشخصي';
      if (c == 'system') return 'النظام-العام';
      return hasArabic(code) ? code : 'معرف-الصلاحية';
    } else {
      return code.isNotEmpty ? code : 'system-access';
    }
  }

  static String contractType(String raw, bool isArabic) {
    final lower = raw.trim().toLowerCase();
    if (isArabic) {
      switch (lower) {
        case 'permanent':
        case 'دائم':
        case 'عقد دائم':
          return 'عقد دائم';
        case 'temporary':
        case 'contract':
        case 'مؤقت':
        case 'عقد مؤقت':
          return 'عقد مؤقت';
        case 'full-time':
        case 'full_time':
        case 'fulltime':
          return 'دوام كامل';
        case 'part-time':
        case 'part_time':
          return 'دوام جزئي';
        case 'probation':
          return 'فترة تجربة';
        default:
          return hasArabic(raw) ? raw : 'عقد عمل معتمد';
      }
    } else {
      switch (lower) {
        case 'permanent':
        case 'دائم':
        case 'عقد دائم':
          return 'PERMANENT';
        case 'temporary':
        case 'contract':
        case 'مؤقت':
        case 'عقد مؤقت':
          return 'TEMPORARY';
        case 'full-time':
        case 'full_time':
        case 'fulltime':
        case 'دوام كامل':
          return 'FULL-TIME';
        case 'part-time':
        case 'part_time':
        case 'دوام جزئي':
          return 'PART-TIME';
        default:
          return !hasArabic(raw) && raw.isNotEmpty
              ? raw.toUpperCase()
              : 'PERMANENT';
      }
    }
  }

  static String statusLabel(String raw, bool isArabic) {
    final lower = raw.trim().toLowerCase();
    if (isArabic) {
      switch (lower) {
        case 'active':
        case 'نشط':
          return 'نشط';
        case 'inactive':
        case 'غير نشط':
          return 'غير نشط';
        case 'pending':
        case 'قيد الانتظار':
        case 'معلق':
          return 'قيد الانتظار';
        case 'in_progress':
        case 'inprogress':
        case 'قيد التنفيذ':
          return 'قيد التنفيذ';
        case 'completed':
        case 'مكتمل':
          return 'مكتمل';
        case 'expired':
        case 'منتهي':
          return 'منتهي';
        case 'rejected':
        case 'مرفوض':
          return 'مرفوض';
        case 'cancelled':
        case 'ملغي':
          return 'ملغي';
        default:
          return hasArabic(raw) ? raw : 'نشط';
      }
    } else {
      switch (lower) {
        case 'active':
        case 'نشط':
          return 'ACTIVE';
        case 'inactive':
        case 'غير نشط':
          return 'INACTIVE';
        case 'pending':
        case 'قيد الانتظار':
        case 'معلق':
          return 'PENDING';
        case 'in_progress':
        case 'inprogress':
        case 'قيد التنفيذ':
          return 'IN PROGRESS';
        case 'completed':
        case 'مكتمل':
          return 'COMPLETED';
        case 'expired':
        case 'منتهي':
          return 'EXPIRED';
        case 'rejected':
        case 'مرفوض':
          return 'REJECTED';
        case 'cancelled':
        case 'ملغي':
          return 'CANCELLED';
        default:
          return !hasArabic(raw) && raw.isNotEmpty
              ? raw.toUpperCase()
              : 'ACTIVE';
      }
    }
  }

  static String benefit(String raw, bool isArabic) {
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (isArabic) {
      if (lower == 'housing' || lower == 'housing allowance' || trimmed == 'سكن') {
        return 'بدل سكن';
      }
      if (lower == 'transportation' ||
          lower == 'transportation allowance' ||
          trimmed == 'مواصلات') {
        return 'بدل مواصلات';
      }
      if (lower == 'entertainment' ||
          lower == 'entertainment allowance' ||
          lower == 'entertainment & wellness' ||
          trimmed == 'ترفيه') {
        return 'بدل ترفيه';
      }
      if (lower == 'health insurance' ||
          lower == 'medical insurance' ||
          trimmed == 'تأمين صحي') {
        return 'تأمين صحي';
      }
      if (lower == 'food' || lower == 'food allowance' || trimmed == 'إعاشة') {
        return 'بدل إعاشة';
      }
      return hasArabic(trimmed) ? trimmed : 'ميزة إضافية';
    } else {
      if (trimmed == 'سكن' ||
          trimmed == 'بدل سكن' ||
          lower == 'housing' ||
          lower == 'housing allowance') {
        return 'Housing Allowance';
      }
      if (trimmed == 'مواصلات' ||
          trimmed == 'بدل مواصلات' ||
          lower == 'transportation' ||
          lower == 'transportation allowance') {
        return 'Transportation Allowance';
      }
      if (trimmed == 'ترفيه' ||
          trimmed == 'بدل ترفيه' ||
          lower == 'entertainment' ||
          lower == 'entertainment allowance') {
        return 'Entertainment Allowance';
      }
      if (trimmed == 'تأمين صحي' ||
          lower == 'health insurance' ||
          lower == 'medical insurance') {
        return 'Health Insurance';
      }
      if (trimmed == 'إعاشة' ||
          trimmed == 'بدل إعاشة' ||
          lower == 'food' ||
          lower == 'food allowance') {
        return 'Food Allowance';
      }
      return !hasArabic(trimmed) && trimmed.isNotEmpty
          ? trimmed
          : 'Employee Benefit';
    }
  }

  static String goalTitle(String raw, bool isArabic) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return isArabic ? 'هدف أداء تشغيلي' : 'Performance Goal';
    }
    final lower = trimmed.toLowerCase();
    if (isArabic) {
      if (lower == 'sales') return 'تطوير المبيعات';
      if (hasArabic(trimmed)) return trimmed;
      return 'هدف: ${employeeName(trimmed, true)}';
    } else {
      if (!hasArabic(trimmed)) return trimmed;
      return employeeName(trimmed, false);
    }
  }

  static String goalDescription(String raw, bool isArabic) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (isArabic) {
      return hasArabic(trimmed)
          ? trimmed
          : 'تحقيق مستهدفات الأداء المعتمدة وفق مؤشرات الإنجاز';
    } else {
      return !hasArabic(trimmed)
          ? trimmed
          : 'Achieve designated key performance indicators and operational targets';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ROLES MODELS
// ─────────────────────────────────────────────────────────────────────────────

class RolePermission {
  final String id;
  final String module;
  final String permissionCode;
  final String permissionName;
  final String description;

  const RolePermission({
    required this.id,
    this.module = '',
    this.permissionCode = '',
    this.permissionName = '',
    this.description = '',
  });

  String permissionNameLocalized(bool isArabic) =>
      HrBilingualLocalizer.permissionName(permissionName, permissionCode, isArabic);

  String descriptionLocalized(bool isArabic) =>
      HrBilingualLocalizer.permissionDescription(description, isArabic);

  String moduleLocalized(bool isArabic) =>
      HrBilingualLocalizer.permissionModule(module, isArabic);

  String codeLocalized(bool isArabic) =>
      HrBilingualLocalizer.permissionCodeLabel(permissionCode, isArabic);

  factory RolePermission.fromJson(Map<String, dynamic> json) {
    return RolePermission(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      module: (json['module'] ?? '').toString(),
      permissionCode: (json['permissionCode'] ?? '').toString(),
      permissionName: (json['permissionName'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
    );
  }
}

class RoleItem {
  final String id;
  final String companyId;
  final String companyCode;
  final String companyNameArabic;
  final String companyNameEnglish;
  final String roleName;
  final String description;
  final List<RolePermission> permissions;
  final bool isSystem;
  final String status;
  final String createdById;
  final String createdByEmail;
  final String updatedById;
  final String updatedByEmail;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const RoleItem({
    required this.id,
    this.companyId = '',
    this.companyCode = '',
    this.companyNameArabic = '',
    this.companyNameEnglish = '',
    required this.roleName,
    this.description = '',
    this.permissions = const [],
    this.isSystem = false,
    this.status = 'active',
    this.createdById = '',
    this.createdByEmail = '',
    this.updatedById = '',
    this.updatedByEmail = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String roleNameLocalized(bool isArabic) =>
      HrBilingualLocalizer.roleName(roleName, isArabic);

  String descriptionLocalized(bool isArabic) =>
      HrBilingualLocalizer.roleDescription(description, isArabic);

  String statusLocalized(bool isArabic) =>
      HrBilingualLocalizer.statusLabel(status, isArabic);

  String companyDisplayName(bool isArabic) {
    if (isArabic) {
      if (companyNameArabic.isNotEmpty) return companyNameArabic;
      if (companyNameEnglish.isNotEmpty) {
        return 'شركة خرائط التتبع لتقنية المعلومات';
      }
      return '';
    }
    if (companyNameEnglish.isNotEmpty) return companyNameEnglish;
    if (companyNameArabic.isNotEmpty) {
      return 'Tracking Maps Information Technology Company';
    }
    return '';
  }

  factory RoleItem.fromJson(Map<String, dynamic> json) {
    String compId = '';
    String compCode = '';
    String compAr = '';
    String compEn = '';

    if (json['companyId'] is Map<String, dynamic>) {
      final cMap = json['companyId'] as Map<String, dynamic>;
      compId = (cMap['_id'] ?? cMap['id'] ?? '').toString();
      compCode = (cMap['companyCode'] ?? '').toString();
      compAr = (cMap['companyNameArabic'] ?? '').toString();
      compEn = (cMap['companyNameEnglish'] ?? '').toString();
    } else if (json['companyId'] != null) {
      compId = json['companyId'].toString();
    }

    final perms = <RolePermission>[];
    if (json['permissionIds'] is List) {
      for (final p in json['permissionIds'] as List) {
        if (p is Map<String, dynamic>) {
          perms.add(RolePermission.fromJson(p));
        } else if (p != null) {
          perms.add(RolePermission(id: p.toString(), permissionName: p.toString()));
        }
      }
    }

    String cById = '';
    String cByEmail = '';
    if (json['createdBy'] is Map<String, dynamic>) {
      final cb = json['createdBy'] as Map<String, dynamic>;
      cById = (cb['_id'] ?? cb['id'] ?? '').toString();
      cByEmail = (cb['email'] ?? '').toString();
    } else if (json['createdBy'] != null) {
      cById = json['createdBy'].toString();
    }

    String uById = '';
    String uByEmail = '';
    if (json['updatedBy'] is Map<String, dynamic>) {
      final ub = json['updatedBy'] as Map<String, dynamic>;
      uById = (ub['_id'] ?? ub['id'] ?? '').toString();
      uByEmail = (ub['email'] ?? '').toString();
    } else if (json['updatedBy'] != null) {
      uById = json['updatedBy'].toString();
    }

    return RoleItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: compId,
      companyCode: compCode,
      companyNameArabic: compAr,
      companyNameEnglish: compEn,
      roleName: (json['roleName'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      permissions: perms,
      isSystem: json['isSystem'] == true,
      status: (json['status'] ?? 'active').toString(),
      createdById: cById,
      createdByEmail: cByEmail,
      updatedById: uById,
      updatedByEmail: uByEmail,
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ROLE-BASED ACCESS CONTROL (RBAC) ENGINE
// ─────────────────────────────────────────────────────────────────────────────

class UserAccessControl {
  final AuthUser? user;
  final RoleItem? activeRole;
  final List<RoleItem> allRoles;

  const UserAccessControl({
    this.user,
    this.activeRole,
    this.allRoles = const [],
  });

  /// Known System Admin Role ID in the backend
  static const String adminRoleId = '6accf573c8c53f184c0487a5';

  /// Known Regular Employee Role ID in the backend
  static const String regularEmployeeRoleId = '6ad4ad0f5b28d0855d583a45';

  /// Static helper to check an AuthUser directly
  static bool isAdminUser(AuthUser? user) {
    if (user == null) return false;
    if (user.roleIds.contains(adminRoleId)) return true;
    for (final perm in user.permissionIds) {
      final p = perm.toLowerCase();
      if (p == 'system' || p == 'all' || p == 'admin') return true;
    }
    final rawRole = user.raw['role'];
    if (rawRole is Map) {
      final name = (rawRole['roleName'] ?? rawRole['name'] ?? '').toString().toLowerCase();
      if (name == 'admin' ||
          name == 'superadmin' ||
          name.contains('مدير') ||
          name.contains('مسؤول')) {
        return true;
      }
    }
    return false;
  }

  /// Whether the user has system administrative access
  bool get isAdmin {
    if (activeRole != null) {
      if (activeRole!.id == adminRoleId) return true;
      final rn = activeRole!.roleName.trim().toLowerCase();
      if (rn == 'admin' ||
          rn == 'superadmin' ||
          rn.contains('مدير') ||
          rn.contains('مسؤول')) {
        return true;
      }
      if (activeRole!.isSystem) return true;
      if (activeRole!.permissions.any((p) =>
          p.module.toLowerCase() == 'system' ||
          p.permissionCode.toLowerCase() == 'system')) {
        return true;
      }
      return false;
    }
    if (user != null) {
      if (isAdminUser(user)) return true;
      if (allRoles.isNotEmpty) {
        for (final rId in user!.roleIds) {
          final matched = allRoles.where((r) => r.id == rId).toList();
          if (matched.isNotEmpty) {
            final r = matched.first;
            if (r.id == adminRoleId ||
                r.isSystem ||
                r.roleName.toLowerCase().trim() == 'admin' ||
                r.roleName.toLowerCase().contains('superadmin') ||
                r.permissions.any((p) =>
                    p.module.toLowerCase() == 'system' ||
                    p.permissionCode.toLowerCase() == 'system')) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  /// Whether the user is a regular employee (non-admin)
  bool get isRegularEmployee => !isAdmin;

  /// Check permission for specific module and permissionCode
  bool hasPermission(String module, [String? code]) {
    if (isAdmin) return true;
    final perms = <RolePermission>[];
    if (activeRole != null) {
      perms.addAll(activeRole!.permissions);
    }
    if (user != null && allRoles.isNotEmpty) {
      for (final rId in user!.roleIds) {
        final matches = allRoles.where((r) => r.id == rId);
        for (final m in matches) {
          perms.addAll(m.permissions);
        }
      }
    }
    return perms.any((p) {
      final mMatch = p.module.toLowerCase() == module.toLowerCase();
      if (code == null) return mMatch;
      return mMatch && p.permissionCode.toLowerCase() == code.toLowerCase();
    });
  }

  // Domain permission gates
  bool get canAddEmployee => isAdmin || hasPermission('employees', 'create');
  bool get canManageEmployees => isAdmin || hasPermission('employees', 'manage');
  bool get canManageRoles => isAdmin || hasPermission('system', 'roles') || hasPermission('roles', 'manage');
  bool get canManageCompany => isAdmin || hasPermission('company', 'manage') || hasPermission('system', 'company');
  bool get canViewContractsHub => isAdmin || hasPermission('contracts', 'view') || hasPermission('system', 'contracts');
  bool get canViewDocumentsVault => isAdmin || hasPermission('documents', 'view') || hasPermission('system', 'documents');
  bool get canManageLeaves => isAdmin || hasPermission('leaves', 'approve') || hasPermission('leaves', 'manage');
  bool get canUpdateProfile => isAdmin || hasPermission('employees', 'update-profile') || isRegularEmployee;

  /// Localized role title for UI headers and profile cards
  String roleDisplayName(bool isArabic) {
    if (isAdmin) {
      return isArabic ? 'مسؤول النظام' : 'System Administrator';
    }
    if (activeRole != null && activeRole!.roleName.isNotEmpty) {
      return activeRole!.roleNameLocalized(isArabic);
    }
    return isArabic ? 'موظف عادي' : 'Regular Employee';
  }

  /// Short role badge label
  String roleBadgeLabel(bool isArabic) {
    if (isAdmin) {
      return isArabic ? 'مسؤول' : 'ADMIN';
    }
    return isArabic ? 'موظف' : 'EMPLOYEE';
  }
}

class RolesCounts {
  final int total;
  final int active;
  final int inactive;
  final int system;
  final int custom;
  final int deleted;

  const RolesCounts({
    this.total = 0,
    this.active = 0,
    this.inactive = 0,
    this.system = 0,
    this.custom = 0,
    this.deleted = 0,
  });

  factory RolesCounts.fromJson(Map<String, dynamic> json, List<RoleItem> fallbackList) {
    final t = int.tryParse(json['total']?.toString() ?? '') ?? fallbackList.length;
    final a = int.tryParse(json['active']?.toString() ?? '') ?? 0;
    final i = int.tryParse(json['inactive']?.toString() ?? '') ?? 0;
    final s = int.tryParse(json['system']?.toString() ?? '') ?? 0;
    final c = int.tryParse(json['custom']?.toString() ?? '') ?? 0;
    final d = int.tryParse(json['deleted']?.toString() ?? '') ?? 0;

    final effectiveActive = (a == 0 && fallbackList.isNotEmpty)
        ? fallbackList.where((r) => r.status.toLowerCase() == 'active').length
        : a;
    final effectiveInactive = (i == 0 && fallbackList.isNotEmpty)
        ? fallbackList.where((r) => r.status.toLowerCase() == 'inactive').length
        : i;
    final effectiveSystem = (s == 0 && fallbackList.isNotEmpty)
        ? fallbackList.where((r) => r.isSystem).length
        : s;
    final effectiveCustom = (c == 0 && fallbackList.isNotEmpty)
        ? fallbackList.where((r) => !r.isSystem).length
        : c;

    return RolesCounts(
      total: t,
      active: effectiveActive,
      inactive: effectiveInactive,
      system: effectiveSystem,
      custom: effectiveCustom,
      deleted: d,
    );
  }
}

class RolesListResponse {
  final bool success;
  final String message;
  final List<RoleItem> data;
  final RolesCounts counts;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;

  const RolesListResponse({
    this.success = true,
    this.message = '',
    this.data = const [],
    this.counts = const RolesCounts(),
    this.page = 1,
    this.limit = 10,
    this.total = 0,
    this.totalPages = 1,
    this.hasNextPage = false,
    this.hasPreviousPage = false,
  });

  factory RolesListResponse.fromJson(Map<String, dynamic> json) {
    final list = <RoleItem>[];
    if (json['data'] is List) {
      for (final e in json['data'] as List) {
        if (e is Map<String, dynamic>) {
          list.add(RoleItem.fromJson(e));
        }
      }
    }
    final pag = json['pagination'] is Map<String, dynamic>
        ? json['pagination'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final cMap = json['counts'] is Map<String, dynamic>
        ? json['counts'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return RolesListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      data: list,
      counts: RolesCounts.fromJson(cMap, list),
      page: int.tryParse(pag['page']?.toString() ?? '') ?? 1,
      limit: int.tryParse(pag['limit']?.toString() ?? '') ?? 10,
      total: int.tryParse(pag['total']?.toString() ?? '') ?? list.length,
      totalPages: int.tryParse(pag['totalPages']?.toString() ?? '') ?? 1,
      hasNextPage: pag['hasNextPage'] == true,
      hasPreviousPage: pag['hasPreviousPage'] == true,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// GOALS MODELS
// ─────────────────────────────────────────────────────────────────────────────

class GoalItem {
  final String id;
  final String companyId;
  final String employeeId;
  final String employeeNumber;
  final String employeeFirstName;
  final String employeeLastName;
  final String title;
  final String description;
  final String status; // 'pending', 'in_progress', 'completed', 'cancelled'
  final int progress;
  final String startDate;
  final String endDate;
  final String dueDate;
  final String priority;
  final String category;
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const GoalItem({
    required this.id,
    this.companyId = '',
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeFirstName = '',
    this.employeeLastName = '',
    required this.title,
    this.description = '',
    this.status = 'in_progress',
    this.progress = 0,
    this.startDate = '',
    this.endDate = '',
    this.dueDate = '',
    this.priority = 'normal',
    this.category = '',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String employeeDisplayName([bool isArabic = false]) {
    final full = '$employeeFirstName $employeeLastName'.trim();
    if (full.isNotEmpty) {
      return HrBilingualLocalizer.employeeName(full, isArabic);
    }
    return employeeNumber;
  }

  String titleLocalized(bool isArabic) =>
      HrBilingualLocalizer.goalTitle(title, isArabic);

  String descriptionLocalized(bool isArabic) =>
      HrBilingualLocalizer.goalDescription(description, isArabic);

  String statusLocalized(bool isArabic) =>
      HrBilingualLocalizer.statusLabel(status, isArabic);

  factory GoalItem.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empFn = '';
    String empLn = '';
    if (json['employeeId'] is Map<String, dynamic>) {
      final eMap = json['employeeId'] as Map<String, dynamic>;
      empId = (eMap['_id'] ?? eMap['id'] ?? '').toString();
      empNum = (eMap['employeeNumber'] ?? '').toString();
      empFn = (eMap['firstName'] ?? '').toString();
      empLn = (eMap['lastName'] ?? '').toString();
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    return GoalItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      companyId: (json['companyId'] ?? '').toString(),
      employeeId: empId,
      employeeNumber: empNum,
      employeeFirstName: empFn,
      employeeLastName: empLn,
      title: (json['title'] ?? json['goalTitle'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      progress: int.tryParse(json['progress']?.toString() ?? '') ?? 0,
      startDate: (json['startDate'] ?? '').toString(),
      endDate: (json['endDate'] ?? '').toString(),
      dueDate: (json['dueDate'] ?? json['targetDate'] ?? '').toString(),
      priority: (json['priority'] ?? 'normal').toString(),
      category: (json['category'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class GoalsCounts {
  final int total;
  final int pending;
  final int inProgress;
  final int completed;
  final int cancelled;

  const GoalsCounts({
    this.total = 0,
    this.pending = 0,
    this.inProgress = 0,
    this.completed = 0,
    this.cancelled = 0,
  });

  factory GoalsCounts.fromJson(Map<String, dynamic> json, List<GoalItem> fallbackList) {
    final parsedTotal = int.tryParse(json['total']?.toString() ?? '');
    final parsedPending = int.tryParse(json['pending']?.toString() ?? '');
    final parsedInProgress = int.tryParse((json['inProgress'] ?? json['in_progress'])?.toString() ?? '');
    final parsedCompleted = int.tryParse(json['completed']?.toString() ?? '');
    final parsedCancelled = int.tryParse(json['cancelled']?.toString() ?? '');

    if (parsedTotal != null && parsedTotal > 0) {
      return GoalsCounts(
        total: parsedTotal,
        pending: parsedPending ?? 0,
        inProgress: parsedInProgress ?? 0,
        completed: parsedCompleted ?? 0,
        cancelled: parsedCancelled ?? 0,
      );
    }

    return GoalsCounts(
      total: fallbackList.length,
      pending: fallbackList.where((g) => g.status.toLowerCase() == 'pending').length,
      inProgress: fallbackList.where((g) =>
          g.status.toLowerCase() == 'in_progress' ||
          g.status.toLowerCase() == 'inprogress').length,
      completed: fallbackList.where((g) => g.status.toLowerCase() == 'completed').length,
      cancelled: fallbackList.where((g) => g.status.toLowerCase() == 'cancelled').length,
    );
  }
}

class GoalsListResponse {
  final bool success;
  final String message;
  final List<GoalItem> data;
  final GoalsCounts counts;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const GoalsListResponse({
    this.success = true,
    this.message = '',
    this.data = const [],
    this.counts = const GoalsCounts(),
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 0,
  });

  factory GoalsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <GoalItem>[];
    List? rawList;
    if (json['data'] is List) {
      rawList = json['data'] as List;
    } else if (json['goals'] is List) {
      rawList = json['goals'] as List;
    } else if (json['data'] is Map<String, dynamic>) {
      final d = json['data'] as Map<String, dynamic>;
      if (d['goals'] is List) {
        rawList = d['goals'] as List;
      } else if (d['data'] is List) {
        rawList = d['data'] as List;
      } else if (d['items'] is List) {
        rawList = d['items'] as List;
      } else if (d['docs'] is List) {
        rawList = d['docs'] as List;
      }
    } else if (json['items'] is List) {
      rawList = json['items'] as List;
    } else if (json['docs'] is List) {
      rawList = json['docs'] as List;
    }

    if (rawList != null) {
      for (final e in rawList) {
        if (e is Map<String, dynamic>) {
          list.add(GoalItem.fromJson(e));
        }
      }
    }

    final pag = json['pagination'] is Map<String, dynamic>
        ? json['pagination'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final cMap = json['counts'] is Map<String, dynamic>
        ? json['counts'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return GoalsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      data: list,
      counts: GoalsCounts.fromJson(cMap, list),
      total: int.tryParse(pag['total']?.toString() ?? '') ??
          int.tryParse(json['total']?.toString() ?? '') ??
          list.length,
      page: int.tryParse(pag['page']?.toString() ?? '') ??
          int.tryParse(json['page']?.toString() ?? '') ??
          1,
      limit: int.tryParse(pag['limit']?.toString() ?? '') ??
          int.tryParse(json['limit']?.toString() ?? '') ??
          10,
      totalPages: int.tryParse(pag['totalPages']?.toString() ?? '') ?? 0,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CONTRACTS LIST MODELS
// ─────────────────────────────────────────────────────────────────────────────

class ContractsListResponse {
  final bool success;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final Map<String, int> statusCounts;
  final List<ContractDetails> data;

  const ContractsListResponse({
    this.success = true,
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.statusCounts = const {},
    this.data = const [],
  });

  int get activeCount =>
      statusCounts['active'] ??
      data.where((c) => c.status.toLowerCase() == 'active').length;

  int get pendingCount =>
      statusCounts['pending'] ??
      data.where((c) => c.status.toLowerCase() == 'pending').length;

  int get expiredCount =>
      statusCounts['expired'] ??
      data.where((c) => c.status.toLowerCase() == 'expired').length;

  factory ContractsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <ContractDetails>[];
    if (json['data'] is List) {
      for (final e in json['data'] as List) {
        if (e is Map<String, dynamic>) {
          list.add(ContractDetails.fromJson(e));
        }
      }
    }

    final countsMap = <String, int>{};
    if (json['counts'] is List) {
      for (final item in json['counts'] as List) {
        if (item is Map<String, dynamic>) {
          final k = (item['_id'] ?? '').toString().toLowerCase();
          final v = int.tryParse(item['count']?.toString() ?? '') ?? 0;
          if (k.isNotEmpty) countsMap[k] = v;
        }
      }
    } else if (json['counts'] is Map<String, dynamic>) {
      (json['counts'] as Map<String, dynamic>).forEach((k, v) {
        countsMap[k.toLowerCase()] = int.tryParse(v?.toString() ?? '') ?? 0;
      });
    }

    return ContractsListResponse(
      success: json['success'] != false,
      total: int.tryParse(json['total']?.toString() ?? '') ?? list.length,
      page: int.tryParse(json['page']?.toString() ?? '') ?? 1,
      limit: int.tryParse(json['limit']?.toString() ?? '') ?? 10,
      totalPages: int.tryParse(json['totalPages']?.toString() ?? '') ?? 1,
      statusCounts: countsMap,
      data: list,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DOCUMENTS MODELS
// ─────────────────────────────────────────────────────────────────────────────

class DocumentItem {
  final String id;
  final String employeeId;
  final String employeeNumber;
  final String employeeFirstName;
  final String employeeLastName;
  final String documentType; // 'iqama', 'national_id', 'passport', etc.
  final String documentNumber;
  final String issueDate;
  final String expiryDate;
  final String fileUrl;
  final bool verified;
  final String verifiedById;
  final String verifiedByEmail;
  final int reminderDays;
  final String status; // 'active', 'expired', 'pending', 'rejected', 'cancelled'
  final String createdAt;
  final String updatedAt;
  final Map<String, dynamic> raw;

  const DocumentItem({
    required this.id,
    this.employeeId = '',
    this.employeeNumber = '',
    this.employeeFirstName = '',
    this.employeeLastName = '',
    this.documentType = '',
    this.documentNumber = '',
    this.issueDate = '',
    this.expiryDate = '',
    this.fileUrl = '',
    this.verified = false,
    this.verifiedById = '',
    this.verifiedByEmail = '',
    this.reminderDays = 30,
    this.status = 'active',
    this.createdAt = '',
    this.updatedAt = '',
    this.raw = const {},
  });

  String employeeFullName([bool isArabic = false]) {
    final full = '$employeeFirstName $employeeLastName'.trim();
    if (full.isNotEmpty) {
      return HrBilingualLocalizer.employeeName(full, isArabic);
    }
    return employeeNumber;
  }

  String employeeDisplayName([bool isArabic = false]) =>
      employeeFullName(isArabic);

  String statusLocalized(bool isArabic) =>
      HrBilingualLocalizer.statusLabel(status, isArabic);

  bool get isPdf => fileUrl.toLowerCase().endsWith('.pdf');
  bool get isImage {
    final u = fileUrl.toLowerCase();
    return u.endsWith('.jpg') ||
        u.endsWith('.jpeg') ||
        u.endsWith('.png') ||
        u.endsWith('.webp');
  }

  String documentTypeLabel(bool isArabic) {
    switch (documentType.toLowerCase()) {
      case 'iqama':
        return isArabic ? 'الإقامة' : 'Iqama / Residency';
      case 'national_id':
        return isArabic ? 'الهوية الوطنية' : 'National ID';
      case 'passport':
        return isArabic ? 'جواز السفر' : 'Passport';
      case 'driving_license':
        return isArabic ? 'رخصة القيادة' : 'Driving License';
      case 'visa':
        return isArabic ? 'تأشيرة' : 'Visa Document';
      case 'contract':
        return isArabic ? 'عقد العمل' : 'Employment Contract';
      case 'certificate':
        return isArabic ? 'شهادة علمية/مهنية' : 'Certificate';
      default:
        return documentType.isNotEmpty
            ? (isArabic
                ? 'وثيقة رسمية'
                : documentType.replaceAll('_', ' ').toUpperCase())
            : (isArabic ? 'وثيقة رسمية' : 'Official Document');
    }
  }

  factory DocumentItem.fromJson(Map<String, dynamic> json) {
    String empId = '';
    String empNum = '';
    String empFn = '';
    String empLn = '';
    if (json['employeeId'] is Map<String, dynamic>) {
      final eMap = json['employeeId'] as Map<String, dynamic>;
      empId = (eMap['_id'] ?? eMap['id'] ?? '').toString();
      empNum = (eMap['employeeNumber'] ?? '').toString();
      empFn = (eMap['firstName'] ?? '').toString();
      empLn = (eMap['lastName'] ?? '').toString();
    } else if (json['employeeId'] != null) {
      empId = json['employeeId'].toString();
    }

    if (empId.isEmpty) {
      if (json['createdBy'] is Map) {
        final cb = json['createdBy'] as Map;
        empId = (cb['_id'] ?? cb['id'] ?? '').toString();
      } else if (json['createdBy'] != null) {
        empId = json['createdBy'].toString();
      } else if (json['userId'] != null) {
        empId = json['userId'].toString();
      }
    }

    String vById = '';
    String vByEmail = '';
    if (json['verifiedBy'] is Map<String, dynamic>) {
      final vb = json['verifiedBy'] as Map<String, dynamic>;
      vById = (vb['_id'] ?? vb['id'] ?? '').toString();
      vByEmail = (vb['email'] ?? '').toString();
    } else if (json['verifiedBy'] != null) {
      vById = json['verifiedBy'].toString();
    }

    return DocumentItem(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      employeeId: empId,
      employeeNumber: empNum,
      employeeFirstName: empFn,
      employeeLastName: empLn,
      documentType: (json['documentType'] ?? '').toString(),
      documentNumber: (json['documentNumber'] ?? '').toString(),
      issueDate: (json['issueDate'] ?? '').toString(),
      expiryDate: (json['expiryDate'] ?? '').toString(),
      fileUrl: (json['fileUrl'] ?? '').toString(),
      verified: json['verified'] == true,
      verifiedById: vById,
      verifiedByEmail: vByEmail,
      reminderDays: int.tryParse(json['reminderDays']?.toString() ?? '') ?? 30,
      status: (json['status'] ?? 'active').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      updatedAt: (json['updatedAt'] ?? '').toString(),
      raw: json,
    );
  }
}

class DocumentsCounts {
  final int total;
  final int active;
  final int expired;
  final int pending;
  final int rejected;
  final int cancelled;
  final int verified;
  final int unverified;
  final int deleted;

  const DocumentsCounts({
    this.total = 0,
    this.active = 0,
    this.expired = 0,
    this.pending = 0,
    this.rejected = 0,
    this.cancelled = 0,
    this.verified = 0,
    this.unverified = 0,
    this.deleted = 0,
  });

  factory DocumentsCounts.fromJson(Map<String, dynamic> json, List<DocumentItem> fallbackList) {
    return DocumentsCounts(
      total: int.tryParse(json['total']?.toString() ?? '') ?? fallbackList.length,
      active: int.tryParse(json['active']?.toString() ?? '') ??
          fallbackList.where((d) => d.status == 'active').length,
      expired: int.tryParse(json['expired']?.toString() ?? '') ??
          fallbackList.where((d) => d.status == 'expired').length,
      pending: int.tryParse(json['pending']?.toString() ?? '') ??
          fallbackList.where((d) => d.status == 'pending').length,
      rejected: int.tryParse(json['rejected']?.toString() ?? '') ??
          fallbackList.where((d) => d.status == 'rejected').length,
      cancelled: int.tryParse(json['cancelled']?.toString() ?? '') ??
          fallbackList.where((d) => d.status == 'cancelled').length,
      verified: int.tryParse(json['verified']?.toString() ?? '') ??
          fallbackList.where((d) => d.verified).length,
      unverified: int.tryParse(json['unverified']?.toString() ?? '') ??
          fallbackList.where((d) => !d.verified).length,
      deleted: int.tryParse(json['deleted']?.toString() ?? '') ?? 0,
    );
  }
}

class DocumentsListResponse {
  final bool success;
  final String message;
  final List<DocumentItem> data;
  final DocumentsCounts counts;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final bool hasNextPage;
  final bool hasPreviousPage;

  const DocumentsListResponse({
    this.success = true,
    this.message = '',
    this.data = const [],
    this.counts = const DocumentsCounts(),
    this.total = 0,
    this.page = 1,
    this.limit = 10,
    this.totalPages = 1,
    this.hasNextPage = false,
    this.hasPreviousPage = false,
  });

  factory DocumentsListResponse.fromJson(Map<String, dynamic> json) {
    final list = <DocumentItem>[];
    if (json['data'] is List) {
      for (final e in json['data'] as List) {
        if (e is Map<String, dynamic>) {
          list.add(DocumentItem.fromJson(e));
        }
      }
    }
    final pag = json['pagination'] is Map<String, dynamic>
        ? json['pagination'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final cMap = json['counts'] is Map<String, dynamic>
        ? json['counts'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return DocumentsListResponse(
      success: json['success'] != false,
      message: (json['message'] ?? '').toString(),
      data: list,
      counts: DocumentsCounts.fromJson(cMap, list),
      total: int.tryParse(pag['total']?.toString() ?? '') ?? list.length,
      page: int.tryParse(pag['page']?.toString() ?? '') ?? 1,
      limit: int.tryParse(pag['limit']?.toString() ?? '') ?? 10,
      totalPages: int.tryParse(pag['totalPages']?.toString() ?? '') ?? 1,
      hasNextPage: pag['hasNextPage'] == true,
      hasPreviousPage: pag['hasPreviousPage'] == true,
    );
  }
}



// asset  

