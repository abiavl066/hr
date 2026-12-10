import 'dart:async';
import 'dart:math' as math;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../models/my_asset_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../services/geofence_service.dart';
import '../services/my_asset_service.dart';
import '../services/session_manager.dart';
import '../theme/empora_theme.dart';
import '../widgets/empora_3d_logo.dart';
import '../widgets/liquid_alert.dart';
import 'add_employee_screen.dart';
import 'attendance_management_screen.dart';
import 'change_password_screen.dart';
import 'contracts_management_screen.dart';
import 'documents_management_screen.dart';
import 'employees_directory_sheet.dart';
import 'goals_management_screen.dart';
import 'leave_management_screen.dart';
import 'notifications_screen.dart';
import 'roles_management_screen.dart';
import 'my_asset_screen.dart';
import 'loan_management_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final LoginResponse session;
  final VoidCallback onLogout;
  final AuthService? authService;
  final bool showWelcomeOnStart;

  const HomeDashboardScreen({
    super.key,
    required this.session,
    required this.onLogout,
    this.authService,
    this.showWelcomeOnStart = true,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen>
    with WidgetsBindingObserver {
  late final AuthService _authService;
  Timer? _autoSyncTimer;
  bool _isAutoSyncing = false;
  DashboardCounts _counts = const DashboardCounts(
    employees: 54,
    branches: 5,
    departments: 6,
    positions: 9,
  );
  bool _loadingCounts = false;
  CountryDistributionResponse? _countryDistribution;
  bool _loadingCountryDistribution = false;
  ProfileCompletenessData? _profileCompleteness;
  bool _loadingCompleteness = false;
  CompanyDetails? _companyDetails;
  CompaniesListResponse? _companiesList;
  bool _loadingCompany = false;
  final TextEditingController _companySearchController =
      TextEditingController();
  PositionsListResponse? _positionsList;
  int? _totalPositionsCount;
  bool _loadingPositions = false;
  bool _showAllPositionsInCatalog = false;
  VoidCallback? _onPositionsLoaded;
  final TextEditingController _positionSearchController =
      TextEditingController();
  BranchesListResponse? _branchesList;
  int? _totalBranchesCount;
  bool _loadingBranches = false;
  bool _showAllBranchesInCatalog = false;
  VoidCallback? _onBranchesLoaded;
  final TextEditingController _branchSearchController = TextEditingController();
  DepartmentsListResponse? _departmentsList;
  int? _totalDepartmentsCount;
  bool _loadingDepartments = false;
  bool _showAllDepartmentsInCatalog = false;
  VoidCallback? _onDepartmentsLoaded;
  final TextEditingController _departmentSearchController =
      TextEditingController();
  ShiftsListResponse? _shiftsList;
  int? _totalShiftsCount;
  bool _loadingShifts = false;
  VoidCallback? _onShiftsLoaded;
  final TextEditingController _shiftsSearchController = TextEditingController();
  String _shiftsFilter = 'all';
  String _assetFilter = 'current';
  AttendanceListResponse? _attendanceList;
  AttendanceAnalyticsResponse? _attendanceAnalytics;
  AttendanceRecord? _todayAttendance;
  bool _loadingAttendance = false;
  final TextEditingController _attendanceSearchController =
      TextEditingController();
  final ScrollController _dashboardScrollController = ScrollController();
  String _attendanceFilterStatus = 'all';
  int _selectedTabIndex = 0;
  int _selectedNavIndex = 2; // Default to Dashboard (index 2)
  int _companyFilterIndex = 0;
  final TextEditingController _directorySearchController =
      TextEditingController();
  String _directoryFilter = 'all'; // 'all', 'active', 'inactive'
  String? _directoryDepartmentFilter;
  String? _directoryJobTitleFilter;
  String? _directoryEmploymentTypeFilter;
  String? _directoryNationalityFilter;
  int _directoryPage = 1;

  bool get _hasDirectoryExtraFilters =>
      _directoryDepartmentFilter != null ||
      _directoryJobTitleFilter != null ||
      _directoryEmploymentTypeFilter != null ||
      _directoryNationalityFilter != null;

  int get _directoryExtraFilterCount =>
      (_directoryDepartmentFilter != null ? 1 : 0) +
      (_directoryJobTitleFilter != null ? 1 : 0) +
      (_directoryEmploymentTypeFilter != null ? 1 : 0) +
      (_directoryNationalityFilter != null ? 1 : 0);
  static const int _directoryPageSize = 20;
  bool _loadingEmployeesList = false;

  EmployeeDetails? _detailedEmployee;
  bool _loadingDetailedEmployee = false;
  EmployeesListResponse? _employeesList;
  int _unreadNotificationsCount = 0;

  RolesListResponse? _rolesList;
  bool _loadingRoles = false;
  RoleItem? _currentUserRole;

  UserAccessControl get _accessControl => UserAccessControl(
    user: widget.session.user,
    activeRole: _currentUserRole,
    allRoles: _rolesList?.data ?? const [],
  );

  GoalsListResponse? _goalsList;
  bool _loadingGoals = false;
  ContractsListResponse? _contractsList;
  bool _loadingContracts = false;
  DocumentsListResponse? _documentsList;
  bool _loadingDocuments = false;
  List<MyAssetData>? _myAssetsList;
  bool _loadingMyAssets = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppUpdateBus.updates.addListener(_onGlobalAppUpdate);
    _authService = widget.authService ?? AuthService();
    SessionManager.loadSavedRole().then((cached) {
      if (cached != null && mounted) {
        setState(() => _currentUserRole = cached);
      }
    });
    _loadDashboardCounts();
    _loadDetailedEmployee();
    _loadEmployeesList();
    _loadProfileCompleteness();
    _loadCompanyData();
    _loadPositionsData();
    _loadBranchesData();
    _loadDepartmentsData();
    _loadShiftsData();
    _loadMyAssetsData();
    _loadAttendanceData();
    _loadNotificationsCount();
    _loadRolesData();
    _loadGoalsData();
    _loadContractsData();
    _loadDocumentsData();

    _startAutoSync();

    if (widget.showWelcomeOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showWelcomePopup();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppUpdateBus.updates.removeListener(_onGlobalAppUpdate);
    _autoSyncTimer?.cancel();
    _directorySearchController.dispose();
    _companySearchController.dispose();
    _positionSearchController.dispose();
    _branchSearchController.dispose();
    _departmentSearchController.dispose();
    _shiftsSearchController.dispose();
    _attendanceSearchController.dispose();
    _dashboardScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAllData(silent: true);
    }
  }

  Future<void> _refreshAllData({bool silent = false}) async {
    await Future.wait([
      _loadDashboardCounts(silent: silent),
      _loadDetailedEmployee(silent: silent),
      _loadEmployeesList(silent: silent),
      _loadAttendanceData(silent: silent),
      _loadNotificationsCount(),
      _loadCompanyData(silent: silent),
      _loadBranchesData(silent: silent),
      _loadDepartmentsData(silent: silent),
      _loadPositionsData(silent: silent),
      _loadShiftsData(silent: silent),
      _loadMyAssetsData(silent: silent),
      _loadRolesData(),
      _loadGoalsData(),
      _loadContractsData(),
      _loadDocumentsData(),
      _loadProfileCompleteness(silent: silent),
    ]);
  }

  void _onGlobalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    switch (type) {
      case HrUpdateType.attendance:
        _loadAttendanceData(silent: true);
        _loadDashboardCounts(silent: true);
        break;
      case HrUpdateType.leaves:
        _loadDashboardCounts(silent: true);
        _loadDetailedEmployee(silent: true);
        break;
      case HrUpdateType.documents:
        _loadDocumentsData();
        _loadDashboardCounts(silent: true);
        break;
      case HrUpdateType.contracts:
        _loadContractsData();
        _loadDashboardCounts(silent: true);
        break;
      case HrUpdateType.goals:
        _loadGoalsData();
        _loadDashboardCounts(silent: true);
        break;
      case HrUpdateType.employees:
        _loadEmployeesList(silent: true);
        _loadDashboardCounts(silent: true);
        _loadDetailedEmployee(silent: true);
        break;
      case HrUpdateType.company:
        _loadCompanyData(silent: true);
        _loadBranchesData(silent: true);
        _loadDepartmentsData(silent: true);
        _loadPositionsData(silent: true);
        _loadShiftsData(silent: true);
        _loadMyAssetsData(silent: true);
        break;
      case HrUpdateType.assets:
        _loadMyAssetsData(silent: true);
        break;
      case HrUpdateType.notifications:
        _loadNotificationsCount();
        break;
      case HrUpdateType.profile:
        _loadDetailedEmployee(silent: true);
        _loadProfileCompleteness(silent: true);
        break;
      case HrUpdateType.all:
        _refreshAllData(silent: true);
        break;
    }
  }

  void _startAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || _isAutoSyncing) return;
      _autoSyncCurrentPage();
    });
  }

  Future<void> _autoSyncCurrentPage() async {
    if (_isAutoSyncing) return;
    _isAutoSyncing = true;
    try {
      final tasks = <Future<void>>[
        _loadNotificationsCount(),
        _loadDashboardCounts(silent: true),
      ];
      switch (_selectedNavIndex) {
        case 0:
          tasks.add(_loadEmployeesList(silent: true));
          break;
        case 1:
          tasks.addAll([
            _loadCompanyData(silent: true),
            _loadBranchesData(silent: true),
            _loadDepartmentsData(silent: true),
            _loadPositionsData(silent: true),
            _loadShiftsData(silent: true),
            _loadMyAssetsData(silent: true),
          ]);
          break;
        case 2:
          tasks.addAll([
            _loadShiftsData(silent: true),
            _loadAttendanceData(silent: true),
            _loadDetailedEmployee(silent: true),
          ]);
          break;
        case 3:
          tasks.add(_loadDetailedEmployee(silent: true));
          break;
        case 4:
          tasks.addAll([
            _loadDetailedEmployee(silent: true),
            _loadProfileCompleteness(silent: true),
          ]);
          break;
      }
      await Future.wait(tasks);
    } finally {
      _isAutoSyncing = false;
    }
  }

  void _clearCompanySearchFilters({bool reload = true}) {
    final hadBranch = _branchSearchController.text.trim().isNotEmpty;
    final hadDept = _departmentSearchController.text.trim().isNotEmpty;
    final hadPos = _positionSearchController.text.trim().isNotEmpty;
    final hadShift = _shiftsSearchController.text.trim().isNotEmpty;

    if (hadBranch) _branchSearchController.clear();
    if (hadDept) _departmentSearchController.clear();
    if (hadPos) _positionSearchController.clear();
    if (hadShift) _shiftsSearchController.clear();

    if (reload) {
      if (hadBranch) _loadBranchesData(silent: true);
      if (hadDept) _loadDepartmentsData(silent: true);
      if (hadPos) _loadPositionsData(silent: true);
      if (hadShift) _loadShiftsData(silent: true);
    }
  }

  void _selectNavigationTab(int index) {
    if (_selectedNavIndex != index) {
      if (_selectedNavIndex == 1) {
        _clearCompanySearchFilters();
      }
      setState(() => _selectedNavIndex = index);
    }
    _syncDataForNavTab(index);
  }

  void _syncDataForNavTab(int index) {
    switch (index) {
      case 0:
        _loadEmployeesList(silent: _employeesList != null);
        break;
      case 1:
        _loadCompanyData(silent: _companyDetails != null);
        _loadContractsData();
        _loadGoalsData();
        _loadBranchesData(silent: _branchesList != null);
        _loadDepartmentsData(
          search: _departmentSearchController.text.trim(),
          silent: _departmentsList != null,
        );
        _loadPositionsData(silent: _positionsList != null);
        _loadShiftsData(silent: _shiftsList != null);
        _loadMyAssetsData(silent: _myAssetsList != null);
        break;
      case 2:
        _loadDashboardCounts(silent: !_loadingCounts);
        _loadShiftsData(silent: _shiftsList != null);
        _loadAttendanceData(silent: _attendanceList != null);
        _loadNotificationsCount();
        break;
      case 3:
        _loadDetailedEmployee(silent: _detailedEmployee != null);
        break;
      case 4:
        _loadDetailedEmployee(silent: _detailedEmployee != null);
        _loadProfileCompleteness(silent: _profileCompleteness != null);
        break;
    }
  }

  Future<void> _loadNotificationsCount() async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;
    try {
      final res = await _authService.fetchNotifications(
        accessToken: token,
        page: 1,
        limit: 1,
      );
      if (res.success && mounted) {
        setState(() {
          _unreadNotificationsCount = res.counts.unread;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadRolesData() async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;
    setState(() => _loadingRoles = true);
    try {
      final res = await _authService.fetchRoles(
        accessToken: token,
        page: 1,
        limit: 20,
      );
      if (mounted) {
        setState(() {
          _rolesList = res;
          _loadingRoles = false;
        });
        _resolveUserRole(res.data);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRoles = false);
    }
  }

  void _resolveUserRole(List<RoleItem> allRoles) {
    final userRoleIds = widget.session.user?.roleIds ?? const [];
    if (userRoleIds.isEmpty) return;
    for (final rId in userRoleIds) {
      final matches = allRoles.where((r) => r.id == rId).toList();
      if (matches.isNotEmpty) {
        final role = matches.first;
        if (mounted) setState(() => _currentUserRole = role);
        SessionManager.saveUserRole(role);
        return;
      }
    }
    // If not in the current page, fetch role directly by ID
    final firstId = userRoleIds.first;
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isNotEmpty && firstId.isNotEmpty) {
      _authService.fetchRoleById(roleId: firstId, accessToken: token).then((r) {
        if (r != null && mounted) {
          setState(() => _currentUserRole = r);
          SessionManager.saveUserRole(r);
        }
      });
    }
  }

  Future<void> _loadGoalsData() async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;
    if (mounted) setState(() => _loadingGoals = true);
    try {
      final res = await _authService.fetchGoals(
        accessToken: token,
        page: 1,
        limit: 20,
      );
      if (mounted) {
        setState(() {
          _goalsList = res;
          _loadingGoals = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingGoals = false);
    }
  }

  Future<void> _loadContractsData() async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;
    if (mounted) setState(() => _loadingContracts = true);
    try {
      final res = await _authService.fetchContracts(
        accessToken: token,
        page: 1,
        limit: 20,
      );
      if (mounted) {
        setState(() {
          _contractsList = res;
          _loadingContracts = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingContracts = false);
    }
  }

  Future<void> _loadDocumentsData() async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;
    if (mounted) setState(() => _loadingDocuments = true);
    try {
      final res = await _authService.fetchDocuments(
        accessToken: token,
        page: 1,
        limit: 20,
      );
      if (mounted) {
        setState(() {
          _documentsList = res;
          _loadingDocuments = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDocuments = false);
    }
  }

  void _openRolesPage() {
    if (!_accessControl.canManageRoles) {
      final isAr = appLanguageController.isArabic;
      LiquidAlert.warning(
        context,
        title: isAr ? 'صلاحية مقيدة' : 'Access Restricted',
        message: isAr
            ? 'قسم الأدوار والصلاحيات متاح فقط لمسؤولي النظام.'
            : 'Roles & Access management is restricted to Administrators.',
        isArabic: isAr,
      );
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => RolesManagementScreen(
              session: widget.session,
              authService: _authService,
            ),
          ),
        )
        .then((_) {
          _loadRolesData();
          _loadDashboardCounts();
          AppUpdateBus.notify(HrUpdateType.all);
        });
  }

  void _openGoalsPage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => GoalsManagementScreen(
              session: widget.session,
              authService: _authService,
            ),
          ),
        )
        .then((_) {
          _loadGoalsData();
          _loadDashboardCounts();
          AppUpdateBus.notify(HrUpdateType.goals);
        });
  }

  void _openLoansPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoanManagementScreen(
          session: widget.session,
          baseUrl: AuthService.baseUrl,
        ),
      ),
    );
  }

  void _openContractsPage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ContractsManagementScreen(
              session: widget.session,
              authService: _authService,
            ),
          ),
        )
        .then((_) {
          _loadContractsData();
          _loadDashboardCounts();
          AppUpdateBus.notify(HrUpdateType.contracts);
        });
  }

  void _openDocumentsPage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => DocumentsManagementScreen(
              session: widget.session,
              authService: _authService,
            ),
          ),
        )
        .then((_) {
          _loadDocumentsData();
          _loadDashboardCounts();
          AppUpdateBus.notify(HrUpdateType.documents);
        });
  }

  void _openAttendancePage() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => AttendanceManagementScreen(
              session: widget.session,
              currentEmployee: _detailedEmployee,
              authService: _authService,
            ),
          ),
        )
        .then((_) {
          _loadAttendanceData();
          _loadDashboardCounts();
          AppUpdateBus.notify(HrUpdateType.attendance);
        });
  }

  Future<void> _loadEmployeesList({bool silent = false}) async {
    if (_loadingEmployeesList && !silent) return;
    if (!silent) {
      setState(() => _loadingEmployeesList = true);
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    try {
      final res = await _authService.fetchEmployeesList(
        accessToken: accessToken,
      );
      if (!mounted) return;
      setState(() {
        if (res.success &&
            (res.employees.isNotEmpty || _employeesList == null)) {
          _employeesList = res;
        }
        _loadingEmployeesList = false;
        if (!silent) {
          _directoryPage = 1;
        } else {
          final currentLen = _employeesList?.employees.length ?? 0;
          final totalPages = (currentLen / _directoryPageSize).ceil();
          if (totalPages > 0 && _directoryPage > totalPages) {
            _directoryPage = totalPages;
          }
        }
        if (res.success &&
            res.counts.total > 0 &&
            _counts.employees != res.counts.total) {
          _counts = DashboardCounts(
            employees: res.counts.total,
            branches: _counts.branches,
            departments: _counts.departments,
            positions: _counts.positions,
          );
        }
      });

      // Instantly auto-resolve and bind current employee from live API list across all pages
      if (_detailedEmployee == null) {
        final match = _findMatchingEmployee(res.employees);
        if (match != null) {
          setState(() => _detailedEmployee = match);
          _loadAttendanceData();
          _fetchAndApplyEmployeeById(match.id, accessToken);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loadingEmployeesList = false);
    }
  }

  Future<void> _fetchAndApplyEmployeeById(
    String empId,
    String accessToken,
  ) async {
    if (empId.isEmpty) return;
    try {
      final detail = await _authService.fetchEmployeeById(
        empId,
        accessToken: accessToken,
      );
      if (!mounted) return;
      if (detail != null) {
        setState(() {
          _detailedEmployee = detail;
          _loadingDetailedEmployee = false;
        });
        _loadAttendanceData();
      }
    } catch (_) {
      if (mounted) setState(() => _loadingDetailedEmployee = false);
    }
  }

  String _resolveCompanyId() {
    final user = widget.session.user;
    if (user != null && user.companyId.trim().isNotEmpty) {
      return user.companyId.trim();
    }
    final rawUserComp = user?.raw['companyId'];
    if (rawUserComp is String && rawUserComp.trim().isNotEmpty) {
      return rawUserComp.trim();
    }
    if (rawUserComp is Map && rawUserComp['_id'] != null) {
      final id = rawUserComp['_id'].toString().trim();
      if (id.isNotEmpty) return id;
    }
    if (_detailedEmployee != null) {
      if (_detailedEmployee!.company?.id.trim().isNotEmpty == true) {
        return _detailedEmployee!.company!.id.trim();
      }
      final rawEmpComp = _detailedEmployee!.raw['companyId'];
      if (rawEmpComp is Map && rawEmpComp['_id'] != null) {
        final id = rawEmpComp['_id'].toString().trim();
        if (id.isNotEmpty) return id;
      } else if (rawEmpComp is String && rawEmpComp.trim().isNotEmpty) {
        return rawEmpComp.trim();
      }
    }
    return '6accf276c8c53f184c04879f';
  }

  String _resolveEmployeeId() {
    final user = widget.session.user;
    if (_detailedEmployee != null && _detailedEmployee!.id.trim().isNotEmpty) {
      return _detailedEmployee!.id.trim();
    }
    if (user != null && user.employee?.id.trim().isNotEmpty == true) {
      return user.employee!.id.trim();
    }
    if (user != null && user.employeeId.trim().isNotEmpty) {
      return user.employeeId.trim();
    }
    final rawUserEmp =
        user?.raw['employeeId'] ??
        user?.raw['employee'] ??
        user?.raw['employee_id'] ??
        user?.raw['empId'];
    if (rawUserEmp is String && rawUserEmp.trim().isNotEmpty) {
      return rawUserEmp.trim();
    }
    if (rawUserEmp is Map &&
        (rawUserEmp['_id'] != null || rawUserEmp['id'] != null)) {
      final id = (rawUserEmp['_id'] ?? rawUserEmp['id']).toString().trim();
      if (id.isNotEmpty) return id;
    }
    final rootEmp =
        widget.session.rawJson['employeeId'] ??
        widget.session.rawJson['employee'] ??
        widget.session.rawJson['employee_id'];
    if (rootEmp is String && rootEmp.trim().isNotEmpty) {
      return rootEmp.trim();
    }
    if (rootEmp is Map && (rootEmp['_id'] != null || rootEmp['id'] != null)) {
      final id = (rootEmp['_id'] ?? rootEmp['id']).toString().trim();
      if (id.isNotEmpty) return id;
    }
    return '';
  }

  EmployeeDetails? _findMatchingEmployee(List<EmployeeDetails> employees) {
    if (employees.isEmpty) return null;
    final user = widget.session.user;
    if (user == null) return null;

    final userEmpId = _resolveEmployeeId();
    final userEmail = user.email.toLowerCase().trim();
    final username = user.username.toLowerCase().trim();
    final userId = user.id.trim();

    // 1. Direct Employee ID match (highest priority)
    if (userEmpId.isNotEmpty) {
      for (final e in employees) {
        if (e.id.trim() == userEmpId) return e;
      }
    }

    // 2. Primary email match (exact)
    if (userEmail.isNotEmpty) {
      for (final e in employees) {
        if (e.email.toLowerCase().trim() == userEmail) return e;
      }
    }

    // 3. Secondary email match (exact)
    if (userEmail.isNotEmpty) {
      for (final e in employees) {
        if (e.secondEmail.toLowerCase().trim() == userEmail) return e;
      }
    }

    // 4. User ID linking (systemTagUserId or raw userId/user)
    if (userId.isNotEmpty) {
      for (final e in employees) {
        if (e.systemTagUserId.trim().isNotEmpty &&
            e.systemTagUserId.trim() == userId)
          return e;
        final rawUserId =
            (e.raw['userId'] ?? e.raw['user'] ?? e.raw['systemTagUserId'])
                ?.toString()
                .trim() ??
            '';
        if (rawUserId.isNotEmpty && rawUserId == userId) return e;
        if (e.raw['userId'] is Map &&
            (e.raw['userId']['_id'] ?? e.raw['userId']['id'])
                    ?.toString()
                    .trim() ==
                userId)
          return e;
        if (e.raw['user'] is Map &&
            (e.raw['user']['_id'] ?? e.raw['user']['id'])?.toString().trim() ==
                userId)
          return e;
      }
    }

    // 5. Match by employee number or code if username or email contains it
    for (final e in employees) {
      if (e.employeeNumber.isNotEmpty &&
          (username.contains(e.employeeNumber.toLowerCase()) ||
              userEmail.contains(e.employeeNumber.toLowerCase()))) {
        return e;
      }
      if (e.employeeCode.isNotEmpty &&
          (username.contains(e.employeeCode.toLowerCase()) ||
              userEmail.contains(e.employeeCode.toLowerCase()))) {
        return e;
      }
    }

    // 6. Name match: username equals employee firstName or fullNameEnglish
    if (username.isNotEmpty &&
        username.length >= 3 &&
        !username.contains('@')) {
      for (final e in employees) {
        if (e.firstName.toLowerCase().trim() == username ||
            e.fullNameEnglish.toLowerCase().trim() == username ||
            e.fullNameEnglish.toLowerCase().trim().startsWith(username)) {
          return e;
        }
      }
    }

    // 7. Email local part match (e.g. arun from arunrio702@gmail.com)
    if (userEmail.isNotEmpty) {
      final local = userEmail.split('@').first;
      for (final e in employees) {
        final f = e.firstName.toLowerCase().trim();
        if (f.isNotEmpty && f.length >= 3 && local.contains(f)) {
          return e;
        }
        final full = e.fullNameEnglish.toLowerCase().trim();
        if (full.isNotEmpty && full.length >= 3 && local.contains(full)) {
          return e;
        }
      }
    }

    // Never return employees.first! If no match is found, return null so we don't bind another user's profile.
    return null;
  }

  Future<void> _loadCompanyData({
    String? searchCountry,
    String? searchCity,
    bool silent = false,
  }) async {
    if (!silent) {
      setState(() => _loadingCompany = true);
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    final companyId = _resolveCompanyId();

    final byIdFuture = _authService.fetchCompanyById(
      companyId,
      accessToken: accessToken,
    );
    final listFuture = _authService.fetchCompanies(
      country: searchCountry,
      city: searchCity,
      accessToken: accessToken,
    );

    try {
      final results = await Future.wait([byIdFuture, listFuture]);
      if (!mounted) return;
      setState(() {
        if (results[0] != null) {
          _companyDetails = results[0] as CompanyDetails?;
        }
        if (results[1] != null) {
          _companiesList = results[1] as CompaniesListResponse?;
        }
        _loadingCompany = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCompany = false);
    }
  }

  Future<void> _loadBranchesData({String? search, bool silent = false}) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingBranches = true);
    }
    final isSearchQuery = search != null && search.trim().isNotEmpty;
    try {
      final res = await _authService.fetchBranches(
        page: 1,
        limit: 50,
        search: search,
        accessToken: accessToken,
      );

      if (!mounted) return;
      final currentQuery = _branchSearchController.text.trim();
      final isStale = isSearchQuery
          ? currentQuery != search.trim()
          : currentQuery.isNotEmpty;
      setState(() {
        if (res.success && !isStale) {
          _branchesList = res;
          if (!isSearchQuery) {
            _totalBranchesCount = res.total > 0 ? res.total : res.data.length;
            if (res.total > 0) {
              _counts = DashboardCounts(
                employees: _counts.employees,
                branches: res.total,
                departments: _counts.departments,
                positions: _counts.positions,
              );
            }
          }
        }
        _loadingBranches = false;
      });
      _onBranchesLoaded?.call();
    } catch (_) {
      if (mounted) setState(() => _loadingBranches = false);
      _onBranchesLoaded?.call();
    }
  }

  Future<void> _loadPositionsData({String? search, bool silent = false}) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingPositions = true);
    }
    final isSearchQuery = search != null && search.trim().isNotEmpty;
    try {
      final res = await _authService.fetchPositions(
        page: 1,
        limit: 50,
        search: search,
        accessToken: accessToken,
      );

      if (!mounted) return;
      final currentQuery = _positionSearchController.text.trim();
      final isStale = isSearchQuery
          ? currentQuery != search.trim()
          : currentQuery.isNotEmpty;
      setState(() {
        if (res.success && !isStale) {
          _positionsList = res;
          if (!isSearchQuery) {
            _totalPositionsCount = res.total > 0 ? res.total : res.data.length;
            if (res.total > 0) {
              _counts = DashboardCounts(
                employees: _counts.employees,
                branches: _counts.branches,
                departments: _counts.departments,
                positions: res.total,
              );
            }
          }
        }
        _loadingPositions = false;
      });
      _onPositionsLoaded?.call();
    } catch (_) {
      if (mounted) setState(() => _loadingPositions = false);
      _onPositionsLoaded?.call();
    }
  }

  Future<void> _loadDepartmentsData({
    String? search,
    bool silent = false,
  }) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingDepartments = true);
    }
    final isSearchQuery = search != null && search.trim().isNotEmpty;
    try {
      final res = await _authService.fetchDepartments(
        page: 1,
        limit: 50,
        search: search,
        accessToken: accessToken,
      );

      if (!mounted) return;
      final currentQuery = _departmentSearchController.text.trim();
      final isStale = isSearchQuery
          ? currentQuery != search.trim()
          : currentQuery.isNotEmpty;
      setState(() {
        if (res.success && !isStale) {
          _departmentsList = res;
          if (!isSearchQuery) {
            _totalDepartmentsCount = res.total > 0
                ? res.total
                : res.data.length;
            if (res.total > 0) {
              _counts = DashboardCounts(
                employees: _counts.employees,
                branches: _counts.branches,
                departments: res.total,
                positions: _counts.positions,
              );
            }
          }
        }
        _loadingDepartments = false;
      });
      _onDepartmentsLoaded?.call();
    } catch (_) {
      if (mounted) setState(() => _loadingDepartments = false);
      _onDepartmentsLoaded?.call();
    }
  }

  Future<void> _loadShiftsData({
    String? search,
    bool? isNightShift,
    bool? isRemotely,
    bool silent = false,
  }) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingShifts = true);
    }
    final isSearchQuery = search != null && search.trim().isNotEmpty;
    try {
      final res = await _authService.fetchShifts(
        page: 1,
        limit: 50,
        search: search,
        isNightShift: isNightShift,
        isRemotely: isRemotely,
        accessToken: accessToken,
      );

      if (!mounted) return;
      final currentQuery = _shiftsSearchController.text.trim();
      final isStale = isSearchQuery
          ? currentQuery != search.trim()
          : currentQuery.isNotEmpty;
      setState(() {
        if (res.success && !isStale) {
          if (res.data.isNotEmpty) {
            _shiftsList = res;
          } else if (_shiftsList == null) {
            _shiftsList = res;
          }
          if (!isSearchQuery) {
            _totalShiftsCount = res.total > 0 ? res.total : res.data.length;
          }
        }
        _loadingShifts = false;
      });
      _onShiftsLoaded?.call();
    } catch (_) {
      if (mounted) setState(() => _loadingShifts = false);
      _onShiftsLoaded?.call();
    }
  }

  Future<void> _loadMyAssetsData({bool silent = false}) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingMyAssets = true);
    }
    try {
      final service = MyAssetService(
        baseUrl: AuthService.baseUrl,
        token: accessToken,
      );
      final rows = await service.fetchMyAssignments();
      final allAssignments = rows.map(MyAssignment.fromJson).toList()
        ..sort(
          (a, b) => (b.assignedDate ?? DateTime(1900)).compareTo(
            a.assignedDate ?? DateTime(1900),
          ),
        );

      final items = await Future.wait(
        allAssignments.map((a) async {
          Map<String, dynamic>? asset = a.embeddedAsset;
          if (a.assetId.isNotEmpty) {
            try {
              final fetched = await service.fetchAssetById(a.assetId);
              if (fetched != null && fetched.isNotEmpty) {
                asset = fetched;
              }
            } catch (_) {}
          }
          return MyAssetData(assignment: a, asset: asset);
        }),
      );

      if (!mounted) return;
      setState(() {
        _myAssetsList = items;
        _loadingMyAssets = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _myAssetsList ??= const [];
          _loadingMyAssets = false;
        });
      }
    }
  }

  bool _isCurrentUserRemote() {
    if (_detailedEmployee?.shift?.isRemotely == true) return true;
    if (widget.session.shift?.isRemotely == true) return true;
    if (widget.session.user?.employee?.shift?.isRemotely == true) return true;

    final sId =
        _detailedEmployee?.shift?.id ??
        _detailedEmployee?.shiftId ??
        widget.session.shift?.id ??
        widget.session.user?.employee?.shift?.id ??
        '';
    if (sId.isNotEmpty && _shiftsList != null) {
      final matched = _shiftsList!.data.where((s) => s.id == sId).firstOrNull;
      if (matched?.isRemotely == true) return true;
    }

    final rawShift =
        widget.session.rawJson['shiftId'] ??
        widget.session.user?.employee?.raw['shiftId'] ??
        _detailedEmployee?.raw['shiftId'];
    if (rawShift is Map) {
      final isRem = rawShift['isRemotly'] ?? rawShift['isRemotely'];
      if (isRem == true || isRem?.toString().toLowerCase() == 'true') {
        return true;
      }
    }

    return false;
  }

  Future<void> _loadAttendanceData({
    String? status,
    String? fromDate,
    String? toDate,
    bool silent = false,
  }) async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) return;

    if (!silent) {
      setState(() => _loadingAttendance = true);
    }
    final companyId = _resolveCompanyId();
    final empId = _resolveEmployeeId();

    try {
      final effectiveStatus = (status != null && status != 'all')
          ? status
          : null;

      final results = await Future.wait([
        // 1. Company-wide list for Directory / Hub modal
        _authService.fetchAttendanceList(
          page: 1,
          limit: 50,
          attendanceStatus: effectiveStatus,
          fromDate: fromDate,
          toDate: toDate,
          accessToken: accessToken,
        ),
        // 2. THIS USER'S own attendance records via GET /attendance?employeeId={empId}
        if (empId.isNotEmpty)
          _authService.fetchAttendanceList(
            employeeId: empId,
            page: 1,
            limit: 10,
            accessToken: accessToken,
          )
        else
          Future.value(const AttendanceListResponse(success: false)),
        // 3. THIS USER'S analytics
        if (companyId.isNotEmpty && empId.isNotEmpty)
          _authService.fetchAttendanceAnalytics(
            companyId: companyId,
            employeeId: empId,
            attendanceStatus: effectiveStatus,
            startDate: fromDate,
            endDate: toDate,
            accessToken: accessToken,
          )
        else
          Future.value(const AttendanceAnalyticsResponse(success: false)),
      ]);

      final companyListRes = results[0] as AttendanceListResponse;
      final userListRes = results[1] as AttendanceListResponse;
      final analyticsRes = results[2] as AttendanceAnalyticsResponse;

      if (!mounted) return;
      setState(() {
        if (companyListRes.success) {
          _attendanceList = companyListRes;
        }

        final now = DateTime.now();
        final todayPrefix =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

        AttendanceRecord? todayMatch;

        // ONLY examine this user's records! If empId is empty or user has no records, todayMatch is null!
        if (empId.isNotEmpty &&
            userListRes.success &&
            userListRes.data.isNotEmpty) {
          // Priority 1: unclosed active check-in session for THIS user
          for (final item in userListRes.data) {
            final hasIn = item.checkIn.trim().isNotEmpty;
            final hasOut =
                item.checkOut != null && item.checkOut!.trim().isNotEmpty;
            if (hasIn && !hasOut) {
              todayMatch = item;
              break;
            }
          }

          // Priority 2: record matching today for THIS user
          if (todayMatch == null) {
            for (final item in userListRes.data) {
              if (item.date.startsWith(todayPrefix) ||
                  item.createdAt.startsWith(todayPrefix) ||
                  item.checkIn.startsWith(todayPrefix)) {
                todayMatch = item;
                break;
              }
            }
          }
        }

        // Must strictly belong to the logged-in user. If this user hasn't checked in, it is null!
        _todayAttendance = todayMatch;

        if (analyticsRes.success) {
          _attendanceAnalytics = analyticsRes;
        } else if (empId.isEmpty) {
          _attendanceAnalytics = null;
        }
        _loadingAttendance = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAttendance = false);
    }
  }

  Future<void> _loadDashboardCounts({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loadingCounts = true;
        _loadingCountryDistribution = true;
      });
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    final companyId = _resolveCompanyId();

    try {
      final results = await Future.wait([
        _authService.fetchDashboardCounts(accessToken: accessToken),
        _authService.fetchCountryDistribution(
          companyId: companyId,
          accessToken: accessToken,
        ),
      ]);

      if (!mounted) return;
      final freshCounts = results[0] as DashboardCounts;
      final dist = results[1] as CountryDistributionResponse?;
      setState(() {
        _counts = DashboardCounts(
          employees: freshCounts.employees ?? _counts.employees,
          branches: freshCounts.branches ?? _counts.branches,
          departments: freshCounts.departments ?? _counts.departments,
          positions: freshCounts.positions ?? _counts.positions,
        );
        if (dist != null) {
          _countryDistribution = dist;
        }
        _loadingCounts = false;
        _loadingCountryDistribution = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingCounts = false;
          _loadingCountryDistribution = false;
        });
      }
    }
  }

  Future<void> _loadProfileCompleteness({bool silent = false}) async {
    String empId = _resolveEmployeeId();
    if (empId.isEmpty &&
        _employeesList != null &&
        _employeesList!.employees.isNotEmpty) {
      final match = _findMatchingEmployee(_employeesList!.employees);
      if (match != null) {
        empId = match.id;
      }
    }
    if (empId.isEmpty) {
      if (!silent) {
        setState(() => _loadingCompleteness = false);
      }
      return;
    }

    if (!silent) {
      setState(() => _loadingCompleteness = true);
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    final companyId = _resolveCompanyId();

    try {
      final res = await _authService.fetchProfileCompleteness(
        employeeId: empId,
        companyId: companyId,
        accessToken: accessToken,
      );
      if (!mounted) return;
      if (res?.data != null) {
        setState(() {
          _profileCompleteness = res!.data;
          _loadingCompleteness = false;
        });
      } else {
        setState(() => _loadingCompleteness = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingCompleteness = false);
    }
  }

  Future<void> _loadDetailedEmployee({bool silent = false}) async {
    String empId = _resolveEmployeeId();
    if (empId.isEmpty &&
        _employeesList != null &&
        _employeesList!.employees.isNotEmpty) {
      final match = _findMatchingEmployee(_employeesList!.employees);
      if (match != null) {
        empId = match.id;
      }
    }
    if (empId.isEmpty) {
      if (widget.session.user?.employee != null) {
        setState(() {
          _detailedEmployee = widget.session.user!.employee;
          _loadingDetailedEmployee = false;
        });
      } else if (!silent) {
        setState(() => _loadingDetailedEmployee = false);
      }
      return;
    }
    if (!silent) {
      setState(() => _loadingDetailedEmployee = true);
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    await _fetchAndApplyEmployeeById(empId, accessToken);
    _loadProfileCompleteness(silent: silent);
  }

  void _openEmployeesDirectory() {
    _selectNavigationTab(0);
  }

  void _showEmployeeProfileModal(EmployeeDetails employee) {
    EmployeeProfileSheet.show(context, employee);
  }

  void _openAddEmployee() {
    if (!_accessControl.canAddEmployee) {
      final isAr = appLanguageController.isArabic;
      LiquidAlert.warning(
        context,
        title: isAr ? 'صلاحية مقيدة' : 'Access Restricted',
        message: isAr
            ? 'لا تملك الصلاحية لإضافة موظف جديد. هذه الميزة متاحة فقط لمسؤول النظام.'
            : 'You do not have permission to add new employees. This feature is restricted to Administrators.',
        isArabic: isAr,
      );
      return;
    }
    final accessToken = widget.session.tokens?.accessToken ?? '';
    final companyId = _resolveCompanyId();
    final branchId =
        _detailedEmployee?.branch?.id ??
        _detailedEmployee?.branchId ??
        (_branchesList != null && _branchesList!.data.isNotEmpty
            ? _branchesList!.data.first.id
            : '6acde2f232dd0223de4114a8');
    final departmentId =
        _detailedEmployee?.departmentInfo?.id ??
        (_departmentsList != null && _departmentsList!.data.isNotEmpty
            ? _departmentsList!.data.first.id
            : '6acde93629a2ab518ea3cc75');

    AddEmployeeScreen.show(
      context,
      authService: _authService,
      accessToken: accessToken,
      companyId: companyId,
      defaultBranchId: branchId,
      defaultDepartmentId: departmentId,
      onEmployeeAdded: (newEmp) {
        setState(() {
          if (_employeesList != null) {
            _employeesList = EmployeesListResponse(
              success: true,
              message: 'Employee added successfully',
              counts: EmployeeCounts(
                total: _employeesList!.counts.total + 1,
                active: _employeesList!.counts.active + 1,
                inactive: _employeesList!.counts.inactive,
              ),
              employees: [newEmp, ..._employeesList!.employees],
            );
          }
          _counts = DashboardCounts(
            employees: (_counts.employees ?? 0) + 1,
            branches: _counts.branches,
            departments: _counts.departments,
            positions: _counts.positions,
          );
          _directoryPage = 1;
        });
        // Instant background sync with server
        _loadDashboardCounts();
        _loadEmployeesList();
        _loadCompanyData();
        _loadProfileCompleteness();
      },
    );
  }

  String _resolveUserDisplayName({bool isArabic = false}) {
    final user = widget.session.user;
    final emp = _detailedEmployee ?? user?.employee;
    if (emp != null) {
      final name = emp.displayNameFor(isArabic: isArabic).trim();
      if (name.isNotEmpty) return name;
    }
    if (user != null && user.username.trim().isNotEmpty) {
      return user.username.trim();
    }
    return user?.email ?? '';
  }

  void _showWelcomePopup() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        Future.delayed(const Duration(milliseconds: 2200), () {
          if (dialogContext.mounted) {
            final nav = Navigator.maybeOf(dialogContext);
            if (nav != null && nav.canPop()) {
              nav.pop();
            }
          }
        });
        return ValueListenableBuilder<AppLanguage>(
          valueListenable: appLanguageController,
          builder: (context, currentLang, _) {
            final strings = AppStrings(currentLang);
            final name = _resolveUserDisplayName(isArabic: strings.isAr);
            final successSubtitle = strings.localizeSuccess(
              widget.session.message,
            );

            return Directionality(
              textDirection: strings.isAr
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: Dialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: EmporaTheme.brandGradient,
                          boxShadow: [
                            BoxShadow(
                              color: EmporaTheme.royalBlue.withValues(
                                alpha: 0.28,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        strings.helloUser(name),
                        textAlign: TextAlign.center,
                        textDirection: strings.isAr
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: EmporaTheme.font(
                          isArabic: strings.isAr,
                          isHeading: true,
                          fontSize: strings.isAr ? 22 : 23,
                          fontWeight: FontWeight.w800,
                          color: EmporaTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        successSubtitle,
                        textAlign: TextAlign.center,
                        textDirection: strings.isAr
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: EmporaTheme.font(
                          isArabic: strings.isAr,
                          fontSize: strings.isAr ? 14 : 14.5,
                          fontWeight: FontWeight.w600,
                          color: EmporaTheme.successGreen,
                        ),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: EmporaTheme.buttonGradient,
                          ),
                          child: TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              strings.continueText,
                              style: EmporaTheme.font(
                                isArabic: strings.isAr,
                                isHeading: true,
                                fontSize: strings.isAr ? 15 : 15.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showLogoutConfirmationPopup() async {
    final strings = AppStrings(appLanguageController.value);
    final userId = widget.session.user?.id ?? '';
    final accessToken = widget.session.tokens?.accessToken ?? '';
    final refreshToken = widget.session.tokens?.refreshToken ?? '';

    bool isSubmittingLogout = false;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: appLanguageController.textDirection,
              child: Dialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: EmporaTheme.errorRose.withValues(alpha: 0.10),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          color: EmporaTheme.errorRose,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        strings.logoutConfirmTitle,
                        textAlign: TextAlign.center,
                        style: EmporaTheme.font(
                          isArabic: strings.isAr,
                          isHeading: true,
                          fontSize: strings.isAr ? 20 : 21,
                          fontWeight: FontWeight.w800,
                          color: EmporaTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.logoutConfirmMessage,
                        textAlign: TextAlign.center,
                        style: EmporaTheme.font(
                          isArabic: strings.isAr,
                          fontSize: strings.isAr ? 13 : 13.5,
                          color: EmporaTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: OutlinedButton(
                                onPressed: isSubmittingLogout
                                    ? null
                                    : () =>
                                          Navigator.of(dialogContext)
                                              .pop(false),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: EmporaTheme.textSecondary,
                                  side: const BorderSide(
                                    color: EmporaTheme.borderSubtle,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(
                                  strings.cancelText,
                                  style: EmporaTheme.font(
                                    isArabic: strings.isAr,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: ElevatedButton(
                                onPressed: isSubmittingLogout
                                    ? null
                                    : () async {
                                        setDialogState(
                                          () => isSubmittingLogout = true,
                                        );
                                        String logoutMsg = '';
                                        if (userId.isNotEmpty) {
                                          try {
                                            final res = await _authService
                                                .logoutAll(
                                                  userId: userId,
                                                  accessToken: accessToken,
                                                  refreshToken: refreshToken,
                                                );
                                            logoutMsg = res.message;
                                          } catch (_) {}
                                        }
                                        if (dialogContext.mounted) {
                                          Navigator.of(dialogContext).pop(true);
                                        }
                                        if (mounted) {
                                          final currentStrings = AppStrings(
                                            appLanguageController.value,
                                          );
                                          final isAr = currentStrings.isAr;
                                          final displayMsg = isAr
                                              ? 'تم تسجيل الخروج من جميع الجلسات بنجاح'
                                              : (logoutMsg.trim().isNotEmpty
                                                    ? logoutMsg.trim()
                                                    : 'All user sessions have been logged out successfully');
                                          ScaffoldMessenger.of(
                                            this.context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                displayMsg,
                                                textAlign: isAr
                                                    ? TextAlign.right
                                                    : TextAlign.left,
                                                textDirection: isAr
                                                    ? TextDirection.rtl
                                                    : TextDirection.ltr,
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                              backgroundColor: const Color(
                                                0xFF0F172A,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: EmporaTheme.errorRose,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: isSubmittingLogout
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : Text(
                                        strings.confirmLogoutText,
                                        style: EmporaTheme.font(
                                          isArabic: strings.isAr,
                                          isHeading: true,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed == true && mounted) {
      AttendanceManagementScreen.clearCache();
      widget.onLogout();
    }
  }

  String _formatDate(String iso) {
    if (iso.isEmpty) return '';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
  }

  String _formatTime(String iso) {
    if (iso.isEmpty) return '—';
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    final local = parsed.toLocal();
    final hour = local.hour;
    final min = local.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '${displayHour.toString().padLeft(2, '0')}:$min $period';
  }

  String _loc(String text, bool isAr) {
    if (text.trim().isEmpty) return '';
    final trimmed = text.trim();

    final coordMatch = RegExp(r'(-?\d+\.\d+)\s*[, ]\s*(-?\d+\.\d+)')
        .firstMatch(trimmed);
    if (coordMatch != null) {
      return EmployeeProfileSheet.formatLocationAddress(
        trimmed,
        isArabic: isAr,
      );
    }

    const enToAr = {
      'active': 'نشط',
      'inactive': 'غير نشط',
      'full-time': 'دوام كامل',
      'fulltime': 'دوام كامل',
      'part-time': 'دوام جزئي',
      'permanent': 'دائم',
      'contract': 'عقد مؤقت',
      'probation': 'تحت التجربة',
      'male': 'ذكر',
      'female': 'أنثى',
      'married': 'متزوج',
      'single': 'أعزب',
      'sudan': 'سوداني',
      'sudanese': 'سوداني',
      'saudi arabia': 'المملكة العربية السعودية',
      'saudi arabic': 'المملكة العربية السعودية',
      'saudi': 'سعودي',
      'egypt': 'مصر',
      'islam': 'الإسلام',
      'muslim': 'الإسلام',
      'al qassim': 'القصيم',
      'unaizah': 'عنيزة',
      'al qassim - unaizah': 'القصيم - عنيزة',
      'al qassim – unaizah': 'القصيم - عنيزة',
      'it': 'تقنية المعلومات',
      'information technology': 'تقنية المعلومات',
      'management': 'الإدارة',
      'administration': 'الإدارة',
      'technical support': 'الدعم الفني',
      'technical support manager': 'مدير الدعم الفني',
      'technical support staff': 'فريق الدعم الفني',
      'it department manager': 'مدير قسم تقنية المعلومات',
      'software developer': 'مطور برامج',
      'developer': 'مطور',
      'programmer': 'مبرمج',
      'riad judai': 'رياض جضيع',
      'arun': 'أرون',
      'human resources': 'الموارد البشرية',
      'hr': 'الموارد البشرية',
      'finance': 'المالية',
      'marketing': 'التسويق',
      'sales': 'المبيعات',
      'operations': 'العمليات',
      'grade 7': 'المرتبة السابعة',
      'brother': 'أخي',
      'father': 'أب',
      'mother': 'أم',
      'sister': 'أخت',
      'alinma bank': 'بنك الإنماء',
      'alinma': 'بنك الإنماء',
      'al rajhi bank': 'مصرف الراجحي',
      'tawuniya': 'شركة التعاونية للتأمين',
      'tawuniya insurance': 'شركة التعاونية للتأمين',
      'night shift': 'الوردية الليلية',
      'morning shift': 'الوردية الصباحية',
      'day shift': 'الوردية النهارية',
      'fit and healthy': 'سليم ومعافى ولله الحمد',
      'fit & healthy': 'سليم ومعافى ولله الحمد',
      'no known allergies': 'لا يوجد تحسس',
      'none': 'لا يوجد',
      'housing': 'سكن',
      'housing allowance': 'سكن',
      'transportation': 'مواصلات',
      'transportation allowance': 'مواصلات',
      'entertainment': 'ترفيه',
      'entertainment & wellness': 'ترفيه',
      'entertainment allowance': 'ترفيه',
      'food': 'إعاشة',
      'saturday': 'السبت',
      'sunday': 'الأحد',
      'monday': 'الاثنين',
      'tuesday': 'الثلاثاء',
      'wednesday': 'الأربعاء',
      'thursday': 'الخميس',
      'friday': 'الجمعة',
      'saturday – thursday': 'السبت – الخميس',
      'saturday - thursday': 'السبت – الخميس',
      'sunday – thursday': 'الأحد – الخميس',
      'sunday - thursday': 'الأحد – الخميس',
      '9:00 am – 6:00 pm': 'من 9:00 ص إلى 6:00 م',
      '9:00 am - 6:00 pm': 'من 9:00 ص إلى 6:00 م',
      'sar': 'ر.س',
      'unaizah branch': 'فرع عنيزة',
      'tracking maps for information technology':
          'خرائط التتبع لتقنية المعلومات',
      'tracking maps': 'خرائط التتبع',
      'abdulrahman emad': 'عبد الرحمن عماد',
      'mohammed emad omer': 'محمد عماد عمر',
      'mohammed emad': 'محمد عماد',
    };

    const arToEn = {
      'نشط': 'Active',
      'غير نشط': 'Inactive',
      'دوام كامل': 'Full-Time',
      'دوام جزئي': 'Part-Time',
      'دائم': 'Permanent',
      'عقد دائم': 'Permanent',
      'عقد مؤقت': 'Contract',
      'تحت التجربة': 'Probation',
      'ذكر': 'Male',
      'أنثى': 'Female',
      'متزوج': 'Married',
      'أعزب': 'Single',
      'مصر': 'Egypt',
      'سودان': 'Sudan',
      'سوداني': 'Sudanese',
      'المملكة العربية السعودية': 'Saudi Arabia',
      'السعودية': 'Saudi Arabia',
      'سعودي': 'Saudi',
      'الإسلام': 'Islam',
      'إسلام': 'Islam',
      'القصيم': 'Al Qassim',
      'عنيزة': 'Unaizah',
      'القصيم - عنيزة': 'Al Qassim - Unaizah',
      'القصيم – عنيزة': 'Al Qassim - Unaizah',
      'تقنية المعلومات': 'Information Technology',
      'الموارد البشرية': 'Human Resources',
      'المالية': 'Finance',
      'التسويق': 'Marketing',
      'المبيعات': 'Sales',
      'العمليات': 'Operations',
      'الإدارة': 'Management',
      'الادارة': 'Management',
      'إدارة': 'Management',
      'ادارة': 'Management',
      'الدعم الفني': 'Technical Support',
      'دعم فني': 'Technical Support',
      'مدير الدعم الفني': 'Technical Support Manager',
      'فريق الدعم الفني': 'Technical Support Staff',
      'مدير قسم تقنية المعلومات': 'IT Department Manager',
      'رياض جضيع': 'Riad Judai',
      'رياض': 'Riad',
      'أرون': 'Arun',
      'المرتبة السابعة': 'Grade 7',
      'مطور برامج': 'Software Developer',
      'مطور': 'Developer',
      'مبرمج': 'Programmer',
      'من 9 ل6': '9:00 AM – 6:00 PM',
      'من 9:00 ص إلى 6:00 م': '9:00 AM – 6:00 PM',
      'السبت للخميس': 'Saturday – Thursday',
      'السبت – الخميس': 'Saturday – Thursday',
      'السبت - الخميس': 'Saturday – Thursday',
      'الأحد – الخميس': 'Sunday – Thursday',
      'سكن': 'Housing Allowance',
      'مواصلات': 'Transportation',
      'ترفيه': 'Entertainment & Wellness',
      'إعاشة': 'Food Allowance',
      'اخي': 'Brother',
      'أخي': 'Brother',
      'اب': 'Father',
      'أب': 'Father',
      'ام': 'Mother',
      'أم': 'Mother',
      'اخت': 'Sister',
      'أخت': 'Sister',
      'بنك الإنماء': 'Alinma Bank',
      'مصرف الراجحي': 'Al Rajhi Bank',
      'التعاونية': 'Tawuniya Insurance',
      'شركة التعاونية للتأمين': 'Tawuniya Insurance',
      'وردية ليلية': 'Night Shift',
      'الوردية الليلية': 'Night Shift',
      'وردية صباحية': 'Morning Shift',
      'الوردية الصباحية': 'Morning Shift',
      'السبت': 'Saturday',
      'الأحد': 'Sunday',
      'الاثنين': 'Monday',
      'الثلاثاء': 'Tuesday',
      'الأربعاء': 'Wednesday',
      'الخميس': 'Thursday',
      'الجمعة': 'Friday',
      'سليم معافاة ولله الحمد': 'Fit & Healthy',
      'سليم ومعافى ولله الحمد': 'Fit & Healthy',
      'لا يوجد تحسس': 'No known allergies',
      'لا يوجد': 'None',
      'عبد الرحمن عماد': 'Abdulrahman Emad',
      'فرع عنيزة': 'Unaizah Branch',
      'خرائط التتبع لتقنية المعلومات':
          'Tracking Maps for Information Technology',
      'خرائط التتبع': 'Tracking Maps',
      'محمد عماد عمر': 'Mohammed Emad Omer',
      'محمد عماد': 'Mohammed Emad',
      'ر.س': 'SAR',
    };

    final lower = trimmed.toLowerCase();
    if (isAr) {
      if (enToAr.containsKey(lower)) {
        return enToAr[lower]!;
      }
      return trimmed;
    } else {
      if (lower == 'it') return 'Information Technology';
      if (lower == 'saudi arabic') return 'Saudi Arabia';
      if (lower == 'full-time' || lower == 'fulltime') return 'Full-Time';
      if (lower == 'part-time') return 'Part-Time';
      if (arToEn.containsKey(trimmed)) {
        return arToEn[trimmed]!;
      }
      if (arToEn.containsKey(lower)) {
        return arToEn[lower]!;
      }
      final norm = trimmed
          .replaceAll('أ', 'ا')
          .replaceAll('إ', 'ا')
          .replaceAll('آ', 'ا');
      for (final entry in arToEn.entries) {
        final keyNorm = entry.key
            .replaceAll('أ', 'ا')
            .replaceAll('إ', 'ا')
            .replaceAll('آ', 'ا');
        if (keyNorm == norm) return entry.value;
      }
      return trimmed;
    }
  }

  Widget _buildCategoryFilterPill({
    required String label,
    required bool isSelected,
    required bool isArabic,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : Colors.white,
          border: isSelected
              ? Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                  width: 1.1,
                )
              : Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ] else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isArabic,
            isHeading: true,
            fontSize: isArabic ? 13.5 : 13,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session.user;
    final emp = _detailedEmployee ?? user?.employee;
    final company = _companyDetails ?? emp?.company;
    final contract = emp?.contract;
    final posInfo = emp?.positionInfo;
    final branch = emp?.branch ?? widget.session.branch;
    final shift = emp?.shift ?? widget.session.shift;

    final statusBadge = (emp?.employmentStatus.isNotEmpty == true)
        ? emp!.employmentStatus
        : (user?.status ?? '');

    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, currentLang, _) {
        final strings = AppStrings(currentLang);
        final isAr = strings.isAr;
        final displayName = _resolveUserDisplayName(isArabic: isAr);

        final avatarInitial = displayName.trim().isNotEmpty
            ? displayName.trim()[0].toUpperCase()
            : '';

        String roleJobTitle = '';
        if (emp != null) {
          if (isAr) {
            if (emp.positionInfo?.titleArabic.isNotEmpty == true) {
              roleJobTitle = emp.positionInfo!.titleArabic;
            } else {
              roleJobTitle = _loc(
                emp.position.isNotEmpty ? emp.position : emp.jobTitle,
                true,
              );
            }
          } else {
            if (emp.positionInfo?.titleEnglish.isNotEmpty == true) {
              roleJobTitle = emp.positionInfo!.titleEnglish;
            } else {
              roleJobTitle = _loc(
                emp.jobTitle.isNotEmpty ? emp.jobTitle : emp.position,
                false,
              );
            }
          }
        }

        String roleDept = '';
        if (emp != null && emp.department.isNotEmpty) {
          if (isAr) {
            if (emp.departmentInfo?.departmentNameArabic.isNotEmpty == true) {
              roleDept = emp.departmentInfo!.departmentNameArabic;
            } else {
              roleDept = _loc(emp.department, true);
            }
          } else {
            if (emp.departmentInfo?.departmentNameEnglish.isNotEmpty == true) {
              roleDept = emp.departmentInfo!.departmentNameEnglish;
            } else {
              roleDept = _loc(emp.department, false);
            }
          }
        }

        final roleSubtitleParts = <String>[];
        final roleNameDisplay = _accessControl.roleDisplayName(isAr);
        // Primary title must be the logged-in employee's actual position/job title from the API
        if (roleJobTitle.isNotEmpty) {
          roleSubtitleParts.add(roleJobTitle);
        } else if (roleNameDisplay.isNotEmpty) {
          // Fall back to administrative role only if no specific job position exists
          roleSubtitleParts.add(roleNameDisplay);
        }
        if (roleDept.isNotEmpty) {
          final jNorm = roleJobTitle.toLowerCase().replaceAll(
            RegExp(r'[^a-z0-9\u0600-\u06FF]'),
            '',
          );
          final dNorm = roleDept.toLowerCase().replaceAll(
            RegExp(r'[^a-z0-9\u0600-\u06FF]'),
            '',
          );
          if (roleSubtitleParts.isEmpty ||
              (jNorm.isNotEmpty &&
                  dNorm.isNotEmpty &&
                  !jNorm.contains(dNorm) &&
                  !dNorm.contains(jNorm))) {
            roleSubtitleParts.add(roleDept);
          }
        }

        final categoryTabs = <String>[
          isAr ? 'الكل' : 'All Details',
          isAr ? 'العمل والوظيفة' : 'Work & Position',
          isAr ? 'عقد العمل' : 'Contract',
          isAr ? 'بيانات المنشأة' : 'Company',
          isAr ? 'الفرع والدوام' : 'Branch & Shift',
          isAr ? 'المالية والوثائق' : 'Finance & Docs',
          isAr ? 'البيانات الشخصية' : 'Personal',
        ];

        final showWorkAndPos = _selectedTabIndex == 0 || _selectedTabIndex == 1;
        final showContract = _selectedTabIndex == 0 || _selectedTabIndex == 2;
        final showCompany = _selectedTabIndex == 0 || _selectedTabIndex == 3;
        final showBranchAndShift =
            _selectedTabIndex == 0 || _selectedTabIndex == 4;
        final showFinanceAndDocs =
            _selectedTabIndex == 0 || _selectedTabIndex == 5;
        final showPersonal = _selectedTabIndex == 0 || _selectedTabIndex == 6;

        return Directionality(
          textDirection: appLanguageController.textDirection,
          child: Theme(
            data: EmporaTheme.themeFor(isArabic: isAr),
            child: Scaffold(
              /*// backgroundColor: const Color(0xFFF8FAFC),
              backgroundColor: Colors.transparent,
              body: Container(
                decoration: const BoxDecoration(
                  gradient: EmporaTheme.bgSurface2,
                ),*/
              backgroundColor: const Color(0xFFF8FAFC), //homebg

              body: SafeArea(
                child: _buildActivePage(
                  strings: strings,
                  isAr: isAr,
                  emp: emp,
                  user: user,
                  company: company,
                  contract: contract,
                  posInfo: posInfo,
                  branch: branch,
                  shift: shift,
                  statusBadge: statusBadge,
                  displayName: displayName,
                  avatarInitial: avatarInitial,
                  roleSubtitleParts: roleSubtitleParts,
                  categoryTabs: categoryTabs,
                  showWorkAndPos: showWorkAndPos,
                  showContract: showContract,
                  showCompany: showCompany,
                  showBranchAndShift: showBranchAndShift,
                  showFinanceAndDocs: showFinanceAndDocs,
                  showPersonal: showPersonal,
                ),
              ),
              bottomNavigationBar: _buildLiquidBottomNavigationBar(
                strings,
                isAr,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActivePage({
    required AppStrings strings,
    required bool isAr,
    required EmployeeDetails? emp,
    required AuthUser? user,
    required CompanyDetails? company,
    required ContractDetails? contract,
    required PositionInfo? posInfo,
    required BranchDetails? branch,
    required ShiftDetails? shift,
    required String statusBadge,
    required String displayName,
    required String avatarInitial,
    required List<String> roleSubtitleParts,
    required List<String> categoryTabs,
    required bool showWorkAndPos,
    required bool showContract,
    required bool showCompany,
    required bool showBranchAndShift,
    required bool showFinanceAndDocs,
    required bool showPersonal,
  }) {
    switch (_selectedNavIndex) {
      case 0:
        return _buildDirectoryPage(strings, isAr);
      case 1:
        return _buildCompanyPage(
          strings: strings,
          isAr: isAr,
          emp: emp,
          company: company,
          shift: shift,
          branch: branch,
          contract: contract,
          posInfo: posInfo,
        );
      case 3:
      case 5:
        return LeaveManagementScreen(
          session: widget.session,
          currentEmployee: _detailedEmployee ?? emp,
          onBack: () => setState(() => _selectedNavIndex = 2),
        );
      case 4:
        return _buildProfilePage(
          strings: strings,
          isAr: isAr,
          emp: emp,
          user: user,
          displayName: displayName,
          avatarInitial: avatarInitial,
          statusBadge: statusBadge,
        );
      case 2:
      default:
        return _buildDashboardView(
          strings: strings,
          isAr: isAr,
          emp: emp,
          user: user,
          company: company,
          contract: contract,
          posInfo: posInfo,
          branch: branch,
          shift: shift,
          statusBadge: statusBadge,
          displayName: displayName,
          avatarInitial: avatarInitial,
          roleSubtitleParts: roleSubtitleParts,
          categoryTabs: categoryTabs,
          showWorkAndPos: showWorkAndPos,
          showContract: showContract,
          showCompany: showCompany,
          showBranchAndShift: showBranchAndShift,
          showFinanceAndDocs: showFinanceAndDocs,
          showPersonal: showPersonal,
        );
    }
  }

  Widget _buildDashboardView({
    required AppStrings strings,
    required bool isAr,
    required EmployeeDetails? emp,
    required AuthUser? user,
    required CompanyDetails? company,
    required ContractDetails? contract,
    required PositionInfo? posInfo,
    required BranchDetails? branch,
    required ShiftDetails? shift,
    required String statusBadge,
    required String displayName,
    required String avatarInitial,
    required List<String> roleSubtitleParts,
    required List<String> categoryTabs,
    required bool showWorkAndPos,
    required bool showContract,
    required bool showCompany,
    required bool showBranchAndShift,
    required bool showFinanceAndDocs,
    required bool showPersonal,
  }) {
    return RefreshIndicator(
      onRefresh: _loadDashboardCounts,
      color: EmporaTheme.royalBlue,
      child: CustomScrollView(
        controller: _dashboardScrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          // ── Top Bar with Exact Logo, Language Flag Selector & Logout Popup Trigger
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD4AF37)
                              .withValues(alpha: 0.20),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/jcop360_app_icon.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'JCOP',
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              color: const Color(0xFF07152B),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '360',
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              color: const Color(0xFFD4AF37),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              gradient: EmporaTheme.goldGradient,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'HR',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  LanguageFlagButton(controller: appLanguageController),
                  const SizedBox(width: 8),
                  _buildNotificationBellButton(),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: _showLogoutConfirmationPopup,
                    style: IconButton.styleFrom(
                      backgroundColor: EmporaTheme.errorRose.withValues(
                        alpha: 0.10,
                      ),
                      foregroundColor: EmporaTheme.errorRose,
                    ),
                    tooltip: strings.signOut,
                    icon: const Icon(Icons.logout_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),

          // ── Hero Employee Executive Card (100% Credit-Card ID Aesthetic)
          if (user != null || emp != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: Builder(
                  builder: (context) {
                    final empIdText =
                        (emp?.employeeNumber.isNotEmpty == true
                                ? emp!.employeeNumber
                                : (emp?.employeeCode ?? ''))
                            .trim()
                            .toUpperCase();
                    final emailText =
                        (user?.email.isNotEmpty == true
                                ? user!.email
                                : (emp?.email ?? ''))
                            .trim();
                    final roleLabelText = _accessControl
                        .roleBadgeLabel(isAr)
                        .toUpperCase();

                    // Format employment type cleanly (e.g. "full_time" -> "Full-Time")
                    String employmentTypeText = '';
                    if (emp != null && emp.employmentType.trim().isNotEmpty) {
                      if (isAr) {
                        employmentTypeText = _loc(emp.employmentType, true);
                      } else {
                        final rawType = emp.employmentType.trim();
                        final parts = rawType
                            .replaceAll('_', '-')
                            .split(RegExp(r'[-\s]+'))
                            .where((p) => p.isNotEmpty)
                            .map(
                              (p) =>
                                  '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}',
                            )
                            .toList();
                        employmentTypeText = parts.isNotEmpty
                            ? parts.join('-')
                            : rawType;
                      }
                    }

                    // Format role subtitle across up to 2 lines: "Position •\nDepartment"
                    final String subtitleText = roleSubtitleParts.length >= 2
                        ? '${roleSubtitleParts[0]} •\n${roleSubtitleParts.sublist(1).join(' • ')}'
                        : roleSubtitleParts.join(' • ');

                    final TextStyle monoBase = isAr
                        ? GoogleFonts.cairo()
                        : GoogleFonts.jetBrainsMono();

                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFD4AF37)
                              .withValues(alpha: 0.55),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF040E1E)
                                .withValues(alpha: 0.42),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                          BoxShadow(
                            color: const Color(0xFFD4AF37)
                                .withValues(alpha: 0.14),
                            blurRadius: 14,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22.7),
                        child: CustomPaint(
                          painter: _DashboardHeroCardPainter(isArabic: isAr),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // ── TOP ROW: Circular Logo + Verified Badge + Name (Left) | Role Label (Right)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Container(
                                          width: 52,
                                          height: 52,
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white,
                                            border: Border.all(
                                              color: const Color(0xFFE5C77E),
                                              width: 1.5,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.28,
                                                ),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: ClipOval(
                                            child:
                                                (company?.logo.isNotEmpty ==
                                                        true &&
                                                    company!.logo.startsWith(
                                                      'http',
                                                    ))
                                                ? Image.network(
                                                    company.logo,
                                                    fit: BoxFit.contain,
                                                    errorBuilder:
                                                        (
                                                          _,
                                                          __,
                                                          ___,
                                                        ) => Image.asset(
                                                          'assets/images/trackingmaps_logo.png',
                                                          fit: BoxFit.contain,
                                                        ),
                                                  )
                                                : Image.asset(
                                                    'assets/images/trackingmaps_logo.png',
                                                    fit: BoxFit.contain,
                                                  ),
                                          ),
                                        ),
                                        Positioned(
                                          bottom: -1,
                                          right: isAr ? null : -1,
                                          left: isAr ? -1 : null,
                                          child: Container(
                                            width: 18,
                                            height: 18,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Colors.white,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.30),
                                                  blurRadius: 4,
                                                  offset: const Offset(0, 1),
                                                ),
                                              ],
                                            ),
                                            child: const Center(
                                              child: Icon(
                                                Icons.verified_rounded,
                                                size: 16.5,
                                                color: Color(0xFF10B981),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: monoBase.copyWith(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                          letterSpacing: isAr ? 0.0 : 1.4,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      roleLabelText,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        isHeading: true,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: isAr ? 0.0 : 2.4,
                                        color: const Color(0xFFE0C47E),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 18),

                                // ── MIDDLE ROW: Gold EMV Chip + ID / EMP-60 + Contactless NFC Waves
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 50,
                                      height: 37,
                                      child: CustomPaint(
                                        painter: _EmvSmartChipPainter(),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isAr ? 'الرقم' : 'ID',
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            isHeading: true,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: isAr ? 0.0 : 1.8,
                                            color: const Color(0xFF8DA2BE),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          empIdText.isNotEmpty
                                              ? empIdText
                                              : '—',
                                          style: monoBase.copyWith(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: isAr ? 0.5 : 2.8,
                                            color: const Color(0xFFF3E7C3),
                                            height: 1.1,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 14),
                                    Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Transform.flip(
                                        flipX: isAr,
                                        child: const SizedBox(
                                          width: 18,
                                          height: 22,
                                          child: CustomPaint(
                                            painter: _ContactlessWavesPainter(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 22),

                                // ── BOTTOM ROW: Position • Dept + Email (Left) | TYPE + Full-Time (Right)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (subtitleText.isNotEmpty)
                                            Text(
                                              subtitleText,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: monoBase.copyWith(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: const Color(0xFFF1F5F9),
                                                height: 1.35,
                                              ),
                                            ),
                                          if (emailText.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              emailText,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.jetBrainsMono(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w400,
                                                color: const Color(0xFF96A9C2),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (employmentTypeText.isNotEmpty) ...[
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            isAr ? 'النوع' : 'TYPE',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isHeading: true,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: isAr ? 0.0 : 1.8,
                                              color: const Color(0xFF8DA2BE),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            employmentTypeText,
                                            style: monoBase.copyWith(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: isAr ? 0.0 : 0.4,
                                              color: const Color(0xFFF8FAFC),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          // ── Highlighted Quick Check-In / Check-Out Action Card (Top of Dashboard)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _buildAttendancePunchCard(strings: strings, isAr: isAr),
            ),
          ),
          // ── Organization Live KPI Counts Grid (count-employees, count-branches, count-departments, count-positions)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: EmporaTheme.brandGradient,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.overviewTitle,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: isAr ? 16 : 16.5,
                            fontWeight: FontWeight.w800,
                            color: EmporaTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (_accessControl.canAddEmployee)
                        InkWell(
                          onTap: _openAddEmployee,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              gradient: EmporaTheme.brandGradient,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: EmporaTheme.royalBlue.withValues(
                                    alpha: 0.25,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  strings.navAddEmployee,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: _openEmployeesDirectory,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: EmporaTheme.royalBlue.withValues(
                              alpha: 0.08,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.people_alt_rounded,
                                size: 13,
                                color: EmporaTheme.royalBlue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                strings.viewDirectory,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  isHeading: true,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: EmporaTheme.royalBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: _loadingCounts
                            ? null
                            : () {
                                _loadDashboardCounts();
                                _loadDetailedEmployee();
                              },
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          size: 19,
                          color: EmporaTheme.royalBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.52,
                    children: [
                      _KpiCountCard(
                        label: strings.employeesCountLabel,
                        count: _counts.employees,
                        isLoading: _loadingCounts,
                        icon: Icons.people_alt_rounded,
                        color: EmporaTheme.magentaViolet,
                        isArabic: isAr,
                        onTap: _openEmployeesDirectory,
                      ),
                      _KpiCountCard(
                        label: strings.branchesCountLabel,
                        count:
                            (_branchesList != null &&
                                _branchesList!.success &&
                                _branchesList!.total > 0)
                            ? _branchesList!.total
                            : _counts.branches,
                        isLoading: _loadingCounts,
                        icon: Icons.storefront_rounded,
                        color: EmporaTheme.electricPurple,
                        isArabic: isAr,
                        onTap: _openBranchesCatalog,
                      ),
                      _KpiCountCard(
                        label: strings.departmentsCountLabel,
                        count:
                            (_departmentsList != null &&
                                _departmentsList!.success &&
                                _departmentsList!.total > 0)
                            ? _departmentsList!.total
                            : _counts.departments,
                        isLoading: _loadingCounts,
                        icon: Icons.account_tree_rounded,
                        color: EmporaTheme.royalBlue,
                        isArabic: isAr,
                        onTap: _openDepartmentsCatalog,
                      ),
                      _KpiCountCard(
                        label: strings.positionsCountLabel,
                        count:
                            (_positionsList != null &&
                                _positionsList!.success &&
                                _positionsList!.total > 0)
                            ? _positionsList!.total
                            : _counts.positions,
                        isLoading: _loadingCounts,
                        icon: Icons.work_history_rounded,
                        color: EmporaTheme.luminousCyan,
                        isArabic: isAr,
                        onTap: _openPositionsCatalog,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 5th KPI Count Card: Work Shifts
                  _buildShiftsKpiBanner(strings: strings, isAr: isAr),
                  const SizedBox(height: 12),
                  // Loan Management Quick Access Card
                  InkWell(
                    onTap: _openLoansPage,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFF0F766E)
                              .withValues(alpha: 0.25),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF0F766E)
                                .withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F766E)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.account_balance_wallet_rounded,
                              color: Color.fromARGB(255, 4, 14, 59),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr ? 'إدارة القروض' : 'Loan Management',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isAr
                                      ? 'تقديم طلبات القروض ومتابعة الموافقات والأقساط'
                                      : 'Apply for loans, review approvals & track installments',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isAr
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            color: const Color(0xFF0F766E),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Workforce Country Distribution Card (Dynamic Live API) — commented out as requested
          // SliverToBoxAdapter(
          //   child: Padding(
          //     padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          //     child: _buildCountryDistributionCard(
          //       dist: _countryDistribution,
          //       isLoading: _loadingCountryDistribution,
          //       isAr: isAr,
          //       strings: strings,
          //     ),
          //   ),
          // ),

          // ── Category Filter Pills
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: categoryTabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  return _buildCategoryFilterPill(
                    label: categoryTabs[index],
                    isSelected: _selectedTabIndex == index,
                    isArabic: isAr,
                    onTap: () => setState(() => _selectedTabIndex = index),
                  );
                },
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 16)),

          // ── Stunning Executive Employee Details Sections (All Login Details, Zero JWT Section!)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  // 1. Work & Organization Bento Card
                  if (showWorkAndPos && emp != null) ...[
                    _ExecutiveSectionCard(
                      title: strings.workSectionTitle,
                      icon: Icons.business_center_rounded,
                      accent: EmporaTheme.electricPurple,
                      trailingBadge: emp.employeeNumber,
                      isArabic: isAr,
                      child: Column(
                        children: [
                          _TileGrid(
                            isArabic: isAr,
                            accent: EmporaTheme.electricPurple,
                            items: [
                              _DetailItem(
                                icon: Icons.engineering_outlined,
                                label: isAr ? 'المسمى الوظيفي' : 'Job Title',
                                value: isAr
                                    ? (emp
                                                  .positionInfo
                                                  ?.titleArabic
                                                  .isNotEmpty ==
                                              true
                                          ? emp.positionInfo!.titleArabic
                                          : _loc(
                                              emp.jobTitle.isNotEmpty
                                                  ? emp.jobTitle
                                                  : emp.position,
                                              true,
                                            ))
                                    : (emp
                                                  .positionInfo
                                                  ?.titleEnglish
                                                  .isNotEmpty ==
                                              true
                                          ? emp.positionInfo!.titleEnglish
                                          : _loc(
                                              emp.jobTitle.isNotEmpty
                                                  ? emp.jobTitle
                                                  : emp.position,
                                              false,
                                            )),
                              ),
                              _DetailItem(
                                icon: Icons.work_outline_rounded,
                                label: isAr ? 'المنصب' : 'Position',
                                value: isAr
                                    ? (emp
                                                  .positionInfo
                                                  ?.titleArabic
                                                  .isNotEmpty ==
                                              true
                                          ? emp.positionInfo!.titleArabic
                                          : _loc(
                                              emp.position.isNotEmpty
                                                  ? emp.position
                                                  : emp.jobTitle,
                                              true,
                                            ))
                                    : (emp
                                                  .positionInfo
                                                  ?.titleEnglish
                                                  .isNotEmpty ==
                                              true
                                          ? emp.positionInfo!.titleEnglish
                                          : _loc(
                                              emp.position.isNotEmpty
                                                  ? emp.position
                                                  : emp.jobTitle,
                                              false,
                                            )),
                              ),
                              _DetailItem(
                                icon: Icons.domain_rounded,
                                label: isAr ? 'القسم' : 'Department',
                                value: isAr
                                    ? (emp
                                                  .departmentInfo
                                                  ?.departmentNameArabic
                                                  .isNotEmpty ==
                                              true
                                          ? emp
                                                .departmentInfo!
                                                .departmentNameArabic
                                          : _loc(emp.department, true))
                                    : (emp
                                                  .departmentInfo
                                                  ?.departmentNameEnglish
                                                  .isNotEmpty ==
                                              true
                                          ? emp
                                                .departmentInfo!
                                                .departmentNameEnglish
                                          : _loc(emp.department, false)),
                              ),
                              _DetailItem(
                                icon: Icons.badge_outlined,
                                label: isAr ? 'نوع التوظيف' : 'Employment Type',
                                value: _loc(emp.employmentType, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.access_time_rounded,
                                label: isAr ? 'أوقات العمل' : 'Work Timing',
                                value: _loc(emp.workTiming, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.date_range_rounded,
                                label: isAr ? 'أيام العمل' : 'Work Week',
                                value: _loc(emp.workWeek, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.meeting_room_outlined,
                                label: isAr ? 'المكتب' : 'Office',
                                value: isAr
                                    ? (emp
                                                  .branch
                                                  ?.branchNameArabic
                                                  .isNotEmpty ==
                                              true
                                          ? emp.branch!.branchNameArabic
                                          : _loc(emp.office, true))
                                    : (emp
                                                  .branch
                                                  ?.branchNameEnglish
                                                  .isNotEmpty ==
                                              true
                                          ? emp.branch!.branchNameEnglish
                                          : _loc(emp.office, false)),
                              ),
                              _DetailItem(
                                icon: Icons.event_available_rounded,
                                label: isAr ? 'تاريخ المباشرة' : 'Joining Date',
                                value: _formatDate(emp.joiningDate),
                              ),
                              _DetailItem(
                                icon: Icons.hourglass_bottom_rounded,
                                label: isAr ? 'نهاية التجربة' : 'Probation End',
                                value: _formatDate(emp.probationEnd),
                              ),
                              _DetailItem(
                                icon: Icons.tag_rounded,
                                label: isAr ? 'معرف النظام' : 'System Tag ID',
                                value: emp.systemTagUserId,
                              ),
                            ],
                          ),
                          if (emp.bio.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.info_outline_rounded,
                              label: isAr ? 'نبذة' : 'Bio',
                              value: _loc(emp.bio, isAr),
                              accent: EmporaTheme.royalBlue,
                              isArabic: isAr,
                            ),
                          ],
                          if (emp.reportsTo.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.supervisor_account_rounded,
                              label: isAr ? 'المدير المباشر' : 'Reports To',
                              value: _loc(emp.reportsTo, isAr),
                              accent: EmporaTheme.electricPurple,
                              isArabic: isAr,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 2. Position & Job Specification Card
                  if (showWorkAndPos &&
                      (posInfo != null || emp?.positionInfo != null)) ...[
                    () {
                      final pos = posInfo ?? emp!.positionInfo!;
                      return _ExecutiveSectionCard(
                        title: strings.positionSectionTitle,
                        icon: Icons.psychology_alt_rounded,
                        accent: EmporaTheme.magentaViolet,
                        trailingBadge: pos.positionCode.isNotEmpty
                            ? pos.positionCode
                            : null,
                        isArabic: isAr,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _TileGrid(
                              isArabic: isAr,
                              accent: EmporaTheme.magentaViolet,
                              items: [
                                _DetailItem(
                                  icon: Icons.qr_code_rounded,
                                  label: strings.codeLabel,
                                  value: pos.positionCode,
                                ),
                                _DetailItem(
                                  icon: Icons.work_outline_rounded,
                                  label: isAr ? 'المسمى الوظيفي' : 'Job Title',
                                  value: isAr
                                      ? (pos.titleArabic.isNotEmpty
                                            ? pos.titleArabic
                                            : _loc(pos.titleEnglish, true))
                                      : (pos.titleEnglish.isNotEmpty
                                            ? pos.titleEnglish
                                            : _loc(pos.titleArabic, false)),
                                ),
                                _DetailItem(
                                  icon: Icons.grade_rounded,
                                  label: strings.jobGrade,
                                  value: _loc(pos.grade, isAr),
                                ),
                                // Salary details commented out as requested
                                // _DetailItem(
                                //   icon: Icons.price_change_outlined,
                                //   label: strings.salaryScale,
                                //   value: pos.salaryScale.isNotEmpty
                                //       ? '${pos.salaryScale} ${isAr ? "ر.س" : "SAR"}'
                                //       : '',
                                // ),
                                _DetailItem(
                                  icon: Icons.verified_outlined,
                                  label: isAr ? 'الحالة' : 'Status',
                                  value: _loc(pos.status, isAr).toUpperCase(),
                                ),
                              ],
                            ),
                            if (pos.description.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _FullWidthFeatureTile(
                                icon: Icons.description_outlined,
                                label: strings.jobDescription,
                                value: _loc(pos.description, isAr),
                                accent: EmporaTheme.magentaViolet,
                                isArabic: isAr,
                              ),
                            ],
                          ],
                        ),
                      );
                    }(),
                    const SizedBox(height: 16),
                  ],

                  // 3. Employment Contract Card
                  if (showContract &&
                      (contract != null || emp?.contract != null)) ...[
                    () {
                      final cont = contract ?? emp!.contract!;
                      return _ExecutiveSectionCard(
                        title: strings.contractSectionTitle,
                        icon: Icons.assignment_rounded,
                        accent: EmporaTheme.electricPurple,
                        trailingBadge: cont.contractNumber.isNotEmpty
                            ? cont.contractNumber
                            : null,
                        isArabic: isAr,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _TileGrid(
                              isArabic: isAr,
                              accent: EmporaTheme.electricPurple,
                              items: [
                                _DetailItem(
                                  icon: Icons.confirmation_number_outlined,
                                  label: strings.contractNumber,
                                  value: cont.contractNumber,
                                ),
                                _DetailItem(
                                  icon: Icons.badge_outlined,
                                  label: strings.contractType,
                                  value: _loc(
                                    cont.contractType,
                                    isAr,
                                  ).toUpperCase(),
                                ),
                                // Salary details commented out as requested
                                // _DetailItem(
                                //   icon: Icons.payments_rounded,
                                //   label: strings.salaryLabel,
                                //   value: cont.basicSalary != null
                                //       ? '${cont.basicSalary} ${isAr ? "ر.س" : (emp?.currency.isNotEmpty == true ? emp!.currency : "SAR")}'
                                //       : '${emp?.basicSalary ?? "—"} ${isAr ? "ر.س" : (emp?.currency.isNotEmpty == true ? emp!.currency : "SAR")}',
                                // ),
                                _DetailItem(
                                  icon: Icons.hourglass_top_rounded,
                                  label: strings.probation,
                                  value: cont.probationMonths != null
                                      ? '${cont.probationMonths} ${strings.monthsUnit}'
                                      : '3 ${strings.monthsUnit}',
                                ),
                                _DetailItem(
                                  icon: Icons.event_available_rounded,
                                  label: strings.startDate,
                                  value: _formatDate(cont.startDate),
                                ),
                                _DetailItem(
                                  icon: Icons.event_busy_rounded,
                                  label: strings.endDate,
                                  value: _formatDate(cont.endDate),
                                ),
                                if (cont.renewalDate.isNotEmpty)
                                  _DetailItem(
                                    icon: Icons.update_rounded,
                                    label: strings.renewalDate,
                                    value: _formatDate(cont.renewalDate),
                                  ),
                                _DetailItem(
                                  icon: Icons.verified_outlined,
                                  label: isAr
                                      ? 'حالة العقد'
                                      : 'Contract Status',
                                  value: _loc(cont.status, isAr).toUpperCase(),
                                ),
                              ],
                            ),
                            if (cont.benefits.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                strings.benefits,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: EmporaTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: cont.benefits.map((b) {
                                  final translatedB = _loc(b, isAr);
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: EmporaTheme.electricPurple
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: EmporaTheme.electricPurple
                                            .withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          size: 14,
                                          color: EmporaTheme.electricPurple,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          translatedB,
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: EmporaTheme.electricPurple,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      );
                    }(),
                    const SizedBox(height: 16),
                  ],

                  // 4. Company & Organization Card
                  if (showCompany &&
                      (company != null || emp?.company != null)) ...[
                    () {
                      final comp = company ?? emp!.company!;
                      final companyName = isAr
                          ? (comp.companyNameArabic.isNotEmpty
                                ? comp.companyNameArabic
                                : _loc(comp.companyNameEnglish, true))
                          : (comp.companyNameEnglish.isNotEmpty
                                ? comp.companyNameEnglish
                                : _loc(comp.companyNameArabic, false));

                      return _ExecutiveSectionCard(
                        title: strings.companySectionTitle,
                        icon: Icons.apartment_rounded,
                        accent: EmporaTheme.royalBlue,
                        trailingBadge: comp.companyCode.isNotEmpty
                            ? comp.companyCode
                            : null,
                        isArabic: isAr,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  if (comp.logo.isNotEmpty)
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      padding: const EdgeInsets.all(4),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          comp.logo,
                                          fit: BoxFit.contain,
                                          errorBuilder:
                                              (context, error, stackTrace) =>
                                                  const Icon(
                                                    Icons.apartment_rounded,
                                                    color:
                                                        EmporaTheme.royalBlue,
                                                    size: 26,
                                                  ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: EmporaTheme.royalBlue.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.apartment_rounded,
                                        color: EmporaTheme.royalBlue,
                                        size: 26,
                                      ),
                                    ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      companyName,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: isAr ? 14 : 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: EmporaTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            _TileGrid(
                              isArabic: isAr,
                              accent: EmporaTheme.royalBlue,
                              items: [
                                _DetailItem(
                                  icon: Icons.app_registration_rounded,
                                  label: strings.commercialReg,
                                  value: comp.commercialRegistration,
                                ),
                                _DetailItem(
                                  icon: Icons.receipt_long_rounded,
                                  label: strings.taxNumber,
                                  value: comp.taxNumber,
                                ),
                                _DetailItem(
                                  icon: Icons.phone_outlined,
                                  label: isAr ? 'هاتف الشركة' : 'Company Phone',
                                  value: comp.phone,
                                ),
                                _DetailItem(
                                  icon: Icons.email_outlined,
                                  label: isAr ? 'بريد الشركة' : 'Company Email',
                                  value: comp.email,
                                ),
                                _DetailItem(
                                  icon: Icons.language_rounded,
                                  label: strings.website,
                                  value: comp.website,
                                ),
                                _DetailItem(
                                  icon: Icons.location_city_rounded,
                                  label: isAr ? 'المدينة' : 'City',
                                  value:
                                      EmployeeProfileSheet.formatLocationAddress(
                                        comp.city,
                                        country: comp.country,
                                        isArabic: isAr,
                                      ),
                                ),
                              ],
                            ),
                            if (comp.address.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              _FullWidthFeatureTile(
                                icon: Icons.place_outlined,
                                label: isAr
                                    ? 'العنوان والمقرات'
                                    : 'Corporate Addresses',
                                value:
                                    EmployeeProfileSheet.formatLocationAddress(
                                      comp.address,
                                      city: comp.city,
                                      country: comp.country,
                                      isArabic: isAr,
                                    ),
                                accent: EmporaTheme.royalBlue,
                                isArabic: isAr,
                              ),
                            ],
                          ],
                        ),
                      );
                    }(),
                    const SizedBox(height: 16),
                  ],

                  // 5. Shift Schedule Card
                  if (showBranchAndShift && shift != null) ...[
                    _ExecutiveSectionCard(
                      title: strings.shiftSectionTitle,
                      icon: Icons.schedule_rounded,
                      accent: EmporaTheme.magentaViolet,
                      trailingBadge: shift.displayName(isAr),
                      isArabic: isAr,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                colors: [
                                  EmporaTheme.magentaViolet.withValues(
                                    alpha: 0.08,
                                  ),
                                  EmporaTheme.royalBlue.withValues(alpha: 0.08),
                                ],
                              ),
                              border: Border.all(
                                color: EmporaTheme.magentaViolet.withValues(
                                  alpha: 0.20,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _ShiftTimePoint(
                                  label: isAr ? 'وقت البدء' : 'Start Time',
                                  time: shift.startTime,
                                  icon: Icons.wb_twilight_rounded,
                                  isArabic: isAr,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: Colors.white,
                                  ),
                                  child: Text(
                                    shift.workingHours != null
                                        ? '${shift.workingHours} ${isAr ? "ساعة" : "hrs"}'
                                        : '—',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: EmporaTheme.royalBlue,
                                    ),
                                  ),
                                ),
                                _ShiftTimePoint(
                                  label: isAr ? 'وقت الانتهاء' : 'End Time',
                                  time: shift.endTime,
                                  icon: Icons.nights_stay_rounded,
                                  isArabic: isAr,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _StatusChip(
                                icon: Icons.dark_mode_outlined,
                                label:
                                    '${isAr ? "وردية ليلية" : "Night Shift"}: ${shift.isNightShift ? strings.yes : strings.no}',
                                color: EmporaTheme.electricPurple,
                                isArabic: isAr,
                              ),
                              _StatusChip(
                                icon: Icons.wifi_tethering_rounded,
                                label:
                                    '${isAr ? "عن بعد" : "Remote"}: ${shift.isRemotely ? strings.yes : strings.no}',
                                color: EmporaTheme.royalBlue,
                                isArabic: isAr,
                              ),
                              if (shift.breakMinutes != null)
                                _StatusChip(
                                  icon: Icons.free_breakfast_outlined,
                                  label:
                                      '${isAr ? "استراحة" : "Break"}: ${shift.breakMinutes}${isAr ? "د" : "m"}',
                                  color: EmporaTheme.luminousCyan,
                                  isArabic: isAr,
                                ),
                              if (shift.gracePeriod != null)
                                _StatusChip(
                                  icon: Icons.timer_outlined,
                                  label:
                                      '${isAr ? "سماح" : "Grace"}: ${shift.gracePeriod}${isAr ? "د" : "m"}',
                                  color: EmporaTheme.magentaViolet,
                                  isArabic: isAr,
                                ),
                            ],
                          ),
                          if (shift.weekend.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _FullWidthFeatureTile(
                              icon: Icons.weekend_outlined,
                              label: isAr ? 'أيام العطلة' : 'Weekend Days',
                              value: shift.weekend
                                  .map((w) => _loc(w, isAr))
                                  .join(' • '),
                              accent: EmporaTheme.magentaViolet,
                              isArabic: isAr,
                            ),
                          ],
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _openShiftsCatalog,
                              icon: const Icon(
                                Icons.calendar_view_week_rounded,
                                size: 16,
                              ),
                              label: Text(
                                strings.viewAllShifts,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: EmporaTheme.magentaViolet,
                                side: BorderSide(
                                  color: EmporaTheme.magentaViolet.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 6. Branch & Geofence Card
                  if (showBranchAndShift && branch != null) ...[
                    _ExecutiveSectionCard(
                      title: strings.branchSectionTitle,
                      icon: Icons.location_on_rounded,
                      accent: EmporaTheme.luminousCyan,
                      trailingBadge: branch.branchCode,
                      isArabic: isAr,
                      child: Column(
                        children: [
                          _TileGrid(
                            isArabic: isAr,
                            accent: EmporaTheme.luminousCyan,
                            items: [
                              _DetailItem(
                                icon: Icons.business_rounded,
                                label: isAr ? 'اسم الفرع' : 'Branch Name',
                                value: isAr
                                    ? (branch.branchNameArabic.isNotEmpty
                                          ? branch.branchNameArabic
                                          : _loc(
                                              branch.branchNameEnglish,
                                              true,
                                            ))
                                    : (branch.branchNameEnglish.isNotEmpty
                                          ? branch.branchNameEnglish
                                          : _loc(
                                              branch.branchNameArabic,
                                              false,
                                            )),
                              ),
                              _DetailItem(
                                icon: Icons.location_city_rounded,
                                label: isAr ? 'المدينة' : 'City',
                                value:
                                    EmployeeProfileSheet.formatLocationAddress(
                                      branch.city,
                                      country: branch.country,
                                      lat: branch.latitude,
                                      lng: branch.longitude,
                                      isArabic: isAr,
                                    ),
                              ),
                              _DetailItem(
                                icon: Icons.public_rounded,
                                label: isAr ? 'الدولة' : 'Country',
                                value: _loc(branch.country, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.phone_outlined,
                                label: isAr ? 'هاتف الفرع' : 'Branch Phone',
                                value: branch.phone,
                              ),
                              _DetailItem(
                                icon: Icons.email_outlined,
                                label: isAr ? 'بريد الفرع' : 'Branch Email',
                                value: branch.email,
                              ),
                              if (branch.radiusInMeters != null)
                                _DetailItem(
                                  icon: Icons.radar_rounded,
                                  label: isAr
                                      ? 'نطاق السياج'
                                      : 'Geofence Radius',
                                  value:
                                      '${branch.radiusInMeters} ${isAr ? "متر" : "m"}',
                                ),
                              _DetailItem(
                                icon: Icons.verified_outlined,
                                label: isAr ? 'حالة الفرع' : 'Branch Status',
                                value: _loc(branch.status, isAr).toUpperCase(),
                              ),
                            ],
                          ),
                          if (branch.address.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.map_outlined,
                              label: isAr ? 'العنوان' : 'Address',
                              value: EmployeeProfileSheet.formatLocationAddress(
                                branch.address,
                                city: branch.city,
                                country: branch.country,
                                lat: branch.latitude,
                                lng: branch.longitude,
                                isArabic: isAr,
                              ),
                              accent: EmporaTheme.luminousCyan,
                              isArabic: isAr,
                            ),
                          ],
                          if (branch.gps.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.my_location_rounded,
                              label: isAr
                                  ? 'موقع الفرع الفعلي (GPS)'
                                  : 'Actual Branch Location (GPS)',
                              value: EmployeeProfileSheet.formatLocationAddress(
                                branch.gps,
                                city: branch.city,
                                country: branch.country,
                                lat: branch.latitude,
                                lng: branch.longitude,
                                isArabic: isAr,
                              ),
                              accent: EmporaTheme.royalBlue,
                              isArabic: isAr,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 7. Compensation & Banking Card
                  if (showFinanceAndDocs &&
                      emp != null &&
                      (emp.bankName.isNotEmpty ||
                          emp.iban.isNotEmpty ||
                          emp.basicSalary != null)) ...[
                    _ExecutiveSectionCard(
                      title: strings.bankingSectionTitle,
                      icon: Icons.account_balance_wallet_rounded,
                      accent: EmporaTheme.royalBlue,
                      isArabic: isAr,
                      child: Column(
                        children: [
                          _TileGrid(
                            isArabic: isAr,
                            accent: EmporaTheme.royalBlue,
                            items: [
                              // Salary details commented out as requested
                              // if (emp.basicSalary != null)
                              //   _DetailItem(
                              //     icon: Icons.payments_rounded,
                              //     label: isAr
                              //         ? 'الراتب الأساسي'
                              //         : 'Basic Salary',
                              //     value:
                              //         '${emp.basicSalary} ${isAr ? "ر.س" : (emp.currency.isNotEmpty ? emp.currency : "SAR")}'
                              //             .trim(),
                              //   ),
                              _DetailItem(
                                icon: Icons.account_balance_rounded,
                                label: isAr ? 'اسم البنك' : 'Bank Name',
                                value: _loc(emp.bankName, isAr),
                              ),
                            ],
                          ),
                          if (emp.iban.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.credit_card_rounded,
                              label: 'IBAN',
                              value: emp.iban,
                              accent: EmporaTheme.royalBlue,
                              isArabic: isAr,
                              onCopy: () {
                                Clipboard.setData(
                                  ClipboardData(text: emp.iban),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isAr
                                          ? 'تم نسخ رقم الآيبان'
                                          : 'IBAN copied to clipboard',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                          if (emp.accountNumber.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.numbers_rounded,
                              label: isAr ? 'رقم الحساب' : 'Account Number',
                              value: emp.accountNumber,
                              accent: EmporaTheme.luminousCyan,
                              isArabic: isAr,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 8. Identity, Residency & Legal Documents Card
                  if (showFinanceAndDocs && emp != null) ...[
                    _ExecutiveSectionCard(
                      title: strings.documentsSectionTitle,
                      icon: Icons.verified_user_rounded,
                      accent: EmporaTheme.successGreen,
                      isArabic: isAr,
                      child: _TileGrid(
                        isArabic: isAr,
                        accent: EmporaTheme.successGreen,
                        items: [
                          _DetailItem(
                            icon: Icons.perm_identity_rounded,
                            label: isAr ? 'الهوية الوطنية' : 'National ID',
                            value: emp.nationalId,
                          ),
                          _DetailItem(
                            icon: Icons.assignment_ind_outlined,
                            label: isAr ? 'رقم الإقامة' : 'Iqama Number',
                            value: emp.iqamaNumber,
                            subValue: emp.iqamaExpiry.isNotEmpty
                                ? '${isAr ? "الانتهاء" : "Exp"}: ${_formatDate(emp.iqamaExpiry)}'
                                : null,
                          ),
                          _DetailItem(
                            icon: Icons.public_rounded,
                            label: isAr ? 'جواز السفر' : 'Passport Number',
                            value: emp.passportNumber,
                            subValue: emp.passportExpiry.isNotEmpty
                                ? '${isAr ? "الانتهاء" : "Exp"}: ${_formatDate(emp.passportExpiry)}'
                                : null,
                          ),
                          _DetailItem(
                            icon: Icons.airplane_ticket_outlined,
                            label: isAr ? 'رقم التأشيرة' : 'Visa Number',
                            value: emp.visaNumber,
                            subValue: emp.visaExpiry.isNotEmpty
                                ? '${isAr ? "الانتهاء" : "Exp"}: ${_formatDate(emp.visaExpiry)}'
                                : null,
                          ),
                          _DetailItem(
                            icon: Icons.drive_eta_outlined,
                            label: isAr ? 'رخصة القيادة' : 'Driving License',
                            value: emp.drivingLicense,
                            subValue: emp.drivingExpiry.isNotEmpty
                                ? '${isAr ? "الانتهاء" : "Exp"}: ${_formatDate(emp.drivingExpiry)}'
                                : null,
                          ),
                          _DetailItem(
                            icon: Icons.health_and_safety_outlined,
                            label: isAr ? 'التأمين الطبي' : 'Medical Insurance',
                            value: _loc(emp.insuranceCompany, isAr),
                            subValue: emp.insuranceNumber.isNotEmpty
                                ? '#${emp.insuranceNumber}'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 9. Personal, Medical & Emergency Contact Card
                  if (showPersonal && emp != null) ...[
                    _ExecutiveSectionCard(
                      title: strings.personalSectionTitle,
                      icon: Icons.favorite_border_rounded,
                      accent: EmporaTheme.magentaViolet,
                      isArabic: isAr,
                      child: Column(
                        children: [
                          _TileGrid(
                            isArabic: isAr,
                            accent: EmporaTheme.magentaViolet,
                            items: [
                              _DetailItem(
                                icon: Icons.badge_outlined,
                                label: isAr ? 'الاسم الكامل' : 'Full Name',
                                value: isAr
                                    ? (emp.fullNameArabic.isNotEmpty
                                          ? emp.fullNameArabic
                                          : _loc(emp.fullNameEnglish, true))
                                    : (emp.fullNameEnglish.isNotEmpty
                                          ? emp.fullNameEnglish
                                          : _loc(emp.fullNameArabic, false)),
                              ),
                              _DetailItem(
                                icon: Icons.flag_outlined,
                                label: isAr ? 'الجنسية' : 'Nationality',
                                value: _loc(emp.nationality, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.wc_rounded,
                                label: isAr ? 'الجنس' : 'Gender',
                                value: _loc(emp.gender, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.person_outline_rounded,
                                label: isAr
                                    ? 'الحالة الاجتماعية'
                                    : 'Marital Status',
                                value: _loc(emp.maritalStatus, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.mosque_outlined,
                                label: isAr ? 'الديانة' : 'Religion',
                                value: _loc(emp.religion, isAr),
                              ),
                              _DetailItem(
                                icon: Icons.bloodtype_outlined,
                                label: isAr ? 'فصيلة الدم' : 'Blood Group',
                                value: emp.bloodGroup,
                              ),
                              _DetailItem(
                                icon: Icons.cake_outlined,
                                label: isAr ? 'تاريخ الميلاد' : 'Birth Date',
                                value: _formatDate(emp.birthDate),
                              ),
                              _DetailItem(
                                icon: Icons.phone_iphone_rounded,
                                label: isAr ? 'الجوال' : 'Mobile',
                                value: emp.mobile,
                              ),
                              _DetailItem(
                                icon: Icons.call_outlined,
                                label: isAr ? 'الهاتف' : 'Phone',
                                value: emp.phone,
                              ),
                              _DetailItem(
                                icon: Icons.alternate_email_rounded,
                                label: isAr
                                    ? 'البريد الإضافي'
                                    : 'Secondary Email',
                                value: emp.secondEmail,
                              ),
                              _DetailItem(
                                icon: Icons.markunread_mailbox_outlined,
                                label: isAr ? 'الرمز البريدي' : 'Postal Code',
                                value: emp.postalCode,
                              ),
                            ],
                          ),
                          if (emp.address.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.home_work_outlined,
                              label: isAr ? 'العنوان الوطني' : 'Home Address',
                              value: EmployeeProfileSheet.formatLocationAddress(
                                emp.address,
                                city: emp.city,
                                country: emp.country,
                                isArabic: isAr,
                              ),
                              accent: EmporaTheme.royalBlue,
                              isArabic: isAr,
                            ),
                          ],
                          if (emp.emergencyContact.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.contact_phone_outlined,
                              label: isAr
                                  ? 'جهة اتصال الطوارئ'
                                  : 'Emergency Contact',
                              value: [
                                _loc(emp.emergencyContact, isAr),
                                if (emp.emergencyRelation.isNotEmpty)
                                  '(${_loc(emp.emergencyRelation, isAr)})',
                                if (emp.emergencyPhone.isNotEmpty)
                                  '• ${emp.emergencyPhone}',
                              ].join(' '),
                              accent: EmporaTheme.errorRose,
                              isArabic: isAr,
                            ),
                          ],
                          if (emp.medicalNotes.isNotEmpty ||
                              emp.allergies.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _FullWidthFeatureTile(
                              icon: Icons.medical_information_outlined,
                              label: isAr
                                  ? 'ملاحظات طبية والحساسية'
                                  : 'Medical Notes & Allergies',
                              value: [
                                if (emp.medicalNotes.isNotEmpty)
                                  _loc(emp.medicalNotes, isAr),
                                if (emp.allergies.isNotEmpty)
                                  _loc(emp.allergies, isAr),
                              ].join(' • '),
                              accent: EmporaTheme.successGreen,
                              isArabic: isAr,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  const Empora3DLogoHeader(size: 64, showWordmark: false),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchGoogleMaps(
    String coords, {
    double? lat,
    double? lng,
  }) async {
    final cleanCoords = coords.trim();
    if (cleanCoords.isEmpty && lat == null && lng == null) return;

    double? resolvedLat = lat;
    double? resolvedLng = lng;

    if ((resolvedLat == null || resolvedLng == null) &&
        cleanCoords.isNotEmpty) {
      final match = RegExp(r'(-?\d+\.\d+)\s*[, ]\s*(-?\d+\.\d+)')
          .firstMatch(cleanCoords);
      if (match != null) {
        try {
          var p1 = double.parse(match.group(1)!);
          var p2 = double.parse(match.group(2)!);
          if (p1 > 34 && p2 < 34) {
            resolvedLat = p2;
            resolvedLng = p1;
          } else {
            resolvedLat = p1;
            resolvedLng = p2;
          }
        } catch (_) {}
      }
    }

    if (resolvedLat != null && resolvedLng != null) {
      if (resolvedLat > 34 && resolvedLng < 34) {
        final tmp = resolvedLat;
        resolvedLat = resolvedLng;
        resolvedLng = tmp;
      }
    }

    final query = (resolvedLat != null && resolvedLng != null)
        ? '$resolvedLat,$resolvedLng'
        : Uri.encodeComponent(cleanCoords);

    // Google Maps Directions (Route Path from Current Location to Target Destination)
    final googleMapsDirectionsUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$query&travelmode=driving',
    );
    final nativeNavUri = Uri.parse('google.navigation:q=$query&mode=d');
    final appleMapsUri = Uri.parse(
      'https://maps.apple.com/?daddr=$query&dirflg=d',
    );

    try {
      if (await canLaunchUrl(googleMapsDirectionsUri)) {
        await launchUrl(
          googleMapsDirectionsUri,
          mode: LaunchMode.externalApplication,
        );
        return;
      }
      if (await canLaunchUrl(nativeNavUri)) {
        await launchUrl(nativeNavUri, mode: LaunchMode.externalApplication);
        return;
      }
      if (await canLaunchUrl(appleMapsUri)) {
        await launchUrl(appleMapsUri, mode: LaunchMode.externalApplication);
        return;
      }
      await launchUrl(
        googleMapsDirectionsUri,
        mode: LaunchMode.platformDefault,
      );
    } catch (_) {
      try {
        await launchUrl(
          googleMapsDirectionsUri,
          mode: LaunchMode.platformDefault,
        );
      } catch (_) {
        await Clipboard.setData(
          ClipboardData(text: googleMapsDirectionsUri.toString()),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                appLanguageController.isArabic
                    ? 'تم نسخ رابط المسار لخرائط Google: $googleMapsDirectionsUri'
                    : 'Google Maps route path copied: $googleMapsDirectionsUri',
                style: const TextStyle(fontSize: 12),
              ),
              backgroundColor: const Color(0xFF0284C7),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
        }
      }
    }
  }

  Widget _buildDismissibleModalSheet({
    required BuildContext context,
    required Widget child,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        final nav = Navigator.maybeOf(context);
        if (nav != null && nav.canPop()) {
          nav.pop();
        }
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                final nav = Navigator.maybeOf(context);
                if (nav != null && nav.canPop()) {
                  nav.pop();
                }
              },
            ),
          ),
          child,
        ],
      ),
    );
  }

  void _openBranchesCatalog() {
    final isAr = appLanguageController.isArabic;
    final strings = AppStrings(appLanguageController.value);
    var initialSyncTriggered = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            _onBranchesLoaded = () {
              if (ctx.mounted) {
                setModalState(() {});
              }
            };
            if (!initialSyncTriggered) {
              initialSyncTriggered = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _loadBranchesData(
                    search: _branchSearchController.text.trim(),
                    silent: _branchesList != null,
                  );
                }
              });
            }
            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.88,
                minChildSize: 0.50,
                maxChildSize: 0.96,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            child: Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Color(0xFF475569),
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                              children: [
                                _buildBranchesCatalogSection(
                                  branches: _branchesList?.data ?? const [],
                                  total:
                                      _totalBranchesCount ??
                                      _branchesList?.total ??
                                      0,
                                  isLoading: _loadingBranches,
                                  isAr: isAr,
                                  strings: strings,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _onBranchesLoaded = null;
      if (_branchSearchController.text.trim().isNotEmpty) {
        _branchSearchController.clear();
        if (mounted) {
          setState(() {});
          _loadBranchesData(silent: true);
        }
      }
    });
  }

  void _showBranchDetailModal(BranchDetails b, bool isAr, AppStrings strings) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        final name = b.displayName(isAr);
        final isActive =
            b.status.toLowerCase() == 'active' || b.status == 'نشط';

        final coordsStr = b.gps.isNotEmpty
            ? b.gps
            : (b.latitude != null && b.longitude != null
                  ? '${b.latitude}, ${b.longitude}'
                  : '');
        final hasCoordinates = coordsStr.isNotEmpty;
        final resolvedCoordsAddress = hasCoordinates
            ? EmployeeProfileSheet.formatLocationAddress(
                coordsStr,
                lat: b.latitude,
                lng: b.longitude,
                isArabic: isAr,
              )
            : '';
        final actualLocationDisplay = resolvedCoordsAddress.isNotEmpty
            ? resolvedCoordsAddress
            : (b.address.isNotEmpty
                  ? _loc(b.address, isAr)
                  : (_loc(b.city, isAr).isNotEmpty
                        ? '${_loc(b.city, isAr)}, ${_loc(b.country, isAr)}'
                        : '—'));

        return _buildDismissibleModalSheet(
          context: ctx,
          child: DraggableScrollableSheet(
            initialChildSize: 0.80,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (ctx, scrollController) {
              return GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Top Hero Liquid Card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF7C3AED),
                              Color(0xFF4F46E5),
                              Color(0xFF2563EB),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF7C3AED)
                                  .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.55,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.20,
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFA78BFA),
                                        Color(0xFF38BDF8),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFA78BFA)
                                            .withValues(alpha: 0.4),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.storefront_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (b.branchCode.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.20,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.30),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Text(
                                                b.branchCode,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  (isActive
                                                          ? const Color(
                                                              0xFF10B981,
                                                            )
                                                          : const Color(
                                                              0xFF94A3B8,
                                                            ))
                                                      .withValues(alpha: 0.25),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color:
                                                    (isActive
                                                            ? const Color(
                                                                0xFF10B981,
                                                              )
                                                            : const Color(
                                                                0xFF94A3B8,
                                                              ))
                                                        .withValues(alpha: 0.6),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              isActive
                                                  ? (isAr ? 'نشط' : 'ACTIVE')
                                                  : (isAr
                                                        ? 'غير نشط'
                                                        : 'INACTIVE'),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isActive
                                                    ? const Color(0xFF6EE7B7)
                                                    : Colors.white70,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            _ExecutiveSectionCard(
                              title: strings.branchDetailsTitle,
                              icon: Icons.info_outline_rounded,
                              accent: const Color(0xFF7C3AED),
                              isArabic: isAr,
                              child: _TileGrid(
                                isArabic: isAr,
                                accent: const Color(0xFF7C3AED),
                                items: [
                                  _DetailItem(
                                    icon: Icons.location_city_rounded,
                                    label: isAr ? 'المدينة' : 'City',
                                    value: _loc(b.city, isAr),
                                  ),
                                  _DetailItem(
                                    icon: Icons.public_rounded,
                                    label: isAr ? 'الدولة' : 'Country',
                                    value: _loc(b.country, isAr),
                                  ),
                                  _DetailItem(
                                    icon: Icons.phone_rounded,
                                    label: isAr ? 'الهاتف' : 'Phone',
                                    value: b.phone.isNotEmpty ? b.phone : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.email_rounded,
                                    label: isAr ? 'البريد الإلكتروني' : 'Email',
                                    value: b.email.isNotEmpty ? b.email : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.my_location_rounded,
                                    label: strings.geoRadiusLabel,
                                    value:
                                        '${b.radiusInMeters ?? 50} ${isAr ? 'متر' : 'meters'}',
                                  ),
                                  _DetailItem(
                                    icon: Icons.explore_rounded,
                                    label: isAr
                                        ? 'الموقع الفعلي'
                                        : 'Actual Location',
                                    value: actualLocationDisplay,
                                  ),
                                ],
                              ),
                            ),

                            // Actual Address Resolved From Coordinates & Physical Address
                            if (resolvedCoordsAddress.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _ExecutiveSectionCard(
                                title: isAr
                                    ? 'العنوان والموقع الفعلي'
                                    : 'Actual Geographic Location',
                                icon: Icons.location_on_rounded,
                                accent: const Color(0xFF0284C7),
                                isArabic: isAr,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFFF0F9FF),
                                        Color(0xFFE0F2FE),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFBAE6FD),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0284C7)
                                                  .withValues(alpha: 0.15),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.explore_rounded,
                                              color: Color(0xFF0284C7),
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  isAr
                                                      ? 'الموقع الجغرافي الفعلي على الخريطة'
                                                      : 'Geographic Location as per GPS',
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: const Color(
                                                      0xFF0369A1,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  resolvedCoordsAddress,
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: const Color(
                                                      0xFF0C4A6E,
                                                    ),
                                                    height: 1.35,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),
                                      GestureDetector(
                                        onTap: () => _launchGoogleMaps(
                                          coordsStr,
                                          lat: b.latitude,
                                          lng: b.longitude,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 9,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFF0284C7),
                                                Color(0xFF0369A1),
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF0284C7)
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.directions_rounded,
                                                size: 17,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 7),
                                              Text(
                                                isAr
                                                    ? 'عرض المسار والاتجاهات'
                                                    : 'Directions & Route Path',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            if (b.address.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _ExecutiveSectionCard(
                                title: isAr
                                    ? 'العنوان المسجل في النظام'
                                    : 'System Registered Address',
                                icon: Icons.business_rounded,
                                accent: const Color(0xFF64748B),
                                isArabic: isAr,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.domain_rounded,
                                        size: 16,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _loc(b.address, isAr),
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF334155),
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildBranchesCatalogSection({
    required List<BranchDetails> branches,
    required int total,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
    Widget? footer,
  }) {
    final query = _branchSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? branches
        : branches.where((b) {
            final name = b.displayName(isAr).toLowerCase();
            final nameEn = b.branchNameEnglish.toLowerCase();
            final nameAr = b.branchNameArabic.toLowerCase();
            final code = b.branchCode.toLowerCase();
            final city = b.city.toLowerCase();
            final country = b.country.toLowerCase();
            final addr = b.address.toLowerCase();
            return name.contains(query) ||
                nameEn.contains(query) ||
                nameAr.contains(query) ||
                code.contains(query) ||
                city.contains(query) ||
                country.contains(query) ||
                addr.contains(query);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7C3AED).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.branchesCatalogTitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.branchesCatalogSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Branch count badge commented out as requested
              /*
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF7C3AED),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '${total > 0 ? total : branches.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
                  ],
                ),
              ),
              */
            ],
          ),
          const SizedBox(height: 14),

          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF94A3B8),
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _branchSearchController,
                    onChanged: (val) {
                      setState(() {});
                      _onBranchesLoaded?.call();
                      _loadBranchesData(search: val);
                    },
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: strings.searchBranchesHint,
                      hintStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                if (_branchSearchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _branchSearchController.clear();
                      setState(() {});
                      _onBranchesLoaded?.call();
                      _loadBranchesData();
                    },
                    child: const Icon(
                      Icons.cancel_rounded,
                      color: Color(0xFF94A3B8),
                      size: 17,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  strings.noBranchesFound,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ...filtered.map((b) {
              final name = b.displayName(isAr);
              final city = _loc(b.city, isAr);
              final country = _loc(b.country, isAr);
              final branchGps = b.gps.isNotEmpty
                  ? b.gps
                  : (b.latitude != null && b.longitude != null
                        ? '${b.latitude}, ${b.longitude}'
                        : '');
              final resolvedAddress = branchGps.isNotEmpty
                  ? EmployeeProfileSheet.formatLocationAddress(
                      branchGps,
                      lat: b.latitude,
                      lng: b.longitude,
                      city: b.city,
                      country: b.country,
                      isArabic: isAr,
                    )
                  : (b.address.isNotEmpty
                        ? _loc(b.address, isAr)
                        : (city.isNotEmpty ? '$city, $country' : country));

              return GestureDetector(
                onTap: () => _showBranchDetailModal(b, isAr, strings),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF7C3AED)
                              .withValues(alpha: 0.12),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: Color(0xFF7C3AED),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.visible,
                                  ),
                                ),
                                if (b.branchCode.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE2E8F0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      b.branchCode,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  size: 13,
                                  color: Color(0xFF0284C7),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    resolvedAddress,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0369A1),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (city.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.location_city_rounded,
                                        size: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        city,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (branchGps.isNotEmpty)
                                  GestureDetector(
                                    onTap: () => _launchGoogleMaps(
                                      branchGps,
                                      lat: b.latitude,
                                      lng: b.longitude,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0284C7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.directions_rounded,
                                            size: 10.5,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            isAr ? 'المسار' : 'Directions',
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (b.radiusInMeters != null)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.radar_rounded,
                                        size: 11,
                                        color: Color(0xFF10B981),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${b.radiusInMeters}m',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isAr
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: const Color(0xFF94A3B8),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (footer != null) ...[const SizedBox(height: 6), footer],
        ],
      ),
    );
  }

  void _openPositionsCatalog() {
    final isAr = appLanguageController.isArabic;
    final strings = AppStrings(appLanguageController.value);
    var initialSyncTriggered = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            _onPositionsLoaded = () {
              if (ctx.mounted) {
                setModalState(() {});
              }
            };
            if (!initialSyncTriggered) {
              initialSyncTriggered = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _loadPositionsData(
                    search: _positionSearchController.text.trim(),
                    silent: _positionsList != null,
                  );
                }
              });
            }
            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.88,
                minChildSize: 0.50,
                maxChildSize: 0.96,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            child: Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Color(0xFF475569),
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                              children: [
                                _buildPositionsCatalogSection(
                                  positions: _positionsList?.data ?? const [],
                                  total:
                                      _totalPositionsCount ??
                                      _positionsList?.total ??
                                      0,
                                  isLoading: _loadingPositions,
                                  isAr: isAr,
                                  strings: strings,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _onPositionsLoaded = null;
      if (_positionSearchController.text.trim().isNotEmpty) {
        _positionSearchController.clear();
        if (mounted) {
          setState(() {});
          _loadPositionsData(silent: true);
        }
      }
    });
  }

  void _showPositionDetailModal(
    PositionInfo pos,
    bool isAr,
    AppStrings strings,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        final title = pos.displayName(isAr);
        final branch = pos.branchName(isAr);
        final department = pos.departmentName(isAr);
        final isActive =
            pos.status.toLowerCase() == 'active' || pos.status == 'نشط';

        return _buildDismissibleModalSheet(
          context: ctx,
          child: DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (ctx, scrollController) {
              return GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Top Hero Liquid Card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF0F172A),
                              Color(0xFF1E293B),
                              Color(0xFF0284C7),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0284C7)
                                  .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Drag Handle & Close Button
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.55,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.20,
                                      ),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            // Title & Status
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF00F5FF),
                                        Color(0xFF2563EB),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF00F5FF)
                                            .withValues(alpha: 0.4),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.work_history_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (pos.positionCode.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.20,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.30),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Text(
                                                pos.positionCode,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  (isActive
                                                          ? const Color(
                                                              0xFF10B981,
                                                            )
                                                          : const Color(
                                                              0xFF94A3B8,
                                                            ))
                                                      .withValues(alpha: 0.25),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color:
                                                    (isActive
                                                            ? const Color(
                                                                0xFF10B981,
                                                              )
                                                            : const Color(
                                                                0xFF94A3B8,
                                                              ))
                                                        .withValues(alpha: 0.6),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              isActive
                                                  ? (isAr ? 'نشط' : 'ACTIVE')
                                                  : (isAr
                                                        ? 'غير نشط'
                                                        : 'INACTIVE'),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isActive
                                                    ? const Color(0xFF6EE7B7)
                                                    : Colors.white70,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Scrollable Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            _ExecutiveSectionCard(
                              title: strings.positionDetailsTitle,
                              icon: Icons.info_outline_rounded,
                              accent: const Color(0xFF0284C7),
                              isArabic: isAr,
                              child: _TileGrid(
                                isArabic: isAr,
                                accent: const Color(0xFF0284C7),
                                items: [
                                  _DetailItem(
                                    icon: Icons.storefront_rounded,
                                    label: isAr ? 'الفرع' : 'Branch',
                                    value: branch.isNotEmpty ? branch : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.domain_rounded,
                                    label: isAr ? 'القسم' : 'Department',
                                    value: department.isNotEmpty
                                        ? department
                                        : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.military_tech_rounded,
                                    label: strings.gradeLabel,
                                    value: pos.grade.isNotEmpty
                                        ? _loc(pos.grade, isAr)
                                        : '—',
                                  ),
                                  // Salary details commented out as requested
                                  // _DetailItem(
                                  //   icon: Icons.price_check_rounded,
                                  //   label: strings.salaryScaleLabel,
                                  //   value: pos.salaryScale.isNotEmpty
                                  //       ? pos.salaryScale
                                  //       : '—',
                                  // ),
                                  if (pos.createdAt.isNotEmpty)
                                    _DetailItem(
                                      icon: Icons.calendar_today_rounded,
                                      label: isAr
                                          ? 'تاريخ الإنشاء'
                                          : 'Created At',
                                      value: _formatDate(pos.createdAt),
                                    ),
                                  if (pos.updatedAt.isNotEmpty)
                                    _DetailItem(
                                      icon: Icons.update_rounded,
                                      label: isAr
                                          ? 'تاريخ التحديث'
                                          : 'Updated At',
                                      value: _formatDate(pos.updatedAt),
                                    ),
                                ],
                              ),
                            ),

                            if (pos.description.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _ExecutiveSectionCard(
                                title: strings.jobDescriptionLabel,
                                icon: Icons.description_outlined,
                                accent: EmporaTheme.royalBlue,
                                isArabic: isAr,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    pos.description,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13,
                                      color: const Color(0xFF334155),
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildCatalogMoreToggleButton({
    required bool isExpanded,
    required bool isArabic,
    required String expandLabel,
    required String collapseLabel,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            gradient: isExpanded ? null : EmporaTheme.buttonGradient2,
            color: isExpanded ? const Color(0xFFF8FAFC) : null,
            borderRadius: BorderRadius.circular(14),
            border: isExpanded
                ? Border.all(color: const Color(0xFFE2E8F0))
                : EmporaTheme.goldBorder,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isExpanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: isExpanded
                    ? const Color.fromARGB(255, 85, 142, 212)
                    : EmporaTheme.goldLight,
              ),
              const SizedBox(width: 6),
              Text(
                isExpanded ? collapseLabel : expandLabel,
                style: EmporaTheme.font(
                  isArabic: isArabic,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isExpanded ? EmporaTheme.navyMidnight : Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPositionsCatalogSection({
    required List<PositionInfo> positions,
    required int total,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
    Widget? footer,
  }) {
    final query = _positionSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? positions
        : positions.where((p) {
            final t = p.displayName(isAr).toLowerCase();
            final tEn = p.titleEnglish.toLowerCase();
            final tAr = p.titleArabic.toLowerCase();
            final c = p.positionCode.toLowerCase();
            final b = p.branchName(isAr).toLowerCase();
            final d = p.departmentName(isAr).toLowerCase();
            final g = p.grade.toLowerCase();
            return t.contains(query) ||
                tEn.contains(query) ||
                tAr.contains(query) ||
                c.contains(query) ||
                b.contains(query) ||
                d.contains(query) ||
                g.contains(query);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0284C7), Color(0xFF2563EB)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.work_history_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.positionsCatalogTitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.positionsCatalogSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF0284C7),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '${total > 0 ? total : positions.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0284C7),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF94A3B8),
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _positionSearchController,
                    onChanged: (val) {
                      setState(() {});
                      _onPositionsLoaded?.call();
                      _loadPositionsData(search: val);
                    },
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: strings.searchPositionsHint,
                      hintStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                if (_positionSearchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _positionSearchController.clear();
                      setState(() {});
                      _onPositionsLoaded?.call();
                      _loadPositionsData();
                    },
                    child: const Icon(
                      Icons.cancel_rounded,
                      color: Color(0xFF94A3B8),
                      size: 17,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  strings.noPositionsFound,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ...filtered.map((pos) {
              final title = pos.displayName(isAr);
              final branch = pos.branchName(isAr);
              final dept = pos.departmentName(isAr);

              return GestureDetector(
                onTap: () => _showPositionDetailModal(pos, isAr, strings),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0284C7)
                              .withValues(alpha: 0.12),
                        ),
                        child: const Icon(
                          Icons.badge_rounded,
                          color: Color(0xFF0284C7),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.visible,
                                  ),
                                ),
                                if (pos.positionCode.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE2E8F0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      pos.positionCode,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                if (dept.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.domain_rounded,
                                        size: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        dept,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                if (branch.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.storefront_rounded,
                                        size: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        branch,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isAr
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: const Color(0xFF94A3B8),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (footer != null) ...[const SizedBox(height: 6), footer],
        ],
      ),
    );
  }

  void _openDepartmentsCatalog() {
    final isAr = appLanguageController.isArabic;
    final strings = AppStrings(appLanguageController.value);
    var initialSyncTriggered = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            _onDepartmentsLoaded = () {
              if (ctx.mounted) {
                setModalState(() {});
              }
            };
            if (!initialSyncTriggered) {
              initialSyncTriggered = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _loadDepartmentsData(
                    search: _departmentSearchController.text.trim(),
                    silent: _departmentsList != null,
                  );
                }
              });
            }
            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.88,
                minChildSize: 0.50,
                maxChildSize: 0.96,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            child: Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Color(0xFF475569),
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(20, 6, 20, 30),
                              children: [
                                _buildDepartmentsCatalogSection(
                                  departments:
                                      _departmentsList?.data ?? const [],
                                  total: _departmentsList?.total ?? 0,
                                  isLoading: _loadingDepartments,
                                  isAr: isAr,
                                  strings: strings,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _onDepartmentsLoaded = null;
      if (_departmentSearchController.text.trim().isNotEmpty) {
        _departmentSearchController.clear();
        if (mounted) {
          setState(() {});
          _loadDepartmentsData(silent: true);
        }
      }
    });
  }

  void _showDepartmentDetailModal(
    DepartmentInfo dept,
    bool isAr,
    AppStrings strings,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        final title = dept.displayName(isAr);
        final branch = dept.branchDisplayName(isAr);
        final company = dept.companyDisplayName(isAr);
        final isActive =
            dept.status.toLowerCase() == 'active' || dept.status == 'نشط';

        return _buildDismissibleModalSheet(
          context: ctx,
          child: DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (ctx, scrollController) {
              return GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Top Hero Liquid Card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF1E1B4B),
                              Color(0xFF312E81),
                              Color(0xFF4F46E5),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4F46E5)
                                  .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Drag Handle & Close Button
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.3,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.35,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.account_tree_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          if (dept.departmentCode.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.20,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.30),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Text(
                                                dept.departmentCode,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  (isActive
                                                          ? const Color(
                                                              0xFF10B981,
                                                            )
                                                          : const Color(
                                                              0xFF94A3B8,
                                                            ))
                                                      .withValues(alpha: 0.25),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color:
                                                    (isActive
                                                            ? const Color(
                                                                0xFF10B981,
                                                              )
                                                            : const Color(
                                                                0xFF94A3B8,
                                                              ))
                                                        .withValues(alpha: 0.6),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              isActive
                                                  ? (isAr ? 'نشط' : 'ACTIVE')
                                                  : (isAr
                                                        ? 'غير نشط'
                                                        : 'INACTIVE'),
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: isActive
                                                    ? const Color(0xFF6EE7B7)
                                                    : Colors.white70,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Scrollable Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            _ExecutiveSectionCard(
                              title: strings.departmentDetailsTitle,
                              icon: Icons.info_outline_rounded,
                              accent: const Color(0xFF4F46E5),
                              isArabic: isAr,
                              child: _TileGrid(
                                isArabic: isAr,
                                accent: const Color(0xFF4F46E5),
                                items: [
                                  _DetailItem(
                                    icon: Icons.storefront_rounded,
                                    label: isAr ? 'الفرع' : 'Branch',
                                    value: branch.isNotEmpty ? branch : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.business_rounded,
                                    label: isAr ? 'الشركة' : 'Company',
                                    value: company.isNotEmpty ? company : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.tag_rounded,
                                    label: strings.departmentCodeLabel,
                                    value: dept.departmentCode.isNotEmpty
                                        ? dept.departmentCode
                                        : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.person_outline_rounded,
                                    label: isAr
                                        ? 'المدير المسؤول'
                                        : 'Manager ID',
                                    value: dept.managerId.isNotEmpty
                                        ? dept.managerId
                                        : '—',
                                  ),
                                  if (dept.createdAt.isNotEmpty)
                                    _DetailItem(
                                      icon: Icons.calendar_today_rounded,
                                      label: isAr
                                          ? 'تاريخ الإنشاء'
                                          : 'Created At',
                                      value: _formatDate(dept.createdAt),
                                    ),
                                  if (dept.updatedAt.isNotEmpty)
                                    _DetailItem(
                                      icon: Icons.update_rounded,
                                      label: isAr
                                          ? 'تاريخ التحديث'
                                          : 'Updated At',
                                      value: _formatDate(dept.updatedAt),
                                    ),
                                ],
                              ),
                            ),

                            if (dept.description.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              _ExecutiveSectionCard(
                                title: isAr ? 'الوصف' : 'Description',
                                icon: Icons.description_outlined,
                                accent: const Color(0xFF4F46E5),
                                isArabic: isAr,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    dept.description,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13,
                                      color: const Color(0xFF334155),
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildDepartmentsCatalogSection({
    required List<DepartmentInfo> departments,
    required int total,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
    Widget? footer,
  }) {
    final query = _departmentSearchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? departments
        : departments.where((d) {
            final t = d.displayName(isAr).toLowerCase();
            final c = d.departmentCode.toLowerCase();
            final b = d.branchDisplayName(isAr).toLowerCase();
            final co = d.companyDisplayName(isAr).toLowerCase();
            return t.contains(query) ||
                c.contains(query) ||
                b.contains(query) ||
                co.contains(query);
          }).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4F46E5), Color(0xFF3B82F6)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.account_tree_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.departmentsCatalogTitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.departmentsCatalogSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF4F46E5).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF4F46E5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '${total > 0 ? total : departments.length}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF94A3B8),
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _departmentSearchController,
                    onChanged: (val) {
                      setState(() {});
                      _loadDepartmentsData(search: val);
                    },
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: strings.searchDepartmentsHint,
                      hintStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
                if (_departmentSearchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _departmentSearchController.clear();
                      setState(() {});
                      _loadDepartmentsData();
                    },
                    child: const Icon(
                      Icons.cancel_rounded,
                      color: Color(0xFF94A3B8),
                      size: 17,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  strings.noDepartmentsFound,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12.5,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ...filtered.map((dept) {
              final title = dept.displayName(isAr);
              final branch = dept.branchDisplayName(isAr);

              return GestureDetector(
                onTap: () => _showDepartmentDetailModal(dept, isAr, strings),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF4F46E5)
                              .withValues(alpha: 0.12),
                        ),
                        child: const Icon(
                          Icons.account_tree_rounded,
                          color: Color(0xFF4F46E5),
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.visible,
                                  ),
                                ),
                                if (dept.departmentCode.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE2E8F0),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      dept.departmentCode,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                if (branch.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.storefront_rounded,
                                        size: 11,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        branch,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isAr
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        color: const Color(0xFF94A3B8),
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (footer != null) ...[const SizedBox(height: 6), footer],
        ],
      ),
    );
  }

  // ─── ATTENDANCE & TIME TRACKING DASHBOARD WIDGETS & MODALS ───────────────────

  Widget _buildAttendancePunchCard({
    required AppStrings strings,
    required bool isAr,
  }) {
    final today = _todayAttendance;
    final isCheckedIn = today != null && today.checkIn.isNotEmpty;
    final isCheckedOut =
        today != null && today.checkOut != null && today.checkOut!.isNotEmpty;

    final summary =
        _attendanceAnalytics?.summary ?? const AttendanceAnalyticsSummary();

    final Color primaryAccent = isCheckedIn && !isCheckedOut
        ? const Color(0xFFE11D48)
        : (isCheckedOut ? const Color(0xFF1E40AF) : const Color(0xFF0C2340));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCheckedIn && !isCheckedOut
              ? const Color(0xFFE11D48).withValues(alpha: 0.35)
              : const Color(0xFFD4AF37).withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF07152B).withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: isCheckedIn && !isCheckedOut
                      ? const LinearGradient(
                          colors: [Color(0xFF991B1B), Color(0xFFE11D48)],
                        )
                      : EmporaTheme.brandGradient,
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  isCheckedIn && !isCheckedOut
                      ? Icons.logout_rounded
                      : (isCheckedOut
                            ? Icons.verified_rounded
                            : Icons.fingerprint_rounded),
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.attendanceTitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.attendanceSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 2,
                      softWrap: true,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C2340).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFFD4AF37)
                              .withValues(alpha: 0.40),
                          width: 0.9,
                        ),
                      ),
                      child: Text(
                        isCheckedIn && !isCheckedOut
                            ? (isAr ? '🔴 دوام نشط' : '🔴 Active Shift')
                            : (isCheckedOut
                                  ? (isAr ? '✓ مكتمل' : '✓ Done')
                                  : (isAr ? '⚡ تسجيل سريع' : '⚡ 1-Tap Punch')),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0C2340),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _openAttendancePage,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C2340).withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF0C2340).withValues(alpha: 0.18),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loadingAttendance) ...[
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFF0C2340),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                      const Icon(
                        Icons.insights_rounded,
                        size: 14,
                        color: Color(0xFF0C2340),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isAr ? 'التحليلات والسجل' : 'Hub & Log',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0C2340),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Today's Status Box
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.1),
            ),
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCheckedIn && !isCheckedOut
                            ? const Color(0xFFE11D48)
                            : (isCheckedOut
                                  ? const Color(0xFF1E40AF)
                                  : const Color(0xFF0C2340)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isCheckedIn && !isCheckedOut
                            ? '${isAr ? "تم تسجيل الحضور في" : "Checked In at"} ${_formatTime(today.checkIn)}'
                            : (isCheckedOut
                                  ? (isAr
                                        ? 'تم إكمال ساعات الدوام اليوم'
                                        : 'Daily Shift Completed')
                                  : strings.notCheckedInToday),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: isCheckedIn && !isCheckedOut
                              ? const Color(0xFF991B1B)
                              : (isCheckedOut
                                    ? const Color(0xFF1E40AF)
                                    : const Color(0xFF0C2340)),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        today?.statusDisplayName(isAr) ??
                            (isAr ? 'غير مسجل' : 'Pending'),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isCheckedIn && !isCheckedOut
                              ? const Color(0xFFE11D48)
                              : (isCheckedOut
                                    ? const Color(0xFF1E40AF)
                                    : const Color(0xFF64748B)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 3 Mini Bento Metrics
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniPunchMetric(
                        label: isAr ? 'الدخول' : 'In',
                        value: isCheckedIn ? _formatTime(today.checkIn) : '—',
                        icon: Icons.login_rounded,
                        isAr: isAr,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniPunchMetric(
                        label: isAr ? 'الخروج' : 'Out',
                        value: isCheckedOut
                            ? _formatTime(today.checkOut!)
                            : '—',
                        icon: Icons.logout_rounded,
                        isAr: isAr,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniPunchMetric(
                        label: isAr ? 'الساعات' : 'Hours',
                        value: today != null && today.workedHours > 0
                            ? '${today.workedHours}h'
                            : '—',
                        icon: Icons.timer_outlined,
                        isAr: isAr,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Main Punch Action Button
                if (!isCheckedIn) ...[
                  SizedBox(
                    width: double.infinity,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: EmporaTheme.buttonGradient,
                        border: Border.all(
                          color: const Color(0xFFD4AF37)
                              .withValues(alpha: 0.70),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF07152B)
                                .withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                          BoxShadow(
                            color: const Color(0xFFD4AF37)
                                .withValues(alpha: 0.22),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _showCheckInModal(strings, isAr),
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFD4AF37)
                                          .withValues(alpha: 0.40),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.fingerprint_rounded,
                                    size: 22,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  strings.checkInButton,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else if (!isCheckedOut) ...[
                  SizedBox(
                    width: double.infinity,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF07152B),
                            Color(0xFF881337),
                            Color(0xFFBE123C),
                          ],
                        ),
                        border: Border.all(
                          color: const Color(0xFFFDA4AF)
                              .withValues(alpha: 0.65),
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFBE123C)
                                .withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _showCheckOutModal(strings, isAr, today),
                          borderRadius: BorderRadius.circular(18),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.logout_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  strings.checkOutButton,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () =>
                          _showAttendanceDetailModal(today, isAr, strings),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(
                          color: Color(0xFFCBD5E1),
                          width: 1.2,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.receipt_long_rounded,
                            size: 19,
                            color: Color(0xFF334155),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isAr
                                ? 'عرض تفاصيل الدوام المسجل'
                                : 'View Shift Details',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Mini Analytics Summary Strip for Today's Punch Session
          Row(
            children: [
              _buildAnalyticsStripItem(
                label: isAr ? 'ساعات اليوم' : 'Worked',
                value: today != null && today.workedHours > 0
                    ? '${today.workedHours}h'
                    : (isCheckedIn ? '0h' : '—'),
                color: const Color(0xFF0C2340),
                isAr: isAr,
              ),
              const SizedBox(width: 8),
              _buildAnalyticsStripItem(
                label: isAr ? 'إضافي اليوم' : 'Overtime',
                value: today != null && today.overtimeHours > 0
                    ? '${today.overtimeHours}h'
                    : (isCheckedIn ? '0h' : '—'),
                color: const Color(0xFF1E40AF),
                isAr: isAr,
              ),
              const SizedBox(width: 8),
              _buildAnalyticsStripItem(
                label: isAr ? 'تأخير اليوم' : 'Late',
                value: today != null && today.lateMinutes > 0
                    ? '${today.lateMinutes}m'
                    : (isCheckedIn ? '0m' : '—'),
                color: const Color(0xFFC59A30),
                isAr: isAr,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Quick Action Shortcut Row: Work Shifts & Attendance Records
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openShiftsCatalog,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF0C2340)
                              .withValues(alpha: 0.16),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C2340)
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.calendar_view_week_rounded,
                              size: 17,
                              color: Color(0xFF0C2340),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: isAr
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Text(
                                    strings.shiftsCountLabel,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 1,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  isAr ? 'عرض الورديات' : 'View Shifts',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF0C2340),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isAr
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            size: 18,
                            color: const Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _openAttendancePage,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF133863)
                              .withValues(alpha: 0.16),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFF133863)
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.history_rounded,
                              size: 17,
                              color: Color(0xFF133863),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: isAr
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Text(
                                    isAr ? 'سجلات الحضور' : 'Attendance Logs',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 1,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  isAr ? 'عرض السجل' : 'View History',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF133863),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isAr
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                            size: 18,
                            color: const Color(0xFF94A3B8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildShiftsKpiBanner({
    required AppStrings strings,
    required bool isAr,
  }) {
    final shiftCount =
        (_shiftsList != null && _shiftsList!.success && _shiftsList!.total > 0)
        ? _shiftsList!.total
        : 5;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openShiftsCatalog,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: EmporaTheme.brandGradient,
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.access_time_filled_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          strings.shiftsCountLabel,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C2340)
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFD4AF37)
                                  .withValues(alpha: 0.40),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            isAr ? 'ورديات معتمدة' : 'Active Schedules',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0C2340),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isAr
                          ? 'جدول الشفتات ومواعيد العمل والورديات الليلية'
                          : 'Shift schedules, working hours & night shifts',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (_loadingShifts)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Color(0xFF0C2340),
                        ),
                      ),
                    )
                  else
                    Text(
                      '$shiftCount',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0C2340),
                        height: 1,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAr ? 'عرض' : 'View',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF133863),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        isAr
                            ? Icons.arrow_back_ios_rounded
                            : Icons.arrow_forward_ios_rounded,
                        size: 10,
                        color: const Color(0xFF133863),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniPunchMetric({
    required String label,
    required String value,
    required IconData icon,
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: const Color(0xFF64748B)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 10.5,
                    color: const Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyticsStripItem({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.20)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── CHECK IN MODAL ──────────────────────────────────────────────────────────
  void _showCheckInModal(AppStrings strings, bool isAr) {
    final employeeId = _resolveEmployeeId();
    if (employeeId.isEmpty) {
      _showStunningAlert(
        title: isAr ? 'ملف الموظف غير مرتبط' : 'Employee Profile Not Linked',
        message: isAr
            ? 'حسابك الحالي غير مرتبط بملف موظف. يرجى التواصل مع إدارة الموارد البشرية لربط حسابك.'
            : 'Your account is not linked to an employee profile. Please contact HR or your system administrator.',
        isWarning: true,
        isAr: isAr,
      );
      return;
    }

    String selectedStatus = 'present';
    final notesController = TextEditingController(text: 'start working');
    bool isSubmitting = false;

    final companyId = _resolveCompanyId();
    final branchId =
        _detailedEmployee?.branch?.id ??
        _detailedEmployee?.branchId ??
        widget.session.branch?.id ??
        (_branchesList != null && _branchesList!.data.isNotEmpty
            ? _branchesList!.data.first.id
            : '6acde2f232dd0223de4114a8');
    final departmentId =
        _detailedEmployee?.departmentInfo?.id ??
        widget.session.user?.employee?.departmentInfo?.id ??
        (_departmentsList != null && _departmentsList!.data.isNotEmpty
            ? _departmentsList!.data.first.id
            : '6acde97f29a2ab518ea3cc76');
    final shiftId =
        _detailedEmployee?.shift?.id ??
        widget.session.shift?.id ??
        '6adca004aa75e1cafb73a424';

    BranchDetails? targetBranch;
    if (_branchesList != null && _branchesList!.data.isNotEmpty) {
      try {
        targetBranch = _branchesList!.data.firstWhere(
          (b) =>
              branchId.isNotEmpty &&
              (b.id == branchId || b.branchCode == branchId),
          orElse: () => _branchesList!.data.firstWhere(
            (b) =>
                b.branchNameEnglish.toLowerCase().contains('unaizah') ||
                b.branchNameArabic.contains('عنيزة'),
            orElse: () => _branchesList!.data.first,
          ),
        );
      } catch (_) {}
    }
    targetBranch ??= _detailedEmployee?.branch ?? widget.session.branch;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.82,
                minChildSize: 0.50,
                maxChildSize: 0.95,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Top Hero Card
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF064E3B),
                                  Color(0xFF065F46),
                                  Color(0xFF059669),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF059669)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const SizedBox(width: 36),
                                    Expanded(
                                      child: Center(
                                        child: Container(
                                          width: 44,
                                          height: 4.5,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.35,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.of(ctx).pop(),
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white.withValues(
                                            alpha: 0.15,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.20,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.fingerprint_rounded,
                                        color: Colors.white,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.confirmCheckIn,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isHeading: true,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            isAr
                                                ? 'تسجيل الحضور اليومي عبر التطبيق الذكي'
                                                : 'Daily smart punch check-in',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 12,
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Scrollable Body
                          Expanded(
                            child: ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.all(20),
                              children: [
                                // Attendance Status Picker
                                Text(
                                  strings.attendanceStatusLabel,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF334155),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setModalState(
                                          () => selectedStatus = 'present',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                            horizontal: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: selectedStatus == 'present'
                                                ? const Color(0xFF10B981)
                                                      .withValues(alpha: 0.12)
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: selectedStatus == 'present'
                                                  ? const Color(0xFF10B981)
                                                  : const Color(0xFFCBD5E1),
                                              width: selectedStatus == 'present'
                                                  ? 1.5
                                                  : 1,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.check_circle_rounded,
                                                size: 16,
                                                color:
                                                    selectedStatus == 'present'
                                                    ? const Color(0xFF059669)
                                                    : const Color(0xFF94A3B8),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isAr
                                                    ? 'حاضر (Present)'
                                                    : 'Present',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      selectedStatus ==
                                                          'present'
                                                      ? const Color(0xFF065F46)
                                                      : const Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => setModalState(
                                          () =>
                                              selectedStatus = 'business-trip',
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                            horizontal: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                selectedStatus ==
                                                    'business-trip'
                                                ? const Color(0xFF0284C7)
                                                      .withValues(alpha: 0.12)
                                                : Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color:
                                                  selectedStatus ==
                                                      'business-trip'
                                                  ? const Color(0xFF0284C7)
                                                  : const Color(0xFFCBD5E1),
                                              width:
                                                  selectedStatus ==
                                                      'business-trip'
                                                  ? 1.5
                                                  : 1,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.flight_takeoff_rounded,
                                                size: 16,
                                                color:
                                                    selectedStatus ==
                                                        'business-trip'
                                                    ? const Color(0xFF0284C7)
                                                    : const Color(0xFF94A3B8),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                isAr
                                                    ? 'مهمة عمل (Trip)'
                                                    : 'Business Trip',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      selectedStatus ==
                                                          'business-trip'
                                                      ? const Color(0xFF0369A1)
                                                      : const Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // Organization Details Card
                                _ExecutiveSectionCard(
                                  title: isAr
                                      ? 'بيانات التسجيل المعتمدة'
                                      : 'Punch Parameters',
                                  icon: Icons.domain_verification_rounded,
                                  accent: const Color(0xFF059669),
                                  isArabic: isAr,
                                  child: _TileGrid(
                                    isArabic: isAr,
                                    accent: const Color(0xFF059669),
                                    items: [
                                      _DetailItem(
                                        icon: Icons.storefront_rounded,
                                        label: isAr ? 'الفرع' : 'Branch',
                                        value:
                                            _detailedEmployee?.branch
                                                ?.displayName(isAr) ??
                                            (_branchesList != null &&
                                                    _branchesList!
                                                        .data
                                                        .isNotEmpty
                                                ? _branchesList!.data.first
                                                      .displayName(isAr)
                                                : 'Unaizah Branch'),
                                      ),
                                      _DetailItem(
                                        icon: Icons.domain_rounded,
                                        label: isAr ? 'القسم' : 'Department',
                                        value:
                                            _detailedEmployee?.departmentInfo
                                                ?.displayName(isAr) ??
                                            (_detailedEmployee
                                                        ?.department
                                                        .isNotEmpty ==
                                                    true
                                                ? _detailedEmployee!.department
                                                : (_departmentsList != null &&
                                                          _departmentsList!
                                                              .data
                                                              .isNotEmpty
                                                      ? _departmentsList!
                                                            .data
                                                            .first
                                                            .displayName(isAr)
                                                      : 'Information Technology')),
                                      ),
                                      _DetailItem(
                                        icon: Icons.schedule_rounded,
                                        label: isAr ? 'الوردية' : 'Shift',
                                        value:
                                            _detailedEmployee?.shift
                                                ?.displayName(isAr) ??
                                            (isAr
                                                ? 'دوام صباحي'
                                                : 'Morning Shift'),
                                      ),
                                      _DetailItem(
                                        icon: Icons.event_available_rounded,
                                        label: isAr
                                            ? 'حالة التسجيل'
                                            : 'Punch Status',
                                        value: selectedStatus == 'present'
                                            ? (isAr ? 'حاضر' : 'Present')
                                            : (isAr
                                                  ? 'مهمة عمل'
                                                  : 'Business Trip'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Notes Input
                                Text(
                                  strings.notesLabel,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF334155),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  child: TextField(
                                    controller: notesController,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: isAr
                                          ? 'أدخل ملاحظاتك هنا...'
                                          : 'Enter notes here...',
                                      hintStyle: const TextStyle(
                                        fontSize: 12.5,
                                        color: Color(0xFF94A3B8),
                                      ),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Submit Button
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: isSubmitting
                                        ? null
                                        : () async {
                                            // 1. Confirmation Dialog (Yes / No)
                                            final confirmed = await showDialog<bool>(
                                              context: context,
                                              builder: (dialogCtx) => Directionality(
                                                textDirection: isAr
                                                    ? TextDirection.rtl
                                                    : TextDirection.ltr,
                                                child: AlertDialog(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          22,
                                                        ),
                                                  ),
                                                  backgroundColor: Colors.white,
                                                  titlePadding:
                                                      const EdgeInsets.fromLTRB(
                                                        20,
                                                        20,
                                                        20,
                                                        10,
                                                      ),
                                                  contentPadding:
                                                      const EdgeInsets.fromLTRB(
                                                        20,
                                                        10,
                                                        20,
                                                        20,
                                                      ),
                                                  actionsPadding:
                                                      const EdgeInsets.fromLTRB(
                                                        16,
                                                        0,
                                                        16,
                                                        16,
                                                      ),
                                                  title: Row(
                                                    children: [
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              8,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              const Color(
                                                                0xFF10B981,
                                                              ).withValues(
                                                                alpha: 0.12,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        child: const Icon(
                                                          Icons
                                                              .fingerprint_rounded,
                                                          color: Color(
                                                            0xFF10B981,
                                                          ),
                                                          size: 22,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Text(
                                                          isAr
                                                              ? 'تأكيد تسجيل الحضور'
                                                              : 'Confirm Check-In',
                                                          style:
                                                              EmporaTheme.font(
                                                                isArabic: isAr,
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color:
                                                                    const Color(
                                                                      0xFF0F172A,
                                                                    ),
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  content: Text(
                                                    isAr
                                                        ? 'هل أنت متأكد من تسجيل الحضور الآن؟ سيتم فحص موقعك الجغرافي للتحقق من التواجد في مقر الفرع.'
                                                        : 'Are you sure you want to record your check-in now? Your GPS location will be verified within the branch perimeter.',
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 13,
                                                      color: const Color(
                                                        0xFF475569,
                                                      ),
                                                      height: 1.45,
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                            dialogCtx,
                                                          ).pop(false),
                                                      style: TextButton.styleFrom(
                                                        foregroundColor:
                                                            const Color(
                                                              0xFF64748B,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 14,
                                                              vertical: 8,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isAr
                                                            ? 'إلغاء'
                                                            : 'Cancel',
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 13.5,
                                                          color: const Color(
                                                            0xFF64748B,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    ElevatedButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                            dialogCtx,
                                                          ).pop(true),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            const Color(
                                                              0xFF10B981,
                                                            ),
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 18,
                                                              vertical: 10,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isAr
                                                            ? 'نعم، تسجيل'
                                                            : 'Yes, Check In',
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 13.5,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );

                                            if (confirmed != true) return;

                                            setModalState(
                                              () => isSubmitting = true,
                                            );

                                            // 2. GPS Location & Geofence Validation
                                            final isRemote =
                                                _isCurrentUserRemote();
                                            String? gpsCoordinates;
                                            if (selectedStatus !=
                                                'business_trip') {
                                              try {
                                                final serviceEnabled =
                                                    await Geolocator.isLocationServiceEnabled();
                                                if (!serviceEnabled &&
                                                    !isRemote) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'خدمة الموقع معطلة'
                                                        : 'Location Services Disabled',
                                                    message: isAr
                                                        ? 'يرجى تفعيل خدمة تحديد الموقع (GPS) في هاتفك لتسجيل الحضور.'
                                                        : 'Please enable GPS location services in your phone settings to check in.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                LocationPermission permission =
                                                    await Geolocator.checkPermission();
                                                if (permission ==
                                                        LocationPermission
                                                            .denied &&
                                                    !isRemote) {
                                                  permission =
                                                      await Geolocator.requestPermission();
                                                  if (permission ==
                                                          LocationPermission
                                                              .denied &&
                                                      !isRemote) {
                                                    setModalState(
                                                      () =>
                                                          isSubmitting = false,
                                                    );
                                                    _showStunningAlert(
                                                      title: isAr
                                                          ? 'صلاحية الموقع مطلوبة'
                                                          : 'Location Permission Required',
                                                      message: isAr
                                                          ? 'يرجى منح التطبيق صلاحية الوصول إلى الموقع الجغرافي لتسجيل الحضور.'
                                                          : 'Please allow location permission to verify your check-in location.',
                                                      isWarning: true,
                                                      isAr: isAr,
                                                    );
                                                    return;
                                                  }
                                                }

                                                if (permission ==
                                                        LocationPermission
                                                            .deniedForever &&
                                                    !isRemote) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'صلاحية الموقع محظورة'
                                                        : 'Location Permission Denied',
                                                    message: isAr
                                                        ? 'صلاحية الموقع محظورة في إعدادات الهاتف. يرجى تفعيلها يدوياً لتسجيل الحضور.'
                                                        : 'Location permission is permanently denied. Please enable it in device Settings to check in.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                Position? position;
                                                try {
                                                  position =
                                                      await Geolocator.getCurrentPosition(
                                                        locationSettings:
                                                            const LocationSettings(
                                                              accuracy:
                                                                  LocationAccuracy
                                                                      .high,
                                                              timeLimit:
                                                                  Duration(
                                                                    seconds: 8,
                                                                  ),
                                                            ),
                                                      );
                                                } catch (locErr) {
                                                  debugPrint(
                                                    '[CheckIn] Current position timed out/failed ($locErr), attempting last known position...',
                                                  );
                                                  try {
                                                    position =
                                                        await Geolocator.getLastKnownPosition();
                                                  } catch (_) {}
                                                }

                                                if (position == null &&
                                                    !isRemote) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'تعذر تحديد موقع GPS'
                                                        : 'GPS Location Required',
                                                    message: isAr
                                                        ? 'لم نتمكن من التقاط إشارة GPS للتحقق من تواجدك بمقر العمل (نطاق 50 م).\nيرجى التأكد من تشغيل الـ GPS والتواجد في مقر الفرع ثم إعادة المحاولة.'
                                                        : 'Could not obtain a GPS signal to verify your presence at the branch premises (50m range).\nPlease ensure GPS is active and you are located at the branch before checking in.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                if (position != null) {
                                                  gpsCoordinates =
                                                      '${position.latitude},${position.longitude}';
                                                }

                                                if ((targetBranch == null ||
                                                        targetBranch
                                                                ?.latitude ==
                                                            null ||
                                                        targetBranch
                                                                ?.radiusInMeters ==
                                                            null) &&
                                                    branchId.isNotEmpty) {
                                                  try {
                                                    final directBranch =
                                                        await _authService
                                                            .fetchBranchById(
                                                              branchId,
                                                              accessToken:
                                                                  widget
                                                                      .session
                                                                      .tokens
                                                                      ?.accessToken ??
                                                                  '',
                                                            );
                                                    if (directBranch != null) {
                                                      targetBranch =
                                                          directBranch;
                                                    }
                                                  } catch (_) {}
                                                }

                                                final branchRaw =
                                                    targetBranch?.raw ??
                                                    _detailedEmployee
                                                        ?.branch
                                                        ?.raw ??
                                                    widget.session.branch?.raw;
                                                final resolvedCoords =
                                                    GeofenceService.extractBranchCoordinates(
                                                      targetBranch ?? branchRaw,
                                                    ) ??
                                                    {
                                                      'lat': GeofenceService
                                                          .defaultCompanyLat,
                                                      'lng': GeofenceService
                                                          .defaultCompanyLon,
                                                    };

                                                final double radius =
                                                    (targetBranch
                                                                ?.radiusInMeters !=
                                                            null &&
                                                        targetBranch!
                                                                .radiusInMeters! >
                                                            0)
                                                    ? targetBranch!
                                                          .radiusInMeters!
                                                          .toDouble()
                                                    : GeofenceService.extractBranchRadius(
                                                        targetBranch ??
                                                            branchRaw,
                                                        fallbackRadius: 50.0,
                                                      );
                                                final maxAllowedRadius = radius;

                                                if (!isRemote &&
                                                    position != null) {
                                                  final distance =
                                                      Geolocator.distanceBetween(
                                                        position.latitude,
                                                        position.longitude,
                                                        resolvedCoords['lat']!,
                                                        resolvedCoords['lng']!,
                                                      );

                                                  if (distance >
                                                      maxAllowedRadius) {
                                                    setModalState(
                                                      () =>
                                                          isSubmitting = false,
                                                    );
                                                    final branchName = isAr
                                                        ? (targetBranch
                                                                      ?.branchNameArabic
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? targetBranch!
                                                                    .branchNameArabic
                                                              : 'مقر العمل')
                                                        : (targetBranch
                                                                      ?.branchNameEnglish
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? targetBranch!
                                                                    .branchNameEnglish
                                                              : 'Branch Office');
                                                    _showStunningAlert(
                                                      title: isAr
                                                          ? 'خارج نطاق الحضور الجغرافي'
                                                          : 'Outside Office Range',
                                                      message: isAr
                                                          ? 'أنت على بعد ${GeofenceService.formatDistance(distance, true)} من موقع $branchName.\nالحد المسموح به هو ${GeofenceService.formatDistance(maxAllowedRadius, true)} وفق نطاق الفرع.\nيرجى التواجد داخل مقر العمل لتسجيل الحضور.'
                                                          : 'You are ${GeofenceService.formatDistance(distance, false)} away from $branchName.\nMaximum allowed radius is ${GeofenceService.formatDistance(maxAllowedRadius, false)} based on branch geofence.\nPlease be within the branch premises to check in.',
                                                      isWarning: true,
                                                      isAr: isAr,
                                                    );
                                                    return;
                                                  }
                                                }
                                              } catch (e) {
                                                if (!isRemote) {
                                                  debugPrint(
                                                    '[CheckIn] Location verification exception: $e',
                                                  );
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'خطأ في التحقق من الموقع'
                                                        : 'Location Verification Error',
                                                    message: isAr
                                                        ? 'حدث خطأ أثناء محاولة التحقق من موقعك الجغرافي. لا يمكن تسجيل الحضور خارج نطاق الفرع (50 م).'
                                                        : 'An error occurred while verifying your GPS location. Check-in is not permitted outside the 50m branch zone.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }
                                              }
                                            } else {
                                              try {
                                                final position =
                                                    await Geolocator.getCurrentPosition(
                                                      locationSettings:
                                                          const LocationSettings(
                                                            accuracy:
                                                                LocationAccuracy
                                                                    .medium,
                                                            timeLimit: Duration(
                                                              seconds: 5,
                                                            ),
                                                          ),
                                                    );
                                                gpsCoordinates =
                                                    '${position.latitude},${position.longitude}';
                                              } catch (_) {}
                                            }

                                            final accessToken =
                                                widget
                                                    .session
                                                    .tokens
                                                    ?.accessToken ??
                                                '';
                                            final now = DateTime.now().toUtc();
                                            final dateStr =
                                                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

                                            final payload = <String, dynamic>{
                                              'companyId': companyId,
                                              'employeeId': employeeId,
                                              'branchId': branchId,
                                              'departmentId': departmentId,
                                              'shiftId': shiftId,
                                              'date': dateStr,
                                              'checkIn': now.toIso8601String(),
                                              'attendanceStatus':
                                                  selectedStatus,
                                              'device': Platform.isIOS
                                                  ? 'iPhone Mobile App'
                                                  : 'Android Mobile App',
                                              'ipAddress':
                                                  await GeofenceService.getPublicIp(),
                                              if (gpsCoordinates != null)
                                                'gps': gpsCoordinates,
                                              'notes':
                                                  notesController.text
                                                      .trim()
                                                      .isNotEmpty
                                                  ? notesController.text.trim()
                                                  : 'start working',
                                              'approvedBy': employeeId,
                                              'createdBy': employeeId,
                                              'updatedBy': employeeId,
                                            };

                                            final res = await _authService
                                                .recordCheckIn(
                                                  payload,
                                                  accessToken: accessToken,
                                                );

                                            if (!mounted || !ctx.mounted)
                                              return;
                                            Navigator.of(ctx).pop();

                                            if (res.success) {
                                              if (res.record != null) {
                                                setState(
                                                  () => _todayAttendance =
                                                      res.record,
                                                );
                                              }
                                              _loadAttendanceData();
                                              _loadDashboardCounts();
                                              AppUpdateBus.notify(
                                                HrUpdateType.attendance,
                                              );
                                              final rec = res.record;
                                              if (rec != null && rec.isLate) {
                                                _showStunningAlert(
                                                  title: isAr
                                                      ? 'تنبيه: تم تسجيل حضور متأخر'
                                                      : 'Notice: Late Check-In Recorded',
                                                  message: isAr
                                                      ? 'تم تسجيل حضورك بتأخير قدره ${rec.lateMinutes} دقيقة (${rec.numberOfHoursOfDelay.toStringAsFixed(2)} ساعة).'
                                                      : 'You checked in ${rec.lateMinutes} min late (${rec.numberOfHoursOfDelay.toStringAsFixed(2)} hrs delay).',
                                                  isWarning: true,
                                                  isAr: isAr,
                                                );
                                              } else {
                                                _showStunningAlert(
                                                  title: isAr
                                                      ? 'تم تسجيل الحضور بنجاح!'
                                                      : 'Checked In Successfully!',
                                                  message:
                                                      res.message.isNotEmpty
                                                      ? res.message
                                                      : strings.checkInSuccess,
                                                  isSuccess: true,
                                                  isAr: isAr,
                                                );
                                              }
                                            } else {
                                              _showStunningAlert(
                                                title: isAr
                                                    ? 'تنبيه تسجيل الحضور'
                                                    : 'Attendance Alert',
                                                message: res.statusCode == 409
                                                    ? (isAr
                                                          ? 'تم تسجيل الحضور مسبقاً لهذا الموظف في هذا اليوم.'
                                                          : res.message)
                                                    : res.message,
                                                isWarning:
                                                    res.statusCode == 409,
                                                isAr: isAr,
                                              );
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF10B981),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    Colors.white,
                                                  ),
                                            ),
                                          )
                                        : Text(
                                            strings.confirmCheckIn,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  // ─── CHECK OUT MODAL ─────────────────────────────────────────────────────────
  void _showCheckOutModal(
    AppStrings strings,
    bool isAr,
    AttendanceRecord record,
  ) {
    bool isSubmitting = false;
    final companyId = _resolveCompanyId();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.65,
                minChildSize: 0.40,
                maxChildSize: 0.85,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Top Hero Card
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF881337),
                                  Color(0xFFBE123C),
                                  Color(0xFFF43F5E),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFF43F5E)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const SizedBox(width: 36),
                                    Expanded(
                                      child: Center(
                                        child: Container(
                                          width: 44,
                                          height: 4.5,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.35,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.of(ctx).pop(),
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white.withValues(
                                            alpha: 0.15,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.20,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.logout_rounded,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.confirmCheckOut,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isHeading: true,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            isAr
                                                ? 'تسجيل مغادرة الوردية وإغلاق الدوام'
                                                : 'End shift & smart punch check-out',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 12,
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Body
                          Expanded(
                            child: ListView(
                              controller: scrollController,
                              padding: const EdgeInsets.all(20),
                              children: [
                                _ExecutiveSectionCard(
                                  title: isAr
                                      ? 'ملخص حضور اليوم'
                                      : 'Today Punch Summary',
                                  icon: Icons.timer_outlined,
                                  accent: const Color(0xFFF43F5E),
                                  isArabic: isAr,
                                  child: _TileGrid(
                                    isArabic: isAr,
                                    accent: const Color(0xFFF43F5E),
                                    items: [
                                      _DetailItem(
                                        icon: Icons.login_rounded,
                                        label: strings.checkInTimeLabel,
                                        value: _formatTime(record.checkIn),
                                      ),
                                      _DetailItem(
                                        icon: Icons.tag_rounded,
                                        label: isAr
                                            ? 'معرف الحركة'
                                            : 'Attendance ID',
                                        value: record.attendanceId,
                                      ),
                                      _DetailItem(
                                        icon: Icons.calendar_today_rounded,
                                        label: isAr ? 'التاريخ' : 'Date',
                                        value: _formatDate(record.date),
                                      ),
                                      _DetailItem(
                                        icon: Icons.storefront_rounded,
                                        label: isAr ? 'الفرع' : 'Branch',
                                        value: record.branchDisplayName(isAr),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 24),

                                // Submit Check Out Button
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: isSubmitting
                                        ? null
                                        : () async {
                                            final confirmed = await showDialog<bool>(
                                              context: context,
                                              builder: (dialogCtx) => Directionality(
                                                textDirection: isAr
                                                    ? TextDirection.rtl
                                                    : TextDirection.ltr,
                                                child: AlertDialog(
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          22,
                                                        ),
                                                  ),
                                                  backgroundColor: Colors.white,
                                                  titlePadding:
                                                      const EdgeInsets.fromLTRB(
                                                        20,
                                                        20,
                                                        20,
                                                        10,
                                                      ),
                                                  contentPadding:
                                                      const EdgeInsets.fromLTRB(
                                                        20,
                                                        10,
                                                        20,
                                                        20,
                                                      ),
                                                  actionsPadding:
                                                      const EdgeInsets.fromLTRB(
                                                        16,
                                                        0,
                                                        16,
                                                        16,
                                                      ),
                                                  title: Row(
                                                    children: [
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              8,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              const Color(
                                                                0xFFF43F5E,
                                                              ).withValues(
                                                                alpha: 0.12,
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        child: const Icon(
                                                          Icons.logout_rounded,
                                                          color: Color(
                                                            0xFFF43F5E,
                                                          ),
                                                          size: 22,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Text(
                                                          isAr
                                                              ? 'تأكيد تسجيل الانصراف'
                                                              : 'Confirm Check-Out',
                                                          style:
                                                              EmporaTheme.font(
                                                                isArabic: isAr,
                                                                fontSize: 16,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color:
                                                                    const Color(
                                                                      0xFF0F172A,
                                                                    ),
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  content: Text(
                                                    isAr
                                                        ? 'هل أنت متأكد من تسجيل الانصراف وإنهاء فترة العمل لليوم؟'
                                                        : 'Are you sure you want to record your check-out and end your work shift for today?',
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 13,
                                                      color: const Color(
                                                        0xFF475569,
                                                      ),
                                                      height: 1.45,
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                            dialogCtx,
                                                          ).pop(false),
                                                      style: TextButton.styleFrom(
                                                        foregroundColor:
                                                            const Color(
                                                              0xFF64748B,
                                                            ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 14,
                                                              vertical: 8,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isAr
                                                            ? 'إلغاء'
                                                            : 'Cancel',
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 13.5,
                                                          color: const Color(
                                                            0xFF64748B,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    ElevatedButton(
                                                      onPressed: () =>
                                                          Navigator.of(
                                                            dialogCtx,
                                                          ).pop(true),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            const Color(
                                                              0xFFF43F5E,
                                                            ),
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 18,
                                                              vertical: 10,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isAr
                                                            ? 'نعم، انصراف'
                                                            : 'Yes, Check Out',
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 13.5,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );

                                            if (confirmed != true) return;

                                            setModalState(
                                              () => isSubmitting = true,
                                            );

                                            // 0. Verify branch geofence radius from API locationRange before Check-Out
                                            final isRemote =
                                                _isCurrentUserRemote();
                                            BranchDetails? targetBranch;
                                            final bId =
                                                _detailedEmployee?.branch?.id ??
                                                _detailedEmployee?.branchId ??
                                                widget.session.branch?.id ??
                                                '';
                                            if (_branchesList != null &&
                                                _branchesList!
                                                    .data
                                                    .isNotEmpty) {
                                              try {
                                                targetBranch = _branchesList!
                                                    .data
                                                    .firstWhere(
                                                      (b) =>
                                                          bId.isNotEmpty &&
                                                          (b.id == bId ||
                                                              b.branchCode ==
                                                                  bId),
                                                      orElse: () => _branchesList!
                                                          .data
                                                          .firstWhere(
                                                            (b) =>
                                                                b.branchNameEnglish
                                                                    .toLowerCase()
                                                                    .contains(
                                                                      'unaizah',
                                                                    ) ||
                                                                b.branchNameArabic
                                                                    .contains(
                                                                      'عنيزة',
                                                                    ),
                                                            orElse: () =>
                                                                _branchesList!
                                                                    .data
                                                                    .first,
                                                          ),
                                                    );
                                              } catch (_) {}
                                            }
                                            targetBranch ??=
                                                _detailedEmployee?.branch ??
                                                widget.session.branch;

                                            if ((targetBranch == null ||
                                                    targetBranch?.latitude ==
                                                        null ||
                                                    targetBranch
                                                            ?.radiusInMeters ==
                                                        null) &&
                                                bId.isNotEmpty) {
                                              try {
                                                final directBranch =
                                                    await _authService
                                                        .fetchBranchById(
                                                          bId,
                                                          accessToken:
                                                              widget
                                                                  .session
                                                                  .tokens
                                                                  ?.accessToken ??
                                                              '',
                                                        );
                                                if (directBranch != null)
                                                  targetBranch = directBranch;
                                              } catch (_) {}
                                            }

                                            final branchRaw =
                                                targetBranch?.raw ??
                                                _detailedEmployee
                                                    ?.branch
                                                    ?.raw ??
                                                widget.session.branch?.raw;
                                            final resolvedCoords =
                                                GeofenceService.extractBranchCoordinates(
                                                  targetBranch ?? branchRaw,
                                                ) ??
                                                {
                                                  'lat': GeofenceService
                                                      .defaultCompanyLat,
                                                  'lng': GeofenceService
                                                      .defaultCompanyLon,
                                                };

                                            if (resolvedCoords != null) {
                                              try {
                                                bool serviceEnabled =
                                                    await Geolocator.isLocationServiceEnabled();
                                                if (!serviceEnabled &&
                                                    !isRemote) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'خدمة تحديد الموقع معطلة'
                                                        : 'Location Services Disabled',
                                                    message: isAr
                                                        ? 'يرجى تفعيل خدمة الموقع (GPS) من إعدادات الهاتف لتسجيل الانصراف.'
                                                        : 'Please enable GPS location services to record check-out.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                LocationPermission permission =
                                                    await Geolocator.checkPermission();
                                                if (permission ==
                                                    LocationPermission.denied) {
                                                  permission =
                                                      await Geolocator.requestPermission();
                                                  if (permission ==
                                                      LocationPermission
                                                          .denied) {
                                                    setModalState(
                                                      () =>
                                                          isSubmitting = false,
                                                    );
                                                    _showStunningAlert(
                                                      title: isAr
                                                          ? 'صلاحية الموقع مطلوبة'
                                                          : 'Location Permission Required',
                                                      message: isAr
                                                          ? 'يلزم منح تطبيق الموارد البشرية صلاحية الوصول للموقع للتحقق من التواجد بمقر العمل.'
                                                          : 'Location permission is required to verify your workplace presence for check-out.',
                                                      isWarning: true,
                                                      isAr: isAr,
                                                    );
                                                    return;
                                                  }
                                                }

                                                if (permission ==
                                                    LocationPermission
                                                        .deniedForever) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'صلاحية الموقع محظورة'
                                                        : 'Location Permission Denied',
                                                    message: isAr
                                                        ? 'صلاحية الموقع محظورة في إعدادات الهاتف. يرجى تفعيلها يدوياً لتسجيل الانصراف.'
                                                        : 'Location permission is permanently denied. Please enable it in device Settings to check out.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                Position? position;
                                                try {
                                                  position =
                                                      await Geolocator.getCurrentPosition(
                                                        locationSettings:
                                                            const LocationSettings(
                                                              accuracy:
                                                                  LocationAccuracy
                                                                      .high,
                                                              timeLimit:
                                                                  Duration(
                                                                    seconds: 8,
                                                                  ),
                                                            ),
                                                      );
                                                } catch (locErr) {
                                                  debugPrint(
                                                    '[CheckOut] Current position timed out/failed ($locErr), attempting last known position...',
                                                  );
                                                  try {
                                                    position =
                                                        await Geolocator.getLastKnownPosition();
                                                  } catch (_) {}
                                                }

                                                if (position == null &&
                                                    !isRemote) {
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'تعذر تحديد موقع GPS'
                                                        : 'GPS Location Required',
                                                    message: isAr
                                                        ? 'لم نتمكن من التقاط إشارة GPS للتحقق من تواجدك بمقر العمل لتسجيل الانصراف.\nيرجى التأكد من تشغيل الـ GPS والتواجد في مقر الفرع ثم إعادة المحاولة.'
                                                        : 'Could not obtain a GPS signal to verify your presence at the branch premises for check-out.\nPlease ensure GPS is active and try again.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }

                                                final double radius =
                                                    (targetBranch
                                                                ?.radiusInMeters !=
                                                            null &&
                                                        targetBranch!
                                                                .radiusInMeters! >
                                                            0)
                                                    ? targetBranch!
                                                          .radiusInMeters!
                                                          .toDouble()
                                                    : GeofenceService.extractBranchRadius(
                                                        targetBranch ??
                                                            branchRaw,
                                                        fallbackRadius: 50.0,
                                                      );
                                                final maxAllowedRadius = radius;

                                                if (!isRemote &&
                                                    position != null) {
                                                  final distance =
                                                      Geolocator.distanceBetween(
                                                        position.latitude,
                                                        position.longitude,
                                                        resolvedCoords['lat']!,
                                                        resolvedCoords['lng']!,
                                                      );

                                                  if (distance >
                                                      maxAllowedRadius) {
                                                    setModalState(
                                                      () =>
                                                          isSubmitting = false,
                                                    );
                                                    final branchName = isAr
                                                        ? (targetBranch
                                                                      ?.branchNameArabic
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? targetBranch!
                                                                    .branchNameArabic
                                                              : 'مقر العمل')
                                                        : (targetBranch
                                                                      ?.branchNameEnglish
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? targetBranch!
                                                                    .branchNameEnglish
                                                              : 'Branch Office');
                                                    _showStunningAlert(
                                                      title: isAr
                                                          ? 'خارج نطاق الانصراف الجغرافي'
                                                          : 'Outside Office Range',
                                                      message: isAr
                                                          ? 'أنت على بعد ${GeofenceService.formatDistance(distance, true)} من موقع $branchName.\nالحد المسموح به هو ${GeofenceService.formatDistance(maxAllowedRadius, true)} وفق نطاق الفرع.\nيرجى التواجد داخل مقر العمل لتسجيل الانصراف.'
                                                          : 'You are ${GeofenceService.formatDistance(distance, false)} away from $branchName.\nMaximum allowed radius is ${GeofenceService.formatDistance(maxAllowedRadius, false)} based on branch geofence.\nPlease be within the branch premises to check out.',
                                                      isWarning: true,
                                                      isAr: isAr,
                                                    );
                                                    return;
                                                  }
                                                }
                                              } catch (e) {
                                                if (!isRemote) {
                                                  debugPrint(
                                                    '[CheckOut] Location verification exception: $e',
                                                  );
                                                  setModalState(
                                                    () => isSubmitting = false,
                                                  );
                                                  _showStunningAlert(
                                                    title: isAr
                                                        ? 'خطأ في التحقق من الموقع'
                                                        : 'Location Verification Error',
                                                    message: isAr
                                                        ? 'حدث خطأ أثناء محاولة التحقق من موقعك الجغرافي. لا يمكن تسجيل الانصراف خارج نطاق الفرع (50 م).'
                                                        : 'An error occurred while verifying your GPS location. Check-out is not permitted outside the branch perimeter.',
                                                    isWarning: true,
                                                    isAr: isAr,
                                                  );
                                                  return;
                                                }
                                              }
                                            }

                                            final accessToken =
                                                widget
                                                    .session
                                                    .tokens
                                                    ?.accessToken ??
                                                '';
                                            final now = DateTime.now().toUtc();

                                            final payload = <String, dynamic>{
                                              'checkOut': now.toIso8601String(),
                                              'shiftId':
                                                  record.shiftId.isNotEmpty
                                                  ? record.shiftId
                                                  : (_detailedEmployee
                                                            ?.shift
                                                            ?.id ??
                                                        '6adca004aa75e1cafb73a424'),
                                              'companyId': companyId,
                                            };

                                            final res = await _authService
                                                .recordCheckOut(
                                                  record.id,
                                                  payload,
                                                  accessToken: accessToken,
                                                );

                                            if (!mounted || !ctx.mounted)
                                              return;
                                            Navigator.of(ctx).pop();

                                            if (res.success) {
                                              if (res.record != null) {
                                                setState(
                                                  () => _todayAttendance =
                                                      res.record,
                                                );
                                              }
                                              _loadAttendanceData();
                                              _loadDashboardCounts();
                                              AppUpdateBus.notify(
                                                HrUpdateType.attendance,
                                              );
                                              final rec = res.record ?? record;
                                              if (rec.earlyLeaveMinutes > 0) {
                                                _showStunningAlert(
                                                  title: isAr
                                                      ? 'تم تسجيل الانصراف'
                                                      : 'Checked Out',
                                                  message: isAr
                                                      ? 'تم تسجيل الانصراف مع خروج مبكر بـ ${rec.earlyLeaveMinutes} دقيقة. ساعات العمل: ${rec.workedHours}h.'
                                                      : 'Checked out with early departure (${rec.earlyLeaveMinutes}m early). Total worked hours: ${rec.workedHours}h.',
                                                  isWarning: true,
                                                  isAr: isAr,
                                                );
                                              } else {
                                                _showStunningAlert(
                                                  title: isAr
                                                      ? 'تم تسجيل الانصراف بنجاح!'
                                                      : 'Checked Out Successfully!',
                                                  message: isAr
                                                      ? 'ساعات العمل المنجزة اليوم: ${rec.workedHours}h • الساعات الإضافية: ${rec.overtimeHours}h.'
                                                      : 'Shift completed! Total hours: ${rec.workedHours}h • Overtime: ${rec.overtimeHours}h.',
                                                  isSuccess: true,
                                                  isAr: isAr,
                                                );
                                              }
                                            } else {
                                              _showStunningAlert(
                                                title: isAr
                                                    ? 'تنبيه تسجيل الانصراف'
                                                    : 'Check-Out Alert',
                                                message: res.message,
                                                isWarning: true,
                                                isAr: isAr,
                                              );
                                            }
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFF43F5E),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: isSubmitting
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    Colors.white,
                                                  ),
                                            ),
                                          )
                                        : Text(
                                            strings.confirmCheckOut,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  // ─── STUNNING ALERT DIALOG ───────────────────────────────────────────────────
  void _showStunningAlert({
    required String title,
    required String message,
    bool isSuccess = false,
    bool isWarning = false,
    required bool isAr,
  }) {
    final primaryColor = isSuccess
        ? const Color(0xFF10B981)
        : (isWarning ? const Color(0xFFF59E0B) : const Color(0xFFF43F5E));

    final iconData = isSuccess
        ? Icons.check_circle_rounded
        : (isWarning
              ? Icons.warning_amber_rounded
              : Icons.error_outline_rounded);

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.18),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.28),
                      width: 2,
                    ),
                  ),
                  child: Icon(iconData, color: primaryColor, size: 34),
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 17.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13,
                    color: const Color(0xFF64748B),
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      isAr ? 'حسناً' : 'OK',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── SHIFTS CATALOG & DETAIL MODAL ─────────────────────────────────────────

  Widget _buildShiftsCatalogSection({
    required List<ShiftDetails> shifts,
    required int total,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    return _ExecutiveSectionCard(
      title: strings.shiftsCatalogTitle,
      icon: Icons.calendar_view_week_rounded,
      accent: EmporaTheme.magentaViolet,
      trailingBadge: total > 0 ? '$total ${isAr ? "ورديات" : "shifts"}' : null,
      isArabic: isAr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.shiftsCatalogSubtitle,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
              TextButton(
                onPressed: _openShiftsCatalog,
                style: TextButton.styleFrom(
                  foregroundColor: EmporaTheme.magentaViolet,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.viewAllShifts,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      isAr
                          ? Icons.arrow_back_rounded
                          : Icons.arrow_forward_rounded,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoading && shifts.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (shifts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  strings.noShiftsFound,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ...shifts
                .take(3)
                .map((shift) => _buildShiftCardItem(shift, isAr, strings)),
        ],
      ),
    );
  }

  Widget _buildShiftCardItem(
    ShiftDetails shift,
    bool isAr,
    AppStrings strings,
  ) {
    final isNight = shift.isNightShift;
    final isRemote = shift.isRemotely;

    return GestureDetector(
      onTap: () => _showShiftDetailModal(shift, isAr, strings),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isNight
                    ? const Color(0xFF4338CA).withValues(alpha: 0.12)
                    : const Color(0xFFF59E0B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isNight ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                color: isNight
                    ? const Color(0xFF4338CA)
                    : const Color(0xFFD97706),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shift.displayName(isAr),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${shift.startTime} – ${shift.endTime}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ),
                      if (shift.workingHours != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${shift.workingHours} ${isAr ? "ساعات" : "hrs"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      if (isRemote)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAr ? 'عن بُعد' : 'Remote',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF059669),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: const Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ─── ASSETS MANAGEMENT CATALOG SECTION ──────────────────────────────────────

  Widget _buildAssetsCatalogSection({
    required List<MyAssetData> assets,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    const accent = Color(0xFF0D9488);
    final currentAssets = assets.where((e) => e.assignment.isActive).toList();
    final returnedAssets = assets.where((e) => !e.assignment.isActive).toList();
    final filteredAssets = _assetFilter == 'returned'
        ? returnedAssets
        : currentAssets;

    return _ExecutiveSectionCard(
      title: isAr ? 'إدارة الأصول' : 'Assets Management',
      icon: Icons.inventory_2_rounded,
      accent: accent,
      trailingBadge: filteredAssets.isNotEmpty
          ? '${filteredAssets.length} ${isAr ? "أصول" : "assets"}'
          : null,
      isArabic: isAr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _assetFilter == 'returned'
                      ? (isAr
                            ? 'الأصول التي تم إرجاعها سابقاً'
                            : 'Previously returned company assets')
                      : (isAr
                            ? 'الأصول والعهد المخصصة لك حالياً'
                            : 'Company assets currently assigned to you'),
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MyAssetScreen(
                        employeeId: _resolveEmployeeId(),
                        baseUrl: AuthService.baseUrl,
                        token: widget.session.tokens?.accessToken ?? '',
                      ),
                    ),
                  ).then((_) {
                    if (mounted) _loadMyAssetsData(silent: true);
                  });
                },
                style: TextButton.styleFrom(
                  foregroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    /*  Text(
                      isAr ? 'عرض التفاصيل' : 'View Details',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),*/
                    //const SizedBox(width: 4),

                    /* Icon(
                      isAr
                          ? Icons.arrow_back_rounded
                          : Icons.arrow_forward_rounded,
                      size: 14,
                    ),*/
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildAssetFilterChip(
                  label: isAr ? 'الأصول الحالية' : 'Current Asset',
                  count: currentAssets.length,
                  isSelected: _assetFilter == 'current',
                  isArabic: isAr,
                  onTap: () => setState(() => _assetFilter = 'current'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildAssetFilterChip(
                  label: isAr ? 'الأصول المُرجَعة' : 'Returned Asset',
                  count: returnedAssets.length,
                  isSelected: _assetFilter == 'returned',
                  isArabic: isAr,
                  onTap: () => setState(() => _assetFilter = 'returned'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (isLoading && assets.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (filteredAssets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  _assetFilter == 'returned'
                      ? (isAr
                            ? 'لا توجد أصول مُرجَعة'
                            : 'No returned assets found')
                      : (isAr
                            ? 'لا توجد أصول مخصصة لك حالياً'
                            : 'No current assets assigned to you'),
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            )
          else
            ...filteredAssets.map((item) => _buildAssetCardItem(item, isAr)),
        ],
      ),
    );
  }

  Widget _buildAssetFilterChip({
    required String label,
    required int count,
    required bool isSelected,
    required bool isArabic,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: isSelected
              ? EmporaTheme.goldBorder
              : Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EmporaTheme.font(
                  isArabic: isArabic,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : const Color(0xFF334155),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.20)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: EmporaTheme.font(
                  isArabic: false,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : const Color(0xFF475569),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssetCardItem(MyAssetData item, bool isAr) {
    final assignment = item.assignment;
    final assignedDate = assignment.assignedDate;
    final dateText = assignedDate == null
        ? '—'
        : '${assignedDate.day.toString().padLeft(2, '0')}/${assignedDate.month.toString().padLeft(2, '0')}/${assignedDate.year}';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MyAssetScreen(
              employeeId: _resolveEmployeeId(),
              baseUrl: AuthService.baseUrl,
              token: widget.session.tokens?.accessToken ?? '',
              initialAsset: item,
            ),
          ),
        ).then((_) {
          if (mounted) _loadMyAssetsData(silent: true);
        });
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.devices_other_rounded,
                color: Color(0xFF0D9488),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.localizedAssetName(isAr),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (assignment.assetCode.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            assignment.assetCode,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ),
                      if (item.localizedBrandModel(isAr).isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.localizedBrandModel(isAr),
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      if (item.localizedAssetType(isAr).isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF5F3FF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.localizedAssetType(isAr),
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF6D28D9),
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${isAr ? "تاريخ التسليم" : "Assigned"}: $dateText',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF059669),
                          ),
                        ),
                      ),
                      if (assignment.returnedDate != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${isAr ? "تاريخ الإرجاع" : "Returned"}: ${assignment.returnedDate!.day.toString().padLeft(2, '0')}/${assignment.returnedDate!.month.toString().padLeft(2, '0')}/${assignment.returnedDate!.year}',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFD97706),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: const Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  void _openShiftsCatalog() {
    final isAr = appLanguageController.isArabic;
    final strings = AppStrings(appLanguageController.value);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            _onShiftsLoaded = () {
              if (ctx.mounted) {
                setModalState(() {});
              }
            };

            if ((_shiftsList == null || _shiftsList!.data.isEmpty) &&
                !_loadingShifts) {
              _loadShiftsData();
            }

            final allShifts = _shiftsList?.data ?? const [];
            final filtered = allShifts.where((s) {
              if (_shiftsFilter == 'day' && s.isNightShift) return false;
              if (_shiftsFilter == 'night' && !s.isNightShift) return false;
              if (_shiftsFilter == 'remote' && !s.isRemotely) return false;
              final q = _shiftsSearchController.text.trim().toLowerCase();
              if (q.isNotEmpty) {
                return s.shiftName.toLowerCase().contains(q) ||
                    s.displayName(isAr).toLowerCase().contains(q) ||
                    s.startTime.contains(q) ||
                    s.endTime.contains(q);
              }
              return true;
            }).toList();

            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.88,
                minChildSize: 0.50,
                maxChildSize: 0.96,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Handle & Actions
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                            child: Row(
                              children: [
                                GestureDetector(
                                  onTap: () async {
                                    await _loadShiftsData();
                                    if (ctx.mounted) {
                                      setModalState(() {});
                                    }
                                  },
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    child: const Icon(
                                      Icons.refresh_rounded,
                                      color: Color(0xFF475569),
                                      size: 19,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFCBD5E1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFFE2E8F0),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Color(0xFF475569),
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: EmporaTheme.magentaViolet
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.calendar_view_week_rounded,
                                        color: EmporaTheme.magentaViolet,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.shiftsCatalogTitle,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 17,
                                              fontWeight: FontWeight.w900,
                                              color: const Color(0xFF0F172A),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            strings.shiftsCatalogSubtitle,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 11.5,
                                              color: const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),

                                // Search bar
                                TextField(
                                  controller: _shiftsSearchController,
                                  onChanged: (_) => setModalState(() {}),
                                  decoration: InputDecoration(
                                    hintText: strings.searchShiftsHint,
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      size: 20,
                                    ),
                                    suffixIcon:
                                        _shiftsSearchController.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(
                                              Icons.clear_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              _shiftsSearchController.clear();
                                              setModalState(() {});
                                            },
                                          )
                                        : null,
                                    filled: true,
                                    fillColor: Colors.white,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                        color: Color(0xFFE2E8F0),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),

                                // Filter Pills
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      _buildShiftsFilterChip(
                                        label: isAr ? 'الكل' : 'All',
                                        count: allShifts.length,
                                        isSelected: _shiftsFilter == 'all',
                                        onTap: () {
                                          setModalState(
                                            () => _shiftsFilter = 'all',
                                          );
                                        },
                                        isAr: isAr,
                                      ),
                                      const SizedBox(width: 8),
                                      _buildShiftsFilterChip(
                                        label: isAr
                                            ? 'دوام نهاري'
                                            : 'Day Shifts',
                                        count: allShifts
                                            .where((s) => !s.isNightShift)
                                            .length,
                                        isSelected: _shiftsFilter == 'day',
                                        onTap: () {
                                          setModalState(
                                            () => _shiftsFilter = 'day',
                                          );
                                        },
                                        isAr: isAr,
                                      ),
                                      const SizedBox(width: 8),
                                      _buildShiftsFilterChip(
                                        label: isAr
                                            ? 'دوام مسائي / ليلي'
                                            : 'Night Shifts',
                                        count: allShifts
                                            .where((s) => s.isNightShift)
                                            .length,
                                        isSelected: _shiftsFilter == 'night',
                                        onTap: () {
                                          setModalState(
                                            () => _shiftsFilter = 'night',
                                          );
                                        },
                                        isAr: isAr,
                                      ),
                                      const SizedBox(width: 8),
                                      _buildShiftsFilterChip(
                                        label: isAr ? 'عمل عن بُعد' : 'Remote',
                                        count: allShifts
                                            .where((s) => s.isRemotely)
                                            .length,
                                        isSelected: _shiftsFilter == 'remote',
                                        onTap: () {
                                          setModalState(
                                            () => _shiftsFilter = 'remote',
                                          );
                                        },
                                        isAr: isAr,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Shifts List
                          Expanded(
                            child: _loadingShifts && allShifts.isEmpty
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : filtered.isEmpty
                                ? Center(
                                    child: Text(
                                      strings.noShiftsFound,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 13,
                                        color: const Color(0xFF94A3B8),
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: scrollController,
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      6,
                                      20,
                                      30,
                                    ),
                                    itemCount: filtered.length,
                                    itemBuilder: (ctx, i) {
                                      return _buildShiftCardItem(
                                        filtered[i],
                                        isAr,
                                        strings,
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    ).whenComplete(() => _onShiftsLoaded = null);
  }

  Widget _buildShiftsFilterChip({
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isAr,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? EmporaTheme.magentaViolet : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? EmporaTheme.magentaViolet
                : const Color(0xFFE2E8F0),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: EmporaTheme.magentaViolet.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.25)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isSelected ? Colors.white : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showShiftDetailModal(
    ShiftDetails shift,
    bool isAr,
    AppStrings strings,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        final isNight = shift.isNightShift;
        final isRemote = shift.isRemotely;

        return _buildDismissibleModalSheet(
          context: ctx,
          child: DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (ctx, scrollController) {
              return GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Top Hero Card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isNight
                                ? const [
                                    Color(0xFF0F172A),
                                    Color(0xFF1E1B4B),
                                    Color(0xFF312E81),
                                  ]
                                : const [
                                    Color(0xFF581C87),
                                    Color(0xFF7C3AED),
                                    Color(0xFF2563EB),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  (isNight
                                          ? const Color(0xFF1E1B4B)
                                          : const Color(0xFF7C3AED))
                                      .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.20),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    isNight
                                        ? Icons.nightlight_round
                                        : Icons.wb_sunny_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        shift.displayName(isAr),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.20,
                                              ), // ← ")" add pannirukken
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              isNight
                                                  ? (isAr
                                                        ? 'وردية ليلية'
                                                        : 'Night Shift')
                                                  : (isAr
                                                        ? 'وردية نهارية'
                                                        : 'Day Shift'),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ), // ← indha Container inga mudiyuthu, adhukku keela irundha extra ")" remove pannitten
                                          if (isRemote)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981)
                                                    .withValues(alpha: 0.35),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                isAr ? 'عن بُعد' : 'Remote',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Shift Timings Box
                            _ExecutiveSectionCard(
                              title: strings.shiftDetailsTitle,
                              icon: Icons.access_time_filled_rounded,
                              accent: isNight
                                  ? const Color(0xFF4338CA)
                                  : const Color(0xFF7C3AED),
                              isArabic: isAr,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      gradient: LinearGradient(
                                        colors: [
                                          (isNight
                                                  ? const Color(0xFF4338CA)
                                                  : const Color(0xFF7C3AED))
                                              .withValues(alpha: 0.08),
                                          const Color(0xFF2563EB)
                                              .withValues(alpha: 0.06),
                                        ],
                                      ),
                                      border: Border.all(
                                        color:
                                            (isNight
                                                    ? const Color(0xFF4338CA)
                                                    : const Color(0xFF7C3AED))
                                                .withValues(alpha: 0.20),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        _ShiftTimePoint(
                                          label: strings.startTimeLabel,
                                          time: shift.startTime,
                                          icon: Icons.wb_twilight_rounded,
                                          isArabic: isAr,
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            color: Colors.white,
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.04,
                                                ),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Text(
                                            shift.workingHours != null
                                                ? '${shift.workingHours} ${isAr ? "ساعة" : "hrs"}'
                                                : '—',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w800,
                                              color: EmporaTheme.royalBlue,
                                            ),
                                          ),
                                        ),
                                        _ShiftTimePoint(
                                          label: strings.endTimeLabel,
                                          time: shift.endTime,
                                          icon: Icons.nights_stay_rounded,
                                          isArabic: isAr,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _TileGrid(
                                    isArabic: isAr,
                                    accent: isNight
                                        ? const Color(0xFF4338CA)
                                        : const Color(0xFF7C3AED),
                                    items: [
                                      _DetailItem(
                                        icon: Icons.timelapse_rounded,
                                        label: strings.workingHoursLabel,
                                        value:
                                            '${shift.workingHours ?? 8} ${isAr ? "ساعة" : "hours"}',
                                      ),
                                      _DetailItem(
                                        icon: Icons.free_breakfast_outlined,
                                        label: isAr
                                            ? 'مدة الاستراحة'
                                            : 'Break Time',
                                        value:
                                            '${shift.breakMinutes ?? 0} ${isAr ? "دقيقة" : "mins"}',
                                      ),
                                      _DetailItem(
                                        icon: Icons.timer_outlined,
                                        label: strings.gracePeriodLabel,
                                        value:
                                            '${shift.gracePeriod ?? 5} ${isAr ? "دقيقة" : "mins"}',
                                      ),
                                      _DetailItem(
                                        icon: Icons.location_city_rounded,
                                        label: isAr
                                            ? 'طبيعة الدوام'
                                            : 'Work Mode',
                                        value: isRemote
                                            ? (isAr
                                                  ? 'عن بُعد (خارجي)'
                                                  : 'Remote')
                                            : (isAr
                                                  ? 'مكتبي (حضوري)'
                                                  : 'On-Site / Office'),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Weekend Days
                            if (shift.weekend.isNotEmpty) ...[
                              _ExecutiveSectionCard(
                                title: strings.weekendDaysLabel,
                                icon: Icons.weekend_outlined,
                                accent: EmporaTheme.magentaViolet,
                                isArabic: isAr,
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: shift.weekend.map((day) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_rounded,
                                            size: 13,
                                            color: Color(0xFF64748B),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _loc(day, isAr),
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: const Color(0xFF334155),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Enterprise & Creator info
                            if (shift.companyDisplayName(isAr).isNotEmpty ||
                                shift.createdByUsername.isNotEmpty)
                              _ExecutiveSectionCard(
                                title: strings.companySectionTitle,
                                icon: Icons.apartment_rounded,
                                accent: EmporaTheme.royalBlue,
                                isArabic: isAr,
                                child: _TileGrid(
                                  isArabic: isAr,
                                  accent: EmporaTheme.royalBlue,
                                  items: [
                                    if (shift
                                        .companyDisplayName(isAr)
                                        .isNotEmpty)
                                      _DetailItem(
                                        icon: Icons.business_rounded,
                                        label: isAr ? 'الشركة' : 'Company',
                                        value: shift.companyDisplayName(isAr),
                                      ),
                                    if (shift.createdByUsername.isNotEmpty)
                                      _DetailItem(
                                        icon: Icons.person_outline_rounded,
                                        label: isAr
                                            ? 'أنشئ بواسطة'
                                            : 'Created By',
                                        value: shift.createdByUsername,
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ─── ATTENDANCE HUB (ANALYTICS & RECORDS DIRECTORY) ──────────────────────────
  void _openAttendanceHub() {
    final isAr = appLanguageController.isArabic;
    final strings = AppStrings(appLanguageController.value);

    int hubTab = 0; // 0: Analytics, 1: Records Log

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setHubState) {
            final summary =
                _attendanceAnalytics?.summary ??
                const AttendanceAnalyticsSummary();
            final records = _attendanceList?.data ?? const [];

            final query = _attendanceSearchController.text.trim().toLowerCase();
            final filtered = records.where((r) {
              if (_attendanceFilterStatus != 'all' &&
                  r.attendanceStatus.toLowerCase() !=
                      _attendanceFilterStatus.toLowerCase()) {
                return false;
              }
              if (query.isNotEmpty) {
                final id = r.attendanceId.toLowerCase();
                final name = r.employeeDisplayName(isAr).toLowerCase();
                final b = r.branchDisplayName(isAr).toLowerCase();
                final d = r.departmentDisplayName(isAr).toLowerCase();
                final n = r.notes.toLowerCase();
                return id.contains(query) ||
                    name.contains(query) ||
                    b.contains(query) ||
                    d.contains(query) ||
                    n.contains(query);
              }
              return true;
            }).toList();

            return _buildDismissibleModalSheet(
              context: ctx,
              child: DraggableScrollableSheet(
                initialChildSize: 0.90,
                minChildSize: 0.50,
                maxChildSize: 0.96,
                builder: (ctx, scrollController) {
                  return GestureDetector(
                    onTap: () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(32),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Top Hero Card
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF0F172A),
                                  Color(0xFF1E293B),
                                  Color(0xFF047857),
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF047857)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    const SizedBox(width: 36),
                                    Expanded(
                                      child: Center(
                                        child: Container(
                                          width: 44,
                                          height: 4.5,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.35,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => Navigator.of(ctx).pop(),
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white.withValues(
                                            alpha: 0.15,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.query_stats_rounded,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            strings.attendanceAnalyticsTitle,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isHeading: true,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            isAr
                                                ? 'إدارة الحضور الذكي والتحليلات المتقدمة'
                                                : 'Attendance analytics & activity logs',
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 12,
                                              color: Colors.white70,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // Segmented Switcher
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () =>
                                              setHubState(() => hubTab = 0),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: hubTab == 0
                                                  ? Colors.white
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              isAr
                                                  ? 'التحليلات والمؤشرات'
                                                  : 'Analytics & Trends',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: hubTab == 0
                                                    ? const Color(0xFF0F172A)
                                                    : Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: GestureDetector(
                                          onTap: () =>
                                              setHubState(() => hubTab = 1),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: hubTab == 1
                                                  ? Colors.white
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            alignment: Alignment.center,
                                            child: Text(
                                              isAr
                                                  ? 'سجل الحركات (${records.length})'
                                                  : 'Records Log (${records.length})',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: hubTab == 1
                                                    ? const Color(0xFF0F172A)
                                                    : Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Tab View Body
                          Expanded(
                            child: hubTab == 0
                                ? _buildAttendanceAnalyticsTab(
                                    summary: summary,
                                    analytics: _attendanceAnalytics,
                                    scrollController: scrollController,
                                    isAr: isAr,
                                    strings: strings,
                                  )
                                : _buildAttendanceRecordsTab(
                                    records: filtered,
                                    allCount: records.length,
                                    scrollController: scrollController,
                                    searchController:
                                        _attendanceSearchController,
                                    activeStatus: _attendanceFilterStatus,
                                    onStatusSelected: (s) => setHubState(
                                      () => _attendanceFilterStatus = s,
                                    ),
                                    onSearchChanged: () => setHubState(() {}),
                                    isAr: isAr,
                                    strings: strings,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAttendanceAnalyticsTab({
    required AttendanceAnalyticsSummary summary,
    required AttendanceAnalyticsResponse? analytics,
    required ScrollController scrollController,
    required bool isAr,
    required AppStrings strings,
  }) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(20),
      children: [
        // KPI Grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            _buildAnalyticsMetricCard(
              title: isAr ? 'إجمالي السجلات' : 'Total Records',
              value: '${summary.totalRecords}',
              icon: Icons.assignment_rounded,
              color: const Color(0xFF0284C7),
              isAr: isAr,
            ),
            _buildAnalyticsMetricCard(
              title: strings.totalWorkedHoursLabel,
              value: '${summary.totalWorkedHours}h',
              icon: Icons.timelapse_rounded,
              color: const Color(0xFF10B981),
              isAr: isAr,
            ),
            _buildAnalyticsMetricCard(
              title: strings.overtimeHoursLabel,
              value: '${summary.totalOvertimeHours}h',
              icon: Icons.more_time_rounded,
              color: const Color(0xFF8B5CF6),
              isAr: isAr,
            ),
            _buildAnalyticsMetricCard(
              title: strings.lateMinutesLabel,
              value: '${summary.totalLateMinutes}m',
              icon: Icons.history_toggle_off_rounded,
              color: const Color(0xFFF59E0B),
              isAr: isAr,
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Status Breakdown Card
        if (analytics != null && analytics.statusBreakdown.isNotEmpty) ...[
          _ExecutiveSectionCard(
            title: isAr ? 'توزيع حالات الحضور' : 'Status Breakdown',
            icon: Icons.donut_small_rounded,
            accent: const Color(0xFF10B981),
            isArabic: isAr,
            child: Column(
              children: analytics.statusBreakdown.map((s) {
                final isPresent = s.status.toLowerCase() == 'present';
                final color = isPresent
                    ? const Color(0xFF10B981)
                    : const Color(0xFF0284C7);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.20)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s.status == 'business-trip'
                              ? (isAr
                                    ? 'مهمة عمل (Business Trip)'
                                    : 'Business Trip')
                              : (s.status == 'present'
                                    ? (isAr ? 'حاضر (Present)' : 'Present')
                                    : s.status),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                      Text(
                        '${s.count} ${isAr ? "حركة" : "records"}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Daily Trends Card
        if (analytics != null && analytics.dailyTrend.isNotEmpty) ...[
          _ExecutiveSectionCard(
            title: isAr ? 'الاتجاه والنشاط اليومي' : 'Daily Trend Log',
            icon: Icons.trending_up_rounded,
            accent: const Color(0xFF0284C7),
            isArabic: isAr,
            child: Column(
              children: analytics.dailyTrend.map((t) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.calendar_month_rounded,
                          size: 16,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.date,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${isAr ? "ساعات العمل" : "Worked"}: ${t.workedHours}h • ${isAr ? "إضافي" : "OT"}: ${t.overtimeHours}h',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${t.totalRecords} ${isAr ? "سجل" : "punch"}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAnalyticsMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF64748B),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceRecordsTab({
    required List<AttendanceRecord> records,
    required int allCount,
    required ScrollController scrollController,
    required TextEditingController searchController,
    required String activeStatus,
    required ValueChanged<String> onStatusSelected,
    required VoidCallback onSearchChanged,
    required bool isAr,
    required AppStrings strings,
  }) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(20),
      children: [
        // Search Input
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: Color(0xFF94A3B8),
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: (_) => onSearchChanged(),
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13,
                    color: const Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: strings.searchAttendanceHint,
                    hintStyle: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      color: const Color(0xFF94A3B8),
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                ),
              ),
              if (searchController.text.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    searchController.clear();
                    onSearchChanged();
                  },
                  child: const Icon(
                    Icons.cancel_rounded,
                    color: Color(0xFF94A3B8),
                    size: 17,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildAttendanceFilterChip(
                label: isAr ? 'الكل' : 'All',
                isActive: activeStatus == 'all',
                onTap: () => onStatusSelected('all'),
              ),
              const SizedBox(width: 8),
              _buildAttendanceFilterChip(
                label: isAr ? 'حاضر' : 'Present',
                isActive: activeStatus == 'present',
                onTap: () => onStatusSelected('present'),
              ),
              const SizedBox(width: 8),
              _buildAttendanceFilterChip(
                label: isAr ? 'مهمة عمل' : 'Business Trip',
                isActive: activeStatus == 'business-trip',
                onTap: () => onStatusSelected('business-trip'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (records.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                strings.noAttendanceFound,
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontSize: 13,
                  color: const Color(0xFF94A3B8),
                ),
              ),
            ),
          )
        else
          ...records.map((r) {
            final isPresent = r.attendanceStatus.toLowerCase() == 'present';
            final statusColor = isPresent
                ? const Color(0xFF10B981)
                : const Color(0xFF0284C7);

            return GestureDetector(
              onTap: () => _showAttendanceDetailModal(r, isAr, strings),
              behavior: HitTestBehavior.opaque,
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isPresent
                            ? Icons.check_circle_rounded
                            : Icons.flight_takeoff_rounded,
                        color: statusColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                _formatDate(r.date),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  r.attendanceId,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${isAr ? "الدخول" : "In"}: ${_formatTime(r.checkIn)} • ${isAr ? "الخروج" : "Out"}: ${r.checkOut != null ? _formatTime(r.checkOut!) : "—"}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          if (r.gps.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(
                                  Icons.place_rounded,
                                  size: 12,
                                  color: Color(0xFF0284C7),
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    _loc(r.gps, isAr),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0369A1),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            r.statusDisplayName(isAr),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ),
                        if (r.workedHours > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${r.workedHours}h',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAttendanceFilterChip({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isActive ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Widget _buildAttendanceRealtimeMapCard({
    required AttendanceRecord rec,
    required bool isAr,
    required AppStrings strings,
  }) {
    final gps = rec.gps.isNotEmpty ? rec.gps : '21.4858,39.1925';
    final resolvedAddress = _loc(gps, isAr);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Visual Simulated Real-Time Map Surface
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
            child: Container(
              height: 170,
              width: double.infinity,
              decoration: const BoxDecoration(color: Color(0xFFE8EEF5)),
              child: Stack(
                children: [
                  // Stylized Map Grid / Roads Texture
                  Positioned.fill(
                    child: CustomPaint(painter: _MapGridPainter()),
                  ),

                  // Map Water Feature Accent
                  Positioned(
                    top: -20,
                    right: isAr ? null : -40,
                    left: isAr ? -40 : null,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.18),
                      ),
                    ),
                  ),

                  // Live GPS Beacon Top Tag
                  Positioned(
                    top: 12,
                    left: isAr ? null : 12,
                    right: isAr ? 12 : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFF10B981),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isAr
                                ? 'تحديد الموقع المباشر (GPS)'
                                : 'LIVE GPS LOCATION',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF065F46),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Center Pin with Radar Wave
                  Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer Radar Ring
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0284C7)
                                .withValues(alpha: 0.12),
                            border: Border.all(
                              color: const Color(0xFF0284C7)
                                  .withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                        ),
                        // Inner Radar Ring
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0284C7)
                                .withValues(alpha: 0.22),
                          ),
                        ),
                        // Marker Pin
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFEF4444),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFFEF4444)
                                        .withValues(alpha: 0.45),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.person_pin_circle_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            Container(
                              width: 3,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                              ),
                            ),
                            Container(
                              width: 10,
                              height: 3,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.25),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Info & Live Google Maps Navigation Button
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.place_rounded,
                        color: Color(0xFF0284C7),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAr
                                ? 'الموقع الجغرافي الفعلي على الخريطة'
                                : 'Resolved Geographic Address',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0369A1),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            resolvedAddress.isNotEmpty
                                ? resolvedAddress
                                : 'Unaizah, Saudi Arabia',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0C4A6E),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Live Google Maps Navigation Button
                GestureDetector(
                  onTap: () => _launchGoogleMaps(gps),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0284C7)
                              .withValues(alpha: 0.35),
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.map_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isAr
                              ? 'فتح في خرائط Google والتوجيه المباشر'
                              : 'Open in Google Maps & Live Route',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── ATTENDANCE DETAIL MODAL (SINGLE RECORD) ─────────────────────────────────
  void _showAttendanceDetailModal(
    AttendanceRecord rec,
    bool isAr,
    AppStrings strings,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) {
        final isPresent = rec.attendanceStatus.toLowerCase() == 'present';
        final statusColor = isPresent
            ? const Color(0xFF10B981)
            : const Color(0xFF0284C7);

        return _buildDismissibleModalSheet(
          context: ctx,
          child: DraggableScrollableSheet(
            initialChildSize: 0.82,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (ctx, scrollController) {
              return GestureDetector(
                onTap: () {},
                behavior: HitTestBehavior.opaque,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Top Hero Card
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isPresent
                                ? [
                                    const Color(0xFF064E3B),
                                    const Color(0xFF065F46),
                                    const Color(0xFF059669),
                                  ]
                                : [
                                    const Color(0xFF0C4A6E),
                                    const Color(0xFF0369A1),
                                    const Color(0xFF0284C7),
                                  ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: statusColor.withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const SizedBox(width: 36),
                                Expanded(
                                  child: Center(
                                    child: Container(
                                      width: 44,
                                      height: 4.5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => Navigator.of(ctx).pop(),
                                  child: Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.15,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.20),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    isPresent
                                        ? Icons.fingerprint_rounded
                                        : Icons.flight_takeoff_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rec.attendanceId,
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.20,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              _formatDate(rec.date),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: 0.20,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              rec.statusDisplayName(isAr),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Scrollable Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Punch Timings & Work Hours Card
                            _ExecutiveSectionCard(
                              title: isAr
                                  ? 'ساعات الحضور والعمل'
                                  : 'Timing & Work Duration',
                              icon: Icons.access_time_filled_rounded,
                              accent: statusColor,
                              isArabic: isAr,
                              child: _TileGrid(
                                isArabic: isAr,
                                accent: statusColor,
                                items: [
                                  _DetailItem(
                                    icon: Icons.login_rounded,
                                    label: strings.checkInTimeLabel,
                                    value: _formatTime(rec.checkIn),
                                  ),
                                  _DetailItem(
                                    icon: Icons.logout_rounded,
                                    label: strings.checkOutTimeLabel,
                                    value: rec.checkOut != null
                                        ? _formatTime(rec.checkOut!)
                                        : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.timelapse_rounded,
                                    label: strings.totalWorkedHoursLabel,
                                    value:
                                        '${rec.workedHours} ${isAr ? "ساعة" : "hours"}',
                                  ),
                                  _DetailItem(
                                    icon: Icons.more_time_rounded,
                                    label: strings.overtimeHoursLabel,
                                    value:
                                        '${rec.overtimeHours} ${isAr ? "ساعة" : "hours"}',
                                  ),
                                  _DetailItem(
                                    icon: Icons.history_toggle_off_rounded,
                                    label: strings.lateMinutesLabel,
                                    value:
                                        '${rec.lateMinutes} ${isAr ? "دقيقة" : "mins"}',
                                  ),
                                  _DetailItem(
                                    icon: Icons.free_breakfast_outlined,
                                    label: isAr ? 'وقت الراحة' : 'Break Time',
                                    value:
                                        '${rec.breakMinutes} ${isAr ? "دقيقة" : "mins"}',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Employee & Org details
                            _ExecutiveSectionCard(
                              title: isAr
                                  ? 'بيانات الموظف والموقع'
                                  : 'Employee & Branch',
                              icon: Icons.person_outline_rounded,
                              accent: const Color(0xFF0284C7),
                              isArabic: isAr,
                              child: _TileGrid(
                                isArabic: isAr,
                                accent: const Color(0xFF0284C7),
                                items: [
                                  _DetailItem(
                                    icon: Icons.badge_rounded,
                                    label: isAr
                                        ? 'اسم الموظف'
                                        : 'Employee Name',
                                    value: rec.employeeDisplayName(isAr),
                                  ),
                                  _DetailItem(
                                    icon: Icons.tag_rounded,
                                    label: strings.idLabel,
                                    value: rec.employeeNumber.isNotEmpty
                                        ? rec.employeeNumber
                                        : '—',
                                  ),
                                  _DetailItem(
                                    icon: Icons.storefront_rounded,
                                    label: isAr ? 'الفرع' : 'Branch',
                                    value: rec.branchDisplayName(isAr),
                                  ),
                                  _DetailItem(
                                    icon: Icons.domain_rounded,
                                    label: isAr ? 'القسم' : 'Department',
                                    value: rec.departmentDisplayName(isAr),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            if (rec.notes.isNotEmpty) ...[
                              _ExecutiveSectionCard(
                                title: strings.notesLabel,
                                icon: Icons.notes_rounded,
                                accent: const Color(0xFF64748B),
                                isArabic: isAr,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Text(
                                    rec.notes,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13,
                                      color: const Color(0xFF334155),
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Real-Time Geographic Map Card
                            _ExecutiveSectionCard(
                              title: isAr
                                  ? 'الخريطة والموقع الجغرافي المباشر'
                                  : 'Real-Time Geographic Map & Location',
                              icon: Icons.map_rounded,
                              accent: const Color(0xFF0284C7),
                              isArabic: isAr,
                              child: _buildAttendanceRealtimeMapCard(
                                rec: rec,
                                isAr: isAr,
                                strings: strings,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildNotificationBellButton({
    Color? iconColor,
    Color? backgroundColor,
  }) {
    final hasUnread = _unreadNotificationsCount > 0;
    final badgeLabel = _unreadNotificationsCount > 99
        ? '99+'
        : '$_unreadNotificationsCount';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton.filledTonal(
          onPressed: () {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) =>
                        NotificationsScreen(session: widget.session),
                  ),
                )
                .then((_) => _loadNotificationsCount());
          },
          style: IconButton.styleFrom(
            backgroundColor:
                backgroundColor ??
                EmporaTheme.royalBlue.withValues(alpha: 0.10),
            foregroundColor: iconColor ?? EmporaTheme.royalBlue,
            padding: const EdgeInsets.all(8),
            minimumSize: const Size(40, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_outlined, size: 20),
        ),
        if (hasUnread)
          PositionedDirectional(
            top: -2,
            end: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
              child: Center(
                child: Text(
                  badgeLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ─── TOP APP BAR (Shared across all pages) ───────────────────────────────
  Widget _buildTopBar(
    AppStrings strings,
    bool isAr, {
    VoidCallback? onBack,
    String? title,
  }) {
    final bool isSubPage = title != null;

    return SliverToBoxAdapter(
      child: Container(
        color: Colors.white,
        padding: EdgeInsets.fromLTRB(
          isSubPage ? 14 : 20,
          10,
          isSubPage ? 14 : 20,
          10,
        ),
        child: Row(
          children: [
            if (onBack != null) ...[
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Icon(
                    isAr
                        ? Icons.arrow_forward_ios_rounded
                        : Icons.arrow_back_ios_new_rounded,
                    size: 15,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              width: isSubPage ? 36 : 44,
              height: isSubPage ? 36 : 44,
              padding: EdgeInsets.all(isSubPage ? 4 : 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(isSubPage ? 11 : 14),
                color: Colors.white,
                border: Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isSubPage ? 8 : 10),
                child: Image.asset(
                  'assets/images/jcop360_app_icon.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: title != null
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          title,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: isAr ? 16 : 15.5,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                            letterSpacing: isAr ? 0 : -0.2,
                          ),
                          maxLines: 1,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'JCOP',
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              color: const Color(0xFF07152B),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '360',
                            style: GoogleFonts.outfit(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              color: const Color(0xFFD4AF37),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              gradient: EmporaTheme.goldGradient,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'HR',
                              style: GoogleFonts.outfit(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(width: 6),
            LanguageFlagButton(controller: appLanguageController),
            const SizedBox(width: 6),
            _buildNotificationBellButton(),
            if (!isSubPage) ...[
              const SizedBox(width: 6),
              IconButton.filledTonal(
                onPressed: _showLogoutConfirmationPopup,
                style: IconButton.styleFrom(
                  backgroundColor: EmporaTheme.errorRose.withValues(
                    alpha: 0.10,
                  ),
                  foregroundColor: EmporaTheme.errorRose,
                ),
                tooltip: strings.signOut,
                icon: const Icon(Icons.logout_rounded, size: 20),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _employeeDepartmentLabel(EmployeeDetails emp, bool isAr) {
    if (isAr) {
      if (emp.departmentInfo?.departmentNameArabic.trim().isNotEmpty == true) {
        return emp.departmentInfo!.departmentNameArabic.trim();
      }
      return _loc(emp.department, true).trim();
    }
    if (emp.departmentInfo?.departmentNameEnglish.trim().isNotEmpty == true) {
      return emp.departmentInfo!.departmentNameEnglish.trim();
    }
    return _loc(emp.department, false).trim();
  }

  String _employeeJobTitleLabel(EmployeeDetails emp, bool isAr) {
    if (isAr) {
      if (emp.positionInfo?.titleArabic.trim().isNotEmpty == true) {
        return emp.positionInfo!.titleArabic.trim();
      }
      final raw = emp.jobTitle.trim().isNotEmpty ? emp.jobTitle : emp.position;
      return _loc(raw, true).trim();
    }
    if (emp.positionInfo?.titleEnglish.trim().isNotEmpty == true) {
      return emp.positionInfo!.titleEnglish.trim();
    }
    final raw = emp.jobTitle.trim().isNotEmpty ? emp.jobTitle : emp.position;
    return _loc(raw, false).trim();
  }

  String _employeeTypeLabel(EmployeeDetails emp, bool isAr) =>
      _loc(emp.employmentType, isAr).trim();

  String _employeeNationalityLabel(EmployeeDetails emp, bool isAr) =>
      _loc(emp.nationality, isAr).trim();

  List<String> _distinctEmployeeValues(
    List<EmployeeDetails> list,
    String Function(EmployeeDetails) selector,
  ) {
    final map = <String, String>{};
    for (final emp in list) {
      final v = selector(emp).trim();
      if (v.isEmpty || v == '—') continue;
      map.putIfAbsent(v.toLowerCase(), () => v);
    }
    final sorted = map.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return sorted;
  }

  Widget _buildDirectoryModalChip({
    required String label,
    required bool selected,
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
        decoration: BoxDecoration(
          gradient: selected ? EmporaTheme.brandGradient : null,
          color: selected ? null : EmporaTheme.bgSurface,
          borderRadius: BorderRadius.circular(11),
          border: selected
              ? EmporaTheme.goldBorder
              : Border.all(color: EmporaTheme.borderSubtle),
        ),
        child: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : EmporaTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildDirectoryActiveTag({
    required String label,
    required bool isAr,
    required VoidCallback onClear,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: EmporaTheme.navyMidnight.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: EmporaTheme.navyMidnight,
            ),
          ),
          const SizedBox(width: 5),
          GestureDetector(
            onTap: onClear,
            child: const Icon(
              Icons.close_rounded,
              size: 14,
              color: EmporaTheme.navyMidnight,
            ),
          ),
        ],
      ),
    );
  }

  void _openDirectoryFilterSheet(bool isAr, List<EmployeeDetails> allList) {
    final departments = _distinctEmployeeValues(
      allList,
      (e) => _employeeDepartmentLabel(e, isAr),
    );
    final jobTitles = _distinctEmployeeValues(
      allList,
      (e) => _employeeJobTitleLabel(e, isAr),
    );
    final empTypes = _distinctEmployeeValues(
      allList,
      (e) => _employeeTypeLabel(e, isAr),
    );
    final nationalities = _distinctEmployeeValues(
      allList,
      (e) => _employeeNationalityLabel(e, isAr),
    );

    String tempStatus = _directoryFilter;
    String? tempDept = _directoryDepartmentFilter;
    String? tempJob = _directoryJobTitleFilter;
    String? tempType = _directoryEmploymentTypeFilter;
    String? tempNat = _directoryNationalityFilter;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            Widget buildSection(
              String title,
              List<String> options,
              String? current,
              void Function(String?) onPick,
            ) {
              if (options.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: EmporaTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildDirectoryModalChip(
                        label: isAr ? 'الكل' : 'All',
                        selected: current == null,
                        isAr: isAr,
                        onTap: () => setSheetState(() => onPick(null)),
                      ),
                      ...options.map(
                        (opt) => _buildDirectoryModalChip(
                          label: opt,
                          selected: current == opt,
                          isAr: isAr,
                          onTap: () => setSheetState(
                            () => onPick(current == opt ? null : opt),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              );
            }

            return Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.80,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      decoration: const BoxDecoration(
                        gradient: EmporaTheme.liquidHeroGradient,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: EmporaTheme.goldLight.withValues(
                                alpha: 0.45,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(11),
                                  border: EmporaTheme.goldBorder,
                                ),
                                child: const Icon(
                                  Icons.filter_alt_sharp,
                                  color: EmporaTheme.goldLight,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  isAr
                                      ? 'تصفية دليل الموظفين'
                                      : 'Filter Employees',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setSheetState(() {
                                    tempStatus = 'all';
                                    tempDept = null;
                                    tempJob = null;
                                    tempType = null;
                                    tempNat = null;
                                  });
                                },
                                child: Text(
                                  isAr ? 'إعادة ضبط' : 'Reset',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: EmporaTheme.goldLight,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'حالة الموظف' : 'Employment Status',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: EmporaTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildDirectoryModalChip(
                                  label: isAr ? 'الكل' : 'All',
                                  selected: tempStatus == 'all',
                                  isAr: isAr,
                                  onTap: () =>
                                      setSheetState(() => tempStatus = 'all'),
                                ),
                                _buildDirectoryModalChip(
                                  label: isAr ? 'نشط' : 'Active',
                                  selected: tempStatus == 'active',
                                  isAr: isAr,
                                  onTap: () => setSheetState(
                                    () => tempStatus = 'active',
                                  ),
                                ),
                                _buildDirectoryModalChip(
                                  label: isAr ? 'غير نشط' : 'Inactive',
                                  selected: tempStatus == 'inactive',
                                  isAr: isAr,
                                  onTap: () => setSheetState(
                                    () => tempStatus = 'inactive',
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            buildSection(
                              isAr ? 'القسم' : 'Department',
                              departments,
                              tempDept,
                              (v) => tempDept = v,
                            ),
                            buildSection(
                              isAr ? 'المسمى الوظيفي' : 'Job Title / Position',
                              jobTitles,
                              tempJob,
                              (v) => tempJob = v,
                            ),
                            buildSection(
                              isAr ? 'نوع التوظيف' : 'Employment Type',
                              empTypes,
                              tempType,
                              (v) => tempType = v,
                            ),
                            buildSection(
                              isAr ? 'الجنسية' : 'Nationality',
                              nationalities,
                              tempNat,
                              (v) => tempNat = v,
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        8,
                        18,
                        MediaQuery.of(ctx).viewInsets.bottom + 18,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: EmporaTheme.buttonGradient,
                            borderRadius: BorderRadius.circular(15),
                            border: EmporaTheme.goldBorder,
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              setState(() {
                                _directoryFilter = tempStatus;
                                _directoryDepartmentFilter = tempDept;
                                _directoryJobTitleFilter = tempJob;
                                _directoryEmploymentTypeFilter = tempType;
                                _directoryNationalityFilter = tempNat;
                                _directoryPage = 1;
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                            ),
                            child: Text(
                              isAr ? 'تطبيق الفلتر' : 'Apply Filters',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─── 1. DEDICATED DIRECTORY PAGE ─────────────────────────────────────────
  Widget _buildDirectoryPage(AppStrings strings, bool isAr) {
    final query = _directorySearchController.text.trim().toLowerCase();
    final allList = _employeesList?.employees ?? const [];

    final filtered = allList.where((emp) {
      if (_directoryFilter == 'active') {
        if (!emp.isActive) return false;
      } else if (_directoryFilter == 'inactive') {
        if (emp.isActive) return false;
      }
      if (_directoryDepartmentFilter != null &&
          _employeeDepartmentLabel(emp, isAr).toLowerCase() !=
              _directoryDepartmentFilter!.toLowerCase()) {
        return false;
      }
      if (_directoryJobTitleFilter != null &&
          _employeeJobTitleLabel(emp, isAr).toLowerCase() !=
              _directoryJobTitleFilter!.toLowerCase()) {
        return false;
      }
      if (_directoryEmploymentTypeFilter != null &&
          _employeeTypeLabel(emp, isAr).toLowerCase() !=
              _directoryEmploymentTypeFilter!.toLowerCase()) {
        return false;
      }
      if (_directoryNationalityFilter != null &&
          _employeeNationalityLabel(emp, isAr).toLowerCase() !=
              _directoryNationalityFilter!.toLowerCase()) {
        return false;
      }
      if (query.isEmpty) return true;
      final nEn = emp.fullNameEnglish.toLowerCase();
      final nAr = emp.fullNameArabic.toLowerCase();
      final num = emp.employeeNumber.toLowerCase();
      final code = emp.employeeCode.toLowerCase();
      final dept = emp.department.toLowerCase();
      final job = emp.jobTitle.toLowerCase();
      final country = emp.country.toLowerCase();
      final nat = emp.nationality.toLowerCase();
      return nEn.contains(query) ||
          nAr.contains(query) ||
          num.contains(query) ||
          code.contains(query) ||
          dept.contains(query) ||
          job.contains(query) ||
          country.contains(query) ||
          nat.contains(query);
    }).toList();

    final activeCount = allList.where((e) => e.isActive).length;
    final inactiveCount = allList.length - activeCount;

    final totalPages = (filtered.length / _directoryPageSize).ceil();
    final safePage = totalPages > 0 ? _directoryPage.clamp(1, totalPages) : 1;
    final startIndex = (safePage - 1) * _directoryPageSize;
    final endIndex = (startIndex + _directoryPageSize < filtered.length)
        ? (startIndex + _directoryPageSize)
        : filtered.length;
    final pageItems = filtered.isEmpty
        ? <EmployeeDetails>[]
        : filtered.sublist(startIndex, endIndex);

    return RefreshIndicator(
      onRefresh: _loadEmployeesList,
      color: EmporaTheme.royalBlue,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          _buildTopBar(
            strings,
            isAr,
            title: strings.directoryTitle,
            onBack: () => setState(() => _selectedNavIndex = 2),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.35),
                      blurRadius: 26,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: EmporaTheme.liquidHeroGradient,
                          ),
                        ),
                      ),
                      Positioned(
                        top: -40,
                        right: isAr ? null : -40,
                        left: isAr ? -40 : null,
                        child: Container(
                          width: 160,
                          height: 160,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFFD4AF37).withValues(alpha: 0.15),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.18),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.35,
                                      ),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.people_alt_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        strings.directoryTitle,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isAr
                                            ? 'تصفح وإدارة كافة موظفي المنظمة'
                                            : 'Browse and manage team members',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: Colors.black.withValues(alpha: 0.22),
                                    border: Border.all(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.5),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${_counts.employees} ${isAr ? "موظف" : "ACTIVE"}',
                                        style: const TextStyle(
                                          color: Color(0xFFE6FFFA),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.32,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: TextField(
                                      controller: _directorySearchController,
                                      onChanged: (_) =>
                                          setState(() => _directoryPage = 1),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      cursorColor: Colors.white,
                                      decoration: InputDecoration(
                                        hintText: strings.searchEmployees,
                                        hintStyle: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.70,
                                          ),
                                          fontSize: 13,
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.search_rounded,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                        suffixIcon:
                                            _directorySearchController
                                                .text
                                                .isNotEmpty
                                            ? IconButton(
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  color: Colors.white,
                                                  size: 18,
                                                ),
                                                onPressed: () {
                                                  _directorySearchController
                                                      .clear();
                                                  setState(
                                                    () => _directoryPage = 1,
                                                  );
                                                },
                                              )
                                            : null,
                                        border: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: () =>
                                      _openDirectoryFilterSheet(isAr, allList),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: _hasDirectoryExtraFilters
                                          ? EmporaTheme.goldPrimary.withValues(
                                              alpha: 0.24,
                                            )
                                          : Colors.white.withValues(
                                              alpha: 0.18,
                                            ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _hasDirectoryExtraFilters
                                            ? EmporaTheme.goldPrimary
                                            : Colors.white.withValues(
                                                alpha: 0.32,
                                              ),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        Icon(
                                          Icons.filter_alt_sharp,
                                          size: 20,
                                          color: _hasDirectoryExtraFilters
                                              ? EmporaTheme.goldLight
                                              : Colors.white,
                                        ),
                                        if (_hasDirectoryExtraFilters)
                                          Positioned(
                                            top: 5,
                                            right: 5,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 1,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: EmporaTheme.goldPrimary,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '$_directoryExtraFilterCount',
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w900,
                                                  color: EmporaTheme.navyDeep,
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
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _buildDirectoryFilterPill(
                    label:
                        '${strings.allFilter} (${allList.isNotEmpty ? allList.length : _counts.employees})',
                    isSelected: _directoryFilter == 'all',
                    onTap: () => setState(() {
                      _directoryFilter = 'all';
                      _directoryPage = 1;
                    }),
                  ),
                  const SizedBox(width: 8),
                  _buildDirectoryFilterPill(
                    label:
                        '${strings.activeFilter} (${allList.isNotEmpty ? activeCount : _counts.employees})',
                    isSelected: _directoryFilter == 'active',
                    onTap: () => setState(() {
                      _directoryFilter = 'active';
                      _directoryPage = 1;
                    }),
                  ),
                  const SizedBox(width: 8),
                  _buildDirectoryFilterPill(
                    label:
                        '${strings.inactiveFilter} (${allList.isNotEmpty ? inactiveCount : 0})',
                    isSelected: _directoryFilter == 'inactive',
                    onTap: () => setState(() {
                      _directoryFilter = 'inactive';
                      _directoryPage = 1;
                    }),
                  ),
                  if (_accessControl.canAddEmployee) ...[
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: _openAddEmployee,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: EmporaTheme.brandGradient,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: EmporaTheme.royalBlue.withValues(
                                alpha: 0.30,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.person_add_rounded,
                              color: Colors.white,
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              strings.navAddEmployee,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_hasDirectoryExtraFilters)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (_directoryDepartmentFilter != null)
                      _buildDirectoryActiveTag(
                        label: _directoryDepartmentFilter!,
                        isAr: isAr,
                        onClear: () => setState(() {
                          _directoryDepartmentFilter = null;
                          _directoryPage = 1;
                        }),
                      ),
                    if (_directoryJobTitleFilter != null)
                      _buildDirectoryActiveTag(
                        label: _directoryJobTitleFilter!,
                        isAr: isAr,
                        onClear: () => setState(() {
                          _directoryJobTitleFilter = null;
                          _directoryPage = 1;
                        }),
                      ),
                    if (_directoryEmploymentTypeFilter != null)
                      _buildDirectoryActiveTag(
                        label: _directoryEmploymentTypeFilter!,
                        isAr: isAr,
                        onClear: () => setState(() {
                          _directoryEmploymentTypeFilter = null;
                          _directoryPage = 1;
                        }),
                      ),
                    if (_directoryNationalityFilter != null)
                      _buildDirectoryActiveTag(
                        label: _directoryNationalityFilter!,
                        isAr: isAr,
                        onClear: () => setState(() {
                          _directoryNationalityFilter = null;
                          _directoryPage = 1;
                        }),
                      ),
                  ],
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 14)),
          if (_loadingEmployeesList && allList.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Center(
                  child: CircularProgressIndicator(
                    color: EmporaTheme.royalBlue,
                  ),
                ),
              ),
            )
          else if (filtered.isEmpty && allList.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Text(
                    strings.noEmployeesFound,
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 14,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ),
              ),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = pageItems[index];
                  return _buildDirectoryEmployeeCard(item, isAr);
                }, childCount: pageItems.length),
              ),
            ),
            if (totalPages > 1)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: _buildDirectoryPaginationBar(
                    totalPages: totalPages,
                    currentPage: safePage,
                    startIndex: startIndex,
                    endIndex: endIndex,
                    totalCount: filtered.length,
                    isArabic: isAr,
                    strings: strings,
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ],
      ),
    );
  }

  Widget _buildDirectoryFilterPill({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : Colors.white,
          border: Border.all(
            color: isSelected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                : const Color(0xFFCBD5E1),
            width: isSelected ? 1.1 : 1.0,
          ),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildDirectoryPaginationBar({
    required int totalPages,
    required int currentPage,
    required int startIndex,
    required int endIndex,
    required int totalCount,
    required bool isArabic,
    required AppStrings strings,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            strings.paginationShowing(startIndex + 1, endIndex, totalCount),
            style: EmporaTheme.font(
              isArabic: isArabic,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Previous button
              GestureDetector(
                onTap: currentPage > 1
                    ? () => setState(() => _directoryPage = currentPage - 1)
                    : null,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: currentPage > 1
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFF8FAFC),
                    border: Border.all(
                      color: currentPage > 1
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isArabic
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                        size: 18,
                        color: currentPage > 1
                            ? EmporaTheme.royalBlue
                            : const Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        strings.paginationPrevious,
                        style: EmporaTheme.font(
                          isArabic: isArabic,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: currentPage > 1
                              ? EmporaTheme.royalBlue
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Numbered Page Pills
              for (int p = 1; p <= totalPages; p++) ...[
                GestureDetector(
                  onTap: () => setState(() => _directoryPage = p),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: p == currentPage
                          ? EmporaTheme.buttonGradient
                          : null,
                      color: p == currentPage ? null : Colors.white,
                      border: p == currentPage
                          ? null
                          : Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: p == currentPage
                          ? [
                              BoxShadow(
                                color: EmporaTheme.royalBlue.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      '$p',
                      style: EmporaTheme.font(
                        isArabic: isArabic,
                        fontSize: 13,
                        fontWeight: p == currentPage
                            ? FontWeight.w900
                            : FontWeight.w700,
                        color: p == currentPage
                            ? Colors.white
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
                if (p < totalPages) const SizedBox(width: 6),
              ],

              const SizedBox(width: 8),

              // Next button
              GestureDetector(
                onTap: currentPage < totalPages
                    ? () => setState(() => _directoryPage = currentPage + 1)
                    : null,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: currentPage < totalPages
                        ? const Color(0xFFF1F5F9)
                        : const Color(0xFFF8FAFC),
                    border: Border.all(
                      color: currentPage < totalPages
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.paginationNext,
                        style: EmporaTheme.font(
                          isArabic: isArabic,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: currentPage < totalPages
                              ? EmporaTheme.royalBlue
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isArabic
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 18,
                        color: currentPage < totalPages
                            ? EmporaTheme.royalBlue
                            : const Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDirectoryEmployeeCard(EmployeeDetails employee, bool isAr) {
    final name = isAr
        ? (employee.fullNameArabic.isNotEmpty
              ? employee.fullNameArabic
              : employee.fullNameEnglish)
        : (employee.fullNameEnglish.isNotEmpty
              ? employee.fullNameEnglish
              : employee.fullNameArabic);
    final job = isAr
        ? (employee.positionInfo?.titleArabic.isNotEmpty == true
              ? employee.positionInfo!.titleArabic
              : _loc(
                  employee.jobTitle.isNotEmpty
                      ? employee.jobTitle
                      : employee.position,
                  true,
                ))
        : (employee.positionInfo?.titleEnglish.isNotEmpty == true
              ? employee.positionInfo!.titleEnglish
              : _loc(
                  employee.jobTitle.isNotEmpty
                      ? employee.jobTitle
                      : employee.position,
                  false,
                ));
    final dept = isAr
        ? (employee.departmentInfo?.departmentNameArabic.isNotEmpty == true
              ? employee.departmentInfo!.departmentNameArabic
              : _loc(employee.department, true))
        : (employee.departmentInfo?.departmentNameEnglish.isNotEmpty == true
              ? employee.departmentInfo!.departmentNameEnglish
              : _loc(employee.department, false));

    String roleSubtitle = job;
    if (dept.isNotEmpty) {
      final jNorm = job.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      final dNorm = dept.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      if (roleSubtitle.isEmpty) {
        roleSubtitle = dept;
      } else if (jNorm.isNotEmpty &&
          dNorm.isNotEmpty &&
          !jNorm.contains(dNorm) &&
          !dNorm.contains(jNorm)) {
        roleSubtitle = '$roleSubtitle • $dept';
      }
    }
    final isActive = employee.isActive;

    return GestureDetector(
      onTap: () => _showEmployeeProfileModal(employee),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            _EmployeeAvatar(
              photoUrl: employee.photo,
              initial: name.isNotEmpty ? name[0].toUpperCase() : 'E',
              size: 52,
              showActiveBadge: isActive,
              isArabic: isAr,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: employee.statusBadgeColor.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          employee.statusDisplayName(isAr),
                          style: TextStyle(
                            color: employee.statusTextColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (roleSubtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      roleSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.visible,
                      softWrap: true,
                    ),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (employee.employeeNumber.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            employee.employeeNumber,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      if (employee.employeeCode.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            employee.employeeCode,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isAr ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: const Color(0xFF94A3B8),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ─── WORKFORCE COUNTRY DISTRIBUTION WIDGET (DYNAMIC LIVE API) ─────────────
  Widget _buildCountryDistributionCard({
    required CountryDistributionResponse? dist,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    final items = dist?.data ?? const [];
    final totalEmployees =
        dist?.totalEmployees != null && dist!.totalEmployees > 0
        ? dist.totalEmployees
        : (_counts.employees ?? 0);
    final totalCountries =
        dist?.totalCountries != null && dist!.totalCountries > 0
        ? dist.totalCountries
        : (items.isNotEmpty ? items.length : 2);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Globe icon, title, subtitle, count badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: EmporaTheme.brandGradient,
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.public_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.countryDistributionTitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF0F172A),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.visible,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      strings.countryDistributionSubtitle,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C2340).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.40),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$totalCountries ',
                          style: const TextStyle(
                            color: Color(0xFF0C2340),
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          strings.countriesCountLabel,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            color: const Color(0xFF0C2340),
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$totalEmployees ${isAr ? 'موظف' : 'Active'}',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF133863),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Liquid Multi-Color Segmented Progress Bar in Cohesive Midnight Navy & Gold
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: items.isEmpty
                  ? LinearProgressIndicator(
                      color: EmporaTheme.navyMidnight,
                      backgroundColor: const Color(0xFFF1F5F9),
                    )
                  : Row(
                      children: items.map((item) {
                        final flex = (item.displayPercentage * 10)
                            .round()
                            .clamp(1, 10000);
                        final isFirst = items.indexOf(item) == 0;
                        final isSecond = items.indexOf(item) == 1;
                        final gradient = isFirst
                            ? const LinearGradient(
                                colors: [
                                  Color(0xFF07152B),
                                  Color(0xFF0C2340),
                                  Color(0xFF133863),
                                ],
                              )
                            : (isSecond
                                  ? const LinearGradient(
                                      colors: [
                                        Color(0xFF1E40AF),
                                        Color(0xFF3B82F6),
                                      ],
                                    )
                                  : const LinearGradient(
                                      colors: [
                                        Color(0xFFD4AF37),
                                        Color(0xFFF9DC7A),
                                      ],
                                    ));
                        return Expanded(
                          flex: flex,
                          child: Container(
                            decoration: BoxDecoration(gradient: gradient),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // Country items breakdown
          if (items.isEmpty && isLoading) ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: CircularProgressIndicator(),
              ),
            ),
          ] else ...[
            ...items.map((item) {
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {},
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFE2E8F0),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        // Flag Container
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            item.flagEmoji,
                            style: const TextStyle(fontSize: 20),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Country Name & Percentage
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.country,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: EmporaTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${item.displayPercentage.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Employee Count Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB)
                                .withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${item.employeeCount} ${isAr ? "موظف" : "Emp"}',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                              color: const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ],
        ],
      ),
    );
  }

  void _showProfileCompletenessSheet(bool isAr, AppStrings strings) {
    final comp = _profileCompleteness;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: appLanguageController.textDirection,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.speed_rounded,
                        color: Color(0xFF2563EB),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isAr ? 'اكتمال الملف التعريفي' : 'Profile Completeness',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: EmporaTheme.textPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${comp?.profileCompleteness ?? 100}%',
                        style: const TextStyle(
                          color: Color(0xFF059669),
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (comp != null && comp.missingFields.isNotEmpty) ...[
                  Text(
                    isAr ? 'الحقول غير المكتملة:' : 'Incomplete Fields:',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: comp.missingFields.map((field) {
                      return Chip(
                        label: Text(
                          field,
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: const Color(0xFFF1F5F9),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: EmporaTheme.royalBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(
                      isAr ? 'حسناً' : 'Close',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompanyPage({
    required AppStrings strings,
    required bool isAr,
    required EmployeeDetails? emp,
    required CompanyDetails? company,
    required ShiftDetails? shift,
    required BranchDetails? branch,
    ContractDetails? contract,
    PositionInfo? posInfo,
  }) {
    final resolvedCompany = company ?? _companyDetails ?? emp?.company;
    final companyName = resolvedCompany != null
        ? (isAr
              ? (resolvedCompany.companyNameArabic.isNotEmpty
                    ? resolvedCompany.companyNameArabic
                    : resolvedCompany.companyNameEnglish)
              : (resolvedCompany.companyNameEnglish.isNotEmpty
                    ? resolvedCompany.companyNameEnglish
                    : resolvedCompany.companyNameArabic))
        : (isAr ? 'بيانات المنشأة والشركة' : 'Company & Organization');

    final code = resolvedCompany?.companyCode ?? '';
    final cr = resolvedCompany?.commercialRegistration ?? '';
    final tax = resolvedCompany?.taxNumber ?? '';
    final phone = resolvedCompany?.phone ?? '';
    final email = resolvedCompany?.email ?? '';
    final website = resolvedCompany?.website ?? '';
    final city = resolvedCompany?.city ?? '';
    final country = resolvedCompany?.country ?? '';
    final address = resolvedCompany?.address ?? '';
    final status = resolvedCompany?.status.isNotEmpty == true
        ? resolvedCompany!.status
        : 'ACTIVE';

    // Auto-fetch data in the background instantly without needing manual refresh
    if (_contractsList == null && !_loadingContracts) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadContractsData();
      });
    }
    if (_documentsList == null && !_loadingDocuments) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDocumentsData();
      });
    }
    if (_goalsList == null && !_loadingGoals) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadGoalsData();
      });
    }
    if (_branchesList == null && !_loadingBranches) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadBranchesData();
      });
    }
    if (_departmentsList == null && !_loadingDepartments) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDepartmentsData();
      });
    }
    if (_positionsList == null && !_loadingPositions) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadPositionsData();
      });
    }
    if (_shiftsList == null && !_loadingShifts) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadShiftsData();
      });
    }
    if (_myAssetsList == null && !_loadingMyAssets) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMyAssetsData();
      });
    }

    final companyTabs = <String>[
      isAr ? 'نظرة عامة' : 'Overview',
      // isAr ? 'عقود العمل' : 'Contracts',
      // isAr ? 'الوثائق الرسمية' : 'Documents',
      // isAr ? 'الأهداف' : 'Goals & OKRs',
      isAr ? 'الفروع' : 'Branches',
      isAr ? 'الأقسام' : 'Departments',
      isAr ? 'الوظائف' : 'Positions',
      isAr ? 'الورديات' : 'Shifts',
      isAr ? 'إدارة الأصول' : 'Assets Management',
      //  isAr ? ' الأصول' : 'all  Assets ',
    ];

    if (_companyFilterIndex > 5) {
      _companyFilterIndex = 0;
    }

    final isOverview = _companyFilterIndex == 0;
    final showOverview = isOverview;
    final showBranches = isOverview || _companyFilterIndex == 1;
    final showDepartments = isOverview || _companyFilterIndex == 2;
    final showPositions = isOverview || _companyFilterIndex == 3;
    final showShifts = isOverview || _companyFilterIndex == 4;
    final showAssets = isOverview || _companyFilterIndex == 5;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          _loadCompanyData(),
          _loadContractsData(),
          _loadDocumentsData(),
          _loadGoalsData(),
          _loadBranchesData(),
          _loadDepartmentsData(),
          _loadPositionsData(),
          _loadShiftsData(),
          _loadMyAssetsData(),
          _loadRolesData(),
          _loadDashboardCounts(),
        ]);
      },
      color: EmporaTheme.royalBlue,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          _buildTopBar(
            strings,
            isAr,
            title: strings.companySectionTitle,
            onBack: () => setState(() => _selectedNavIndex = 2),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.35),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                    BoxShadow(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                      blurRadius: 18,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: EmporaTheme.liquidHeroGradient,
                          ),
                        ),
                      ),
                      Positioned(
                        top: -40,
                        right: isAr ? null : -40,
                        left: isAr ? -40 : null,
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFFD4AF37).withValues(alpha: 0.15),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: Colors.white,
                                    border: Border.all(
                                      color: const Color(0xFFD4AF37)
                                          .withValues(alpha: 0.65),
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF07152B)
                                            .withValues(alpha: 0.25),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  padding: const EdgeInsets.all(5),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child:
                                        (resolvedCompany?.logo.isNotEmpty ==
                                                true &&
                                            resolvedCompany!.logo.startsWith(
                                              'http',
                                            ))
                                        ? Image.network(
                                            resolvedCompany.logo,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) =>
                                                Image.asset(
                                                  'assets/images/trackingmaps_logo.png',
                                                  fit: BoxFit.contain,
                                                ),
                                          )
                                        : Image.asset(
                                            'assets/images/trackingmaps_logo.png',
                                            fit: BoxFit.contain,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        companyName,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isAr
                                            ? 'المقر الرئيسي، الفروع المعتمدة ونطاق الورديات'
                                            : 'Corporate headquarters, branches & shifts',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (code.isNotEmpty)
                                  _StatusChip(
                                    icon: Icons.tag_rounded,
                                    label: 'Code: $code',
                                    color: Colors.white,
                                    isArabic: isAr,
                                  ),
                                _StatusChip(
                                  icon: Icons.check_circle_rounded,
                                  label: status.toUpperCase(),
                                  color: const Color(0xFF10B981),
                                  bgColor: const Color(0xFF10B981),
                                  iconColor: Colors.white,
                                  textColor: Colors.white,
                                  isArabic: isAr,
                                ),
                                if (cr.isNotEmpty)
                                  _StatusChip(
                                    icon: Icons.receipt_long_rounded,
                                    label: 'CR: $cr',
                                    color: Colors.white,
                                    isArabic: isAr,
                                  ),
                                if (tax.isNotEmpty)
                                  _StatusChip(
                                    icon: Icons.account_balance_rounded,
                                    label: 'Tax: $tax',
                                    color: Colors.white,
                                    isArabic: isAr,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // ── Category filter pills for Company sections  (company page)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 46,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: companyTabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  int? count;
                  // Branch count commented out as requested

                  /*
                  if (index == 1) {
                    count = _totalBranchesCount ??
                        _branchesList?.total ??
                        _branchesList?.data.length;
                  } else
                  */

                  if (index == 2) {
                    count =
                        _totalDepartmentsCount ??
                        _departmentsList?.total ??
                        _departmentsList?.data.length;
                  } else if (index == 3) {
                    count =
                        _totalPositionsCount ??
                        _positionsList?.total ??
                        _positionsList?.data.length;
                  } else if (index == 4) {
                    count =
                        _totalShiftsCount ??
                        _shiftsList?.total ??
                        _shiftsList?.data.length;
                  } else if (index == 5) {
                    count = _myAssetsList
                        ?.where((item) => item.assignment.isActive)
                        .length;
                  }

                  return _buildCompanyTabPill(
                    label: companyTabs[index],
                    count: count,
                    isSelected: _companyFilterIndex == index,
                    isArabic: isAr,
                    onTap: () {
                      if (_companyFilterIndex != index) {
                        _clearCompanySearchFilters();
                      }
                      setState(() => _companyFilterIndex = index);
                      if (index == 0) {
                        _loadCompanyData(silent: true);
                        _loadBranchesData(silent: true);
                        _loadDepartmentsData(
                          search: _departmentSearchController.text.trim(),
                          silent: true,
                        );
                        _loadPositionsData(silent: true);
                        _loadShiftsData(silent: true);
                        _loadMyAssetsData(silent: true);
                      } else if (index == 1) {
                        _loadBranchesData(silent: _branchesList != null);
                      } else if (index == 2) {
                        _loadDepartmentsData(
                          search: _departmentSearchController.text.trim(),
                          silent: _departmentsList != null,
                        );
                      } else if (index == 3) {
                        _loadPositionsData(silent: _positionsList != null);
                      } else if (index == 4) {
                        _loadShiftsData(silent: _shiftsList != null);
                      } else if (index == 5) {
                        _loadMyAssetsData(silent: _myAssetsList != null);
                      }
                    },
                  );
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),

          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  // Back button when a specific card list is isolated
                  if (_companyFilterIndex != 0) ...[
                    Align(
                      alignment: isAr
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: InkWell(
                          onTap: () {
                            _clearCompanySearchFilters();
                            setState(() => _companyFilterIndex = 0);
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF1E293B)
                                      .withValues(alpha: 0.04),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAr
                                      ? Icons.arrow_forward_rounded
                                      : Icons.arrow_back_rounded,
                                  size: 15,
                                  color: EmporaTheme.royalBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  isAr
                                      ? 'الرجوع لنظرة عامة والبطاقات'
                                      : 'Back to Overview Cards',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: EmporaTheme.royalBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  // 1. Company & Organization Overview Card
                  if (showOverview) ...[
                    _ExecutiveSectionCard(
                      title: strings.companySectionTitle,
                      icon: Icons.apartment_rounded,
                      accent: EmporaTheme.royalBlue,
                      trailingBadge: code.isNotEmpty ? code : null,
                      isArabic: isAr,
                      child: Column(
                        children: [
                          _FullWidthFeatureTile(
                            isArabic: isAr,
                            accent: EmporaTheme.royalBlue,
                            icon: Icons.corporate_fare_rounded,
                            label: isAr
                                ? 'الشركة المشغلة لمنظومة الموارد البشرية'
                                : 'HR Operating Enterprise',
                            value: companyName,
                          ),
                          const SizedBox(height: 12),
                          _TileGrid(
                            isArabic: isAr,
                            accent: EmporaTheme.royalBlue,
                            items: [
                              if (cr.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.receipt_long_rounded,
                                  label: strings.commercialReg,
                                  value: cr,
                                ),
                              if (tax.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.account_balance_rounded,
                                  label: strings.taxNumber,
                                  value: tax,
                                ),
                              if (phone.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.phone_rounded,
                                  label: isAr ? 'هاتف الشركة' : 'Company Phone',
                                  value: phone,
                                ),
                              if (email.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.email_rounded,
                                  label: isAr
                                      ? 'البريد الإلكتروني'
                                      : 'Company Email',
                                  value: email,
                                ),
                              if (website.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.language_rounded,
                                  label: strings.website,
                                  value: website,
                                ),
                              if (city.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.location_city_rounded,
                                  label: isAr ? 'المدينة' : 'City',
                                  value: _loc(city, isAr),
                                ),
                              if (country.isNotEmpty)
                                _DetailItem(
                                  icon: Icons.public_rounded,
                                  label: isAr ? 'الدولة' : 'Country',
                                  value: _loc(country, isAr),
                                ),
                            ],
                          ),
                          if (address.isNotEmpty || city.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _FullWidthFeatureTile(
                              isArabic: isAr,
                              accent: EmporaTheme.royalBlue,
                              icon: Icons.place_rounded,
                              label: isAr
                                  ? 'المقر الرئيسي للمنشأة'
                                  : 'Corporate Headquarters',
                              value: address.isNotEmpty
                                  ? _loc(address, isAr)
                                  : '$city, $country',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 2. Executive KPI Cards Grid (Image 4 style: 2-column cards with counts & chevrons)
                  /*
                  if (isOverview) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 3.5,
                              height: 16,
                              decoration: BoxDecoration(
                                color: EmporaTheme.royalBlue,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isAr
                                  ? 'الهيكل والوحدات المؤسسية'
                                  : 'Enterprise Units & Operations',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              isAr
                                  ? 'اضغط لعرض القائمة'
                                  : 'Tap card to view list',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 11.5,
                                color: const Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 1.52,
                          children: [
                            _KpiCountCard(
                              label: strings.employeesCountLabel,
                              count:
                                  (_employeesList != null &&
                                      _employeesList!.success &&
                                      _employeesList!.total > 0)
                                  ? _employeesList!.total
                                  : _counts.employees,
                              isLoading:
                                  _loadingEmployeesList || _loadingCounts,
                              icon: Icons.people_alt_rounded,
                              color: EmporaTheme.magentaViolet,
                              isArabic: isAr,
                              onTap: _openEmployeesDirectory,
                            ),
                            _KpiCountCard(
                              label: strings.branchesCountLabel,
                              count:
                                  (_branchesList != null &&
                                      _branchesList!.success &&
                                      _branchesList!.total > 0)
                                  ? _branchesList!.total
                                  : _counts.branches,
                              isLoading: _loadingBranches,
                              icon: Icons.storefront_rounded,
                              color: EmporaTheme.electricPurple,
                              isArabic: isAr,
                              onTap: () =>
                                  setState(() => _companyFilterIndex = 1),
                            ),
                            _KpiCountCard(
                              label: strings.departmentsCountLabel,
                              count:
                                  (_departmentsList != null &&
                                      _departmentsList!.success &&
                                      _departmentsList!.total > 0)
                                  ? _departmentsList!.total
                                  : _counts.departments,
                              isLoading: _loadingDepartments,
                              icon: Icons.account_tree_rounded,
                              color: EmporaTheme.royalBlue,
                              isArabic: isAr,
                              onTap: () =>
                                  setState(() => _companyFilterIndex = 2),
                            ),
                            _KpiCountCard(
                              label: strings.positionsCountLabel,
                              count:
                                  (_positionsList != null &&
                                      _positionsList!.success &&
                                      _positionsList!.total > 0)
                                  ? _positionsList!.total
                                  : _counts.positions,
                              isLoading: _loadingPositions,
                              icon: Icons.work_history_rounded,
                              color: EmporaTheme.luminousCyan,
                              isArabic: isAr,
                              onTap: () =>
                                  setState(() => _companyFilterIndex = 3),
                            ),
                            /*
                            _KpiCountCard(
                              label: isAr ? 'عقود العمل' : 'Contracts',
                              count: _contractsList?.total ?? _contractsList?.data.length,
                              isLoading: _loadingContracts,
                              icon: Icons.assignment_turned_in_rounded,
                              color: const Color(0xFF0D9488),
                              isArabic: isAr,
                              onTap: () => setState(() => _companyFilterIndex = 1),
                            ),
                            _KpiCountCard(
                              label: isAr ? 'الوثائق الرسمية' : 'Documents',
                              count: _documentsList?.counts.total ?? _documentsList?.total ?? _documentsList?.data.length,
                              isLoading: _loadingDocuments,
                              icon: Icons.folder_shared_rounded,
                              color: const Color(0xFF2563EB),
                              isArabic: isAr,
                              onTap: _openDocumentsPage,
                            ),
                            _KpiCountCard(
                              label: isAr ? 'الأهداف والـ OKRs' : 'Goals & OKRs',
                              count: _goalsList?.counts.total ?? _goalsList?.total ?? _goalsList?.data.length,
                              isLoading: _loadingGoals,
                              icon: Icons.track_changes_rounded,
                              color: const Color(0xFFF59E0B),
                              isArabic: isAr,
                              onTap: () => setState(() => _companyFilterIndex = 3),
                            ),
                            */
                            _KpiCountCard(
                              label: isAr ? 'الورديات' : 'Shifts',
                              count:
                                  _shiftsList?.total ??
                                  _shiftsList?.data.length,
                              isLoading: _loadingShifts,
                              icon: Icons.schedule_rounded,
                              color: const Color(0xFF6366F1),
                              isArabic: isAr,
                              onTap: () =>
                                  setState(() => _companyFilterIndex = 4),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ],
*/
                  /*
                  // 2. Official Employment Contracts & Agreements
                  if (showContracts) ...[
                    _buildContractsCompanySection(
                      contractsResponse: _contractsList,
                      isLoading: _loadingContracts,
                      isAr: isAr,
                      strings: strings,
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 3. Official Documents & Verification Records
                  if (showDocuments) ...[
                    _buildDocumentsCompanySection(
                      documentsResponse: _documentsList,
                      isLoading: _loadingDocuments,
                      isAr: isAr,
                      strings: strings,
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 4. Corporate Goals & OKR Performance
                  if (showGoals) ...[
                    _buildGoalsCompanySection(
                      goalsResponse: _goalsList,
                      isLoading: _loadingGoals,
                      isAr: isAr,
                      strings: strings,
                    ),
                    const SizedBox(height: 18),
                  ],
                  */

                  // 5. Official Branches List & Catalog
                  if (showBranches) ...[
                    Builder(
                      builder: (context) {
                        final isSearching = _branchSearchController.text
                            .trim()
                            .isNotEmpty;
                        final allBranches = _branchesList?.data ?? const [];
                        final totalBranchesCount =
                            _totalBranchesCount ??
                            _branchesList?.total ??
                            allBranches.length;

                        final myBranches = allBranches.where((b) {
                          if (branch == null) return false;
                          return b.branchCode == branch.branchCode ||
                              b.branchNameEnglish == branch.branchNameEnglish;
                        }).toList();

                        final visibleBranches =
                            (isSearching || _showAllBranchesInCatalog)
                            ? allBranches
                            : myBranches;

                        final canToggleMore =
                            !isSearching &&
                            allBranches.length > myBranches.length;

                        return _buildBranchesCatalogSection(
                          branches: visibleBranches,
                          total: totalBranchesCount,
                          isLoading: _loadingBranches,
                          isAr: isAr,
                          strings: strings,
                          footer: canToggleMore
                              ? _buildCatalogMoreToggleButton(
                                  isExpanded: _showAllBranchesInCatalog,
                                  isArabic: isAr,
                                  expandLabel: isAr
                                      ? 'المزيد من الفروع (${allBranches.length})'
                                      : 'More Branches (${allBranches.length})',
                                  collapseLabel: isAr
                                      ? 'عرض فرعي فقط'
                                      : 'Show My Branch',
                                  onTap: () {
                                    setState(() {
                                      _showAllBranchesInCatalog =
                                          !_showAllBranchesInCatalog;
                                    });
                                    if (_showAllBranchesInCatalog) {
                                      _loadBranchesData(silent: true);
                                    }
                                  },
                                )
                              : null,
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    if (branch != null) ...[
                      _ExecutiveSectionCard(
                        title: strings.branchSectionTitle,
                        icon: Icons.location_on_rounded,
                        accent: const Color(0xFF0284C7),
                        trailingBadge: branch.branchCode.isNotEmpty == true
                            ? branch.branchCode
                            : null,
                        isArabic: isAr,
                        child: Column(
                          children: [
                            _TileGrid(
                              isArabic: isAr,
                              accent: const Color(0xFF0284C7),
                              items: [
                                _DetailItem(
                                  icon: Icons.domain_rounded,
                                  label: isAr ? 'اسم الفرع' : 'Branch Name',
                                  value: isAr
                                      ? (branch.branchNameArabic.isNotEmpty
                                            ? branch.branchNameArabic
                                            : branch.branchNameEnglish)
                                      : (branch.branchNameEnglish.isNotEmpty
                                            ? branch.branchNameEnglish
                                            : branch.branchNameArabic),
                                ),
                                if (branch.city.isNotEmpty)
                                  _DetailItem(
                                    icon: Icons.location_city_rounded,
                                    label: isAr ? 'المدينة' : 'City',
                                    value: _loc(branch.city, isAr),
                                  ),
                                if (branch.country.isNotEmpty)
                                  _DetailItem(
                                    icon: Icons.public_rounded,
                                    label: isAr ? 'الدولة' : 'Country',
                                    value: _loc(branch.country, isAr),
                                  ),
                                if (branch.phone.isNotEmpty)
                                  _DetailItem(
                                    icon: Icons.phone_rounded,
                                    label: isAr ? 'هاتف الفرع' : 'Branch Phone',
                                    value: branch.phone,
                                  ),
                                if (branch.email.isNotEmpty)
                                  _DetailItem(
                                    icon: Icons.email_rounded,
                                    label: isAr
                                        ? 'البريد الإلكتروني'
                                        : 'Branch Email',
                                    value: branch.email,
                                  ),
                                if (branch.radiusInMeters != null)
                                  _DetailItem(
                                    icon: Icons.radar_rounded,
                                    label: isAr
                                        ? 'نطاق السياج الجغرافي'
                                        : 'Geofence Radius',
                                    value: '${branch.radiusInMeters} m',
                                  ),
                              ],
                            ),
                            if (branch.status.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _FullWidthFeatureTile(
                                isArabic: isAr,
                                accent: const Color(0xFF0284C7),
                                icon: Icons.verified_rounded,
                                label: isAr ? 'حالة الفرع' : 'Branch Status',
                                value: _loc(branch.status, isAr).toUpperCase(),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ],

                  // 6. Company Departments & Divisions Catalog
                  if (showDepartments) ...[
                    Builder(
                      builder: (context) {
                        final isSearching = _departmentSearchController.text
                            .trim()
                            .isNotEmpty;
                        final allDepartments =
                            _departmentsList?.data ?? const [];
                        final totalDepartmentsCount =
                            _totalDepartmentsCount ??
                            _departmentsList?.total ??
                            allDepartments.length;

                        final userDept =
                            emp?.departmentInfo ??
                            _detailedEmployee?.departmentInfo ??
                            widget.session.user?.employee?.departmentInfo;
                        final userDeptId =
                            (userDept?.id.isNotEmpty == true
                                    ? userDept!.id
                                    : (posInfo?.departmentId.isNotEmpty == true
                                          ? posInfo!.departmentId
                                          : (emp?.raw['departmentId'] is String
                                                ? emp!.raw['departmentId']
                                                      .toString()
                                                : '')))
                                .trim();
                        final userDeptCode = (userDept?.departmentCode ?? '')
                            .trim();
                        final userDeptNameEn =
                            (userDept?.departmentNameEnglish.isNotEmpty == true
                                    ? userDept!.departmentNameEnglish
                                    : (posInfo?.departmentNameEnglish ?? ''))
                                .trim()
                                .toLowerCase();
                        final userDeptNameAr =
                            (userDept?.departmentNameArabic.isNotEmpty == true
                                    ? userDept!.departmentNameArabic
                                    : (posInfo?.departmentNameArabic ?? ''))
                                .trim();

                        final myDepartments = allDepartments.where((d) {
                          if (userDeptId.isNotEmpty && d.id == userDeptId) {
                            return true;
                          }
                          if (userDeptCode.isNotEmpty &&
                              d.departmentCode == userDeptCode) {
                            return true;
                          }
                          if (userDeptNameEn.isNotEmpty &&
                              d.departmentNameEnglish.trim().toLowerCase() ==
                                  userDeptNameEn) {
                            return true;
                          }
                          if (userDeptNameAr.isNotEmpty &&
                              d.departmentNameArabic.trim() == userDeptNameAr) {
                            return true;
                          }
                          return false;
                        }).toList();

                        final visibleDepartments =
                            (isSearching || _showAllDepartmentsInCatalog)
                            ? allDepartments
                            : myDepartments;

                        final canToggleMore =
                            !isSearching &&
                            allDepartments.length > myDepartments.length;

                        return _buildDepartmentsCatalogSection(
                          departments: visibleDepartments,
                          total: totalDepartmentsCount,
                          isLoading: _loadingDepartments,
                          isAr: isAr,
                          strings: strings,
                          footer: canToggleMore
                              ? _buildCatalogMoreToggleButton(
                                  isExpanded: _showAllDepartmentsInCatalog,
                                  isArabic: isAr,
                                  expandLabel: isAr
                                      ? 'المزيد من الأقسام (${allDepartments.length})'
                                      : 'More Departments (${allDepartments.length})',
                                  collapseLabel: isAr
                                      ? 'عرض قسمي فقط'
                                      : 'Show My Department',
                                  onTap: () {
                                    setState(() {
                                      _showAllDepartmentsInCatalog =
                                          !_showAllDepartmentsInCatalog;
                                    });
                                    if (_showAllDepartmentsInCatalog) {
                                      _loadDepartmentsData(silent: true);
                                    }
                                  },
                                )
                              : null,
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                  ],

                  // 7. Job Positions & Corporate Roles
                  if (showPositions) ...[
                    Builder(
                      builder: (context) {
                        final isSearching = _positionSearchController.text
                            .trim()
                            .isNotEmpty;
                        final allPositions = _positionsList?.data ?? const [];
                        final totalPositionsCount =
                            _totalPositionsCount ??
                            _positionsList?.total ??
                            allPositions.length;

                        final userPos =
                            posInfo ??
                            emp?.positionInfo ??
                            _detailedEmployee?.positionInfo ??
                            widget.session.user?.employee?.positionInfo;
                        final userPosId =
                            (userPos?.id.isNotEmpty == true
                                    ? userPos!.id
                                    : (emp?.raw['positionId'] is String
                                          ? emp!.raw['positionId'].toString()
                                          : ''))
                                .trim();
                        final userPosCode = (userPos?.positionCode ?? '')
                            .trim();
                        final userPosTitleEn =
                            (userPos?.titleEnglish.isNotEmpty == true
                                    ? userPos!.titleEnglish
                                    : (emp?.jobTitle ?? ''))
                                .trim()
                                .toLowerCase();
                        final userPosTitleAr = (userPos?.titleArabic ?? '')
                            .trim();

                        // 1) ID match (most accurate)
                        var matched = allPositions
                            .where(
                              (p) => userPosId.isNotEmpty && p.id == userPosId,
                            )
                            .toList();

                        // 2) ID kidaikkala na → Code match
                        if (matched.isEmpty) {
                          matched = allPositions
                              .where(
                                (p) =>
                                    userPosCode.isNotEmpty &&
                                    p.positionCode == userPosCode,
                              )
                              .toList();
                        }

                        // 3) Code-um kidaikkala na mattum → Title match (last fallback)
                        if (matched.isEmpty) {
                          matched = allPositions
                              .where(
                                (p) =>
                                    (userPosTitleEn.isNotEmpty &&
                                        p.titleEnglish.trim().toLowerCase() ==
                                            userPosTitleEn) ||
                                    (userPosTitleAr.isNotEmpty &&
                                        p.titleArabic.trim() == userPosTitleAr),
                              )
                              .toList();
                        }

                        final myPositions = matched.take(1).toList();

                        // Search illa na → namma position oru thadava mattum
                        final visiblePositions =
                            (isSearching || _showAllPositionsInCatalog)
                            ? allPositions
                            : myPositions;

                        final canToggleMore =
                            !isSearching &&
                            allPositions.length > myPositions.length;

                        return _buildPositionsCatalogSection(
                          positions: visiblePositions,
                          total: totalPositionsCount,
                          isLoading: _loadingPositions,
                          isAr: isAr,
                          strings: strings,
                          footer: canToggleMore
                              ? _buildCatalogMoreToggleButton(
                                  isExpanded: _showAllPositionsInCatalog,
                                  isArabic: isAr,
                                  expandLabel: isAr
                                      ? 'المزيد من الوظائف (${allPositions.length})'
                                      : 'More Positions (${allPositions.length})',
                                  collapseLabel: isAr
                                      ? 'عرض وظيفتي فقط'
                                      : 'Show My Position',
                                  onTap: () {
                                    setState(() {
                                      _showAllPositionsInCatalog =
                                          !_showAllPositionsInCatalog;
                                    });
                                    if (_showAllPositionsInCatalog) {
                                      _loadPositionsData(silent: true);
                                    }
                                  },
                                )
                              : null,
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildRolesShortcutCard(isAr: isAr, strings: strings),
                    const SizedBox(height: 18),
                  ],
                  // 8. Company Shifts & Working Schedules
                  if (showShifts) ...[
                    _buildShiftsCatalogSection(
                      shifts: _shiftsList?.data ?? const [],
                      total: _shiftsList?.total ?? 0,
                      isLoading: _loadingShifts,
                      isAr: isAr,
                      strings: strings,
                    ),
                    const SizedBox(height: 18),
                    if (shift != null) ...[
                      _ExecutiveSectionCard(
                        title: strings.shiftSectionTitle,
                        icon: Icons.access_time_filled_rounded,
                        accent: EmporaTheme.magentaViolet,
                        trailingBadge: shift.displayName(isAr).isNotEmpty
                            ? shift.displayName(isAr)
                            : null,
                        isArabic: isAr,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: EmporaTheme.magentaViolet.withValues(
                                    alpha: 0.20,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _ShiftTimePoint(
                                    label: isAr ? 'وقت البدء' : 'Start Time',
                                    time: shift.startTime.isNotEmpty
                                        ? shift.startTime
                                        : '--:--',
                                    icon: Icons.wb_twilight_rounded,
                                    isArabic: isAr,
                                  ),
                                  if (shift.workingHours != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: EmporaTheme.royalBlue.withValues(
                                          alpha: 0.10,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${shift.workingHours} ${isAr ? "ساعة" : "hrs"}',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: EmporaTheme.royalBlue,
                                        ),
                                      ),
                                    ),
                                  _ShiftTimePoint(
                                    label: isAr ? 'وقت الانتهاء' : 'End Time',
                                    time: shift.endTime.isNotEmpty
                                        ? shift.endTime
                                        : '--:--',
                                    icon: Icons.nights_stay_rounded,
                                    isArabic: isAr,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusChip(
                                  icon: Icons.nightlight_round,
                                  label:
                                      '${isAr ? "وردية ليلية" : "Night Shift"}: ${shift.isNightShift ? (isAr ? "نعم" : "Yes") : (isAr ? "لا" : "No")}',
                                  color: const Color(0xFF6366F1),
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.wifi_tethering_rounded,
                                  label:
                                      '${isAr ? "عمل عن بعد" : "Remote"}: ${shift.isRemote ? (isAr ? "نعم" : "Yes") : (isAr ? "لا" : "No")}',
                                  color: const Color(0xFF0284C7),
                                  isArabic: isAr,
                                ),
                                if (shift.breakMinutes != null)
                                  _StatusChip(
                                    icon: Icons.free_breakfast_rounded,
                                    label:
                                        '${isAr ? "الاستراحة" : "Break"}: ${shift.breakMinutes}m',
                                    color: const Color(0xFF059669),
                                    isArabic: isAr,
                                  ),
                                if (shift.gracePeriodMinutes != null)
                                  _StatusChip(
                                    icon: Icons.timer_rounded,
                                    label:
                                        '${isAr ? "السماح" : "Grace"}: ${shift.gracePeriodMinutes}m',
                                    color: const Color(0xFFD97706),
                                    isArabic: isAr,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                  ],

                  // 9. Company & Employee Assets Management
                  if (showAssets) ...[
                    _buildAssetsCatalogSection(
                      assets: _myAssetsList ?? const [],
                      isLoading: _loadingMyAssets,
                      isAr: isAr,
                      strings: strings,
                    ),
                    const SizedBox(height: 18),
                  ],

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanyTabPill({
    required String label,
    int? count,
    required bool isSelected,
    required bool isArabic,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : Colors.white,
          border: isSelected
              ? Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                  width: 1.1,
                )
              : Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.30),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ] else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isArabic,
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.25)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isSelected ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGoalMiniStat({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 11,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildGoalStatDivider() {
    return Container(width: 1, height: 24, color: const Color(0xFFE2E8F0));
  }

  Widget _buildRolesShortcutCard({
    required bool isAr,
    required AppStrings strings,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
              ),
            ),
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isAr
                      ? 'الأدوار والصلاحيات المؤسسية'
                      : 'Corporate Roles & Permissions',
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isAr
                      ? 'إدارة صلاحيات الوصول وأدوار الموظفين'
                      : 'Manage employee access roles & privileges',
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 11.5,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _openRolesPage,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              isAr ? 'عرض' : 'View',
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalsCompanySection({
    required GoalsListResponse? goalsResponse,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    final counts = goalsResponse?.counts ?? const GoalsCounts();
    final totalCount = (goalsResponse?.total ?? 0) > 0
        ? goalsResponse!.total
        : counts.total;
    final goals = goalsResponse?.data ?? const [];

    Color statusColor(String status) {
      switch (status.toLowerCase()) {
        case 'completed':
        case 'مكتمل':
          return const Color(0xFF10B981);
        case 'in_progress':
        case 'قيد التنفيذ':
          return const Color(0xFF0284C7);
        case 'pending':
        case 'معلق':
          return const Color(0xFFF59E0B);
        case 'cancelled':
        case 'ملغي':
          return const Color(0xFFEF4444);
        default:
          return const Color(0xFF6B7280);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0D9488), Color(0xFF0284C7)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.track_changes_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'الأهداف المؤسسية ومؤشرات الأداء'
                          : 'Corporate Goals & Performance',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr ? 'متابعة أهداف المنشأة، نسب الإنجاز والمؤشرات' : 'Track organizational objectives, progress & milestones',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF0D9488),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '$totalCount',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0D9488),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // KPI Summary Strip (Total, In Progress, Completed, Pending)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildGoalMiniStat(
                  label: isAr ? 'الإجمالي' : 'Total',
                  value: '$totalCount',
                  color: const Color(0xFF0F172A),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'قيد التنفيذ' : 'In Progress',
                  value: '${counts.inProgress}',
                  color: const Color(0xFF0284C7),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'مكتمل' : 'Completed',
                  value: '${counts.completed}',
                  color: const Color(0xFF10B981),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'معلق' : 'Pending',
                  value: '${counts.pending}',
                  color: const Color(0xFFF59E0B),
                  isAr: isAr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Action row: "Manage Goals & OKRs" button
          InkWell(
            onTap: _openGoalsPage,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF0D9488).withValues(alpha: 0.08),
                    const Color(0xFF0284C7).withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.auto_graph_rounded,
                    color: Color(0xFF0D9488),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAr
                        ? 'عرض وتفاصيل جميع الأهداف والـ OKRs'
                        : 'Manage All Goals & OKRs Performance',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0D9488),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isAr
                        ? Icons.arrow_back_ios_new_rounded
                        : Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: const Color(0xFF0D9488),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Goals list or empty state
          if (goals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAr
                          ? 'لا توجد أهداف نشطة حالياً'
                          : 'No active performance goals yet',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _loadGoalsData,
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: Text(
                        isAr ? 'تحديث الأهداف' : 'Sync Goals',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0D9488),
                        side: const BorderSide(color: Color(0xFF0D9488)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...goals.take(25).map((g) {
              final color = statusColor(g.status);
              return GestureDetector(
                onTap: _openGoalsPage,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: color.withValues(alpha: 0.12),
                            ),
                            child: Icon(
                              Icons.flag_rounded,
                              color: color,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  g.titleLocalized(isAr),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (g.employeeDisplayName(isAr).isNotEmpty)
                                  Text(
                                    g.employeeDisplayName(isAr),
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11.5,
                                      color: const Color(0xFF64748B),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              g.statusLocalized(isAr),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${g.progress}%',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: color,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (g.progress / 100).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildContractsCompanySection({
    required ContractsListResponse? contractsResponse,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    final total = contractsResponse?.total ?? 0;
    final active = contractsResponse?.activeCount ?? 0;
    final pending = contractsResponse?.pendingCount ?? 0;
    final expired = contractsResponse?.expiredCount ?? 0;
    final contracts = contractsResponse?.data ?? const [];

    Color statusColor(String status) {
      switch (status.toLowerCase()) {
        case 'active':
        case 'نشط':
          return const Color(0xFF10B981);
        case 'pending':
        case 'معلق':
          return const Color(0xFFF59E0B);
        case 'expired':
        case 'منتهي':
          return const Color(0xFFEF4444);
        default:
          return const Color(0xFF6B7280);
      }
    }

    String statusLabel(String status) {
      switch (status.toLowerCase()) {
        case 'active':
          return isAr ? 'ساري' : 'Active';
        case 'pending':
          return isAr ? 'معلق' : 'Pending';
        case 'expired':
          return isAr ? 'منتهي' : 'Expired';
        default:
          return status.toUpperCase();
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF047857), Color(0xFF0D9488)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF047857).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.assignment_turned_in_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'عقود العمل والاتفاقيات'
                          : 'Employment Contracts & Agreements',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr ? 'سجل العقود الرسمية الموثقة، الرواتب والبدلات' : 'Official contracts, compensation & benefit packages',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF047857).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF047857).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF047857),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '$total',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // KPI Summary Strip (Total, Active, Pending, Expired)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildGoalMiniStat(
                  label: isAr ? 'الإجمالي' : 'Total',
                  value: '$total',
                  color: const Color(0xFF0F172A),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'ساري' : 'Active',
                  value: '$active',
                  color: const Color(0xFF10B981),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'معلق' : 'Pending',
                  value: '$pending',
                  color: const Color(0xFFF59E0B),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'منتهي' : 'Expired',
                  value: '$expired',
                  color: const Color(0xFFEF4444),
                  isAr: isAr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Action row: "Manage Contracts"
          InkWell(
            onTap: _openContractsPage,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF047857).withValues(alpha: 0.08),
                    const Color(0xFF0D9488).withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF047857).withValues(alpha: 0.20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.description_rounded,
                    color: Color(0xFF047857),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAr
                        ? 'عرض وتفاصيل جميع عقود العمل'
                        : 'Manage All Employment Contracts',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF047857),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isAr
                        ? Icons.arrow_back_ios_new_rounded
                        : Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: const Color(0xFF047857),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Contracts List or Empty state
          if (contracts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAr
                          ? 'لا توجد عقود مسجلة حالياً'
                          : 'No contracts recorded yet',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _loadContractsData,
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: Text(
                        isAr ? 'تحديث العقود' : 'Sync Contracts',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF047857),
                        side: const BorderSide(color: Color(0xFF047857)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...contracts.take(25).map((c) {
              final color = statusColor(c.status);
              final empName = c.employeeDisplayName(isAr);
              final startDateStr = c.startDate.isNotEmpty
                  ? c.startDate.split('T').first
                  : '';
              final endDateStr = c.endDate.isNotEmpty
                  ? c.endDate.split('T').first
                  : '';

              return GestureDetector(
                onTap: _openContractsPage,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF047857)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.tag_rounded,
                                      size: 13,
                                      color: Color(0xFF047857),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      c.contractNumber.isNotEmpty
                                          ? c.contractNumber
                                          : 'CNT',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF047857),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (c.contractType.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0284C7)
                                        .withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    c.contractType == 'permanent'
                                        ? (isAr ? 'عقد دائم' : 'Permanent')
                                        : (c.contractType == 'temporary'
                                              ? (isAr
                                                    ? 'عقد مؤقت'
                                                    : 'Temporary')
                                              : c.contractType),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0284C7),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              statusLabel(c.status),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (empName.isNotEmpty ||
                          c.employeeNumber.isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.person_rounded,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                empName.isNotEmpty
                                    ? (c.employeeNumber.isNotEmpty
                                          ? '$empName (${c.employeeNumber})'
                                          : empName)
                                    : c.employeeNumber,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Salary details commented out as requested
                          // if (c.basicSalary != null)
                          //   Row(
                          //     mainAxisSize: MainAxisSize.min,
                          //     children: [
                          //       const Icon(
                          //         Icons.payments_rounded,
                          //         size: 14,
                          //         color: Color(0xFF047857),
                          //       ),
                          //       const SizedBox(width: 4),
                          //       Text(
                          //         '${c.basicSalary} ${isAr ? "ر.س" : "SAR"}',
                          //         style: const TextStyle(
                          //           fontSize: 12.5,
                          //           fontWeight: FontWeight.w800,
                          //           color: Color(0xFF047857),
                          //         ),
                          //       ),
                          //     ],
                          //   ),
                          if (c.probationMonths != null &&
                              c.probationMonths! > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.timelapse_rounded,
                                  size: 14,
                                  color: Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${c.probationMonths} ${isAr ? "أشهر تجربة" : "mos probation"}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      if (c.benefits.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: c.benefits.map((b) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                b,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      if (startDateStr.isNotEmpty || endDateStr.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              size: 13,
                              color: Color(0xFF94A3B8),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$startDateStr  →  ${endDateStr.isNotEmpty ? endDateStr : (isAr ? "مستمر" : "Ongoing")}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildDocumentsCompanySection({
    required DocumentsListResponse? documentsResponse,
    required bool isLoading,
    required bool isAr,
    required AppStrings strings,
  }) {
    final counts = documentsResponse?.counts ?? const DocumentsCounts();
    final total = (documentsResponse?.total ?? 0) > 0
        ? documentsResponse!.total
        : counts.total;
    final verified = counts.verified;
    final active = counts.active;
    final expired = counts.expired;
    final documents = documentsResponse?.data ?? const [];

    Color statusColor(String status) {
      switch (status.toLowerCase()) {
        case 'active':
        case 'نشط':
          return const Color(0xFF10B981);
        case 'expired':
        case 'منتهي':
          return const Color(0xFFEF4444);
        case 'pending':
        case 'معلق':
          return const Color(0xFFF59E0B);
        default:
          return const Color(0xFF6B7280);
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.folder_shared_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAr
                          ? 'الوثائق والمستندات الرسمية'
                          : 'Official Documents & Records',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAr
                          ? 'الإقامات، الهويات، الجوازات وحالات التوثيق'
                          : 'Employee IDs, Iqamas, Passports & Verification',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11.5,
                        color: const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLoading) ...[
                      const SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF2563EB),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      '$total',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // KPI Summary Strip (Total, Verified, Active, Expired)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildGoalMiniStat(
                  label: isAr ? 'الإجمالي' : 'Total',
                  value: '$total',
                  color: const Color(0xFF0F172A),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'موثق' : 'Verified',
                  value: '$verified',
                  color: const Color(0xFF10B981),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'نشط' : 'Active',
                  value: '$active',
                  color: const Color(0xFF0284C7),
                  isAr: isAr,
                ),
                _buildGoalStatDivider(),
                _buildGoalMiniStat(
                  label: isAr ? 'منتهي' : 'Expired',
                  value: '$expired',
                  color: const Color(0xFFEF4444),
                  isAr: isAr,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Action row: "Manage Documents"
          InkWell(
            onTap: _openDocumentsPage,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF2563EB).withValues(alpha: 0.08),
                    const Color(0xFF7C3AED).withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.badge_rounded,
                    color: Color(0xFF2563EB),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isAr
                        ? 'عرض وتصفح جميع الوثائق والمستندات'
                        : 'Manage All Employee Documents',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2563EB),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isAr
                        ? Icons.arrow_back_ios_new_rounded
                        : Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: const Color(0xFF2563EB),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Documents List or Empty state
          if (documents.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isAr
                          ? 'لا توجد وثائق مسجلة حالياً'
                          : 'No documents recorded yet',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _loadDocumentsData,
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: Text(
                        isAr ? 'تحديث الوثائق' : 'Sync Documents',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2563EB),
                        side: const BorderSide(color: Color(0xFF2563EB)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...documents.take(30).map((d) {
              final color = statusColor(d.status);
              final empName = d.employeeDisplayName(isAr);
              final expiryStr = d.expiryDate.isNotEmpty
                  ? d.expiryDate.split('T').first
                  : '';

              return GestureDetector(
                onTap: _openDocumentsPage,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 0.9,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB)
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  d.documentTypeLabel(isAr),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                              if (d.documentNumber.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(
                                  d.documentNumber,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (d.verified) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 12,
                                        color: Color(0xFF10B981),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        isAr ? 'موثق' : 'Verified',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF10B981),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  d.statusLocalized(isAr),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (empName.isNotEmpty ||
                          d.employeeNumber.isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                empName.isNotEmpty
                                    ? (d.employeeNumber.isNotEmpty
                                          ? '$empName (${d.employeeNumber})'
                                          : empName)
                                    : d.employeeNumber,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF334155),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (expiryStr.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.event_available_rounded,
                                  size: 13,
                                  color: Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${isAr ? "الانتهاء:" : "Expires:"} $expiryStr',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          if (d.reminderDays > 0)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 13,
                                  color: Color(0xFFD97706),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${d.reminderDays} ${isAr ? "يوم تنبيه" : "d alert"}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          if (d.fileUrl.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  d.isPdf
                                      ? Icons.picture_as_pdf_rounded
                                      : Icons.image_rounded,
                                  size: 14,
                                  color: const Color(0xFF2563EB),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isAr ? 'مرفق' : 'Attachment',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildWorkAndContractPage({
    required AppStrings strings,
    required bool isAr,
    required EmployeeDetails? emp,
    required ContractDetails? contract,
    required PositionInfo? posInfo,
  }) {
    final title = isAr
        ? (emp?.positionInfo?.titleArabic.isNotEmpty == true
              ? emp!.positionInfo!.titleArabic
              : _loc(emp?.jobTitle ?? 'Software Developer', true))
        : (emp?.positionInfo?.titleEnglish.isNotEmpty == true
              ? emp!.positionInfo!.titleEnglish
              : _loc(emp?.jobTitle ?? 'Software Developer', false));

    final dept = isAr
        ? _loc(emp?.department ?? 'Information Technology', true)
        : _loc(emp?.department ?? 'Information Technology', false);

    return RefreshIndicator(
      onRefresh: _loadDetailedEmployee,
      color: EmporaTheme.royalBlue,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          _buildTopBar(
            strings,
            isAr,
            title: strings.contractSectionTitle,
            onBack: () => setState(() => _selectedNavIndex = 2),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.38),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF047857).withValues(alpha: 0.35),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF047857),
                                Color(0xFF0D9488),
                                Color(0xFF2563EB),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -40,
                        right: isAr ? null : -40,
                        left: isAr ? -40 : null,
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFF34D399).withValues(alpha: 0.40),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.20),
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.40,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.assignment_ind_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        dept,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13,
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusChip(
                                  icon: Icons.badge_rounded,
                                  label: 'EMP-37',
                                  color: Colors.white,
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.code_rounded,
                                  label: 'Code: e-17',
                                  color: Colors.white,
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.description_rounded,
                                  label: 'CNT-1',
                                  color: Colors.white,
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.check_circle_rounded,
                                  label: isAr ? 'عقد دائم' : 'PERMANENT',
                                  color: const Color(0xFF67E8F9),
                                  isArabic: isAr,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  _ExecutiveSectionCard(
                    title: strings.workSectionTitle,
                    icon: Icons.business_center_rounded,
                    accent: EmporaTheme.electricPurple,
                    trailingBadge: emp?.employeeNumber.isNotEmpty == true
                        ? emp!.employeeNumber
                        : 'EMP-37',
                    isArabic: isAr,
                    child: Column(
                      children: [
                        _TileGrid(
                          isArabic: isAr,
                          accent: EmporaTheme.electricPurple,
                          items: [
                            _DetailItem(
                              icon: Icons.engineering_outlined,
                              label: isAr ? 'المسمى الوظيفي' : 'Job Title',
                              value: title,
                            ),
                            _DetailItem(
                              icon: Icons.work_outline_rounded,
                              label: isAr ? 'المنصب' : 'Position',
                              value: title,
                            ),
                            _DetailItem(
                              icon: Icons.domain_rounded,
                              label: isAr ? 'القسم' : 'Department',
                              value: dept,
                            ),
                            _DetailItem(
                              icon: Icons.badge_outlined,
                              label: isAr ? 'نوع التوظيف' : 'Employment Type',
                              value: isAr ? 'دوام كامل' : 'full-time',
                            ),
                            _DetailItem(
                              icon: Icons.schedule_rounded,
                              label: isAr ? 'ساعات العمل' : 'Work Timing',
                              value: '9:00 AM – 6:00 PM',
                            ),
                            _DetailItem(
                              icon: Icons.calendar_month_rounded,
                              label: isAr ? 'أيام العمل' : 'Work Week',
                              value: isAr
                                  ? 'السبت – الخميس'
                                  : 'Saturday – Thursday',
                            ),
                            _DetailItem(
                              icon: Icons.apartment_rounded,
                              label: isAr ? 'مقر العمل' : 'Office',
                              value: isAr ? 'فرع عنيزة' : 'Unaizah Branch',
                            ),
                            _DetailItem(
                              icon: Icons.event_available_rounded,
                              label: isAr ? 'تاريخ الانضمام' : 'Joining Date',
                              value: '2025-06-15',
                            ),
                            _DetailItem(
                              icon: Icons.hourglass_bottom_rounded,
                              label: isAr ? 'نهاية التجربة' : 'Probation End',
                              value: '2026-08-15',
                            ),
                            _DetailItem(
                              icon: Icons.tag_rounded,
                              label: isAr ? 'معرف النظام' : 'System Tag ID',
                              value: '110',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FullWidthFeatureTile(
                          isArabic: isAr,
                          accent: EmporaTheme.electricPurple,
                          icon: Icons.info_outline_rounded,
                          label: isAr ? 'الوصف المهني' : 'Professional Summary',
                          value: isAr ? 'مطور برامج' : 'Software Developer',
                        ),
                        const SizedBox(height: 10),
                        _FullWidthFeatureTile(
                          isArabic: isAr,
                          accent: EmporaTheme.electricPurple,
                          icon: Icons.supervisor_account_rounded,
                          label: isAr ? 'التسلسل الإداري' : 'Direct Reporting',
                          value: 'رياض جضيع (info@trackingmaps.sa)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _ExecutiveSectionCard(
                    title: strings.positionSectionTitle,
                    icon: Icons.psychology_rounded,
                    accent: EmporaTheme.magentaViolet,
                    trailingBadge: posInfo?.positionCode.isNotEmpty == true
                        ? posInfo!.positionCode
                        : 'e-17',
                    isArabic: isAr,
                    child: _TileGrid(
                      isArabic: isAr,
                      accent: EmporaTheme.magentaViolet,
                      items: [
                        _DetailItem(
                          icon: Icons.qr_code_2_rounded,
                          label: strings.codeLabel,
                          value: posInfo?.positionCode.isNotEmpty == true
                              ? posInfo!.positionCode
                              : 'e-17',
                        ),
                        _DetailItem(
                          icon: Icons.work_outline_rounded,
                          label: strings.jobTitleLabel,
                          value: title,
                        ),
                        _DetailItem(
                          icon: Icons.star_border_rounded,
                          label: strings.jobGrade,
                          value: isAr ? 'المرتبة الثامنة' : 'Grade 8',
                        ),
                        _DetailItem(
                          icon: Icons.verified_user_rounded,
                          label: isAr ? 'الحالة' : 'Status',
                          value: isAr ? 'نشط' : 'ACTIVE',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _ExecutiveSectionCard(
                    title: strings.contractSectionTitle,
                    icon: Icons.assignment_rounded,
                    accent: EmporaTheme.royalBlue,
                    trailingBadge: contract?.contractNumber.isNotEmpty == true
                        ? contract!.contractNumber
                        : 'CNT-1',
                    isArabic: isAr,
                    child: Column(
                      children: [
                        _TileGrid(
                          isArabic: isAr,
                          accent: EmporaTheme.royalBlue,
                          items: [
                            _DetailItem(
                              icon: Icons.confirmation_number_outlined,
                              label: strings.contractNumber,
                              value: contract?.contractNumber.isNotEmpty == true
                                  ? contract!.contractNumber
                                  : 'CNT-1',
                            ),
                            _DetailItem(
                              icon: Icons.badge_outlined,
                              label: strings.contractType,
                              value: isAr ? 'عقد دائم' : 'PERMANENT',
                            ),
                            // Salary details commented out as requested
                            // _DetailItem(
                            //   icon: Icons.payments_rounded,
                            //   label: strings.salaryLabel,
                            //   value: '15000 SAR',
                            // ),
                            _DetailItem(
                              icon: Icons.hourglass_top_rounded,
                              label: strings.probation,
                              value: isAr ? '3 أشهر' : '3 months',
                            ),
                            _DetailItem(
                              icon: Icons.event_rounded,
                              label: strings.startDate,
                              value: '2025-10-14',
                            ),
                            _DetailItem(
                              icon: Icons.event_busy_rounded,
                              label: strings.endDate,
                              value: '2026-10-20',
                            ),
                            _DetailItem(
                              icon: Icons.update_rounded,
                              label: strings.renewalDate,
                              value: '2026-10-14',
                            ),
                            _DetailItem(
                              icon: Icons.check_circle_outline_rounded,
                              label: isAr ? 'حالة العقد' : 'Contract Status',
                              value: isAr ? 'نشط' : 'ACTIVE',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Align(
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            strings.benefits,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _StatusChip(
                              icon: Icons.check_circle_rounded,
                              label: isAr ? 'سكن' : 'Housing Allowance',
                              color: EmporaTheme.royalBlue,
                              isArabic: isAr,
                            ),
                            _StatusChip(
                              icon: Icons.check_circle_rounded,
                              label: isAr ? 'مواصلات' : 'Transportation',
                              color: EmporaTheme.electricPurple,
                              isArabic: isAr,
                            ),
                            _StatusChip(
                              icon: Icons.check_circle_rounded,
                              label: isAr ? 'تأمين صحي' : 'Health Insurance',
                              color: const Color(0xFF059669),
                              isArabic: isAr,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 4. DEDICATED PROFILE PAGE ───────────────────────────────────────────
  Widget _buildProfilePage({
    required AppStrings strings,
    required bool isAr,
    required EmployeeDetails? emp,
    required AuthUser? user,
    required String displayName,
    required String avatarInitial,
    required String statusBadge,
  }) {
    return RefreshIndicator(
      onRefresh: _loadDetailedEmployee,
      color: EmporaTheme.royalBlue,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          _buildTopBar(
            strings,
            isAr,
            title: strings.navProfile,
            onBack: () => setState(() => _selectedNavIndex = 2),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.38),
                      blurRadius: 30,
                      offset: const Offset(0, 14),
                    ),
                    BoxShadow(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: Stack(
                    children: [
                      // Base Liquid Gradient in Deep Midnight Navy
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: EmporaTheme.liquidHeroGradient,
                          ),
                        ),
                      ),

                      // Ambient Glow Orb 1 (Liquid Gold)
                      Positioned(
                        top: -45,
                        right: isAr ? null : -45,
                        left: isAr ? -45 : null,
                        child: Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFFF9DC7A).withValues(alpha: 0.26),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Ambient Glow Orb 2 (Sapphire Ocean)
                      Positioned(
                        bottom: -50,
                        left: isAr ? null : -35,
                        right: isAr ? -35 : null,
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                const Color(0xFF1A4980).withValues(alpha: 0.35),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Glass Sheen Diagonal Overlay
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withValues(alpha: 0.18),
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.05),
                              ],
                              stops: const [0.0, 0.45, 1.0],
                            ),
                          ),
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                _EmployeeAvatar(
                                  photoUrl: emp?.photo ?? '',
                                  initial: avatarInitial,
                                  size: 74,
                                  showActiveBadge: true,
                                  isArabic: isAr,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayName,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        (emp?.email.isNotEmpty == true)
                                            ? emp!.email
                                            : (user?.email.isNotEmpty == true
                                                  ? user!.email
                                                  : '—'),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Colors.white70,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _StatusChip(
                                  icon: Icons.badge_rounded,
                                  label:
                                      (emp?.employeeNumber.isNotEmpty == true)
                                      ? emp!.employeeNumber
                                      : (emp?.employeeCode.isNotEmpty == true
                                            ? emp!.employeeCode
                                            : (user?.isAdmin == true
                                                  ? (isAr
                                                        ? 'مسؤول النظام'
                                                        : 'ADMIN')
                                                  : '—')),
                                  color: Colors.white,
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.qr_code_rounded,
                                  label: (emp?.employeeCode.isNotEmpty == true)
                                      ? '${strings.codeLabel}: ${emp!.employeeCode}'
                                      : (user != null
                                            ? _accessControl.roleBadgeLabel(
                                                isAr,
                                              )
                                            : '—'),
                                  color: Colors.white,
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.verified_rounded,
                                  label:
                                      '${isAr ? "الملف" : "Profile"}: ${_profileCompleteness?.profileCompleteness ?? emp?.profileCompleteness ?? (emp != null ? 100 : 0)}%',
                                  color: const Color(0xFFF9DC7A),
                                  isArabic: isAr,
                                ),
                                _StatusChip(
                                  icon: Icons.check_circle_rounded,
                                  imagePath: 'assets/images/greentick.png',
                                  label: statusBadge.isNotEmpty
                                      ? statusBadge.toUpperCase()
                                      : (isAr ? 'نشط' : 'ACTIVE'),
                                  color: Colors.white,
                                  iconColor: const Color(0xFF10B981),
                                  textColor: Colors.white,
                                  isArabic: isAr,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  _ExecutiveSectionCard(
                    title: strings.personalSectionTitle,
                    icon: Icons.person_rounded,
                    accent: EmporaTheme.luminousCyan,
                    trailingBadge: isAr ? 'البيانات الشخصية' : 'Personal Info',
                    isArabic: isAr,
                    child: Column(
                      children: [
                        _TileGrid(
                          isArabic: isAr,
                          accent: EmporaTheme.luminousCyan,
                          items: [
                            _DetailItem(
                              icon: Icons.credit_card_rounded,
                              label: isAr
                                  ? 'رقم الهوية الوطنية'
                                  : 'National ID',
                              value: (emp?.nationalId.isNotEmpty == true)
                                  ? emp!.nationalId
                                  : ((emp?.iqamaNumber.isNotEmpty == true)
                                        ? emp!.iqamaNumber
                                        : '—'),
                            ),
                            _DetailItem(
                              icon: Icons.flight_takeoff_rounded,
                              label: isAr
                                  ? 'رقم جواز السفر'
                                  : 'Passport Number',
                              value: (emp?.passportNumber.isNotEmpty == true)
                                  ? emp!.passportNumber
                                  : '—',
                            ),
                            _DetailItem(
                              icon: Icons.flag_rounded,
                              label: isAr ? 'الجنسية' : 'Nationality',
                              value: (emp?.nationality.isNotEmpty == true)
                                  ? _loc(emp!.nationality, isAr)
                                  : '—',
                            ),
                            _DetailItem(
                              icon: Icons.mosque_rounded,
                              label: isAr ? 'الديانة' : 'Religion',
                              value: (emp?.religion.isNotEmpty == true)
                                  ? _loc(emp!.religion, isAr)
                                  : '—',
                            ),
                            _DetailItem(
                              icon: Icons.family_restroom_rounded,
                              label: isAr
                                  ? 'الحالة الاجتماعية'
                                  : 'Marital Status',
                              value: (emp?.maritalStatus.isNotEmpty == true)
                                  ? _loc(emp!.maritalStatus, isAr)
                                  : '—',
                            ),
                            _DetailItem(
                              icon: Icons.cake_rounded,
                              label: isAr ? 'تاريخ الميلاد' : 'Date of Birth',
                              value: (emp?.birthDate.isNotEmpty == true)
                                  ? _formatDate(emp!.birthDate)
                                  : '—',
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FullWidthFeatureTile(
                          isArabic: isAr,
                          accent: EmporaTheme.luminousCyan,
                          icon: Icons.contact_emergency_rounded,
                          label: isAr
                              ? 'جهة اتصال الطوارئ'
                              : 'Emergency Contact Person',
                          value:
                              (emp != null &&
                                  (emp.emergencyContact.isNotEmpty ||
                                      emp.emergencyPhone.isNotEmpty))
                              ? "${emp.emergencyContact.isNotEmpty ? _loc(emp.emergencyContact, isAr) : ""}${emp.emergencyRelation.isNotEmpty ? " (${_loc(emp.emergencyRelation, isAr)})" : ""}${emp.emergencyPhone.isNotEmpty ? " • ${emp.emergencyPhone}" : ""}"
                                    .trim()
                              : '—',
                        ),
                        const SizedBox(height: 10),
                        _FullWidthFeatureTile(
                          isArabic: isAr,
                          accent: EmporaTheme.luminousCyan,
                          icon: Icons.health_and_safety_rounded,
                          label: isAr
                              ? 'السجل الصحي والتأميني'
                              : 'Health & Insurance Status',
                          value: (emp?.insuranceCompany.isNotEmpty == true)
                              ? "${_loc(emp!.insuranceCompany, isAr)}${emp.insuranceNumber.isNotEmpty ? " • #${emp.insuranceNumber}" : ""}"
                              : ((emp?.bloodGroup.isNotEmpty == true)
                                    ? "${isAr ? "فصيلة الدم" : "Blood Group"}: ${emp!.bloodGroup}"
                                    : (emp != null
                                          ? (isAr
                                                ? 'سليم ومعافى'
                                                : 'Fit & Healthy')
                                          : '—')),
                        ),
                      ],
                    ),
                  ),
                  if (emp != null) ...[
                    const SizedBox(height: 18),
                    _ExecutiveSectionCard(
                      title: isAr ? 'العمل والوظيفة' : 'Work & Position',
                      icon: Icons.work_outline_rounded,
                      accent: EmporaTheme.electricPurple,
                      trailingBadge: isAr ? 'بيانات العمل' : 'Work Info',
                      isArabic: isAr,
                      child: _TileGrid(
                        isArabic: isAr,
                        accent: EmporaTheme.electricPurple,
                        items: [
                          _DetailItem(
                            icon: Icons.domain_rounded,
                            label: isAr ? 'القسم' : 'Department',
                            value:
                                emp
                                        .departmentInfo
                                        ?.departmentNameEnglish
                                        .isNotEmpty ==
                                    true
                                ? (isAr &&
                                          emp
                                                  .departmentInfo
                                                  ?.departmentNameArabic
                                                  .isNotEmpty ==
                                              true
                                      ? emp.departmentInfo!.departmentNameArabic
                                      : emp
                                            .departmentInfo!
                                            .departmentNameEnglish)
                                : (emp.department.isNotEmpty
                                      ? _loc(emp.department, isAr)
                                      : '—'),
                          ),
                          _DetailItem(
                            icon: Icons.badge_outlined,
                            label: isAr ? 'المسمى الوظيفي' : 'Job Title',
                            value:
                                emp.positionInfo?.titleEnglish.isNotEmpty ==
                                    true
                                ? (isAr &&
                                          emp
                                                  .positionInfo
                                                  ?.titleArabic
                                                  .isNotEmpty ==
                                              true
                                      ? emp.positionInfo!.titleArabic
                                      : emp.positionInfo!.titleEnglish)
                                : (emp.jobTitle.isNotEmpty
                                      ? _loc(emp.jobTitle, isAr)
                                      : (emp.position.isNotEmpty
                                            ? _loc(emp.position, isAr)
                                            : '—')),
                          ),
                          _DetailItem(
                            icon: Icons.location_on_outlined,
                            label: isAr ? 'الفرع' : 'Branch',
                            value:
                                emp.branch?.branchNameEnglish.isNotEmpty == true
                                ? (isAr &&
                                          emp
                                                  .branch
                                                  ?.branchNameArabic
                                                  .isNotEmpty ==
                                              true
                                      ? emp.branch!.branchNameArabic
                                      : emp.branch!.branchNameEnglish)
                                : (emp.office.isNotEmpty
                                      ? _loc(emp.office, isAr)
                                      : '—'),
                          ),
                          _DetailItem(
                            icon: Icons.schedule_rounded,
                            label: isAr ? 'الدوام' : 'Shift',
                            value: emp.shift?.shiftName.isNotEmpty == true
                                ? emp.shift!.shiftName
                                : (emp.workTiming.isNotEmpty
                                      ? _loc(emp.workTiming, isAr)
                                      : '—'),
                          ),
                          _DetailItem(
                            icon: Icons.calendar_today_rounded,
                            label: isAr ? 'تاريخ الالتحاق' : 'Joining Date',
                            value: emp.joiningDate.isNotEmpty
                                ? _formatDate(emp.joiningDate)
                                : '—',
                          ),
                          _DetailItem(
                            icon: Icons.supervisor_account_rounded,
                            label: isAr ? 'المدير المباشر' : 'Reports To',
                            value: emp.reportsTo.isNotEmpty
                                ? _loc(emp.reportsTo, isAr)
                                : '—',
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _ExecutiveSectionCard(
                    title: strings.bankingSectionTitle,
                    icon: Icons.account_balance_wallet_rounded,
                    accent: EmporaTheme.royalBlue,
                    trailingBadge: isAr ? 'الحساب البنكي' : 'Bank Account',
                    isArabic: isAr,
                    child: _TileGrid(
                      isArabic: isAr,
                      accent: EmporaTheme.royalBlue,
                      items: [
                        _DetailItem(
                          icon: Icons.account_balance_rounded,
                          label: isAr ? 'البنك' : 'Bank Name',
                          value: emp?.bankName.isNotEmpty == true
                              ? _loc(emp!.bankName, isAr)
                              : '—',
                        ),
                        // Salary details commented out as requested
                        // _DetailItem(
                        //   icon: Icons.monetization_on_rounded,
                        //   label: strings.salaryLabel,
                        //   value: '4000 SAR',
                        // ),
                        _DetailItem(
                          icon: Icons.currency_exchange_rounded,
                          label: isAr ? 'العملة' : 'Currency',
                          value: emp?.currency.isNotEmpty == true
                              ? emp!.currency
                              : 'SAR',
                        ),
                        _DetailItem(
                          icon: Icons.credit_score_rounded,
                          label: isAr ? 'طريقة الصرف' : 'Payout Method',
                          value: emp?.iban.isNotEmpty == true
                              ? 'IBAN: ${emp!.iban}'
                              : (emp?.accountNumber.isNotEmpty == true
                                    ? 'Acc: ${emp!.accountNumber}'
                                    : (emp != null
                                          ? (isAr
                                                ? 'تحويل بنكي مباشر'
                                                : 'Direct Deposit')
                                          : '—')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ChangePasswordScreen(
                              authService: _authService,
                              accessToken:
                                  widget.session.tokens?.accessToken ?? '',
                              isArabic: isAr,
                              onPasswordChanged: () {
                                AttendanceManagementScreen.clearCache();
                                widget.onLogout();
                              },
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    EmporaTheme.navyMidnight.withValues(
                                      alpha: 0.12,
                                    ),
                                    EmporaTheme.royalBlue.withValues(
                                      alpha: 0.08,
                                    ),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: EmporaTheme.royalBlue.withValues(
                                    alpha: 0.18,
                                  ),
                                ),
                              ),
                              child: const Icon(
                                Icons.lock_reset_rounded,
                                color: EmporaTheme.navyMidnight,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAr
                                        ? 'تغيير كلمة المرور'
                                        : 'Change Password',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAr
                                        ? 'تحديث كلمة المرور الخاصة بحسابك'
                                        : 'Update your account password',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 12,
                                      color: EmporaTheme.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: EmporaTheme.goldPrimary.withValues(
                                  alpha: 0.14,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: EmporaTheme.goldPrimary.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Text(
                                isAr ? 'الأمان' : 'Security',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: EmporaTheme.goldDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isAr
                                  ? Icons.chevron_left_rounded
                                  : Icons.chevron_right_rounded,
                              color: EmporaTheme.textMuted,
                              size: 22,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.language_rounded,
                              color: Color(0xFF0C2340),
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              strings.selectLanguage,
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            const Spacer(),
                            LanguageFlagButton(
                              controller: appLanguageController,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: _showLogoutConfirmationPopup,
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: Text(
                            strings.signOut,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: EmporaTheme.errorRose.withValues(
                              alpha: 0.12,
                            ),
                            foregroundColor: EmporaTheme.errorRose,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── LIQUID BOTTOM NAVIGATION BAR ────────────────────────────────────────
  Widget _buildLiquidBottomNavigationBar(AppStrings strings, bool isAr) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
        border: const Border(
          top: BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Container(
          height: 74,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(
                icon: Icons.people_alt_rounded,
                label: strings.navDirectory,
                isSelected: _selectedNavIndex == 0,
                onTap: () => _selectNavigationTab(0),
              ),
              _buildBottomNavItem(
                icon: Icons.apartment_rounded,
                label: strings.navCompany,
                isSelected: _selectedNavIndex == 1,
                onTap: () => _selectNavigationTab(1),
              ),
              _buildCenterDashboardButton(
                label: strings.navDashboard,
                isSelected: _selectedNavIndex == 2,
                onTap: () => _selectNavigationTab(2),
              ),
              _buildBottomNavItem(
                icon: Icons.beach_access_rounded,
                label: strings.navLeaves,
                isSelected: _selectedNavIndex == 3,
                onTap: () => _selectNavigationTab(3),
              ),
              _buildBottomNavItem(
                icon: Icons.account_circle_rounded,
                label: strings.navProfile,
                isSelected: _selectedNavIndex == 4,
                onTap: () => _selectNavigationTab(4),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCenterDashboardButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isAr = RegExp(r'[\u0600-\u06FF]').hasMatch(label);
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: const Offset(0, -5),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFFFDF7D),
                      Color(0xFFD4AF37),
                      Color(0xFF9E781B),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF07152B).withValues(alpha: 0.30),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                    if (isSelected)
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.50),
                        blurRadius: 20,
                        offset: const Offset(0, 3),
                        spreadRadius: 2,
                      ),
                  ],
                ),
                padding: const EdgeInsets.all(2.5),
                child: Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0F2647), Color(0xFF07152B)],
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.dashboard_rounded,
                      color: Color(0xFFF9DC7A),
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -3),
              child: Text(
                label,
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontSize: isAr ? 10.5 : 10,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                  color: isSelected
                      ? const Color(0xFF07152B)
                      : const Color(0xFF64748B),
                  height: 1.0,
                ),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavItem({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : Colors.transparent,
          border: isSelected
              ? Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.70),
                  width: 1.1,
                )
              : null,
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF64748B),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: EmporaTheme.font(
                  isArabic: RegExp(r'[\u0600-\u06FF]').hasMatch(label),
                  fontSize: RegExp(r'[\u0600-\u06FF]').hasMatch(label)
                      ? 10.5
                      : 10,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                  color: isSelected ? Colors.white : const Color(0xFF64748B),
                  height: 1.0,
                ),
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCBD5E1).withValues(alpha: 0.45)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const step = 24.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EmployeeAvatar extends StatelessWidget {
  final String photoUrl;
  final String initial;
  final double size;
  final bool showActiveBadge;
  final bool isArabic;

  const _EmployeeAvatar({
    required this.photoUrl,
    required this.initial,
    this.size = 76,
    this.showActiveBadge = false,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = photoUrl.trim();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                Color(0xFFF9DC7A),
                Color(0xFFD4AF37),
                Colors.white,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Container(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            padding: const EdgeInsets.all(2),
            child: ClipOval(
              child: trimmedUrl.isNotEmpty
                  ? Image.network(
                      trimmedUrl,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildInitialFallback(),
                    )
                  : _buildInitialFallback(),
            ),
          ),
        ),
        if (showActiveBadge)
          Positioned(
            bottom: 0,
            right: isArabic ? null : 0,
            left: isArabic ? 0 : null,
            child: Container(
              width: size > 60 ? 24 : 18,
              height: size > 60 ? 24 : 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF07152B).withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // White backing for the inner checkmark cutout of the verified rosette
                  Container(
                    width: size > 60 ? 11 : 8,
                    height: size > 60 ? 11 : 8,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Icon(
                    Icons.verified_rounded,
                    size: size > 60 ? 22 : 16,
                    color: const Color(0xFF10B981),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInitialFallback() {
    return Container(
      color: EmporaTheme.bgSurface,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
          color: EmporaTheme.royalBlue,
        ),
      ),
    );
  }
}

class _KpiCountCard extends StatelessWidget {
  final String label;
  final int? count;
  final bool isLoading;
  final IconData icon;
  final Color color;
  final bool isArabic;
  final VoidCallback? onTap;

  const _KpiCountCard({
    required this.label,
    required this.count,
    required this.isLoading,
    required this.icon,
    required this.color,
    this.isArabic = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withValues(alpha: 0.16),
                      color.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(
                    color: color.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              if (isLoading && count == null)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      count != null ? '$count' : '—',
                      style: EmporaTheme.font(
                        isArabic: false,
                        isHeading: true,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: color,
                        height: 1.0,
                      ),
                    ),
                    if (onTap != null) ...[
                      const SizedBox(width: 4),
                      Icon(
                        isArabic
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 16,
                        color: color.withValues(alpha: 0.7),
                      ),
                    ],
                  ],
                ),
            ],
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EmporaTheme.font(
              isArabic: isArabic,
              fontSize: isArabic ? 13 : 12.5,
              fontWeight: FontWeight.w700,
              color: EmporaTheme.textSecondary,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: card,
        ),
      );
    }
    return card;
  }
}

class _ExecutiveSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final String? trailingBadge;
  final bool isArabic;
  final Widget child;

  const _ExecutiveSectionCard({
    required this.title,
    required this.icon,
    required this.accent,
    this.trailingBadge,
    this.isArabic = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white,
        border: Border.all(color: accent.withValues(alpha: 0.18), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.16),
                      accent.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    isHeading: true,
                    fontSize: isArabic ? 15.5 : 15,
                    fontWeight: FontWeight.w800,
                    color: EmporaTheme.textPrimary,
                  ),
                ),
              ),
              if (trailingBadge != null && trailingBadge!.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: accent.withValues(alpha: 0.10),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.20),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    trailingBadge!,
                    style: EmporaTheme.font(
                      isArabic: isArabic,
                      isHeading: true,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _DetailItem {
  final IconData icon;
  final String label;
  final String value;
  final String? subValue;

  const _DetailItem({
    required this.icon,
    required this.label,
    required this.value,
    this.subValue,
  });
}

class _TileGrid extends StatelessWidget {
  final List<_DetailItem> items;
  final bool isArabic;
  final Color accent;

  const _TileGrid({
    required this.items,
    this.isArabic = false,
    this.accent = EmporaTheme.royalBlue,
  });

  @override
  Widget build(BuildContext context) {
    final visible = items
        .where((item) => item.value.trim().isNotEmpty)
        .toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (int i = 0; i < visible.length; i += 2) {
      final first = visible[i];
      final second = (i + 1 < visible.length) ? visible[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < visible.length ? 10 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _MiniInfoTile(
                  item: first,
                  isArabic: isArabic,
                  accent: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: second != null
                    ? _MiniInfoTile(
                        item: second,
                        isArabic: isArabic,
                        accent: accent,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(children: rows);
  }
}

class _MiniInfoTile extends StatelessWidget {
  final _DetailItem item;
  final bool isArabic;
  final Color accent;

  const _MiniInfoTile({
    required this.item,
    this.isArabic = false,
    this.accent = EmporaTheme.royalBlue,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: accent.withValues(alpha: 0.10),
                ),
                child: Icon(item.icon, size: 13, color: accent),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    fontSize: isArabic ? 11.5 : 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.value,
            style: EmporaTheme.font(
              isArabic: isArabic,
              isHeading: true,
              fontSize: isArabic ? 13 : 13,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          if (item.subValue != null && item.subValue!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.subValue!,
              style: EmporaTheme.font(
                isArabic: isArabic,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: EmporaTheme.electricPurple,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FullWidthFeatureTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final bool isArabic;
  final VoidCallback? onCopy;

  const _FullWidthFeatureTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.isArabic = false,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.22), width: 1),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: accent.withValues(alpha: 0.12),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    fontSize: isArabic ? 11.5 : 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    isHeading: true,
                    fontSize: isArabic ? 13 : 13,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null) ...[
            const SizedBox(width: 8),
            IconButton(
              onPressed: onCopy,
              icon: Icon(Icons.copy_rounded, size: 17, color: accent),
              tooltip: isArabic ? 'نسخ' : 'Copy',
              visualDensity: VisualDensity.compact,
            ),
          ],
        ],
      ),
    );
  }
}

class _ShiftTimePoint extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final bool isArabic;

  const _ShiftTimePoint({
    required this.label,
    required this.time,
    required this.icon,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: EmporaTheme.magentaViolet),
            const SizedBox(width: 5),
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isArabic,
                fontSize: 11.5,
                color: EmporaTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          time.isNotEmpty ? time : '—',
          style: EmporaTheme.font(
            isArabic: isArabic,
            isHeading: true,
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: EmporaTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color? bgColor;
  final Color? iconColor;
  final Color? textColor;
  final Border? border;
  final bool isArabic;
  final String? imagePath;

  const _StatusChip({
    required this.icon,
    required this.label,
    required this.color,
    this.bgColor,
    this.iconColor,
    this.textColor,
    this.border,
    this.isArabic = false,
    this.imagePath,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: bgColor ?? color.withValues(alpha: 0.10),
        border: border,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imagePath != null)
            Image.asset(imagePath!, width: 14, height: 14)
          else
            Icon(icon, size: 14, color: iconColor ?? color),
          const SizedBox(width: 6),
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isArabic,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: textColor ?? color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isArabic;

  const _MetricPill({
    required this.icon,
    required this.label,
    required this.value,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.32),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(5.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 0.8,
              ),
            ),
            child: Icon(icon, size: 13, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: EmporaTheme.font(
                  isArabic: isArabic,
                  fontSize: 9,
                  letterSpacing: isArabic ? 0.0 : 0.8,
                  color: Colors.white.withValues(alpha: 0.80),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: EmporaTheme.font(
                  isArabic: isArabic,
                  isHeading: true,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── DASHBOARD EXECUTIVE ID HERO CARD PAINTERS ────────────────────────────────

class _DashboardHeroCardPainter extends CustomPainter {
  final bool isArabic;

  const _DashboardHeroCardPainter({this.isArabic = false});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Conic brushed-steel midnight navy sheen matching executive ID card
    final conicCenter = Alignment(isArabic ? -0.06 : 0.06, 0.08);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        center: conicCenter,
        startAngle: 0.0,
        endAngle: math.pi * 2,
        colors: const [
          Color(0xFF061731),
          Color(0xFF0A2244),
          Color(0xFF153E73),
          Color(0xFF081B38),
          Color(0xFF051329),
          Color(0xFF133A6D),
          Color(0xFF092041),
          Color(0xFF061731),
        ],
        stops: const [0.0, 0.10, 0.19, 0.30, 0.52, 0.68, 0.84, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, sweepPaint);

    // 2. Subtle top-left / bottom-right depth vignette
    final vignettePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF040F22).withValues(alpha: 0.32),
          Colors.transparent,
          const Color(0xFF030B1A).withValues(alpha: 0.38),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignettePaint);

    // 3. Subtle concentric geometric arcs on the trailing edge
    final arcPaint = Paint()
      ..color = const Color(0xFF3E71B0).withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final arcCenter = Offset(
      isArabic ? -size.width * 0.05 : size.width * 1.05,
      size.height * 0.28,
    );
    for (final radius in [
      size.width * 0.26,
      size.width * 0.33,
      size.width * 0.40,
    ]) {
      canvas.drawCircle(arcCenter, radius, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashboardHeroCardPainter oldDelegate) =>
      oldDelegate.isArabic != isArabic;
}

class _EmvSmartChipPainter extends CustomPainter {
  const _EmvSmartChipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(7),
    );

    // Brushed metallic gold body
    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFECD698),
          Color(0xFFC8A550),
          Color(0xFFE3C87D),
          Color(0xFFB7923E),
        ],
        stops: [0.0, 0.38, 0.72, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(rrect, fillPaint);

    // Outer metallic rim
    final borderPaint = Paint()
      ..color = const Color(0xFF8C6B24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(rrect, borderPaint);

    // EMV contact pad etched lines
    final linePaint = Paint()
      ..color = const Color(0xFF7B5D1E).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    final w = size.width;
    final h = size.height;
    final cx1 = w * 0.34;
    final cx2 = w * 0.66;
    final cy1 = h * 0.28;
    final cy2 = h * 0.72;

    // Central contact island
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(cx1, cy1, cx2, cy2),
        const Radius.circular(3),
      ),
      linePaint,
    );

    // Left & right horizontal contact traces
    canvas.drawLine(Offset(0, h * 0.33), Offset(cx1, h * 0.33), linePaint);
    canvas.drawLine(Offset(0, h * 0.67), Offset(cx1, h * 0.67), linePaint);
    canvas.drawLine(Offset(cx2, h * 0.33), Offset(w, h * 0.33), linePaint);
    canvas.drawLine(Offset(cx2, h * 0.67), Offset(w, h * 0.67), linePaint);

    // Top & bottom vertical contact traces
    canvas.drawLine(Offset(w * 0.5, 0), Offset(w * 0.5, cy1), linePaint);
    canvas.drawLine(Offset(w * 0.5, cy2), Offset(w * 0.5, h), linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ContactlessWavesPainter extends CustomPainter {
  const _ContactlessWavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD6BA73)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;

    final center = Offset(0, size.height * 0.5);
    const startAngle = -math.pi * 0.30;
    const sweepAngle = math.pi * 0.60;

    for (final r in [5.5, 10.0, 14.5]) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
