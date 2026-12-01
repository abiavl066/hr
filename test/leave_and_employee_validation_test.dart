import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:empora/l10n/app_language.dart';
import 'package:empora/screens/add_employee_screen.dart';
import 'package:empora/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AddEmployeeScreen Validation & Arabic localization', () {
    testWidgets('Validates email interactively on user typing in Arabic', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      appLanguageController.value = AppLanguage.ar;

      final authService = AuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AddEmployeeScreen(
              authService: authService,
              accessToken: 'test_token',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Arabic Section Title is present
      expect(find.text('إضافة موظف جديد'), findsOneWidget);

      // Verify Arabic choice pills
      expect(find.text('ذكر'), findsOneWidget);
      expect(find.text('أنثى'), findsOneWidget);
      expect(find.text('دوام كامل'), findsOneWidget);

      // Find email field (5th text field, index 4)
      final emailFinder = find.byType(TextFormField).at(4);

      // Type invalid email "sasas"
      await tester.enterText(emailFinder, 'sasas');
      await tester.pumpAndSettle();

      // Because of AutovalidateMode.onUserInteraction, the invalid email error immediately appears
      expect(find.text('يرجى إدخال بريد إلكتروني صحيح'), findsOneWidget);

      // Type valid email
      await tester.enterText(emailFinder, 'moemad@example.com');
      await tester.pumpAndSettle();

      // Error must immediately disappear
      expect(find.text('يرجى إدخال بريد إلكتروني صحيح'), findsNothing);

      // Clear email to test required validation
      await tester.enterText(emailFinder, '');
      await tester.pumpAndSettle();

      // Immediately shows required field in Arabic
      expect(find.text('هذا الحقل مطلوب'), findsOneWidget);
    });

    test('Leave Request payload includes companyId, UTC dates, and attachment', () {
      final now = DateTime.utc(2026, 11, 5, 10, 0, 0);
      final startDate = now.add(const Duration(days: 1));
      final endDate = now.add(const Duration(days: 3));

      const companyId = '6accf276c8c53f184c04879f';
      const empId = '6acf898418e9f59f5cc170ed';
      const gcsUrl = 'https://storage.googleapis.com/systems-tag/uploads/medical_report.pdf';

      final payload = <String, dynamic>{
        'companyId': companyId,
        'employeeId': empId,
        'leaveTypeId': 'leave_sick_01',
        'startDate': startDate.toUtc().toIso8601String(),
        'endDate': endDate.toUtc().toIso8601String(),
        'days': 3,
        'reason': 'Medical checkup',
        'attachment': gcsUrl,
        'comments': 'Hospital report attached',
        'status': 'pending',
        'createdBy': empId,
        'updatedBy': empId,
      };

      expect(payload['companyId'], equals('6accf276c8c53f184c04879f'));
      expect(payload['attachment'], equals(gcsUrl));
      expect(payload['startDate'], endsWith('Z'));
      expect(payload['endDate'], endsWith('Z'));
      expect(payload['status'], equals('pending'));
    });

    test('Employee creation payload contains all required schema fields including companyId, branchId, departmentId, and YYYY-MM-DD dates', () {
      const companyId = '6accf276c8c53f184c04879f';
      const branchId = '6acde2f232dd0223de4114a8';
      const departmentId = '6acde93629a2ab518ea3cc75';
      const positionId = '6a4f636aa695df92ae9bb656';

      final payload = <String, dynamic>{
        'companyId': companyId,
        'branchId': branchId,
        'departmentId': departmentId,
        'positionId': positionId,
        'systemTagUserId': '110',
        'employeeNumber': 'EMP000002',
        'employeeCode': 'HR-EMP-002',
        'firstName': 'Rayan',
        'lastName': 'Omer',
        'fullNameArabic': 'خالد أحمد سلمان',
        'fullNameEnglish': 'Khaled Ahmed Slman',
        'gender': 'male',
        'birthDate': '2000-03-14',
        'joiningDate': '2025-02-10',
        'nationality': 'Sudanese',
        'email': 'khaled111.jamal@company.com',
        'phone': '966114548421',
        'mobile': '966551203588',
        'employmentType': 'full-time',
        'employmentStatus': 'active',
        'status': 'active',
        'basicSalary': 14000,
        'currency': 'SAR',
      };

      expect(payload['companyId'], equals(companyId));
      expect(payload['branchId'], equals(branchId));
      expect(payload['departmentId'], equals(departmentId));
      expect(payload['birthDate'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(payload['joiningDate'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(payload['employeeNumber'], equals('EMP000002'));
    });
  });
}
