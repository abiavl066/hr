import 'package:flutter/material.dart';

enum AppLanguage { en, ar }

class AppLanguageController extends ValueNotifier<AppLanguage> {
  AppLanguageController([super.value = AppLanguage.en]);

  bool get isArabic => value == AppLanguage.ar;

  TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  void setLanguage(AppLanguage lang) {
    if (value != lang) {
      value = lang;
    }
  }

  void toggleLanguage() {
    value = (value == AppLanguage.en) ? AppLanguage.ar : AppLanguage.en;
  }
}

final AppLanguageController appLanguageController = AppLanguageController();

class AppStrings {
  final AppLanguage lang;
  const AppStrings(this.lang);

  bool get isAr => lang == AppLanguage.ar;

  String get appTitle => 'Jcop360';
  String get subtitle =>
      isAr ? 'إدارة الموارد البشرية بذكاء' : 'SMART HUMAN RESOURCES MANAGEMENT';
  String get welcomeBack => isAr ? 'مرحباً بعودتك' : 'Welcome Back';
  String get signInSubtitle => isAr
      ? 'سجل الدخول إلى بوابة Jcop360 HR'
      : 'Sign in to your Jcop360 HR portal';
  String get emailLabel =>
      isAr ? 'البريد الإلكتروني للعمل' : 'WORK EMAIL ADDRESS';
  String get emailHint =>
      isAr ? 'أدخل بريدك الإلكتروني' : 'Enter your work email';
  String get emailRequired => isAr
      ? 'يرجى إدخال البريد الإلكتروني'
      : 'Please enter your email address';
  String get emailInvalid => isAr
      ? 'يرجى إدخال بريد إلكتروني صحيح'
      : 'Please enter a valid email address';
  String get passwordLabel => isAr ? 'كلمة المرور' : 'PASSWORD';
  String get passwordHint =>
      isAr ? 'أدخل كلمة المرور' : 'Enter your password';
  String get passwordRequired =>
      isAr ? 'يرجى إدخال كلمة المرور' : 'Please enter your password';
  String get invalidCredentials =>
      isAr ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.' : 'Invalid email or password.';

  String localizeAuthError(String serverMsg) {
    if (!isAr) {
      if (serverMsg.isEmpty ||
          serverMsg.toLowerCase().contains('invalid') ||
          serverMsg.toLowerCase().contains('credential')) {
        return 'Invalid email or password.';
      }
      return serverMsg;
    }
    final lower = serverMsg.toLowerCase();
    if (lower.contains('credential') ||
        lower.contains('password') ||
        lower.contains('email') ||
        lower.contains('unauthorized') ||
        lower.contains('401') ||
        lower.contains('invalid') ||
        lower.contains('auth')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    }
    if (lower.contains('timeout') ||
        lower.contains('connection') ||
        lower.contains('internet')) {
      return 'تعذر الاتصال بالخادم. يرجى التحقق من اتصالك بالإنترنت.';
    }
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  }
  String get keepSessionActive =>
      isAr ? 'البقاء متصلاً' : 'Keep session active';
  String get showDeviceInfo => isAr ? 'معلومات الجهاز' : 'Device Info';
  String get hideDeviceInfo => isAr ? 'إخفاء المعلومات' : 'Hide Telemetry';
  String get detectedTelemetryTitle =>
      isAr ? 'بيانات الجهاز المتصل' : 'DETECTED DEVICE TELEMETRY';
  String get deviceField => isAr ? 'الجهاز' : 'Device';
  String get browserField => isAr ? 'المتصفح' : 'Browser';
  String get ipField => isAr ? 'عنوان IP' : 'IP Addr';
  String get signInButton =>
      isAr ? 'تسجيل الدخول إلى Jcop360' : 'Sign In to Jcop360';
  String get signingIn =>
      isAr ? 'جاري تسجيل الدخول...' : 'Authenticating with Jcop360...';
  String get selectLanguage => isAr ? 'تغيير اللغة' : 'Switch Language';
  String get signOut => isAr ? 'تسجيل الخروج' : 'Sign Out';

  // Post-login welcome popup
  String helloUser(String name) => isAr ? 'مرحباً، $name' : 'Hello, $name';
  String get loginSuccessSubtitle =>
      isAr ? 'تم تسجيل الدخول بنجاح' : 'Login successful.';
  String get continueText => isAr ? 'متابعة' : 'Continue';

