// ============================================================================
// AUTOMATED UNIT & WIDGET TESTS ONLY (test/widget_test.dart)
// ============================================================================
// This file is NOT part of the runtime mobile application (which is in lib/).
// It is exclusively executed by the test runner (`flutter test`) to verify
// widgets in a headless offline environment where no live backend is available.
// All running application code in lib/ receives and parses live backend API data.
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:empora/l10n/app_language.dart';
import 'package:empora/models/auth_models.dart';
import 'package:empora/screens/home_dashboard_screen.dart';
import 'package:empora/screens/employees_directory_sheet.dart';
import 'package:empora/services/auth_service.dart';
import 'package:empora/services/session_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:empora/screens/login_screen.dart';

void main() {
  testWidgets('Empora Login Screen renders empty dynamic fields',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In to Jcop360'), findsOneWidget);
  });

  test('EmployeeDetails correctly parses populated company, contract, and position', () {
    final rawJson = {
      '_id': '6acf898418e9f59f5cc170ed',
      'employeeNumber': 'EMP-37',
      'employeeCode': 'e-37',
      'firstName': 'Mohammed',
      'lastName': 'Emad',
      'fullNameArabic': 'محمد عماد',
      'fullNameEnglish': 'Mohammed Emad',
      'basicSalary': 4000,
      'currency': 'SAR',
      'companyId': {
        '_id': '6accf276c8c53f184c04879f',
        'companyCode': 'c-1',
        'companyNameArabic': 'خرائط التتبع لتقنية المعلومات',
        'companyNameEnglish': 'Tracking Maps for Information Technology',
        'commercialRegistration': 'tracking-123',
        'taxNumber': 'Aa123456',
        'email': 'avl@trackingmaps.sa',
        'phone': '966920013711',
      },
      'contractId': {
        '_id': '6acf67064cb057e35182f1f0',
        'contractNumber': 'CNT-1',
        'contractType': 'permanent',
        'basicSalary': 15000,
        'benefits': ['سكن', 'مواصلات', 'ترفيه'],
        'probationMonths': 3,
        'status': 'active',
      },
      'positionId': {
        '_id': '6acf54c01a7b5bbe09572b18',
        'positionCode': 'e-2',
        'titleArabic': 'مطور برامج',
        'titleEnglish': 'Software Developer',
        'grade': 'Grade 7',
        'salaryScale': '12000-8000',
        'status': 'active',
      },
    };

    final employee = EmployeeDetails.fromJson(rawJson);
    expect(employee.id, '6acf898418e9f59f5cc170ed');
    expect(employee.employeeNumber, 'EMP-37');
    expect(employee.company?.companyCode, 'c-1');
    expect(employee.company?.companyNameEnglish, 'Tracking Maps for Information Technology');
    expect(employee.company?.commercialRegistration, 'tracking-123');
    expect(employee.contract?.contractNumber, 'CNT-1');
    expect(employee.contract?.basicSalary, 15000);
    expect(employee.contract?.benefits.length, 3);
    expect(employee.positionInfo?.positionCode, 'e-2');
    expect(employee.positionInfo?.titleEnglish, 'Software Developer');
  });

  test('EmployeesListResponse parses count and employees list correctly', () {
    final rawJson = {
      'success': true,
      'message': 'Employees retrieved successfully.',
      'counts': {
        'total': 54,
        'active': 53,
        'inactive': 1,
      },
      'pagination': {
        'page': '1',
        'limit': '100',
        'totalPages': 1,
      },
      'data': [
        {
          '_id': '6acf898418e9f59f5cc170cb',
          'employeeNumber': 'EMP-2',
          'firstName': 'Ahmed',
          'lastName': 'Ali',
          'employmentStatus': 'active',
        },
        {
          '_id': '6acf898418e9f59f5cc170ed',
          'employeeNumber': 'EMP-37',
          'firstName': 'Mohammed',
          'lastName': 'Emad',
          'employmentStatus': 'active',
        },
      ],
    };

    final response = EmployeesListResponse.fromJson(rawJson);
    expect(response.success, true);
    expect(response.counts.total, 54);
    expect(response.counts.active, 53);
    expect(response.counts.inactive, 1);
    expect(response.employees.length, 2);
    expect(response.employees[0].employeeNumber, 'EMP-2');
    expect(response.employees[1].employeeNumber, 'EMP-37');
  });

  testWidgets('HomeDashboardScreen renders employee details, counts and directory button',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    appLanguageController.setLanguage(AppLanguage.en);
    final session = LoginResponse(
      success: true,
      message: 'Login successful.',
      user: const AuthUser(
        id: '6ace2f5b4ec3551a19c1fb13',
        companyId: '6accf276c8c53f184c04879f',
        username: 'moemad191@gmail.com',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: ['6accf573c8c53f184c0487a5'],
        permissionIds: [],
        employee: EmployeeDetails(
          id: '6acf898418e9f59f5cc170ed',
          employeeNumber: 'EMP-37',
          employeeCode: 'e-37',
          firstName: 'Mohammed',
          middleName: 'Omer',
          lastName: 'Emad',
          fullNameArabic: 'محمد عماد',
          fullNameEnglish: 'Mohammed Emad Omer',
          email: 'moemad191@gmail.com',
          secondEmail: '',
          phone: '0551203580',
          mobile: '+966551203580',
          department: 'IT',
          jobTitle: 'Software Developer',
          position: 'مطور برامج',
          bio: '',
          employmentStatus: 'active',
          employmentType: 'full-time',
          status: 'active',
          basicSalary: 4000,
          currency: 'SAR',
          country: 'Saudi Arabia',
          city: 'Al Qassim',
          office: 'Unaizah',
          address: '',
          postalCode: '51911',
          nationality: 'Sudan',
          gender: 'male',
          maritalStatus: 'married',
          religion: 'Muslim',
          bloodGroup: 'O+',
          workTiming: 'من 9 ل6',
          workWeek: 'السبت للخميس',
          reportsTo: 'Riyadh',
          bankName: 'Alinma Bank',
          iban: 'SA01230215698878754545121',
          accountNumber: '01230215698878754545121',
          iqamaNumber: '2366671911',
          iqamaExpiry: '',
          nationalId: '2366671911',
          passportNumber: 'P09968434',
          passportExpiry: '',
          visaNumber: '',
          visaExpiry: '',
          drivingLicense: '',
          drivingExpiry: '',
          insuranceCompany: 'Tawuniya',
          insuranceNumber: '102030405060',
          emergencyContact: 'Abdulrahman',
          emergencyPhone: '0553110577',
          emergencyRelation: 'Brother',
          medicalNotes: '',
          allergies: 'None',
          photo: '',
          profileCompleteness: 100,
          joiningDate: '2025-06-15',
          probationEnd: '2025-09-15',
          birthDate: '1988-10-07',
          facebook: '',
          instagram: '',
          linkedin: '',
          xcom: '',
          systemTagUserId: '',
        ),
      ),
      tokens: const AuthTokens(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          session: session,
          onLogout: () {},
          showWelcomeOnStart: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('JCOP'), findsOneWidget);
    expect(find.text('Mohammed Emad Omer'), findsWidgets);
    expect(find.text('View Directory'), findsOneWidget);
    expect(find.byIcon(Icons.dashboard_rounded), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Add Employee'), findsWidgets);
    expect(find.text('54'), findsOneWidget);
    expect(find.text('5'), findsAtLeastNWidgets(1));
    expect(find.text('6'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('Work Shifts'), findsWidgets);
    expect(find.text('All Details'), findsOneWidget);
    expect(find.text('Work & Position'), findsOneWidget);
  });

  testWidgets('Login validation persists until proper value is given and hides when valid',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );

    // Tap submit button with empty fields
    await tester.tap(find.text('Sign In to Jcop360'));
    await tester.pump();

    // Validation errors show below suitable fields (not in top alert)
    expect(find.text('Please enter your email address'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);

    // Typing valid email hides the email error below the field
    await tester.enterText(find.byType(TextFormField).first, 'moemad191@gmail.com');
    await tester.pump();
    expect(find.text('Please enter your email address'), findsNothing);
    expect(find.text('Please enter your password'), findsOneWidget);

    // Typing valid password hides the password error below the field
    await tester.enterText(find.byType(TextFormField).at(1), '123123');
    await tester.pump();
    expect(find.text('Please enter your password'), findsNothing);
  });

  testWidgets('Arabic mode displays validation alerts and inputs properly in Arabic',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    appLanguageController.setLanguage(AppLanguage.ar);
    addTearDown(() {
      appLanguageController.setLanguage(AppLanguage.en);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );

    // Tap submit button in Arabic
    await tester.tap(find.text('تسجيل الدخول إلى Jcop360'));
    await tester.pump();

    // Arabic validation errors show below suitable fields
    expect(find.text('يرجى إدخال البريد الإلكتروني'), findsOneWidget);
    expect(find.text('يرجى إدخال كلمة المرور'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);

    // Enter valid email and password in Arabic
    await tester.enterText(find.byType(TextFormField).first, 'moemad@gmail.com');
    await tester.enterText(find.byType(TextFormField).at(1), '123123');
    await tester.pump();

    // Error messages hide when proper values are given
    expect(find.text('يرجى إدخال البريد الإلكتروني'), findsNothing);
    expect(find.text('يرجى إدخال كلمة المرور'), findsNothing);
    expect(find.text('moemad@gmail.com'), findsOneWidget);
    expect(find.text('123123'), findsOneWidget);
  });

  testWidgets('Welcome panel displays Arabic content and alignment in Arabic mode',
      (WidgetTester tester) async {
    appLanguageController.setLanguage(AppLanguage.ar);
    addTearDown(() {
      appLanguageController.setLanguage(AppLanguage.en);
    });

    final session = LoginResponse(
      success: true,
      message: 'Login successful.',
      user: const AuthUser(
        id: '6ace2f5b4ec3551a19c1fb13',
        companyId: '6accf276c8c53f184c04879f',
        username: 'moemad191@gmail.com',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: ['6accf573c8c53f184c0487a5'],
        permissionIds: [],
        employee: EmployeeDetails(
          id: '6acf898418e9f59f5cc170ed',
          employeeNumber: 'EMP-37',
          employeeCode: 'e-37',
          firstName: 'Mohammed',
          middleName: 'Omer',
          lastName: 'Emad',
          fullNameArabic: 'محمد عماد',
          fullNameEnglish: 'Mohammed Emad Omer',
          email: 'moemad191@gmail.com',
          secondEmail: '',
          phone: '0551203580',
          mobile: '+966551203580',
          department: 'IT',
          jobTitle: 'Software Developer',
          position: 'مطور برامج',
          bio: '',
          employmentStatus: 'active',
          employmentType: 'full-time',
          status: 'active',
          basicSalary: 4000,
          currency: 'SAR',
          country: 'Saudi Arabia',
          city: 'Al Qassim',
          office: 'Unaizah',
          address: '',
          postalCode: '51911',
          nationality: 'Sudan',
          gender: 'male',
          maritalStatus: 'married',
          religion: 'Muslim',
          bloodGroup: 'O+',
          workTiming: 'من 9 ل6',
          workWeek: 'السبت للخميس',
          reportsTo: 'Riyadh',
          bankName: 'Alinma Bank',
          iban: 'SA01230215698878754545121',
          accountNumber: '01230215698878754545121',
          iqamaNumber: '2366671911',
          iqamaExpiry: '',
          nationalId: '2366671911',
          passportNumber: 'P09968434',
          passportExpiry: '',
          visaNumber: '',
          visaExpiry: '',
          drivingLicense: '',
          drivingExpiry: '',
          insuranceCompany: 'Tawuniya',
          insuranceNumber: '102030405060',
          emergencyContact: 'Abdulrahman',
          emergencyPhone: '0553110577',
          emergencyRelation: 'Brother',
          medicalNotes: '',
          allergies: 'None',
          photo: '',
          profileCompleteness: 100,
          joiningDate: '2025-06-15',
          probationEnd: '2025-09-15',
          birthDate: '1988-10-07',
          facebook: '',
          instagram: '',
          linkedin: '',
          xcom: '',
          systemTagUserId: '',
        ),
      ),
      tokens: const AuthTokens(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          session: session,
          onLogout: () {},
          showWelcomeOnStart: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify Arabic content inside welcome popup
    expect(find.textContaining('محمد عماد'), findsWidgets);
    expect(find.text('تم تسجيل الدخول بنجاح'), findsOneWidget);
    expect(find.text('متابعة'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Tap continue button to close dialog
    await tester.tap(find.text('متابعة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('متابعة'), findsNothing);
  });

  testWidgets('Logout alert displays Arabic message in Arabic mode',
      (WidgetTester tester) async {
    appLanguageController.setLanguage(AppLanguage.ar);
    addTearDown(() {
      appLanguageController.setLanguage(AppLanguage.en);
    });

    final strings = AppStrings(AppLanguage.ar);
    final arabicLogoutMsg = strings.localizeLogoutSuccess('All user sessions have been logged out successfully');
    expect(arabicLogoutMsg, 'تم تسجيل الخروج من جميع الجلسات بنجاح');
  });

  testWidgets('Category filter pills filter dashboard sections properly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      appLanguageController.setLanguage(AppLanguage.en);
    });
    appLanguageController.setLanguage(AppLanguage.en);

    const session = LoginResponse(
      success: true,
      message: 'Success',
      user: AuthUser(
        id: 'user_1',
        companyId: 'comp_1',
        username: 'moemad',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: ['employee'],
        permissionIds: ['view_dashboard'],
        employee: EmployeeDetails(
          id: 'emp_1',
          employeeNumber: 'EMP-37',
          employeeCode: 'e-37',
          firstName: 'Mohammed',
          middleName: '',
          lastName: 'Emad',
          fullNameArabic: 'محمد عماد عمر',
          fullNameEnglish: 'Mohammed Emad Omer',
          email: 'moemad191@gmail.com',
          secondEmail: '',
          phone: '',
          mobile: '0553110577',
          department: 'IT',
          jobTitle: 'Software Developer',
          position: 'Software Developer',
          bio: '',
          employmentStatus: 'active',
          employmentType: 'full-time',
          status: 'active',
          basicSalary: 4000,
          currency: 'SAR',
          country: 'Saudi Arabia',
          city: 'Unaizah',
          office: 'Unaizah Branch',
          address: '',
          postalCode: '51911',
          nationality: 'Sudanese',
          gender: 'male',
          maritalStatus: 'married',
          religion: 'Islam',
          bloodGroup: 'O+',
          workTiming: '9:00 AM – 6:00 PM',
          workWeek: 'Saturday – Thursday',
          reportsTo: 'Direct Management',
          bankName: 'Alinma Bank',
          iban: 'SA01230215698878754545121',
          accountNumber: '01230215698878754545121',
          iqamaNumber: '2366671911',
          iqamaExpiry: '',
          nationalId: '2366671911',
          passportNumber: 'P09968434',
          passportExpiry: '',
          visaNumber: '',
          visaExpiry: '',
          drivingLicense: '',
          drivingExpiry: '',
          insuranceCompany: 'Tawuniya',
          insuranceNumber: '102030405060',
          emergencyContact: 'Abdulrahman Emad',
          emergencyPhone: '0553110577',
          emergencyRelation: 'Brother',
          medicalNotes: 'Fit & Healthy',
          allergies: 'None',
          photo: '',
          profileCompleteness: 100,
          joiningDate: '2025-06-15',
          probationEnd: '2025-09-15',
          birthDate: '1988-10-07',
          facebook: '',
          instagram: '',
          linkedin: '',
          xcom: '',
          systemTagUserId: '',
        ),
      ),
      tokens: AuthTokens(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          session: session,
          onLogout: () {},
          showWelcomeOnStart: false,
        ),
      ),
    );
    await tester.pump();

    // Verify initial "All Details" shows both Work and Documents
    expect(find.text('Work & Organization'), findsOneWidget);
    expect(find.text('Identity & Legal Documents'), findsOneWidget);

    // Tap "Work & Position" category filter pill
    await tester.tap(find.text('Work & Position'));
    await tester.pump();

    // Now Work & Organization is visible, Documents is hidden
    expect(find.text('Work & Organization'), findsOneWidget);
    expect(find.text('Identity & Legal Documents'), findsNothing);

    // Tap back to "All Details"
    await tester.tap(find.text('All Details'));
    await tester.pump();
    expect(find.text('Identity & Legal Documents'), findsOneWidget);
  });

  testWidgets('Bottom navigation switches seamlessly between dedicated separate pages',
      (WidgetTester tester) async {
    final session = LoginResponse(
      success: true,
      message: 'Success',
      user: AuthUser(
        id: 'user_1',
        companyId: 'comp_1',
        username: 'moemad',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: ['employee'],
        permissionIds: ['view_dashboard'],
        employee: EmployeeDetails.fromJson({
          'employeeNumber': 'EMP-37',
          'employeeCode': 'e-37',
          'firstName': 'Mohammed',
          'lastName': 'Emad Omer',
          'fullNameArabic': 'محمد عماد عمر',
          'fullNameEnglish': 'Mohammed Emad Omer',
          'email': 'moemad191@gmail.com',
          'phone': '0553110577',
          'department': 'Information Technology',
          'jobTitle': 'Software Developer',
          'position': 'Software Developer',
          'employmentStatus': 'active',
        }),
      ),
      tokens: const AuthTokens(
        accessToken: 'mock_token',
        refreshToken: 'mock_refresh',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardScreen(
          session: session,
          onLogout: () {},
          showWelcomeOnStart: false,
        ),
      ),
    );
    await tester.pump();

    // 1. Initial page is Dashboard
    expect(find.text('Organization Overview'), findsOneWidget);

    // 2. Switch to Company page via bottom nav (houses both Company and Contract sections)
    await tester.tap(find.text('Company').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Company & Organization'), findsWidgets);

    // 3. Switch to Leaves page via bottom nav
    await tester.tap(find.text('Leaves'));
    await tester.pump();
    expect(find.text('Leave Management'), findsOneWidget);

    // 4. Switch to Profile page via bottom nav
    await tester.tap(find.text('Profile'));
    await tester.pump();
    expect(find.text('Personal, Medical & Emergency'), findsOneWidget);

    // 5. Switch back to Dashboard via Center Button
    await tester.tap(find.byIcon(Icons.dashboard_rounded));
    await tester.pump();
    expect(find.text('Organization Overview'), findsOneWidget);
  });

  testWidgets('EmployeesDirectorySheet paginates 20 by 20 and opens stunning EmployeeProfileSheet',
      (WidgetTester tester) async {
    // Generate 54 dummy employees
    final mockEmployees = List.generate(
      54,
      (i) => EmployeeDetails.fromJson({
        'id': 'emp-$i',
        'employeeNumber': 'EMP-${i + 1}',
        'employeeCode': 'e-${i + 1}',
        'firstName': 'User',
        'lastName': '${i + 1}',
        'fullNameEnglish': 'Employee ${i + 1}',
        'fullNameArabic': 'موظف ${i + 1}',
        'email': 'emp${i + 1}@empora.sa',
        'department': 'الإدارة',
        'jobTitle': 'مبرمج',
        'employmentStatus': 'active',
        'basicSalary': 4000,
      }),
    );

    final mockResponse = EmployeesListResponse(
      success: true,
      message: 'OK',
      counts: const EmployeeCounts(total: 54, active: 54, inactive: 0),
      employees: mockEmployees,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmployeesDirectorySheet(
            authService: AuthService(),
            accessToken: 'mock_token',
            initialData: mockResponse,
          ),
        ),
      ),
    );
    await tester.pump();

    // Verify first page contains Employee 1 and does not contain Employee 21
    expect(find.text('Employee 1'), findsOneWidget);
    expect(find.text('Employee 21'), findsNothing);

    // Scroll to pagination bar using the ListView scrollable
    await tester.scrollUntilVisible(
      find.text('Showing 1–20 of 54 employees'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Showing 1–20 of 54 employees'), findsOneWidget);

    // Tap page 2
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();

    // Verify page 2 shows Employee 21 and does not contain Employee 1
    expect(find.text('Employee 21'), findsOneWidget);
    expect(find.text('Employee 1'), findsNothing);

    // Tap an employee card to open EmployeeProfileSheet
    await tester.tap(find.text('Employee 21'));
    await tester.pumpAndSettle();

    // Verify stunning profile sheet contents & localization
    expect(find.text('Work Details'), findsOneWidget);
    expect(find.text('Management'), findsWidgets); // 'الإدارة' translated to 'Management'
    expect(find.text('Software Developer'), findsWidgets); // 'مبرمج' translated
  });
  test('CountryDistributionResponse parses exact API payload correctly', () {
    final payload = {
      'success': true,
      'message': 'Employee country distribution retrieved successfully.',
      'totalEmployees': 54,
      'totalCountries': 2,
      'data': [
        {
          'country': 'Saudi Arabia',
          'countryCode': 'SA',
          'employeeCount': 45,
          'percentage': 83.33,
          'coordinates': [24.7136, 46.6753],
        },
        {
          'country': 'Egypt',
          'countryCode': 'EG',
          'employeeCount': 9,
          'percentage': 16.67,
          'coordinates': [30.0444, 31.2357],
        },
      ],
    };

    final response = CountryDistributionResponse.fromJson(payload);
    expect(response.success, true);
    expect(response.totalEmployees, 54);
    expect(response.totalCountries, 2);
    expect(response.data.length, 2);

    final sa = response.data[0];
    expect(sa.country, 'Saudi Arabia');
    expect(sa.countryCode, 'SA');
    expect(sa.employeeCount, 45);
    expect(sa.percentage, 83.33);
    expect(sa.displayPercentage, 83.33);
    expect(sa.latitude, 24.7136);
    expect(sa.longitude, 46.6753);
    expect(sa.flagEmoji, '🇸🇦');

    final eg = response.data[1];
    expect(eg.country, 'Egypt');
    expect(eg.countryCode, 'EG');
    expect(eg.employeeCount, 9);
    expect(eg.percentage, 16.67);
    expect(eg.latitude, 30.0444);
    expect(eg.longitude, 31.2357);
    expect(eg.flagEmoji, '🇪🇬');

    // Verify coordinate resolution
    final saLocEn = EmployeeProfileSheet.formatLocationAddress(
      '${sa.latitude}, ${sa.longitude}',
      isArabic: false,
    );
    expect(saLocEn, contains('Riyadh, Saudi Arabia'));

    final egLocAr = EmployeeProfileSheet.formatLocationAddress(
      '${eg.latitude}, ${eg.longitude}',
      isArabic: true,
    );
    expect(egLocAr, contains('القاهرة، جمهورية مصر العربية'));
  });

  test('ProfileCompletenessResponse parses exact API payload correctly', () {
    final payload = {
      'success': true,
      'message': 'Employee profile completeness calculated successfully.',
      'data': {
        'employeeId': '6acf898418e9f59f5cc170ed',
        'employeeNumber': 'EMP-37',
        'companyId': '6accf276c8c53f184c04879f',
        'profileCompleteness': 100,
        'totalFields': 68,
        'completedFields': 68,
        'missingFieldsCount': 0,
        'invalidFieldsCount': 0,
        'missingFields': <dynamic>[],
        'invalidFields': <dynamic>[],
      },
    };

    final response = ProfileCompletenessResponse.fromJson(payload);
    expect(response.success, true);
    expect(response.message, contains('Employee profile completeness'));
    expect(response.data, isNotNull);

    final data = response.data!;
    expect(data.employeeId, '6acf898418e9f59f5cc170ed');
    expect(data.employeeNumber, 'EMP-37');
    expect(data.companyId, '6accf276c8c53f184c04879f');
    expect(data.profileCompleteness, 100);
    expect(data.totalFields, 68);
    expect(data.completedFields, 68);
    expect(data.missingFieldsCount, 0);
    expect(data.invalidFieldsCount, 0);
    expect(data.missingFields.isEmpty, true);
    expect(data.invalidFields.isEmpty, true);
  });

  test('CompaniesListResponse and CompanyDetails parse exact live API payloads correctly', () {
    final listPayload = {
      'success': true,
      'total': 1,
      'page': 1,
      'limit': 10,
      'totalPages': 1,
      'count': 1,
      'data': [
        {
          '_id': '6accf276c8c53f184c04879f',
          'companyCode': 'c-1',
          'companyNameArabic': 'خرائط التتبع لتقنية المعلومات',
          'companyNameEnglish': 'Tracking Maps for Information Technology',
          'commercialRegistration': 'tracking-123',
          'email': 'avl@trackingmaps.sa',
          'password': '123123',
          'taxNumber': 'Aa123456',
          'logo': 'https://trackingmaps.sa/assets/avlapp0-C2Eub0QL.png',
          'phone': '966920013711',
          'website': 'https://trackingmaps.sa',
          'country': 'Saudi Arabic',
          'city': 'Unaizah',
          'address': 'Alqaseem Unaizah - Ibn Issa\\nبريدة\\nشارع الملك عبدالعزيز، القصيم، مكتب رقم 06\\nانقر للفتح في خرائط Google\\n\\nجدة\\n\\nشارع المياه، حي الجوهرة\\nانقر للفتح في خرائط Google\\n\\nالرياض\\nشارع ابن العميد، حي السلي',
          'postalCode': '4548422',
          'timezone': 'GMT+3',
          'currency': 'SAR',
          'language': 'Arabic',
          'status': 'active',
          'createdBy': '',
          'updatedBy': '6accf276c8c53f184c0487a1',
          'deletedAt': null,
          'isDeleted': false,
          'createdAt': '2026-10-12T14:45:10.339Z',
          'updatedAt': '2026-10-13T06:16:21.828Z',
          '__v': 0,
        },
      ],
    };

    final listResponse = CompaniesListResponse.fromJson(listPayload);
    expect(listResponse.success, true);
    expect(listResponse.total, 1);
    expect(listResponse.data.length, 1);

    final company = listResponse.data.first;
    expect(company.id, '6accf276c8c53f184c04879f');
    expect(company.companyCode, 'c-1');
    expect(company.companyNameArabic, 'خرائط التتبع لتقنية المعلومات');
    expect(company.companyNameEnglish, 'Tracking Maps for Information Technology');
    expect(company.commercialRegistration, 'tracking-123');
    expect(company.taxNumber, 'Aa123456');
    expect(company.logo, 'https://trackingmaps.sa/assets/avlapp0-C2Eub0QL.png');
    expect(company.phone, '966920013711');
    expect(company.website, 'https://trackingmaps.sa');
    expect(company.city, 'Unaizah');
    expect(company.status, 'active');

    // Test Search Empty Response
    final searchEmptyPayload = {
      'success': true,
      'total': 0,
      'page': 1,
      'limit': 10,
      'totalPages': 0,
      'count': 0,
      'data': <dynamic>[],
    };
    final searchRes = CompaniesListResponse.fromJson(searchEmptyPayload);
    expect(searchRes.success, true);
    expect(searchRes.total, 0);
    expect(searchRes.data.isEmpty, true);
  });

  test('PositionsListResponse and PositionInfo parse exact live API payloads correctly', () {
    final payload = {
      'success': true,
      'message': 'positions retrieved successfully.',
      'counts': {'total': 9},
      'pagination': {
        'page': 1,
        'limit': 10,
        'totalPages': 1,
        'hasNextPage': false,
        'hasPreviousPage': false,
      },
      'data': [
        {
          '_id': '6ada09f7aa75e1cafb73a414',
          'companyId': {
            '_id': '6accf276c8c53f184c04879f',
            'companyCode': 'c-1',
            'companyNameArabic': 'شركة خرائط التتبع لتقنية المعلومات',
            'companyNameEnglish': 'Tracking Maps Information Technology Company',
            'status': 'active',
          },
          'branchId': {
            '_id': '6acdd927af9f4cc0798822c5',
            'branchNameArabic': 'فرع بريدة',
            'branchNameEnglish': 'Buraydah Branch',
            'status': 'active',
          },
          'departmentId': {
            '_id': '6acde9fd29a2ab518ea3cc78',
            'departmentNameArabic': 'الصيانة والتركيب',
            'departmentNameEnglish': 'Maintenance and Installation',
            'status': 'active',
          },
          'positionCode': 'e-12',
          'titleArabic': 'مدير الصيانة والتشغيل',
          'titleEnglish': 'Maintenance Manager',
          'status': 'active',
          'description': 'Maintenance responsibilities',
          'grade': 'bachelor',
          'salaryScale': 'Scale 1',
          'createdAt': '2026-10-22T13:04:55.385Z',
          'updatedAt': '2026-10-22T13:05:09.831Z',
        },
      ],
    };

    final response = PositionsListResponse.fromJson(payload);
    expect(response.success, true);
    expect(response.total, 9);
    expect(response.page, 1);
    expect(response.totalPages, 1);
    expect(response.data.length, 1);

    final pos = response.data.first;
    expect(pos.id, '6ada09f7aa75e1cafb73a414');
    expect(pos.positionCode, 'e-12');
    expect(pos.titleArabic, 'مدير الصيانة والتشغيل');
    expect(pos.titleEnglish, 'Maintenance Manager');
    expect(pos.branchNameArabic, 'فرع بريدة');
    expect(pos.branchNameEnglish, 'Buraydah Branch');
    expect(pos.departmentNameArabic, 'الصيانة والتركيب');
    expect(pos.departmentNameEnglish, 'Maintenance and Installation');
    expect(pos.grade, 'bachelor');
    expect(pos.salaryScale, 'Scale 1');
    expect(pos.displayName(true), 'مدير الصيانة والتشغيل');
    expect(pos.displayName(false), 'Maintenance Manager');

    // Search empty positions response test
    final searchPayload = {
      'success': true,
      'message': 'positions retrieved successfully.',
      'counts': {'total': 0},
      'pagination': {
        'page': '1',
        'limit': '10',
        'totalPages': 0,
        'hasNextPage': false,
        'hasPreviousPage': false,
      },
      'data': <dynamic>[],
    };
    final searchRes = PositionsListResponse.fromJson(searchPayload);
    expect(searchRes.success, true);
    expect(searchRes.total, 0);
    expect(searchRes.data.isEmpty, true);
  });

  test('BranchesListResponse and BranchDetails parse exact live API payloads correctly', () {
    final payload = {
      'success': true,
      'total': 4,
      'count': 4,
      'page': 1,
      'limit': 10,
      'totalPages': 1,
      'data': [
        {
          '_id': '6acdf51166b62349bf484524',
          'branchId': 'branch-16',
          'gps': '46.6753, 24.7136',
          'branchNameArabic': 'فرع المدينة',
          'branchNameEnglish': 'Madinah',
          'country': 'Saudi Arabia',
          'city': 'Madinah',
          'address': 'Madinah',
          'phone': '+966551203580',
          'email': 'madinah@gmail.com',
          'status': 'active',
          'locationRange': {
            'type': 'Point',
            'coordinates': [46.6753, 24.7136],
            'radiusInMeters': 200,
          },
        },
      ],
    };

    final res = BranchesListResponse.fromJson(payload);
    expect(res.success, true);
    expect(res.total, 4);
    expect(res.count, 4);
    expect(res.data.length, 1);

    final b = res.data.first;
    expect(b.id, '6acdf51166b62349bf484524');
    expect(b.branchCode, 'branch-16');
    expect(b.branchNameArabic, 'فرع المدينة');
    expect(b.branchNameEnglish, 'Madinah');
    expect(b.country, 'Saudi Arabia');
    expect(b.city, 'Madinah');
    expect(b.address, 'Madinah');
    expect(b.phone, '+966551203580');
    expect(b.email, 'madinah@gmail.com');
    expect(b.status, 'active');
    expect(b.longitude, 46.6753);
    expect(b.latitude, 24.7136);
    expect(b.radiusInMeters, 200);
    expect(b.displayName(true), 'فرع المدينة');
    expect(b.displayName(false), 'Madinah');

    final searchPayload = {
      'success': true,
      'total': 0,
      'count': 0,
      'page': 1,
      'limit': 1,
      'totalPages': 0,
      'data': <dynamic>[],
    };
    final searchRes = BranchesListResponse.fromJson(searchPayload);
    expect(searchRes.success, true);
    expect(searchRes.total, 0);
    expect(searchRes.data.isEmpty, true);
  });

  test('formatLocationAddress accurately maps coordinates to real geographic addresses', () {
    // Jeddah Coordinates (21.4858, 39.1925) from Dammam branch GPS
    final jeddahBranch = BranchDetails.fromJson({
      '_id': 'branch-dammam-test',
      'branchId': 'branch-18',
      'branchNameArabic': 'فرع الدمام',
      'branchNameEnglish': 'Dammam Branch',
      'city': 'Dammam',
      'country': 'Saudi Arabia',
      'address': 'Dammam',
      'gps': '21.4858,39.1925',
    });
    expect(jeddahBranch.latitude, 21.4858);
    expect(jeddahBranch.longitude, 39.1925);

    final resolvedEn = EmployeeProfileSheet.formatLocationAddress(
      jeddahBranch.gps,
      lat: jeddahBranch.latitude,
      lng: jeddahBranch.longitude,
      isArabic: false,
    );
    expect(resolvedEn, 'Jeddah, Makkah Province, Saudi Arabia');

    final resolvedAr = EmployeeProfileSheet.formatLocationAddress(
      jeddahBranch.gps,
      lat: jeddahBranch.latitude,
      lng: jeddahBranch.longitude,
      isArabic: true,
    );
    expect(resolvedAr, 'جدة، منطقة مكة المكرمة، المملكة العربية السعودية');

    // Unaizah / Al Qassim Coordinates (26.0858, 43.9925)
    final unaizahEn = EmployeeProfileSheet.formatLocationAddress(
      '26.0858, 43.9925',
      isArabic: false,
    );
    expect(unaizahEn, 'Unaizah, Al Qassim, Saudi Arabia');

    // Riyadh Coordinates (24.7136, 46.6753)
    final riyadhEn = EmployeeProfileSheet.formatLocationAddress(
      '46.6753, 24.7136',
      isArabic: false,
    );
    expect(riyadhEn, 'Riyadh, Saudi Arabia');
  });

  test('DepartmentsListResponse and DepartmentInfo parse correctly with nested objects', () {
    final rawJson = {
      'success': true,
      'total': 6,
      'count': 6,
      'page': 1,
      'limit': 10,
      'totalPages': 1,
      'data': [
        {
          '_id': '6ada06daaa75e1cafb73a40d',
          'companyId': {
            '_id': '6accf276c8c53f184c04879f',
            'companyCode': 'c-1',
            'companyNameArabic': 'شركة خرائط التتبع لتقنية المعلومات',
            'companyNameEnglish': 'Tracking Maps Information Technology Company',
            'status': 'active'
          },
          'branchId': {
            '_id': '6acde2f232dd0223de4114a8',
            'branchNameArabic': 'فرع عنيزة',
            'branchNameEnglish': 'Unaizah Branch',
            'status': 'active'
          },
          'departmentId': 'department-8',
          'departmentNameArabic': 'المبيعات',
          'departmentNameEnglish': 'sales',
          'managerId': '6acf898418e9f59f5cc170e0',
          'description': 'قسم المبيعات',
          'status': 'active',
          'createdBy': '6ad89b8b7c99767d4dc6b4f0',
          'deletedAt': null,
          'createdAt': '2026-10-22T12:51:38.403Z',
          'updatedAt': '2026-10-22T12:54:48.213Z',
          '__v': 0,
        },
        {
          '_id': '6ad9d7657c99767d4dc6b4f7',
          'companyId': '6accf276c8c53f184c04879f',
          'branchId': '6acde2f232dd0223de4114a8',
          'departmentId': 'department-7',
          'departmentNameArabic': 'المستودع',
          'departmentNameEnglish': 'warehouse',
          'managerId': '6ace2f5b4ec3551a19c1fb12',
          'description': 'قسم المستودع للشركةويديره محمود عبد الله',
          'status': 'active',
          'createdAt': '2026-10-22T09:29:41.000Z',
          'updatedAt': '2026-10-22T09:30:00.000Z',
        }
      ]
    };

    final response = DepartmentsListResponse.fromJson(rawJson);
    expect(response.success, true);
    expect(response.total, 6);
    expect(response.data.length, 2);

    final d1 = response.data.first;
    expect(d1.id, '6ada06daaa75e1cafb73a40d');
    expect(d1.departmentCode, 'department-8');
    expect(d1.displayName(true), 'المبيعات');
    expect(d1.displayName(false), 'sales');
    expect(d1.branchDisplayName(false), 'Unaizah Branch');
    expect(d1.branchDisplayName(true), 'فرع عنيزة');
    expect(d1.companyDisplayName(false), 'Tracking Maps Information Technology Company');
    expect(d1.managerId, '6acf898418e9f59f5cc170e0');
    expect(d1.description, 'قسم المبيعات');
    expect(d1.status, 'active');

    final d2 = response.data[1];
    expect(d2.departmentCode, 'department-7');
    expect(d2.branchId, '6acde2f232dd0223de4114a8');
    expect(d2.companyId, '6accf276c8c53f184c04879f');
  });

  test('AttendanceListResponse and AttendanceRecord parse exact live API payload', () {
    final rawJson = {
      'success': true,
      'total': 3,
      'count': 3,
      'page': 1,
      'limit': 10,
      'totalPages': 1,
      'data': [
        {
          '_id': '6adf4e418626e45782e991e4',
          'attendanceId': 'attendance-11',
          'employeeId': {
            '_id': '6accf276c8c53f184c0487a0',
            'employeeNumber': 'EMP-1',
            'fullNameArabic': 'Initial Setup 1',
            'fullNameEnglish': 'Initial Setup '
          },
          'companyId': {
            '_id': '6accf276c8c53f184c04879f',
            'companyCode': 'c-1',
            'companyNameArabic': 'شركة خرائط التتبع لتقنية المعلومات',
            'companyNameEnglish': 'Tracking Maps Information Technology Company'
          },
          'branchId': {
            '_id': '6acde2f232dd0223de4114a8',
            'branchNameArabic': 'فرع عنيزة',
            'branchNameEnglish': 'Unaizah Branch'
          },
          'departmentId': {
            '_id': '6acde97f29a2ab518ea3cc76',
            'departmentNameArabic': 'تقنية المعلومات',
            'departmentNameEnglish': 'Information Technology'
          },
          'date': '2026-10-26T00:00:00.000Z',
          'shiftId': {
            '_id': '6adca004aa75e1cafb73a424'
          },
          'checkIn': '2026-10-26T06:00:00.000Z',
          'lateMinutes': 0,
          'earlyLeaveMinutes': 0,
          'breakMinutes': 0,
          'workedHours': 0,
          'overtimeHours': 0,
          'is_delay': false,
          'number_of_hours_of_delay': 0,
          'number_of_excess_hours': 0,
          'attendanceStatus': 'present',
          'device': 'Mobile Application',
          'ipAddress': '102.45.66.77',
          'gps': '21.4858,39.1925',
          'notes': 'start working',
          'createdAt': '2026-10-26T12:57:37.848Z',
          'updatedAt': '2026-10-26T12:57:37.848Z',
        },
        {
          '_id': '6ad31bc30a4c7fcb181a2363',
          'attendanceId': 'attendance-3',
          'employeeId': {
            '_id': '6accf276c8c53f184c0487a0',
            'employeeNumber': 'EMP-1',
            'fullNameArabic': 'Initial Setup 1',
            'fullNameEnglish': 'Initial Setup '
          },
          'date': '2026-10-17T00:00:00.000Z',
          'checkIn': '2026-10-17T15:00:00.000Z',
          'checkOut': '2026-10-17T18:30:00.000Z',
          'workedHours': 3.5,
          'overtimeHours': 0.5,
          'attendanceStatus': 'business-trip',
          'device': 'Mobile Application',
          'ipAddress': '102.45.66.77',
          'gps': '21.4858,39.1925',
          'notes': 'start working',
        }
      ]
    };

    final res = AttendanceListResponse.fromJson(rawJson);
    expect(res.success, true);
    expect(res.total, 3);
    expect(res.data.length, 2);

    final item1 = res.data.first;
    expect(item1.id, '6adf4e418626e45782e991e4');
    expect(item1.attendanceId, 'attendance-11');
    expect(item1.employeeNumber, 'EMP-1');
    expect(item1.employeeDisplayName(true), 'Initial Setup 1');
    expect(item1.branchDisplayName(false), 'Unaizah Branch');
    expect(item1.departmentDisplayName(true), 'تقنية المعلومات');
    expect(item1.attendanceStatus, 'present');
    expect(item1.statusDisplayName(true), 'حاضر');
    expect(item1.statusDisplayName(false), 'Present');
    expect(item1.device, 'Mobile Application');

    final item2 = res.data[1];
    expect(item2.attendanceId, 'attendance-3');
    expect(item2.workedHours, 3.5);
    expect(item2.checkOut, '2026-10-17T18:30:00.000Z');
    expect(item2.statusDisplayName(true), 'مهمة عمل');
    expect(item2.statusDisplayName(false), 'Business Trip');
  });

  test('AttendanceAnalyticsResponse parses summary and trends accurately', () {
    final rawJson = {
      'success': true,
      'message': 'Attendance analytics retrieved successfully.',
      'summary': {
        'totalRecords': 2,
        'presentRecords': 0,
        'absentRecords': 0,
        'lateRecords': 1,
        'delayedRecords': 1,
        'recordsMissingCheckIn': 0,
        'recordsMissingCheckOut': 0,
        'approvedRecords': 2,
        'totalLateMinutes': 10,
        'totalEarlyLeaveMinutes': 1410,
        'totalBreakMinutes': 60,
        'totalWorkedHours': 12.08,
        'totalOvertimeHours': 1.08,
        'totalDelayHours': 0.17,
        'totalExcessHours': 1.08,
        'totalEmployees': 1,
        'averageWorkedHours': 6.04
      },
      'statusBreakdown': [
        {
          'count': 2,
          'status': 'business-trip'
        }
      ],
      'dailyTrend': [
        {
          'totalRecords': 1,
          'workedHours': 8.58,
          'overtimeHours': 0.58,
          'lateMinutes': 10,
          'present': 0,
          'absent': 0,
          'late': 0,
          'date': '2026-10-15'
        }
      ],
      'data': []
    };

    final analytics = AttendanceAnalyticsResponse.fromJson(rawJson);
    expect(analytics.success, true);
    expect(analytics.summary.totalRecords, 2);
    expect(analytics.summary.totalWorkedHours, 12.08);
    expect(analytics.summary.totalOvertimeHours, 1.08);
    expect(analytics.summary.averageWorkedHours, 6.04);
    expect(analytics.statusBreakdown.first.status, 'business-trip');
    expect(analytics.statusBreakdown.first.count, 2);
    expect(analytics.dailyTrend.first.date, '2026-10-15');
    expect(analytics.dailyTrend.first.workedHours, 8.58);
  });

  test('ShiftsListResponse and ShiftDetails parse live API response correctly', () {
    final rawJson = {
      'success': true,
      'total': 5,
      'page': 1,
      'limit': 10,
      'totalPages': 1,
      'count': 5,
      'data': [
        {
          '_id': '6adca672aa75e1cafb73a429',
          'companyId': {
            '_id': '6accf276c8c53f184c04879f',
            'companyNameArabic': 'شركة خرائط التتبع لتقنية المعلومات',
            'companyNameEnglish': 'Tracking Maps Information Technology Company'
          },
          'shiftName': 'يوم السبت من 1 م الى 6 م',
          'startTime': '13:00',
          'endTime': '18:00',
          'breakMinutes': 0,
          'gracePeriod': 5,
          'workingHours': 8,
          'weekend': ['Saturday'],
          'isNightShift': false,
          'isRemotly': false,
          'status': 'active',
          'createdBy': {
            '_id': '6ad89b8b7c99767d4dc6b4f0',
            'username': 'info@trackingmaps.sa'
          },
          'deletedAt': null,
          'createdAt': '2026-10-24T12:37:06.740Z',
          'updatedAt': '2026-10-24T12:37:06.740Z',
          '__v': 0
        },
        {
          '_id': '6adca61aaa75e1cafb73a428',
          'companyId': {
            '_id': '6accf276c8c53f184c04879f',
            'companyNameArabic': 'شركة خرائط التتبع لتقنية المعلومات',
            'companyNameEnglish': 'Tracking Maps Information Technology Company'
          },
          'shiftName': 'شفت مسائي من 3:00 م  الى 11 م',
          'startTime': '15:00',
          'endTime': '23:00',
          'breakMinutes': 0,
          'gracePeriod': 5,
          'workingHours': 8,
          'weekend': [
            'Saturday',
            'Thursday',
            'Sunday',
            'Monday',
            'Tuesday',
            'Wednesday'
          ],
          'isNightShift': true,
          'isRemotly': true,
          'status': 'active',
          'createdBy': {
            '_id': '6ad89b8b7c99767d4dc6b4f0',
            'username': 'info@trackingmaps.sa'
          },
          'deletedAt': null,
          'createdAt': '2026-10-24T12:35:38.168Z',
          'updatedAt': '2026-10-24T12:35:38.168Z',
          '__v': 0
        }
      ]
    };

    final shiftsResponse = ShiftsListResponse.fromJson(rawJson);
    expect(shiftsResponse.success, true);
    expect(shiftsResponse.total, 5);
    expect(shiftsResponse.count, 5);
    expect(shiftsResponse.data.length, 2);

    final s1 = shiftsResponse.data[0];
    expect(s1.id, '6adca672aa75e1cafb73a429');
    expect(s1.shiftName, 'يوم السبت من 1 م الى 6 م');
    expect(s1.startTime, '13:00');
    expect(s1.endTime, '18:00');
    expect(s1.breakMinutes, 0);
    expect(s1.gracePeriod, 5);
    expect(s1.workingHours, 8);
    expect(s1.weekend, ['Saturday']);
    expect(s1.isNightShift, false);
    expect(s1.isRemotely, false);
    expect(s1.status, 'active');
    expect(s1.createdByUsername, 'info@trackingmaps.sa');
    expect(s1.companyDisplayName(false), 'Tracking Maps Information Technology Company');
    expect(s1.companyDisplayName(true), 'شركة خرائط التتبع لتقنية المعلومات');

    final s2 = shiftsResponse.data[1];
    expect(s2.id, '6adca61aaa75e1cafb73a428');
    expect(s2.isNightShift, true);
    expect(s2.isRemotely, true);
    expect(s2.weekend.length, 6);
  });

  test('LeaveTypesListResponse parses live API payload correctly', () {
    final rawJson = {
      'success': true,
      'counts': {'total': 6},
      'pagination': {'page': 1, 'limit': 10, 'totalPages': 1},
      'data': [
        {
          '_id': '6adca8b9aa75e1cafb73a42f',
          'companyId': '6accf276c8c53f184c04879f',
          'nameArabic': 'اجازة حج',
          'nameEnglish': 'اجازة حج',
          'code': '6',
          'isPaid': true,
          'maxDays': 15,
          'requiresAttachment': false,
          'genderRestriction': 'both',
          'carryForward': false,
          'status': 'active',
          'createdBy': '6ad89b8b7c99767d4dc6b4f0',
          'updatedBy': '6ad89b8b7c99767d4dc6b4f0',
          'deletedAt': null,
          'createdAt': '2026-10-24T12:46:49.479Z',
          'updatedAt': '2026-10-24T12:46:49.479Z',
          '__v': 0
        },
        {
          '_id': '6adca7ddaa75e1cafb73a42b',
          'companyId': '6accf276c8c53f184c04879f',
          'nameArabic': 'اجازة مرضية',
          'nameEnglish': 'اجازة مرضية',
          'code': '2',
          'isPaid': true,
          'maxDays': 30,
          'requiresAttachment': true,
          'genderRestriction': 'both',
          'carryForward': false,
          'status': 'active',
        }
      ]
    };

    final res = LeaveTypesListResponse.fromJson(rawJson);
    expect(res.success, true);
    expect(res.total, 6);
    expect(res.data.length, 2);

    final t1 = res.data[0];
    expect(t1.id, '6adca8b9aa75e1cafb73a42f');
    expect(t1.nameArabic, 'اجازة حج');
    expect(t1.code, '6');
    expect(t1.isPaid, true);
    expect(t1.maxDays, 15);
    expect(t1.requiresAttachment, false);

    final t2 = res.data[1];
    expect(t2.id, '6adca7ddaa75e1cafb73a42b');
    expect(t2.maxDays, 30);
    expect(t2.requiresAttachment, true);
  });

  test('LeaveBalancesListResponse parses live API payload correctly', () {
    final rawJson = {
      'success': true,
      'total': 216,
      'page': 1,
      'limit': 10,
      'totalPages': 22,
      'count': 10,
      'data': [
        {
          '_id': '6adf31fc49fc121a60ec14d2',
          'employeeId': {
            '_id': '6accf276c8c53f184c0487a0',
            'employeeNumber': 'EMP-1',
            'firstName': 'Initial Setup',
            'lastName': 'tracking maps'
          },
          'leaveTypeId': {
            '_id': '6adca78aaa75e1cafb73a42a',
            'nameArabic': 'اجازة سنوية',
            'nameEnglish': 'اجازة سنوية',
            'code': '1'
          },
          'year': 2026,
          'allocated': 21,
          'used': 16,
          'remaining': 1.28,
          'carriedForward': 17.22,
          'createdAt': '2026-10-26T10:57:00.020Z',
          'updatedAt': '2026-10-27T06:17:06.984Z',
        }
      ]
    };

    final res = LeaveBalancesListResponse.fromJson(rawJson);
    expect(res.success, true);
    expect(res.total, 216);
    expect(res.count, 10);
    expect(res.data.length, 1);

    final b = res.data.first;
    expect(b.id, '6adf31fc49fc121a60ec14d2');
    expect(b.employeeNumber, 'EMP-1');
    expect(b.allocated, 21);
    expect(b.used, 16);
    expect(b.remaining, 1.28);
    expect(b.carriedForward, 17.22);
    expect(b.leaveTypeDisplayName(true), 'اجازة سنوية');
  });

  test('LeaveRequestsListResponse parses live API payload correctly', () {
    final rawJson = {
      'success': true,
      'message': 'Leave requests retrieved successfully.',
      'data': [
        {
          '_id': '6ae0426d7d1f45ecc11357b3',
          'employeeId': {
            'employeeNumber': 'EMP-1',
            'fullNameArabic': 'Initial Setup 1',
            'fullNameEnglish': 'Initial Setup ',
          },
          'companyId': '6accf276c8c53f184c04879f',
          'leaveTypeId': {
            '_id': '6adca836aa75e1cafb73a42d',
            'nameArabic': 'اجازة زواج',
            'nameEnglish': 'Marriage Leave',
            'code': '4',
          },
          'startDate': '2026-10-28T00:00:00.000Z',
          'endDate': '2026-10-30T00:00:00.000Z',
          'days': 2,
          'reason': 'Wedding ceremony',
          'status': 'approved',
        }
      ],
      'pagination': {'total': 3, 'page': 1, 'limit': 10, 'totalPages': 1},
      'counts': {'total': 3, 'returned': 1}
    };

    final res = LeaveRequestsListResponse.fromJson(rawJson);
    expect(res.success, true);
    expect(res.total, 3);
    expect(res.data.length, 1);

    // Test with null employeeId & null approverId (as seen in live records 2 & 3)
    final rawWithNulls = {
      'success': true,
      'data': [
        {
          '_id': '6ae042457d1f45ecc11357a7',
          'employeeId': null,
          'companyId': '6accf276c8c53f184c04879f',
          'leaveTypeId': {
            '_id': '6adca7a5aa75e1cafb73a42a',
            'nameArabic': 'اجازة سنوية',
            'nameEnglish': 'Annual Leave',
            'code': '1'
          },
          'startDate': '2026-10-28T00:00:00.000Z',
          'endDate': '2026-10-30T00:00:00.000Z',
          'days': 2,
          'reason': 'Annual vacation',
          'attachment': null,
          'approverId': null,
          'approvalDate': null,
          'comments': null,
          'status': 'pending',
          'createdBy': '6accf276c8c53f184c0487a0',
          'updatedBy': '6accf276c8c53f184c0487a0',
        }
      ]
    };
    final nullRes = LeaveRequestsListResponse.fromJson(rawWithNulls);
    expect(nullRes.success, true);
    expect(nullRes.data.length, 1);
    expect(nullRes.data.first.employeeFullName, '');
    expect(nullRes.data.first.status, 'pending');
    expect(nullRes.data.first.leaveTypeDisplayName(true), 'اجازة سنوية');

    final req = res.data.first;
    expect(req.id, '6ae0426d7d1f45ecc11357b3');
    expect(req.days, 2);
    expect(req.status, 'approved');
    expect(req.statusDisplayName(false), 'Approved');
    expect(req.statusDisplayName(true), 'مقبول');
    expect(req.leaveTypeDisplayName(false), 'Marriage Leave');
  });

  test('SessionManager saves, restores, and clears active session correctly', () async {
    SharedPreferences.setMockInitialValues({});

    final mockPayload = {
      'success': true,
      'message': 'Login successful',
      'user': {
        '_id': 'user-123',
        'email': 'avl@trackingmaps.sa',
        'companyId': '6accf276c8c53f184c04879f',
      },
      'tokens': {
        'accessToken': 'test-jwt-token-12345',
        'refreshToken': 'test-refresh-token-12345',
      }
    };

    final session = LoginResponse.fromJson(mockPayload);
    await SessionManager.saveSession(session, email: 'avl@trackingmaps.sa');

    final loadedSession = await SessionManager.loadSavedSession();
    expect(loadedSession, isNotNull);
    expect(loadedSession!.success, true);
    expect(loadedSession.tokens?.accessToken, 'test-jwt-token-12345');
    expect(loadedSession.user?.email, 'avl@trackingmaps.sa');

    final savedEmail = await SessionManager.getSavedEmail();
    expect(savedEmail, 'avl@trackingmaps.sa');

    await SessionManager.clearSession();
    final sessionAfterClear = await SessionManager.loadSavedSession();
    expect(sessionAfterClear, isNull);
  });

  test('NotificationsListResponse and NotificationItem parse exact live API payloads', () {
    final mockJson = {
      'success': true,
      'counts': {
        'total': 365,
        'unread': 334,
        'read': 31,
      },
      'pagination': {
        'page': 1,
        'limit': 10,
        'totalPages': 37,
        'hasNextPage': true,
        'hasPreviousPage': false,
      },
      'data': [
        {
          '_id': '6ae048ed7d1f45ecc11357b4',
          'companyId': '6accf276c8c53f184c04879f',
          'employeeId': {
            '_id': '6acf898418e9f59f5cc170ed',
            'email': 'moemad191@gmail.com',
            'firstName': 'محمد',
            'lastName': 'عمر',
          },
          'userId': '6ace2f5b4ec3551a19c1fb13',
          'recipientId': {
            '_id': '6ace2f5b4ec3551a19c1fb13',
            'email': 'moemad191@gmail.com',
          },
          'title': 'Employee Profile Updated',
          'message': 'Your employee profile has been updated.',
          'relatedModule': 'employee',
          'relatedId': '6acf898418e9f59f5cc170ed',
          'isRead': false,
          'readAt': null,
          'deletedAt': null,
          'referenceId': '6acf898418e9f59f5cc170ed',
          'type': 'EMPLOYEE_UPDATED',
          'isDeleted': false,
          'referenceType': 'EMPLOYEE',
          'isArchived': false,
          'priority': 'HIGH',
          'actionUrl': '/employees/6acf898418e9f59f5cc170ed',
          'source': 'EMPLOYEE',
          'expiresAt': '2026-11-26T06:47:09.765Z',
          'createdAt': '2026-10-27T06:47:09.766Z',
          'updatedAt': '2026-10-27T14:59:30.676Z',
        }
      ]
    };

    final response = NotificationsListResponse.fromJson(mockJson);
    expect(response.success, true);
    expect(response.counts.total, 365);
    expect(response.counts.unread, 334);
    expect(response.counts.read, 31);
    expect(response.pagination.totalPages, 37);
    expect(response.pagination.hasNextPage, true);
    expect(response.notifications.length, 1);

    final item = response.notifications.first;
    expect(item.id, '6ae048ed7d1f45ecc11357b4');
    expect(item.title, 'Employee Profile Updated');
    expect(item.isRead, false);
    expect(item.priority, 'HIGH');
    expect(item.employeeName, 'محمد عمر');
    expect(item.localizedTitle(true), contains('تحديث'));
    expect(item.moduleLabel(false), 'Employee');
  });
}
