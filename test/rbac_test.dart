import 'package:flutter_test/flutter_test.dart';
import 'package:empora/models/auth_models.dart';

void main() {
  group('Role-Based Access Control (RBAC) Engine Tests', () {
    test('Admin User has full access to manage employees, roles, and company', () {
      final adminUser = AuthUser(
        id: '6ace2f5b4ec3551a19c1fb13',
        companyId: '6accf276c8c53f184c04879f',
        username: 'moemad191@gmail.com',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: const ['6accf573c8c53f184c0487a5'],
        permissionIds: const [],
      );

      final adminRole = RoleItem(
        id: '6accf573c8c53f184c0487a5',
        roleName: 'admin',
        description: 'Responsible for the system',
        permissions: const [
          RolePermission(
            id: '6accf508c8c53f184c0487a4',
            module: 'system',
            permissionCode: 'system',
            permissionName: 'system',
          ),
        ],
      );

      final accessControl = UserAccessControl(
        user: adminUser,
        activeRole: adminRole,
        allRoles: [adminRole],
      );

      expect(accessControl.isAdmin, isTrue);
      expect(accessControl.isRegularEmployee, isFalse);
      expect(accessControl.canAddEmployee, isTrue);
      expect(accessControl.canManageRoles, isTrue);
      expect(accessControl.canManageCompany, isTrue);
      expect(accessControl.canViewContractsHub, isTrue);
      expect(accessControl.canViewDocumentsVault, isTrue);
      expect(accessControl.roleBadgeLabel(false), equals('ADMIN'));
      expect(accessControl.roleDisplayName(false), equals('System Administrator'));
    });

    test('Regular Employee (موظف عادي) is restricted to self-service only', () {
      final employeeUser = AuthUser(
        id: 'user_emp_123',
        companyId: '6accf276c8c53f184c04879f',
        username: 'employee@trackingmaps.sa',
        email: 'employee@trackingmaps.sa',
        status: 'active',
        isTwoFactor: false,
        roleIds: const ['6ad4ad0f5b28d0855d583a45'],
        permissionIds: const [],
      );

      final regularRole = RoleItem(
        id: '6ad4ad0f5b28d0855d583a45',
        roleName: 'موظف عادي',
        description: 'موظف عادي يمكنه فقط تحديث ملفه والإطلاع على معلوماته',
        permissions: const [
          RolePermission(
            id: '6ad4afb35b28d0855d583a47',
            module: 'employees',
            permissionCode: 'update-profile',
            permissionName: 'تعديل الملف الشخصي',
          ),
        ],
      );

      final accessControl = UserAccessControl(
        user: employeeUser,
        activeRole: regularRole,
        allRoles: [regularRole],
      );

      expect(accessControl.isAdmin, isFalse);
      expect(accessControl.isRegularEmployee, isTrue);
      // Restricted permissions
      expect(accessControl.canAddEmployee, isFalse);
      expect(accessControl.canManageRoles, isFalse);
      // Self permissions
      expect(accessControl.canUpdateProfile, isTrue);
      expect(accessControl.hasPermission('employees', 'update-profile'), isTrue);
      expect(accessControl.roleBadgeLabel(false), equals('EMPLOYEE'));
      expect(accessControl.roleBadgeLabel(true), equals('موظف'));
      expect(accessControl.roleDisplayName(true), equals('موظف عادي'));
    });

    test('Admin check works even before activeRole is loaded from network', () {
      final adminUser = AuthUser(
        id: '6ace2f5b4ec3551a19c1fb13',
        companyId: '6accf276c8c53f184c04879f',
        username: 'moemad191@gmail.com',
        email: 'moemad191@gmail.com',
        status: 'active',
        isTwoFactor: false,
        roleIds: const ['6accf573c8c53f184c0487a5'],
        permissionIds: const [],
      );

      final accessControl = UserAccessControl(
        user: adminUser,
        activeRole: null,
      );

      expect(accessControl.isAdmin, isTrue);
      expect(accessControl.canAddEmployee, isTrue);
    });
  });
}