  String localizeSuccess(String? message) {
    if (!isAr) {
      if (message == null || message.trim().isEmpty) return 'Login successful.';
      return message.trim();
    }
    final lower = (message ?? '').toLowerCase();
    if (lower.contains('login successful') ||
        lower.contains('successful') ||
        lower.contains('success') ||
        message == null ||
        message.trim().isEmpty) {
      return 'تم تسجيل الدخول بنجاح';
    }
    return 'تم تسجيل الدخول بنجاح';
  }

  // Logout confirmation popup
  String get logoutConfirmTitle =>
      isAr ? 'تسجيل الخروج' : 'Confirm Sign Out';
  String get logoutConfirmMessage => isAr
      ? 'هل أنت متأكد أنك تريد تسجيل الخروج من جلسة Jcop360؟'
      : 'Are you sure you want to log out of your Jcop360 session?';
  String get cancelText => isAr ? 'إلغاء' : 'Cancel';
  String get confirmLogoutText => isAr ? 'تسجيل الخروج' : 'Log Out';
  String get loggingOutText =>
      isAr ? 'جاري تسجيل الخروج...' : 'Logging out...';
  String get logoutSuccessMessage =>
      isAr ? 'تم تسجيل الخروج من جميع الجلسات بنجاح' : 'All user sessions have been logged out successfully';

  String localizeLogoutSuccess(String? serverMsg) {
    if (!isAr) {
      if (serverMsg == null || serverMsg.trim().isEmpty) {
        return logoutSuccessMessage;
      }
      return serverMsg.trim();
    }
    final lower = (serverMsg ?? '').toLowerCase();
    if (lower.contains('logged out') ||
        lower.contains('logout') ||
        lower.contains('session') ||
        lower.contains('all user') ||
        serverMsg == null ||
        serverMsg.trim().isEmpty) {
      return logoutSuccessMessage;
    }
    return logoutSuccessMessage;
  }

  // Dashboard KPI count labels
  String get overviewTitle =>
      isAr ? 'نظرة عامة على المنظمة' : 'Organization Overview';
  String get employeesCountLabel => isAr ? 'الموظفون' : 'Employees';
  String get branchesCountLabel => isAr ? 'الفروع' : 'Branches';
  String get departmentsCountLabel => isAr ? 'الأقسام' : 'Departments';
  String get positionsCountLabel => isAr ? 'المسميات الوظيفية' : 'Positions';
  String get shiftsCountLabel => isAr ? 'ورديات العمل' : 'Work Shifts';

  // Branches strings
  String get branchesCatalogTitle =>
      isAr ? 'فروع المنشأة المعتمدة' : 'Official Company Branches';
  String get branchesCatalogSubtitle => isAr
      ? 'قائمة الفروع، النطاق الجغرافي والإحداثيات'
      : 'Directory of branches, geo-fencing & GPS';
  String get searchBranchesHint =>
      isAr ? 'بحث في الفروع والمدن...' : 'Search branches or cities...';
  String get branchDetailsTitle =>
      isAr ? 'تفاصيل الفرع' : 'Branch Details';
  String get branchCodeLabel => isAr ? 'رمز الفرع' : 'Branch Code';
  String get geoRadiusLabel =>
      isAr ? 'نطاق الموقع المسموح' : 'Geo-fence Radius';
  String get noBranchesFound =>
      isAr ? 'لا توجد فروع مطابقة' : 'No matching branches found';
  String get openInMaps =>
      isAr ? 'فتح في خرائط Google' : 'Open in Google Maps';

  // Positions strings
  String get positionsCatalogTitle =>
      isAr ? 'دليل المسميات الوظيفية' : 'Positions Catalog';
  String get positionsCatalogSubtitle => isAr
      ? 'قائمة الوظائف المعتمدة والوصف الوظيفي'
      : 'Official positions directory & job descriptions';
  String get searchPositionsHint =>
      isAr ? 'بحث في المسميات الوظيفية...' : 'Search positions...';
  String get positionDetailsTitle =>
      isAr ? 'تفاصيل المسمى الوظيفي' : 'Position Details';
  String get salaryScaleLabel => isAr ? 'سلم الرواتب' : 'Salary Scale';
  String get gradeLabel => isAr ? 'المرتبة / المؤهل' : 'Grade / Qualification';
  String get jobDescriptionLabel =>
      isAr ? 'الوصف الوظيفي والمسؤوليات' : 'Job Description & Duties';
  String get positionCodeLabel => isAr ? 'رمز الوظيفة' : 'Position Code';
  String get noPositionsFound =>
      isAr ? 'لا توجد مسميات وظيفية مطابقة' : 'No matching positions found';

