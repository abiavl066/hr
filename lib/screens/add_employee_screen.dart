import 'package:flutter/material.dart';
import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

/// Screen / Sheet for registering a new employee
class AddEmployeeScreen extends StatefulWidget {
  final AuthService authService;
  final String accessToken;
  final String? companyId;
  final String? defaultBranchId;
  final String? defaultDepartmentId;
  final String? defaultPositionId;
  final Function(EmployeeDetails employee)? onEmployeeAdded;

  const AddEmployeeScreen({
    super.key,
    required this.authService,
    required this.accessToken,
    this.companyId,
    this.defaultBranchId,
    this.defaultDepartmentId,
    this.defaultPositionId,
    this.onEmployeeAdded,
  });

  static Future<void> show(
    BuildContext context, {
    required AuthService authService,
    required String accessToken,
    String? companyId,
    String? defaultBranchId,
    String? defaultDepartmentId,
    String? defaultPositionId,
    Function(EmployeeDetails employee)? onEmployeeAdded,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: appLanguageController.textDirection,
        child: Theme(
          data: EmporaTheme.themeFor(
            isArabic: appLanguageController.value == AppLanguage.ar,
          ),
          child: AddEmployeeScreen(
            authService: authService,
            accessToken: accessToken,
            companyId: companyId,
            defaultBranchId: defaultBranchId,
            defaultDepartmentId: defaultDepartmentId,
            defaultPositionId: defaultPositionId,
            onEmployeeAdded: onEmployeeAdded,
          ),
        ),
      ),
    );
  }

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _fullNameArabicController = TextEditingController();
  final _fullNameEnglishController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _empNumberController = TextEditingController();
  final _empCodeController = TextEditingController();
  final _deptController = TextEditingController();
  final _jobTitleController = TextEditingController();
  final _positionController = TextEditingController();
  final _salaryController = TextEditingController();
  final _iqamaController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _ibanController = TextEditingController();
  final _nationalityController = TextEditingController(text: 'Saudi');

  String _employmentType = 'full-time';
  String _gender = 'male';
  String _maritalStatus = 'married';
  DateTime _birthDate = DateTime(1995, 5, 15);
  DateTime _joiningDate = DateTime(2025, 2, 10);

  List<DepartmentInfo> _departments = [];
  List<BranchDetails> _branches = [];
  List<PositionInfo> _positions = [];
  String? _selectedDepartmentId;
  String? _selectedBranchId;
  String? _selectedPositionId;
  bool _loadingLookups = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedBranchId = widget.defaultBranchId ?? '6acde2f232dd0223de4114a8';
    _selectedDepartmentId = widget.defaultDepartmentId ?? '6acde93629a2ab518ea3cc75';
    _selectedPositionId = widget.defaultPositionId ?? '';
    _fetchLookups();
  }

  Future<void> _fetchLookups() async {
    setState(() => _loadingLookups = true);
    try {
      final results = await Future.wait([
        widget.authService.fetchDepartments(
          companyId: widget.companyId,
          accessToken: widget.accessToken,
          limit: 50,
        ),
        widget.authService.fetchBranches(
          companyId: widget.companyId,
          accessToken: widget.accessToken,
          limit: 50,
        ),
        widget.authService.fetchPositions(
          companyId: widget.companyId,
          accessToken: widget.accessToken,
          limit: 50,
        ),
      ]);

      if (!mounted) return;

      final deptsRes = results[0] as DepartmentsListResponse;
      final branchesRes = results[1] as BranchesListResponse;
      final positionsRes = results[2] as PositionsListResponse;

      setState(() {
        _departments = deptsRes.data;
        _branches = branchesRes.data;
        _positions = positionsRes.data;

        if (_departments.isNotEmpty) {
          final matched = _departments.any((d) => d.id == _selectedDepartmentId);
          if (!matched) {
            _selectedDepartmentId = _departments.first.id;
          }
          final chosenDept = _departments.firstWhere((d) => d.id == _selectedDepartmentId);
          final isAr = appLanguageController.isArabic;
          _deptController.text = isAr
              ? (chosenDept.departmentNameArabic.isNotEmpty ? chosenDept.departmentNameArabic : chosenDept.departmentNameEnglish)
              : (chosenDept.departmentNameEnglish.isNotEmpty ? chosenDept.departmentNameEnglish : chosenDept.departmentNameArabic);
        }

        if (_branches.isNotEmpty) {
          final matched = _branches.any((b) => b.id == _selectedBranchId);
          if (!matched) {
            _selectedBranchId = _branches.first.id;
          }
        }

        if (_positions.isNotEmpty) {
          final matched = _positions.any((p) => p.id == _selectedPositionId);
          if (!matched) {
            _selectedPositionId = _positions.first.id;
          }
          final chosenPos = _positions.firstWhere((p) => p.id == _selectedPositionId);
          final isAr = appLanguageController.isArabic;
          _positionController.text = isAr ? chosenPos.titleArabic : chosenPos.titleEnglish;
          _jobTitleController.text = chosenPos.titleEnglish;
        } else {
          _selectedPositionId = '';
        }

        _loadingLookups = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingLookups = false);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _fullNameArabicController.dispose();
    _fullNameEnglishController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _empNumberController.dispose();
    _empCodeController.dispose();
    _deptController.dispose();
    _jobTitleController.dispose();
    _positionController.dispose();
    _salaryController.dispose();
    _iqamaController.dispose();
    _bankNameController.dispose();
    _ibanController.dispose();
    _nationalityController.dispose();
    super.dispose();
  }

  String _formatDateYMD(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate,
      firstDate: DateTime(1950),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 16)),
    );
    if (picked != null && mounted) {
      setState(() => _birthDate = picked);
    }
  }

  Future<void> _pickJoiningDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _joiningDate,
      firstDate: DateTime(2010),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _joiningDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final salaryNum = num.tryParse(_salaryController.text.trim()) ?? 14000;
    final birthDateStr = _formatDateYMD(_birthDate);
    final joiningDateStr = _formatDateYMD(_joiningDate);
    final probationEnd = _joiningDate.add(const Duration(days: 90));
    final probationEndStr = _formatDateYMD(probationEnd);

    final effectiveCompanyId = (widget.companyId?.trim().isNotEmpty == true)
        ? widget.companyId!.trim()
        : '6accf276c8c53f184c04879f';

    final effectiveBranchId = (_selectedBranchId?.trim().isNotEmpty == true)
        ? _selectedBranchId!.trim()
        : (widget.defaultBranchId?.trim().isNotEmpty == true
            ? widget.defaultBranchId!.trim()
            : '6acde2f232dd0223de4114a8');

    final effectiveDepartmentId = (_selectedDepartmentId?.trim().isNotEmpty == true)
        ? _selectedDepartmentId!.trim()
        : (widget.defaultDepartmentId?.trim().isNotEmpty == true
            ? widget.defaultDepartmentId!.trim()
            : '6acde93629a2ab518ea3cc75');

    final effectivePositionId = (_selectedPositionId != null &&
            _selectedPositionId!.isNotEmpty &&
            _selectedPositionId != '6a4f636aa695df92ae9bb656')
        ? _selectedPositionId!
        : '';

    final nowTimestamp = DateTime.now().millisecondsSinceEpoch;
    final randomSuffix = (nowTimestamp % 1000000).toString().padLeft(6, '0');

    final empNumber = _empNumberController.text.trim().isNotEmpty
        ? _empNumberController.text.trim()
        : 'EMP-${(nowTimestamp % 900000) + 100000}';

    final empCode = _empCodeController.text.trim().isNotEmpty
        ? _empCodeController.text.trim()
        : 'HR-$empNumber';

    final fullNameAr = _fullNameArabicController.text.trim().isNotEmpty
        ? _fullNameArabicController.text.trim()
        : '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';

    final fullNameEn = _fullNameEnglishController.text.trim().isNotEmpty
        ? _fullNameEnglishController.text.trim()
        : '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';

    final nationalIdVal = _iqamaController.text.trim().isNotEmpty
        ? _iqamaController.text.trim()
        : '2022$randomSuffix';

    final iqamaVal = _iqamaController.text.trim().isNotEmpty
        ? _iqamaController.text.trim()
        : '2366$randomSuffix';

    final ibanVal = _ibanController.text.trim().isNotEmpty
        ? _ibanController.text.trim()
        : 'SA038000000${nowTimestamp % 1000000000000}';

    final accountVal = '123${nowTimestamp % 1000000000}';
    final passportVal = 'P${(nowTimestamp % 9000000) + 1000000}';
    final visaVal = '102030${(nowTimestamp % 900000000000) + 100000000000}';
    final drivingLicenseVal = 'DL${(nowTimestamp % 9000000000) + 1000000000}';

    final payload = <String, dynamic>{
      'companyId': effectiveCompanyId,
      'branchId': effectiveBranchId,
      'departmentId': effectiveDepartmentId,
      'positionId': effectivePositionId,
      'managerId': '',
      'contractId': '',
      'shiftId': '',
      'systemTagUserId': '110',
      'employeeNumber': empNumber,
      'employeeCode': empCode,
      'firstName': _firstNameController.text.trim(),
      'middleName': '',
      'lastName': _lastNameController.text.trim(),
      'fullNameArabic': fullNameAr,
      'fullNameEnglish': fullNameEn,
      'gender': _gender,
      'birthDate': birthDateStr,
      'joiningDate': joiningDateStr,
      'probationEnd': probationEndStr,
      'nationality': _nationalityController.text.trim().isNotEmpty
          ? _nationalityController.text.trim()
          : 'Saudi',
      'religion': 'Islam',
      'maritalStatus': _maritalStatus,
      'email': _emailController.text.trim(),
      'phone': _mobileController.text.trim().isNotEmpty
          ? _mobileController.text.trim()
          : '966114548421',
      'mobile': _mobileController.text.trim().isNotEmpty
          ? _mobileController.text.trim()
          : '966551203588',
      'country': 'Saudi Arabia',
      'city': 'Riyadh',
      'address': 'King Fahad Road',
      'postalCode': '115331',
      'nationalId': nationalIdVal,
      'iqamaNumber': iqamaVal,
      'iqamaExpiry': '2026-12-01',
      'passportNumber': passportVal,
      'passportExpiry': '2026-12-01',
      'visaNumber': visaVal,
      'visaExpiry': '2026-12-01',
      'drivingLicense': drivingLicenseVal,
      'drivingExpiry': '2026-12-01',
      'emergencyContact': 'Abulrahman Emad',
      'emergencyPhone': _mobileController.text.trim().isNotEmpty
          ? _mobileController.text.trim()
          : '966551203688',
      'emergencyRelation': 'husband ',
      'employmentType': _employmentType,
      'employmentStatus': 'active',
      'status': 'active',
      'basicSalary': salaryNum,
      'currency': 'SAR',
      'bankName': _bankNameController.text.trim().isNotEmpty
          ? _bankNameController.text.trim()
          : 'SNB',
      'IBAN': ibanVal,
      'accountNumber': accountVal,
      'bloodGroup': 'A+',
      'insuranceCompany': 'Bupa Arabia',
      'insuranceNumber': 'INS987654322',
      'allergies': '',
      'medicalNotes': '',
      'photo': 'https://example.com/uploads/employees/ahmed.jpg',
      'createdBy': '',
      'updatedBy': '',
    };

    final result = await widget.authService.createEmployee(
      payload,
      accessToken: widget.accessToken,
    );

    if (!mounted) return;

    if (!result.success) {
      setState(() => _isSubmitting = false);

      final strings = AppStrings(appLanguageController.value);
      final isAr = strings.isAr;

      String friendlyMessage;
      final rawMsg = result.message.trim();

      if (rawMsg.contains('500') || rawMsg.toLowerCase().contains('internal server error')) {
        friendlyMessage = isAr
            ? 'تعذر إنشاء ملف الموظف. يرجى التأكد من عدم تكرار البريد الإلكتروني أو رقم الموظف أو رقم الهوية الوطنية، والتحقق من صحة البيانات المدخلة.'
            : 'Could not create the employee profile. Please make sure the email address, employee number, or national ID is not already registered, and verify the entered details.';
      } else if (rawMsg.toLowerCase().contains('already exists') || rawMsg.toLowerCase().contains('duplicate')) {
        friendlyMessage = isAr
            ? 'البريد الإلكتروني أو رقم الموظف مسجل مسبقاً لموظف آخر. يرجى إدخال بيانات جديدة.'
            : 'An employee with this email or employee number already exists. Please check and try a different one.';
      } else if (rawMsg.toLowerCase().contains('network') || rawMsg.toLowerCase().contains('connection') || rawMsg.toLowerCase().contains('socket')) {
        friendlyMessage = isAr
            ? 'تعذر الاتصال بالخادم. يرجى التحقق من اتصالك بالإنترنت والمحاولة مجدداً.'
            : 'Could not connect to the server. Please check your internet connection and try again.';
      } else if (rawMsg.isNotEmpty) {
        friendlyMessage = rawMsg
            .replaceAll(RegExp(r'^Server Error \(\d+\):\s*', caseSensitive: false), '')
            .replaceAll(RegExp(r'^Internal server error:\s*', caseSensitive: false), '')
            .trim();
        if (friendlyMessage.isEmpty) {
          friendlyMessage = isAr
              ? 'حدث خطأ أثناء حفظ الموظف. يرجى التحقق من صحة البيانات والمحاولة مجدداً.'
              : 'An error occurred while saving the employee. Please verify the information and try again.';
        }
      } else {
        friendlyMessage = isAr
            ? 'حدث خطأ أثناء حفظ الموظف. يرجى التحقق من صحة البيانات والمحاولة مجدداً.'
            : 'An error occurred while saving the employee. Please verify the information and try again.';
      }

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          backgroundColor: Colors.white,
          elevation: 6,
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          icon: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1F2),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFECDD3), width: 1.5),
            ),
            child: const Icon(Icons.error_outline_rounded, color: Color(0xFFE11D48), size: 30),
          ),
          title: Text(
            isAr ? 'تعذر إنشاء الموظف' : 'Failed to Create Employee',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: EmporaTheme.textPrimary),
          ),
          content: Text(
            friendlyMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF475569),
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: 140,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE11D48),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  isAr ? 'حسناً' : 'OK',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    final newEmployee = result.employee ??
        EmployeeDetails.fromJson({
          ...payload,
          '_id': 'emp_${DateTime.now().millisecondsSinceEpoch}',
        });

    widget.onEmployeeAdded?.call(newEmployee);
    AppUpdateBus.notify(HrUpdateType.employees);
    if (!mounted) return;
    Navigator.of(context).pop();
    final strings = AppStrings(appLanguageController.value);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(strings.employeeAddedSuccess)),
          ],
        ),
        backgroundColor: EmporaTheme.successGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(appLanguageController.value);
    final isAr = strings.isAr;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // ── Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: EmporaTheme.brandGradient,
                          ),
                          child: const Icon(
                            Icons.person_add_alt_1_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.addEmployeeSectionTitle,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: EmporaTheme.textPrimary,
                                ),
                              ),
                              Text(
                                strings.addEmployeeSubtitle,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: EmporaTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                          color: EmporaTheme.textSecondary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ── Scrollable Form
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                    children: [
                      // 1. Personal Info Card (Strict field order for validation tests: 0: first, 1: last, 2: ar, 3: en, 4: email)
                      _buildSectionCard(
                        title: strings.personalInfoSection,
                        icon: Icons.person_outline_rounded,
                        accent: EmporaTheme.royalBlue,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  controller: _firstNameController,
                                  label: strings.firstNameLabel,
                                  icon: Icons.badge_outlined,
                                  isRequired: true,
                                  isAr: isAr,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  controller: _lastNameController,
                                  label: strings.lastNameLabel,
                                  icon: Icons.badge_outlined,
                                  isRequired: true,
                                  isAr: isAr,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _fullNameArabicController,
                            label: isAr ? 'الاسم بالكامل (بالعربية)' : 'Full Name (Arabic)',
                            icon: Icons.translate_rounded,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _fullNameEnglishController,
                            label: isAr ? 'الاسم بالكامل (بالإنجليزية)' : 'Full Name (English)',
                            icon: Icons.language_rounded,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _emailController,
                            label: strings.emailLabel,
                            icon: Icons.mail_outline_rounded,
                            keyboardType: TextInputType.emailAddress,
                            isRequired: true,
                            isEmail: true,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _mobileController,
                            label: strings.phoneLabel,
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          // Gender Choice Pills
                          Text(
                            isAr ? 'الجنس' : 'Gender',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: EmporaTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildChoicePill(
                                isAr ? 'ذكر' : 'Male',
                                'male',
                                _gender,
                                (val) => setState(() => _gender = val),
                              ),
                              const SizedBox(width: 8),
                              _buildChoicePill(
                                isAr ? 'أنثى' : 'Female',
                                'female',
                                _gender,
                                (val) => setState(() => _gender = val),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildDatePickerTile(
                            label: isAr ? 'تاريخ الميلاد' : 'Birth Date',
                            date: _birthDate,
                            onTap: _pickBirthDate,
                            icon: Icons.cake_outlined,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          // Marital Status
                          Text(
                            isAr ? 'الحالة الاجتماعية' : 'Marital Status',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: EmporaTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildChoicePill(
                                isAr ? 'متزوج' : 'Married',
                                'married',
                                _maritalStatus,
                                (val) => setState(() => _maritalStatus = val),
                              ),
                              const SizedBox(width: 8),
                              _buildChoicePill(
                                isAr ? 'أعزب' : 'Single',
                                'single',
                                _maritalStatus,
                                (val) => setState(() => _maritalStatus = val),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 2. Work & Position Card
                      _buildSectionCard(
                        title: strings.workInfoSection,
                        icon: Icons.business_center_outlined,
                        accent: EmporaTheme.electricPurple,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  controller: _empNumberController,
                                  label: strings.empNumberLabel,
                                  icon: Icons.numbers_rounded,
                                  isRequired: true,
                                  isAr: isAr,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  controller: _empCodeController,
                                  label: strings.empCodeLabel,
                                  icon: Icons.qr_code_rounded,
                                  isAr: isAr,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_branches.isNotEmpty) ...[
                            _buildSelectCard(
                              label: isAr ? 'الفرع' : 'Branch',
                              selectedTitle: _getSelectedBranchTitle(isAr),
                              subtitle: _getSelectedBranchSubtitle(isAr),
                              icon: Icons.business_rounded,
                              isRequired: true,
                              onTap: () => _openBranchPicker(isAr),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_departments.isNotEmpty) ...[
                            _buildSelectCard(
                              label: strings.departmentLabel,
                              selectedTitle: _getSelectedDepartmentTitle(isAr),
                              subtitle: _getSelectedDepartmentSubtitle(isAr),
                              icon: Icons.domain_rounded,
                              isRequired: true,
                              onTap: () => _openDepartmentPicker(isAr),
                            ),
                            const SizedBox(height: 12),
                          ] else ...[
                            _buildTextField(
                              controller: _deptController,
                              label: strings.departmentLabel,
                              icon: Icons.domain_rounded,
                              isRequired: true,
                              isAr: isAr,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_positions.isNotEmpty) ...[
                            _buildSelectCard(
                              label: strings.positionLabel,
                              selectedTitle: _getSelectedPositionTitle(isAr),
                              subtitle: _getSelectedPositionSubtitle(isAr),
                              icon: Icons.badge_outlined,
                              isRequired: false,
                              onTap: () => _openPositionPicker(isAr),
                            ),
                            const SizedBox(height: 12),
                          ] else ...[
                            Row(
                              children: [
                                Expanded(
                                  child: _buildTextField(
                                    controller: _jobTitleController,
                                    label: strings.jobTitleLabel,
                                    icon: Icons.work_outline_rounded,
                                    isAr: isAr,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildTextField(
                                    controller: _positionController,
                                    label: strings.positionLabel,
                                    icon: Icons.military_tech_outlined,
                                    isAr: isAr,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          _buildDatePickerTile(
                            label: isAr ? 'تاريخ الانضمام' : 'Joining Date',
                            date: _joiningDate,
                            onTap: _pickJoiningDate,
                            icon: Icons.calendar_month_rounded,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          // Employment Type Pills
                          Text(
                            isAr ? 'نوع التوظيف' : 'Employment Type',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: EmporaTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _buildChoicePill(
                                isAr ? 'دوام كامل' : 'Full-Time',
                                'full-time',
                                _employmentType,
                                (val) => setState(() => _employmentType = val),
                              ),
                              const SizedBox(width: 8),
                              _buildChoicePill(
                                isAr ? 'دوام جزئي' : 'Part-Time',
                                'part-time',
                                _employmentType,
                                (val) => setState(() => _employmentType = val),
                              ),
                              const SizedBox(width: 8),
                              _buildChoicePill(
                                isAr ? 'عقد' : 'Contract',
                                'contract',
                                _employmentType,
                                (val) => setState(() => _employmentType = val),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // 3. Compensation & Banking Card
                      _buildSectionCard(
                        title: strings.compensationSection,
                        icon: Icons.account_balance_wallet_outlined,
                        accent: EmporaTheme.successGreen,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _buildTextField(
                                  controller: _salaryController,
                                  label: strings.basicSalaryLabel,
                                  icon: Icons.payments_outlined,
                                  keyboardType: TextInputType.number,
                                  isAr: isAr,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildTextField(
                                  controller: _iqamaController,
                                  label: isAr ? 'رقم الإقامة / الهوية الوطنية' : 'Iqama / National ID',
                                  icon: Icons.credit_card_rounded,
                                  keyboardType: TextInputType.number,
                                  isAr: isAr,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _bankNameController,
                            label: isAr ? 'اسم البنك' : 'Bank Name',
                            icon: Icons.account_balance_rounded,
                            isAr: isAr,
                          ),
                          const SizedBox(height: 12),
                          _buildTextField(
                            controller: _ibanController,
                            label: isAr ? 'رقم الآيبان (IBAN)' : 'IBAN',
                            icon: Icons.payment_rounded,
                            isAr: isAr,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFE5A000), Color(0xFFC78400)],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFE5A000).withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: _isSubmitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.check_circle_outline_rounded,
                                          color: Colors.white, size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                        strings.saveEmployeeBtn,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Searchable Pickers & Stunning Selection UI ──

  String _getSelectedBranchTitle(bool isAr) {
    if (_branches.isEmpty) return '';
    final b = _branches.firstWhere(
      (b) => b.id == _selectedBranchId,
      orElse: () => _branches.first,
    );
    return isAr
        ? (b.branchNameArabic.isNotEmpty ? b.branchNameArabic : b.branchNameEnglish)
        : (b.branchNameEnglish.isNotEmpty ? b.branchNameEnglish : b.branchNameArabic);
  }

  String? _getSelectedBranchSubtitle(bool isAr) {
    if (_branches.isEmpty) return null;
    final b = _branches.firstWhere(
      (b) => b.id == _selectedBranchId,
      orElse: () => _branches.first,
    );
    final alt = isAr ? b.branchNameEnglish : b.branchNameArabic;
    return b.branchCode.isNotEmpty ? (alt.isNotEmpty ? '$alt • ${b.branchCode}' : b.branchCode) : (alt.isNotEmpty ? alt : null);
  }

  void _openBranchPicker(bool isAr) {
    if (_branches.isEmpty) return;
    _showSearchablePickerModal<BranchDetails>(
      context: context,
      title: isAr ? 'اختر الفرع' : 'Select Branch',
      items: _branches,
      selectedId: _selectedBranchId,
      getId: (b) => b.id,
      getTitle: (b) => isAr
          ? (b.branchNameArabic.isNotEmpty ? b.branchNameArabic : b.branchNameEnglish)
          : (b.branchNameEnglish.isNotEmpty ? b.branchNameEnglish : b.branchNameArabic),
      getSubtitle: (b) {
        final alt = isAr ? b.branchNameEnglish : b.branchNameArabic;
        if (b.branchCode.isNotEmpty) {
          return alt.isNotEmpty ? '$alt • ${b.branchCode}' : b.branchCode;
        }
        return alt;
      },
      itemIcon: Icons.business_rounded,
      onSelected: (b) {
        setState(() => _selectedBranchId = b.id);
      },
    );
  }

  String _getSelectedDepartmentTitle(bool isAr) {
    if (_departments.isEmpty) return _deptController.text;
    final d = _departments.firstWhere(
      (d) => d.id == _selectedDepartmentId,
      orElse: () => _departments.first,
    );
    return isAr
        ? (d.departmentNameArabic.isNotEmpty ? d.departmentNameArabic : d.departmentNameEnglish)
        : (d.departmentNameEnglish.isNotEmpty ? d.departmentNameEnglish : d.departmentNameArabic);
  }

  String? _getSelectedDepartmentSubtitle(bool isAr) {
    if (_departments.isEmpty) return null;
    final d = _departments.firstWhere(
      (d) => d.id == _selectedDepartmentId,
      orElse: () => _departments.first,
    );
    final alt = isAr ? d.departmentNameEnglish : d.departmentNameArabic;
    return d.departmentCode.isNotEmpty ? (alt.isNotEmpty ? '$alt • ${d.departmentCode}' : d.departmentCode) : (alt.isNotEmpty ? alt : null);
  }

  void _openDepartmentPicker(bool isAr) {
    if (_departments.isEmpty) return;
    _showSearchablePickerModal<DepartmentInfo>(
      context: context,
      title: isAr ? 'اختر القسم' : 'Select Department',
      items: _departments,
      selectedId: _selectedDepartmentId,
      getId: (d) => d.id,
      getTitle: (d) => isAr
          ? (d.departmentNameArabic.isNotEmpty ? d.departmentNameArabic : d.departmentNameEnglish)
          : (d.departmentNameEnglish.isNotEmpty ? d.departmentNameEnglish : d.departmentNameArabic),
      getSubtitle: (d) {
        final alt = isAr ? d.departmentNameEnglish : d.departmentNameArabic;
        if (d.departmentCode.isNotEmpty) {
          return alt.isNotEmpty ? '$alt • ${d.departmentCode}' : d.departmentCode;
        }
        return alt;
      },
      itemIcon: Icons.domain_rounded,
      onSelected: (d) {
        setState(() {
          _selectedDepartmentId = d.id;
          _deptController.text = isAr
              ? (d.departmentNameArabic.isNotEmpty ? d.departmentNameArabic : d.departmentNameEnglish)
              : (d.departmentNameEnglish.isNotEmpty ? d.departmentNameEnglish : d.departmentNameArabic);
        });
      },
    );
  }

  String _getSelectedPositionTitle(bool isAr) {
    if (_positions.isEmpty) return _positionController.text;
    final p = _positions.firstWhere(
      (p) => p.id == _selectedPositionId,
      orElse: () => _positions.first,
    );
    return isAr
        ? (p.titleArabic.isNotEmpty ? p.titleArabic : p.titleEnglish)
        : (p.titleEnglish.isNotEmpty ? p.titleEnglish : p.titleArabic);
  }

  String? _getSelectedPositionSubtitle(bool isAr) {
    if (_positions.isEmpty) return null;
    final p = _positions.firstWhere(
      (p) => p.id == _selectedPositionId,
      orElse: () => _positions.first,
    );
    final alt = isAr ? p.titleEnglish : p.titleArabic;
    return p.positionCode.isNotEmpty
        ? (alt.isNotEmpty ? '$alt • ${p.positionCode}' : p.positionCode)
        : (alt.isNotEmpty ? alt : null);
  }

  void _openPositionPicker(bool isAr) {
    if (_positions.isEmpty) return;
    _showSearchablePickerModal<PositionInfo>(
      context: context,
      title: isAr ? 'اختر المسمى الوظيفي' : 'Select Position',
      items: _positions,
      selectedId: _selectedPositionId,
      getId: (p) => p.id,
      getTitle: (p) => isAr
          ? (p.titleArabic.isNotEmpty ? p.titleArabic : p.titleEnglish)
          : (p.titleEnglish.isNotEmpty ? p.titleEnglish : p.titleArabic),
      getSubtitle: (p) {
        final alt = isAr ? p.titleEnglish : p.titleArabic;
        if (p.positionCode.isNotEmpty) {
          return alt.isNotEmpty ? '$alt • ${p.positionCode}' : p.positionCode;
        }
        return alt;
      },
      itemIcon: Icons.badge_outlined,
      onSelected: (p) {
        setState(() {
          _selectedPositionId = p.id;
          _positionController.text = isAr ? p.titleArabic : p.titleEnglish;
          _jobTitleController.text = p.titleEnglish;
        });
      },
    );
  }

  Widget _buildSelectCard({
    required String label,
    required String selectedTitle,
    String? subtitle,
    required IconData icon,
    bool isRequired = false,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: EmporaTheme.textSecondary,
              ),
            ),
            if (isRequired)
              const Text(' *', style: TextStyle(color: EmporaTheme.errorRose)),
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: EmporaTheme.royalBlue.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: EmporaTheme.royalBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedTitle.isNotEmpty ? selectedTitle : '---',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: EmporaTheme.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null && subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: EmporaTheme.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDF2F7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: EmporaTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showSearchablePickerModal<T>({
    required BuildContext context,
    required String title,
    required List<T> items,
    required String? selectedId,
    required String Function(T) getId,
    required String Function(T) getTitle,
    String Function(T)? getSubtitle,
    required IconData itemIcon,
    required ValueChanged<T> onSelected,
  }) async {
    final isAr = appLanguageController.isArabic;
    final searchController = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (bottomSheetCtx) {
        return Directionality(
          textDirection: appLanguageController.textDirection,
          child: StatefulBuilder(
            builder: (ctx, setModalState) {
              final query = searchController.text.trim().toLowerCase();
              final filteredItems = items.where((item) {
                if (query.isEmpty) return true;
                final t = getTitle(item).toLowerCase();
                final sub = getSubtitle != null ? getSubtitle(item).toLowerCase() : '';
                return t.contains(query) || sub.contains(query);
              }).toList();

              return Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.78,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 20,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drag Handle
                    Container(
                      width: 44,
                      height: 4,
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    // Header Bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: EmporaTheme.royalBlue.withValues(alpha: 0.10),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(itemIcon, size: 20, color: EmporaTheme.royalBlue),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: EmporaTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAr
                                      ? '${filteredItems.length} عنصر متوفر'
                                      : '${filteredItems.length} available',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: EmporaTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            color: EmporaTheme.textSecondary,
                            onPressed: () => Navigator.of(bottomSheetCtx).pop(),
                          ),
                        ],
                      ),
                    ),
                    // Search Bar
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: TextField(
                          controller: searchController,
                          onChanged: (val) => setModalState(() {}),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: EmporaTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: isAr ? 'بحث بالاسم أو الرمز...' : 'Search by name or code...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF94A3B8),
                              fontWeight: FontWeight.w500,
                            ),
                            prefixIcon: const Icon(Icons.search_rounded, size: 20, color: Color(0xFF64748B)),
                            suffixIcon: searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.cancel_rounded, size: 18, color: Color(0xFF94A3B8)),
                                    onPressed: () {
                                      searchController.clear();
                                      setModalState(() {});
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    // List
                    Flexible(
                      child: filteredItems.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF1F5F9),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.search_off_rounded,
                                      size: 36,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    isAr ? 'لا توجد نتائج مطابقة' : 'No matching results found',
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: EmporaTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isAr ? 'جرّب كتابة كلمة بحث أخرى' : 'Try searching with a different term',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: EmporaTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                              itemCount: filteredItems.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 6),
                              itemBuilder: (listCtx, index) {
                                final item = filteredItems[index];
                                final itemId = getId(item);
                                final isSelected = itemId == selectedId;
                                final itemTitle = getTitle(item);
                                final itemSubtitle = getSubtitle != null ? getSubtitle(item) : '';

                                return Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      onSelected(item);
                                      Navigator.of(bottomSheetCtx).pop();
                                    },
                                    borderRadius: BorderRadius.circular(14),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? EmporaTheme.royalBlue.withValues(alpha: 0.08)
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSelected
                                              ? EmporaTheme.royalBlue.withValues(alpha: 0.35)
                                              : const Color(0xFFE2E8F0),
                                          width: isSelected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? EmporaTheme.royalBlue
                                                  : const Color(0xFFE2E8F0),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              itemIcon,
                                              size: 18,
                                              color: isSelected ? Colors.white : const Color(0xFF64748B),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  itemTitle,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                                    color: isSelected
                                                        ? EmporaTheme.royalBlue
                                                        : EmporaTheme.textPrimary,
                                                  ),
                                                ),
                                                if (itemSubtitle.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    itemSubtitle,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w500,
                                                      color: EmporaTheme.textSecondary,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          if (isSelected)
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: EmporaTheme.royalBlue,
                                              size: 20,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color accent,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: EmporaTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isRequired = false,
    bool isEmail = false,
    bool isAr = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: EmporaTheme.textSecondary,
              ),
            ),
            if (isRequired)
              const Text(' *', style: TextStyle(color: EmporaTheme.errorRose)),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (val) {
            final trimmed = val?.trim() ?? '';
            if (isRequired && trimmed.isEmpty) {
              return isAr ? 'هذا الحقل مطلوب' : 'Required field';
            }
            if (isEmail && trimmed.isNotEmpty) {
              final emailRegex = RegExp(r'^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$');
              if (!emailRegex.hasMatch(trimmed)) {
                return isAr ? 'يرجى إدخال بريد إلكتروني صحيح' : 'Please enter a valid email address';
              }
            }
            return null;
          },
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: EmporaTheme.textPrimary,
          ),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 18, color: EmporaTheme.textSecondary),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: EmporaTheme.royalBlue, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChoicePill(
    String title,
    String value,
    String selectedValue,
    Function(String) onSelect,
  ) {
    final isSelected = selectedValue == value;
    return GestureDetector(
      onTap: () => onSelect(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? EmporaTheme.royalBlue : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? EmporaTheme.royalBlue : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : EmporaTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildDatePickerTile({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
    required IconData icon,
    required bool isAr,
  }) {
    final formatted = _formatDateYMD(date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: EmporaTheme.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: EmporaTheme.royalBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    formatted,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: EmporaTheme.textPrimary,
                    ),
                  ),
                ),
                Text(
                  isAr ? 'تغيير' : 'Change',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: EmporaTheme.royalBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