  // Departments strings
  String get departmentsCatalogTitle =>
      isAr ? 'دليل الأقسام والوحدات' : 'Departments Catalog';
  String get departmentsCatalogSubtitle => isAr
      ? 'قائمة الأقسام الرسمية والوحدات التنظيمية'
      : 'Official departments directory & organizational units';
  String get searchDepartmentsHint =>
      isAr ? 'بحث في الأقسام...' : 'Search departments...';
  String get departmentDetailsTitle =>
      isAr ? 'تفاصيل القسم' : 'Department Details';
  String get departmentCodeLabel => isAr ? 'رمز القسم' : 'Department Code';
  String get noDepartmentsFound =>
      isAr ? 'لا توجد أقسام مطابقة' : 'No matching departments found';

  // Attendance & Time Tracking strings
  String get attendanceTitle => isAr ? 'الحضور والانصراف' : 'Attendance & Time';
  String get attendanceSubtitle =>
      isAr ? 'سجل الحضور الذكي والتحليلات اليومية' : 'Smart punch log & daily analytics';
  String get checkInButton => isAr ? 'تسجيل حضور' : 'Check In';
  String get checkOutButton => isAr ? 'تسجيل انصراف' : 'Check Out';
  String get alreadyCheckedIn => isAr ? 'تم تسجيل الحضور اليوم' : 'Checked In Today';
  String get alreadyCheckedOut => isAr ? 'تم تسجيل الانصراف اليوم' : 'Checked Out Today';
  String get notCheckedInToday => isAr ? 'لم تسجل الحضور بعد' : 'Not Checked In Yet';
  String get attendanceAnalyticsTitle =>
      isAr ? 'تحليلات الحضور' : 'Attendance Analytics';
  String get attendanceRecordsTitle =>
      isAr ? 'سجل الحركات اليومية' : 'Attendance Records';
  String get searchAttendanceHint =>
      isAr ? 'بحث في السجلات...' : 'Search attendance...';
  String get noAttendanceFound =>
      isAr ? 'لا توجد سجلات حضور' : 'No attendance records found';
  String get totalWorkedHoursLabel =>
      isAr ? 'إجمالي ساعات العمل' : 'Total Worked Hours';
  String get overtimeHoursLabel =>
      isAr ? 'ساعات العمل الإضافية' : 'Overtime Hours';
  String get lateMinutesLabel => isAr ? 'دقائق التأخير' : 'Late Minutes';
  String get checkInTimeLabel => isAr ? 'وقت الدخول' : 'Check-In Time';
  String get checkOutTimeLabel => isAr ? 'وقت الخروج' : 'Check-Out Time';
  String get attendanceStatusLabel => isAr ? 'حالة الحضور' : 'Attendance Status';
  String get notesLabel => isAr ? 'ملاحظات' : 'Notes';
  String get confirmCheckIn => isAr ? 'تأكيد تسجيل الحضور' : 'Confirm Check-In';
  String get confirmCheckOut => isAr ? 'تأكيد تسجيل الانصراف' : 'Confirm Check-Out';
  String get checkInSuccess =>
      isAr ? 'تم تسجيل حضورك بنجاح!' : 'Checked in successfully!';
  String get checkOutSuccess =>
      isAr ? 'تم تسجيل انصرافك بنجاح!' : 'Checked out successfully!';

  // Dashboard Employee labels
  String get idLabel => isAr ? 'الرقم الوظيفي' : 'ID';
  String get codeLabel => isAr ? 'الكود' : 'Code';
  String get typeLabel => isAr ? 'نوع العمل' : 'Type';
  String get salaryLabel => isAr ? 'الراتب' : 'Salary';
  String get profileLabel => isAr ? 'اكتمال الملف' : 'Profile';

  String get workSectionTitle =>
      isAr ? 'معلومات العمل والوظيفة' : 'Work & Organization';
  String get branchSectionTitle =>
      isAr ? 'الفرع والنطاق الجغرافي' : 'Branch & Location Range';
  String get shiftSectionTitle =>
      isAr ? 'جدول الدوام والوردية' : 'Shift Assignment';
  String get bankingSectionTitle =>
      isAr ? 'البيانات المالية والبنكية' : 'Compensation & Banking';
  String get documentsSectionTitle =>
      isAr ? 'الهوية والوثائق الرسمية' : 'Identity & Legal Documents';
  String get personalSectionTitle =>
      isAr ? 'البيانات الشخصية والطوارئ' : 'Personal, Medical & Emergency';

  String get companySectionTitle =>
      isAr ? 'بيانات المنشأة والشركة' : 'Company & Organization';
  String get contractSectionTitle =>
      isAr ? 'تفاصيل عقد العمل' : 'Employment Contract';
  String get positionSectionTitle =>
      isAr ? 'الوظيفة والتوصيف المهني' : 'Position & Job Spec';
  String get directoryTitle =>
      isAr ? 'دليل موظفي المنظمة' : 'Employees Directory';
  String get searchEmployees =>
      isAr ? 'ابحث بالاسم، الكود، القسم...' : 'Search by name, code, dept...';
  String get allFilter => isAr ? 'الكل' : 'All';
  String get activeFilter => isAr ? 'نشط' : 'Active';
  String get inactiveFilter => isAr ? 'غير نشط' : 'Inactive';
  String get employeeProfileTitle =>
      isAr ? 'الملف التعريفي للموظف' : 'Employee Profile';
  String get contractNumber => isAr ? 'رقم العقد' : 'Contract Number';
  String get contractType => isAr ? 'نوع العقد' : 'Contract Type';
  String get startDate => isAr ? 'تاريخ البداية' : 'Start Date';
  String get endDate => isAr ? 'تاريخ الانتهاء' : 'End Date';
  String get renewalDate => isAr ? 'تاريخ التجديد' : 'Renewal Date';
  String get benefits => isAr ? 'المزايا والبدلات' : 'Benefits';
  String get probation => isAr ? 'فترة التجربة' : 'Probation Period';
  String get monthsUnit => isAr ? 'أشهر' : 'months';
  String get companyCode => isAr ? 'رمز الشركة' : 'Company Code';
  String get commercialReg => isAr ? 'السجل التجاري' : 'Commercial Reg.';
  String get taxNumber => isAr ? 'الرقم الضريبي' : 'Tax Number';
  String get website => isAr ? 'الموقع الإلكتروني' : 'Website';
  String get salaryScale => isAr ? 'سلم الرواتب' : 'Salary Scale';
  String get jobGrade => isAr ? 'المرتبة الوظيفية' : 'Job Grade';
  String get jobDescription => isAr ? 'الوصف الوظيفي' : 'Job Description';
  String get viewDirectory => isAr ? 'عرض الدليل' : 'View Directory';
  String get noEmployeesFound =>
      isAr ? 'لم يتم العثور على موظفين' : 'No employees found';

  // Pagination
  String get paginationPrevious => isAr ? 'السابق' : 'Previous';
  String get paginationNext => isAr ? 'التالي' : 'Next';
  String paginationShowing(int start, int end, int total) =>
      isAr ? 'عرض $start–$end من أصل $total موظف' : 'Showing $start–$end of $total employees';

  // Bottom Navigation Menu Bar
  String get navDashboard => isAr ? 'الرئيسية' : 'Dashboard';
  String get navDirectory => isAr ? 'الدليل' : 'Directory';
  String get navCompany => isAr ? 'المنشأة' : 'Company';
  String get navAddEmployee => isAr ? 'إضافة موظف' : 'Add Employee';
  String get navLeaves => isAr ? 'الإجازات' : 'Leaves';
  String get navProfile => isAr ? 'الملف' : 'Profile';

  // Add Employee Section
  String get addEmployeeSectionTitle =>
      isAr ? 'إضافة موظف جديد' : 'Add New Employee';
  String get addEmployeeSubtitle => isAr
      ? 'أدخل بيانات الموظف لتسجيله في المنظومة'
      : 'Enter employee profile to register in Jcop360 HR';
  String get personalInfoSection =>
      isAr ? 'المعلومات الشخصية' : 'Personal Information';
  String get workInfoSection =>
      isAr ? 'معلومات العمل والوظيفة' : 'Work & Position Info';
  String get compensationSection =>
      isAr ? 'الراتب والبيانات البنكية' : 'Compensation & Banking';
  String get firstNameLabel => isAr ? 'الاسم الأول' : 'First Name';
  String get lastNameLabel => isAr ? 'اسم العائلة' : 'Last Name';
  String get phoneLabel => isAr ? 'رقم الهاتف' : 'Phone Number';
  String get departmentLabel => isAr ? 'القسم' : 'Department';
  String get jobTitleLabel => isAr ? 'المسمى الوظيفي' : 'Job Title';
  String get positionLabel => isAr ? 'المنصب' : 'Position';
  String get empNumberLabel => isAr ? 'الرقم الوظيفي' : 'Employee Number';
  String get empCodeLabel => isAr ? 'الكود الوظيفي' : 'Employee Code';
  String get basicSalaryLabel => isAr ? 'الراتب الأساسي' : 'Basic Salary';
  String get saveEmployeeBtn =>
      isAr ? 'حفظ وإضافة الموظف' : 'Save & Register Employee';
  String get employeeAddedSuccess =>
      isAr ? 'تمت إضافة الموظف بنجاح إلى النظام' : 'Employee registered successfully!';

  String get countryDistributionTitle =>
      isAr ? 'توزيع الموظفين حسب الدول' : 'Workforce Country Distribution';
  String get countryDistributionSubtitle =>
      isAr ? 'الانتشار الجغرافي لفريق العمل' : 'Geographic workforce presence';
  String get countriesCountLabel => isAr ? 'الدول' : 'Countries';

  String get profileCompletenessTitle =>
      isAr ? 'اكتمال الملف التعريفي' : 'Profile Completeness';
  String get profileCompletenessSubtitle =>
      isAr ? 'حساب جودة واكتمال بيانات الموظف' : 'Employee profile data fidelity & health';
  String get completedFieldsLabel =>
      isAr ? 'الحقول المكتملة' : 'Completed Fields';
  String get totalFieldsLabel =>
      isAr ? 'إجمالي الحقول' : 'Total Fields';
  String get missingFieldsLabel =>
      isAr ? 'حقول غير مكتملة' : 'Missing Fields';
  String get invalidFieldsLabel =>
      isAr ? 'حقول غير صحيحة' : 'Invalid Fields';
  String get allFieldsCompleted =>
      isAr ? 'جميع الحقول مكتملة وموثقة بنجاح' : 'All profile fields completed & verified';
  String get recalculateCompleteness =>
      isAr ? 'إعادة فحص الاكتمال' : 'Recalculate';

  String get searchCompaniesHint =>
      isAr ? 'بحث عن منشأة أو فرع...' : 'Search company or branch...';
  String get companyDetailsTitle =>
      isAr ? 'بيانات المنشأة الرسمية' : 'Official Enterprise Details';
  String get registeredOffices =>
      isAr ? 'المقرات والفروع المعتمدة' : 'Corporate Offices & Branches';
  String get contactInfo =>
      isAr ? 'معلومات التواصل والإنترنت' : 'Contact & Online Presence';
  String get visitWebsite =>
      isAr ? 'الموقع الإلكتروني' : 'Website';
  String get callOffice =>
      isAr ? 'اتصال بالمنشأة' : 'Call';
  String get sendEmail =>
      isAr ? 'مراسلة البريد' : 'Email';
  String get openMap =>
      isAr ? 'خرائط Google' : 'Google Maps';
  String get companyLanguage =>
      isAr ? 'لغة النظام' : 'System Language';
  String get companyTimezone =>
      isAr ? 'المنطقة الزمنية' : 'Timezone';
  String get allCompaniesLabel =>
      isAr ? 'الشركات والمنشآت المسجلة' : 'Registered Companies';

  String get shiftsCatalogTitle =>
      isAr ? 'دليل الورديات والدوام' : 'Company Shifts Catalog';
  String get shiftsCatalogSubtitle =>
      isAr ? 'عرض وتصفح أوقات وجداول الورديات' : 'Explore active timing shifts & schedules';
  String get shiftDetailsTitle =>
      isAr ? 'تفاصيل الوردية' : 'Shift Details';
  String get startTimeLabel => isAr ? 'وقت البدء' : 'Start Time';
  String get endTimeLabel => isAr ? 'وقت الانتهاء' : 'End Time';
  String get gracePeriodLabel => isAr ? 'فترة السماح' : 'Grace Period';
  String get workingHoursLabel => isAr ? 'ساعات العمل' : 'Working Hours';
  String get weekendDaysLabel => isAr ? 'أيام العطلة الأسبوعية' : 'Weekend Days';
  String get nightShiftLabel => isAr ? 'وردية ليلية' : 'Night Shift';
  String get remoteShiftLabel => isAr ? 'العمل عن بُعد' : 'Remote Mode';
  String get noShiftsFound => isAr ? 'لا توجد ورديات متاحة' : 'No shifts available';
  String get viewAllShifts => isAr ? 'عرض جميع الورديات' : 'View All Shifts';
  String get searchShiftsHint => isAr ? 'بحث عن وردية...' : 'Search shifts...';

  // Leave Management Strings
  String get leaveManagementTitle => isAr ? 'إدارة الإجازات' : 'Leave Management';
  String get leaveManagementSubtitle =>
      isAr ? 'الأرصدة، طلبات الإجازة، وأنواع الإجازات' : 'Balances, requests & leave types';
  String get leaveBalancesTab => isAr ? 'أرصدة الإجازات' : 'Leave Balances';
  String get leaveRequestsTab => isAr ? 'طلبات الإجازة' : 'Leave Requests';
  String get leaveTypesTab => isAr ? 'أنواع الإجازات' : 'Leave Types';
  String get newLeaveRequestBtn => isAr ? 'تقديم طلب إجازة' : 'New Leave Request';
  String get allocatedDaysLabel => isAr ? 'المخصصة' : 'Allocated';
  String get usedDaysLabel => isAr ? 'المستخدمة' : 'Used';
  String get remainingDaysLabel => isAr ? 'المتبقية' : 'Remaining';
  String get carriedForwardLabel => isAr ? 'المرحل' : 'Carried Over';
  String get paidLeaveLabel => isAr ? 'مدفوعة الأجر' : 'Paid Leave';
  String get unpaidLeaveLabel => isAr ? 'غير مدفوعة' : 'Unpaid Leave';
  String get maxDaysAllowedLabel => isAr ? 'الحد الأقصى للأيام' : 'Max Allowed Days';
  String get requiresAttachmentLabel => isAr ? 'يتطلب مرفق رسمي' : 'Document Required';
  String get attachmentNotRequiredLabel => isAr ? 'لا يتطلب مرفق' : 'No Document Required';
  String get genderRestrictionLabel => isAr ? 'الفئة المستهدفة' : 'Eligible Gender';
  String get bothGenders => isAr ? 'للجميع (ذكور وإناث)' : 'Both Genders';
  String get maleOnly => isAr ? 'للذكور فقط' : 'Male Only';
  String get femaleOnly => isAr ? 'للإناث فقط' : 'Female Only';
  String get leaveRequestReasonHint => isAr ? 'سبب طلب الإجازة بالتفصيل...' : 'Reason for leave request...';
  String get leaveAttachmentUrlHint => isAr ? 'رابط ملف أو وثيقة المرفق...' : 'Attachment or document URL...';
  String get submitLeaveRequestBtn => isAr ? 'إرسال طلب الإجازة' : 'Submit Leave Request';
  String get selectLeaveTypeHint => isAr ? 'اختر نوع الإجازة' : 'Select Leave Type';
  String get startDateLabel => isAr ? 'تاريخ البدء' : 'Start Date';
  String get endDateLabel => isAr ? 'تاريخ الانتهاء' : 'End Date';
  String get daysCountLabel => isAr ? 'عدد الأيام' : 'Duration (Days)';
  String get leaveRequestSuccess => isAr ? 'تم إرسال طلب الإجازة بنجاح!' : 'Leave request submitted successfully!';
  String get noLeaveBalancesFound => isAr ? 'لا توجد أرصدة إجازات مسجلة' : 'No leave balances found';
  String get noLeaveRequestsFound => isAr ? 'لا توجد طلبات إجازة سابقة' : 'No leave requests found';
  String get noLeaveTypesFound => isAr ? 'لا توجد أنواع إجازات متاحة' : 'No leave types found';
  String get remainingBalanceWarning =>
      isAr ? 'تنبيه: الأيام المطلوبة قد تتجاوز رصيدك المتبقي' : 'Warning: Requested days may exceed available balance';

  String get yes => isAr ? 'نعم' : 'Yes';
  String get no => isAr ? 'لا' : 'No';
}

/// Exact Language Selector Rounded Icon design from AVL-Tracking-Map-IOS-4.6.1_26
class LanguageFlagButton extends StatelessWidget {
  final AppLanguageController controller;

  const LanguageFlagButton({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: controller,
      builder: (context, currentLang, _) {
        final isArabic = currentLang == AppLanguage.ar;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: controller.toggleLanguage,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.network(
                  isArabic
                      ? 'https://flagcdn.com/w80/sa.png'
                      : 'https://flagcdn.com/w80/us.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Center(
                    child: Text(
                      isArabic ? '🇸🇦' : '🇺🇸',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
