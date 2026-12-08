import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import 'add_employee_screen.dart';

/// Interactive Employees Directory Modal & Full Sheet
class EmployeesDirectorySheet extends StatefulWidget {
  final AuthService authService;
  final String accessToken;
  final EmployeesListResponse? initialData;

  const EmployeesDirectorySheet({
    super.key,
    required this.authService,
    required this.accessToken,
    this.initialData,
  });

  static Future<void> show(
    BuildContext context, {
    required AuthService authService,
    required String accessToken,
    EmployeesListResponse? initialData,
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
          child: EmployeesDirectorySheet(
            authService: authService,
            accessToken: accessToken,
            initialData: initialData,
          ),
        ),
      ),
    );
  }

  @override
  State<EmployeesDirectorySheet> createState() =>
      _EmployeesDirectorySheetState();
}

class _EmployeesDirectorySheetState extends State<EmployeesDirectorySheet>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  EmployeesListResponse? _response;
  bool _isLoading = false;
  String _activeFilter = 'all'; // 'all', 'active', 'inactive'
  String? _selectedDepartment;
  String? _selectedJobTitle;
  String? _selectedEmploymentType;
  String? _selectedNationality;
  int _currentPage = 1;
  static const int _pageSize = 20;

  bool get _hasExtraFilters =>
      _selectedDepartment != null ||
      _selectedJobTitle != null ||
      _selectedEmploymentType != null ||
      _selectedNationality != null;

  int get _extraFilterCount =>
      (_selectedDepartment != null ? 1 : 0) +
      (_selectedJobTitle != null ? 1 : 0) +
      (_selectedEmploymentType != null ? 1 : 0) +
      (_selectedNationality != null ? 1 : 0);

  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _response = widget.initialData;
    if (_response == null || _response!.employees.isEmpty) {
      _loadEmployees();
    } else {
      _fadeController.forward();
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _searchController.dispose();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.employees || type == HrUpdateType.all) {
      _loadEmployees();
    }
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);
    _fadeController.reset();
    final res = await widget.authService.fetchEmployeesList(
      accessToken: widget.accessToken,
    );
    if (!mounted) return;
    setState(() {
      _response = res;
      _isLoading = false;
      _currentPage = 1;
    });
    _fadeController.forward();
  }

  List<EmployeeDetails> _getFilteredEmployees() {
    final list = _response?.employees ?? const [];
    final query = _searchController.text.trim().toLowerCase();

    return list.where((emp) {
      if (_activeFilter == 'active') {
        if (!emp.isActive) return false;
      } else if (_activeFilter == 'inactive') {
        if (emp.isActive) return false;
      }

      if (_selectedDepartment != null &&
          emp.department.trim() != _selectedDepartment) {
        return false;
      }
      if (_selectedJobTitle != null) {
        final title = emp.jobTitle.trim().isNotEmpty
            ? emp.jobTitle.trim()
            : emp.position.trim();
        if (title != _selectedJobTitle) return false;
      }
      if (_selectedEmploymentType != null &&
          emp.employmentType.trim() != _selectedEmploymentType) {
        return false;
      }
      if (_selectedNationality != null &&
          emp.nationality.trim() != _selectedNationality) {
        return false;
      }

      if (query.isEmpty) return true;

      final nameEn = emp.fullNameEnglish.toLowerCase();
      final nameAr = emp.fullNameArabic.toLowerCase();
      final first = emp.firstName.toLowerCase();
      final last = emp.lastName.toLowerCase();
      final numCode = emp.employeeNumber.toLowerCase();
      final empCode = emp.employeeCode.toLowerCase();
      final dept = emp.department.toLowerCase();
      final job = emp.jobTitle.toLowerCase();
      final pos = emp.position.toLowerCase();
      final email = emp.email.toLowerCase();

      return nameEn.contains(query) ||
          nameAr.contains(query) ||
          first.contains(query) ||
          last.contains(query) ||
          numCode.contains(query) ||
          empCode.contains(query) ||
          dept.contains(query) ||
          job.contains(query) ||
          pos.contains(query) ||
          email.contains(query);
    }).toList();
  }

  List<String> _distinctValues(String Function(EmployeeDetails) selector) {
    final set = <String>{};
    for (final emp in _response?.employees ?? const <EmployeeDetails>[]) {
      final v = selector(emp).trim();
      if (v.isNotEmpty && v != '—') set.add(v);
    }
    final list = set.toList()..sort();
    return list;
  }

  void _openFilterSheet(bool isAr) {
    final departments = _distinctValues((e) => e.department);
    final jobTitles = _distinctValues(
      (e) => e.jobTitle.trim().isNotEmpty ? e.jobTitle : e.position,
    );
    final empTypes = _distinctValues((e) => e.employmentType);
    final nationalities = _distinctValues((e) => e.nationality);

    String tempStatus = _activeFilter;
    String? tempDept = _selectedDepartment;
    String? tempJob = _selectedJobTitle;
    String? tempType = _selectedEmploymentType;
    String? tempNat = _selectedNationality;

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
                      _DirectoryFilterChip(
                        label: isAr ? 'الكل' : 'All',
                        selected: current == null,
                        isAr: isAr,
                        onTap: () => setSheetState(() => onPick(null)),
                      ),
                      ...options.map(
                        (opt) => _DirectoryFilterChip(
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
                                _DirectoryFilterChip(
                                  label: isAr ? 'الكل' : 'All',
                                  selected: tempStatus == 'all',
                                  isAr: isAr,
                                  onTap: () =>
                                      setSheetState(() => tempStatus = 'all'),
                                ),
                                _DirectoryFilterChip(
                                  label: isAr ? 'نشط' : 'Active',
                                  selected: tempStatus == 'active',
                                  isAr: isAr,
                                  onTap: () => setSheetState(
                                    () => tempStatus = 'active',
                                  ),
                                ),
                                _DirectoryFilterChip(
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
                                _activeFilter = tempStatus;
                                _selectedDepartment = tempDept;
                                _selectedJobTitle = tempJob;
                                _selectedEmploymentType = tempType;
                                _selectedNationality = tempNat;
                                _currentPage = 1;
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

  void _openAddEmployee() {
    AddEmployeeScreen.show(
      context,
      authService: widget.authService,
      accessToken: widget.accessToken,
      companyId: '6accf276c8c53f184c04879f',
      defaultBranchId: '6acde2f232dd0223de4114a8',
      defaultDepartmentId: '6acde93629a2ab518ea3cc75',
      onEmployeeAdded: (newEmp) {
        setState(() {
          if (_response != null) {
            _response = EmployeesListResponse(
              success: true,
              message: 'Employee added successfully',
              counts: EmployeeCounts(
                total: _response!.counts.total + 1,
                active: _response!.counts.active + 1,
                inactive: _response!.counts.inactive,
              ),
              employees: [newEmp, ..._response!.employees],
            );
          }
          _currentPage = 1;
        });
        _loadEmployees();
      },
    );
  }

  void _showEmployeeProfileModal(EmployeeDetails employee) {
    EmployeeProfileSheet.show(context, employee);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(appLanguageController.value);
    final isAr = strings.isAr;

    final counts = _response?.counts;
    final totalCount = counts?.total ?? _response?.employees.length ?? 0;
    final activeCount =
        counts?.active ??
        (_response?.employees.where((e) => e.isActive).length ?? 0);
    final inactiveCount =
        counts?.inactive ??
        (_response?.employees.where((e) => !e.isActive).length ?? 0);

    final filteredList = _getFilteredEmployees();
    final totalPages = (filteredList.length / _pageSize).ceil();
    final safePage = totalPages > 0 ? _currentPage.clamp(1, totalPages) : 1;
    final startIndex = (safePage - 1) * _pageSize;
    final endIndex = min(startIndex + _pageSize, filteredList.length);
    final pageItems = filteredList.isEmpty
        ? <EmployeeDetails>[]
        : filteredList.sublist(startIndex, endIndex);

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.50,
      maxChildSize: 0.97,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF4F7FB),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // ── HEADER ──────────────────────────────────────────────────
              _DirectoryHeader(
                isAr: isAr,
                strings: strings,
                totalCount: totalCount,
                activeCount: activeCount,
                inactiveCount: inactiveCount,
                isLoading: _isLoading,
                onRefresh: _loadEmployees,
                onClose: () => Navigator.of(context).pop(),
              ),

              // ── SEARCH & FILTERS ─────────────────────────────────────────
              _SearchFilterBar(
                isAr: isAr,
                strings: strings,
                searchController: _searchController,
                activeFilter: _activeFilter,
                totalCount: totalCount,
                activeCount: activeCount,
                inactiveCount: inactiveCount,
                hasExtraFilters: _hasExtraFilters,
                extraFilterCount: _extraFilterCount,
                selectedDepartment: _selectedDepartment,
                selectedJobTitle: _selectedJobTitle,
                selectedEmploymentType: _selectedEmploymentType,
                selectedNationality: _selectedNationality,
                onOpenFilterSheet: () => _openFilterSheet(isAr),
                onClearDepartment: () => setState(() {
                  _selectedDepartment = null;
                  _currentPage = 1;
                }),
                onClearJobTitle: () => setState(() {
                  _selectedJobTitle = null;
                  _currentPage = 1;
                }),
                onClearEmploymentType: () => setState(() {
                  _selectedEmploymentType = null;
                  _currentPage = 1;
                }),
                onClearNationality: () => setState(() {
                  _selectedNationality = null;
                  _currentPage = 1;
                }),
                onFilterChanged: (f) => setState(() {
                  _activeFilter = f;
                  _currentPage = 1;
                }),
                onSearchChanged: () => setState(() => _currentPage = 1),
                onAddEmployee: _openAddEmployee,
              ),

              // ── LIST ─────────────────────────────────────────────────────
              Expanded(
                child: _isLoading && (_response == null)
                    ? _LoadingIndicator()
                    : filteredList.isEmpty
                    ? _EmptyState(isAr: isAr, strings: strings)
                    : FadeTransition(
                        opacity: _fadeAnim,
                        child: ListView.separated(
                          controller: scrollController,
                          padding:
                              const EdgeInsets.fromLTRB(16, 14, 16, 28),
                          itemCount:
                              pageItems.length + (totalPages > 1 ? 1 : 0),
                          separatorBuilder: (_, index) {
                            if (index == pageItems.length - 1) {
                              return const SizedBox(height: 14);
                            }
                            return const SizedBox(height: 8);
                          },
                          itemBuilder: (context, index) {
                            if (index == pageItems.length) {
                              return _buildSheetPaginationBar(
                                totalPages: totalPages,
                                currentPage: safePage,
                                startIndex: startIndex,
                                endIndex: endIndex,
                                totalCount: filteredList.length,
                                isArabic: isAr,
                                strings: strings,
                                scrollController: scrollController,
                              );
                            }
                            final emp = pageItems[index];
                            return _EmployeeListCard(
                              employee: emp,
                              isAr: isAr,
                              index: index,
                              onTap: () => _showEmployeeProfileModal(emp),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _changeSheetPage(int p, ScrollController? scrollController) {
    setState(() => _currentPage = p);
    if (scrollController != null && scrollController.hasClients) {
      scrollController.jumpTo(0.0);
    }
  }

  Widget _buildSheetPaginationBar({
    required int totalPages,
    required int currentPage,
    required int startIndex,
    required int endIndex,
    required int totalCount,
    required bool isArabic,
    required AppStrings strings,
    ScrollController? scrollController,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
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
              _PaginationButton(
                label: strings.paginationPrevious,
                icon: isArabic
                    ? Icons.chevron_right_rounded
                    : Icons.chevron_left_rounded,
                iconFirst: true,
                enabled: currentPage > 1,
                isArabic: isArabic,
                onTap: currentPage > 1
                    ? () => _changeSheetPage(currentPage - 1, scrollController)
                    : null,
              ),
              const SizedBox(width: 10),

              // Page Numbers
              for (int p = 1; p <= totalPages; p++) ...[
                GestureDetector(
                  onTap: () => _changeSheetPage(p, scrollController),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient:
                          p == currentPage ? EmporaTheme.buttonGradient : null,
                      color: p == currentPage ? null : Colors.white,
                      border: p == currentPage
                          ? null
                          : Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: p == currentPage
                          ? [
                              BoxShadow(
                                color: EmporaTheme.royalBlue.withValues(
                                  alpha: 0.30,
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
                            : FontWeight.w600,
                        color: p == currentPage
                            ? Colors.white
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                ),
                if (p < totalPages) const SizedBox(width: 6),
              ],

              const SizedBox(width: 10),
              _PaginationButton(
                label: strings.paginationNext,
                icon: isArabic
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                iconFirst: false,
                enabled: currentPage < totalPages,
                isArabic: isArabic,
                onTap: currentPage < totalPages
                    ? () => _changeSheetPage(currentPage + 1, scrollController)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  HEADER
// ─────────────────────────────────────────────────────────────
class _DirectoryHeader extends StatelessWidget {
  final bool isAr;
  final AppStrings strings;
  final int totalCount;
  final int activeCount;
  final int inactiveCount;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  const _DirectoryHeader({
    required this.isAr,
    required this.strings,
    required this.totalCount,
    required this.activeCount,
    required this.inactiveCount,
    required this.isLoading,
    required this.onRefresh,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),

          // Title row
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 12, 10),
            child: Row(
              children: [
                // Icon badge
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: EmporaTheme.brandGradient,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.royalBlue.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.groups_2_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),

                // Title & subtitle
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.directoryTitle,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          isHeading: true,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isAr
                            ? '$totalCount موظف مسجل'
                            : '$totalCount registered employees',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          color: const Color(0xFF94A3B8),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                // Refresh
                _IconBtn(
                  onTap: isLoading ? null : onRefresh,
                  child: isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: EmporaTheme.royalBlue,
                          ),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: EmporaTheme.royalBlue,
                          size: 20,
                        ),
                ),

                // Close
                _IconBtn(
                  onTap: onClose,
                  child: const Icon(
                    Icons.close_rounded,
                    color: Color(0xFF94A3B8),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),

          // Stat chips row
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            child: Row(
              children: [
                _StatChip(
                  label: isAr ? 'الكل' : 'Total',
                  value: totalCount,
                  color: EmporaTheme.royalBlue,
                ),
                const SizedBox(width: 10),
                _StatChip(
                  label: isAr ? 'نشط' : 'Active',
                  value: activeCount,
                  color: const Color(0xFF059669),
                ),
                const SizedBox(width: 10),
                _StatChip(
                  label: isAr ? 'غير نشط' : 'Inactive',
                  value: inactiveCount,
                  color: const Color(0xFFDC2626),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _StatChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: color,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  SEARCH & FILTER BAR
// ─────────────────────────────────────────────────────────────
class _SearchFilterBar extends StatelessWidget {
  final bool isAr;
  final AppStrings strings;
  final TextEditingController searchController;
  final String activeFilter;
  final int totalCount;
  final int activeCount;
  final int inactiveCount;
  final bool hasExtraFilters;
  final int extraFilterCount;
  final String? selectedDepartment;
  final String? selectedJobTitle;
  final String? selectedEmploymentType;
  final String? selectedNationality;
  final VoidCallback onOpenFilterSheet;
  final VoidCallback onClearDepartment;
  final VoidCallback onClearJobTitle;
  final VoidCallback onClearEmploymentType;
  final VoidCallback onClearNationality;
  final void Function(String) onFilterChanged;
  final VoidCallback onSearchChanged;
  final VoidCallback onAddEmployee;

  const _SearchFilterBar({
    required this.isAr,
    required this.strings,
    required this.searchController,
    required this.activeFilter,
    required this.totalCount,
    required this.activeCount,
    required this.inactiveCount,
    required this.hasExtraFilters,
    required this.extraFilterCount,
    this.selectedDepartment,
    this.selectedJobTitle,
    this.selectedEmploymentType,
    this.selectedNationality,
    required this.onOpenFilterSheet,
    required this.onClearDepartment,
    required this.onClearJobTitle,
    required this.onClearEmploymentType,
    required this.onClearNationality,
    required this.onFilterChanged,
    required this.onSearchChanged,
    required this.onAddEmployee,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search bar + Filter button
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: searchController,
                    onChanged: (_) => onSearchChanged(),
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0F172A),
                    ),
                    decoration: InputDecoration(
                      hintText: strings.searchEmployees,
                      hintStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 13,
                        color: const Color(0xFFB2BECC),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF94A3B8),
                        size: 20,
                      ),
                      suffixIcon: searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Color(0xFF94A3B8),
                              ),
                              onPressed: () {
                                searchController.clear();
                                onSearchChanged();
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onOpenFilterSheet,
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: hasExtraFilters
                        ? EmporaTheme.brandGradient
                        : null,
                    color: hasExtraFilters ? null : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    border: hasExtraFilters
                        ? EmporaTheme.goldBorder
                        : Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.filter_alt_sharp,
                        size: 20,
                        color: hasExtraFilters
                            ? EmporaTheme.goldLight
                            : EmporaTheme.navyMidnight,
                      ),
                      if (hasExtraFilters)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: EmporaTheme.goldPrimary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$extraFilterCount',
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
          if (hasExtraFilters) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (selectedDepartment != null)
                  _ActiveFilterTag(
                    label: selectedDepartment!,
                    isAr: isAr,
                    onClear: onClearDepartment,
                  ),
                if (selectedJobTitle != null)
                  _ActiveFilterTag(
                    label: selectedJobTitle!,
                    isAr: isAr,
                    onClear: onClearJobTitle,
                  ),
                if (selectedEmploymentType != null)
                  _ActiveFilterTag(
                    label: selectedEmploymentType!,
                    isAr: isAr,
                    onClear: onClearEmploymentType,
                  ),
                if (selectedNationality != null)
                  _ActiveFilterTag(
                    label: selectedNationality!,
                    isAr: isAr,
                    onClear: onClearNationality,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),

          // Filter row + Add button
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        label: '${strings.allFilter} ($totalCount)',
                        isSelected: activeFilter == 'all',
                        color: EmporaTheme.royalBlue,
                        onTap: () => onFilterChanged('all'),
                        isAr: isAr,
                      ),
                      const SizedBox(width: 7),
                      _FilterPill(
                        label: '${strings.activeFilter} ($activeCount)',
                        isSelected: activeFilter == 'active',
                        color: const Color(0xFF059669),
                        onTap: () => onFilterChanged('active'),
                        isAr: isAr,
                      ),
                      const SizedBox(width: 7),
                      _FilterPill(
                        label: '${strings.inactiveFilter} ($inactiveCount)',
                        isSelected: activeFilter == 'inactive',
                        color: const Color(0xFFDC2626),
                        onTap: () => onFilterChanged('inactive'),
                        isAr: isAr,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Add Employee FAB-style button
              GestureDetector(
                onTap: onAddEmployee,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    gradient: EmporaTheme.buttonGradient,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.royalBlue.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_add_alt_1_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        strings.navAddEmployee,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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
    );
  }
}

class _DirectoryFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isAr;
  final VoidCallback onTap;

  const _DirectoryFilterChip({
    required this.label,
    required this.selected,
    required this.isAr,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
}

class _ActiveFilterTag extends StatelessWidget {
  final String label;
  final bool isAr;
  final VoidCallback onClear;

  const _ActiveFilterTag({
    required this.label,
    required this.isAr,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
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
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;
  final bool isAr;

  const _FilterPill({
    required this.label,
    required this.isSelected,
    required this.color,
    required this.onTap,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFDDE3EE),
            width: 1.2,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: color.withValues(alpha: 0.22),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color:
                isSelected ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  LOADING & EMPTY
// ─────────────────────────────────────────────────────────────
class _LoadingIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(color: EmporaTheme.royalBlue),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final bool isAr;
  final AppStrings strings;

  const _EmptyState({required this.isAr, required this.strings});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.people_outline_rounded,
              size: 36,
              color: Color(0xFFCBD5E1),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            strings.noEmployeesFound,
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isAr ? 'جرّب تعديل الفلتر أو البحث' : 'Try adjusting your filter or search',
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 13,
              color: const Color(0xFFCBD5E1),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PAGINATION BUTTON
// ─────────────────────────────────────────────────────────────
class _PaginationButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool iconFirst;
  final bool enabled;
  final bool isArabic;
  final VoidCallback? onTap;

  const _PaginationButton({
    required this.label,
    required this.icon,
    required this.iconFirst,
    required this.enabled,
    required this.isArabic,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        enabled ? EmporaTheme.royalBlue : const Color(0xFFCBD5E1);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: enabled
              ? const Color(0xFFF1F5F9)
              : const Color(0xFFFAFCFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: enabled
                ? const Color(0xFFCBD5E1)
                : const Color(0xFFEEF1F7),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconFirst) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isArabic,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            if (!iconFirst) ...[
              const SizedBox(width: 4),
              Icon(icon, size: 18, color: color),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  ICON BUTTON HELPER
// ─────────────────────────────────────────────────────────────
class _IconBtn extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _IconBtn({required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 38,
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F7FB),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE9EEF4)),
        ),
        child: Center(child: child),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  EMPLOYEE LIST CARD
// ─────────────────────────────────────────────────────────────
class _EmployeeListCard extends StatelessWidget {
  final EmployeeDetails employee;
  final bool isAr;
  final int index;
  final VoidCallback onTap;

  const _EmployeeListCard({
    required this.employee,
    required this.isAr,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = isAr
        ? (employee.fullNameArabic.isNotEmpty
              ? employee.fullNameArabic
              : employee.displayName)
        : (employee.fullNameEnglish.isNotEmpty
              ? employee.fullNameEnglish
              : employee.displayName);
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'E';
    final isActive = employee.isActive;

    final job = isAr
        ? (employee.positionInfo?.titleArabic.isNotEmpty == true
              ? employee.positionInfo!.titleArabic
              : EmployeeProfileSheet._loc(
                  employee.jobTitle.isNotEmpty
                      ? employee.jobTitle
                      : employee.position,
                  true,
                ))
        : (employee.positionInfo?.titleEnglish.isNotEmpty == true
              ? employee.positionInfo!.titleEnglish
              : EmployeeProfileSheet._loc(
                  employee.jobTitle.isNotEmpty
                      ? employee.jobTitle
                      : employee.position,
                  false,
                ));

    final dept = isAr
        ? (employee.departmentInfo?.departmentNameArabic.isNotEmpty == true
              ? employee.departmentInfo!.departmentNameArabic
              : EmployeeProfileSheet._loc(employee.department, true))
        : (employee.departmentInfo?.departmentNameEnglish.isNotEmpty == true
              ? employee.departmentInfo!.departmentNameEnglish
              : EmployeeProfileSheet._loc(employee.department, false));

    String roleSubtitle = job;
    if (dept.isNotEmpty) {
      final jNorm =
          job.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      final dNorm =
          dept.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      if (roleSubtitle.isEmpty) {
        roleSubtitle = dept;
      } else if (jNorm.isNotEmpty &&
          dNorm.isNotEmpty &&
          !jNorm.contains(dNorm) &&
          !dNorm.contains(jNorm)) {
        roleSubtitle = '$roleSubtitle • $dept';
      }
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: EmporaTheme.royalBlue.withValues(alpha: 0.06),
        highlightColor: EmporaTheme.royalBlue.withValues(alpha: 0.03),
        child: Ink(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFEDF0F7), width: 1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF64748B).withValues(alpha: 0.055),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Avatar
                _CleanAvatar(
                  photoUrl: employee.photo,
                  initial: initial,
                  size: 52,
                  showActiveBadge: isActive,
                  isArabic: isAr,
                ),
                const SizedBox(width: 13),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name + Status badge
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0D1B2A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _StatusBadge(employee: employee, isAr: isAr),
                        ],
                      ),

                      // Role
                      if (roleSubtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          roleSubtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 12,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ],

                      const SizedBox(height: 8),

                      // ID & Code tags
                      Row(
                        children: [
                          if (employee.employeeNumber.isNotEmpty) ...[
                            _InfoTag(
                              text: '#${employee.employeeNumber}',
                              color: EmporaTheme.royalBlue,
                            ),
                            const SizedBox(width: 6),
                          ],
                          if (employee.employeeCode.isNotEmpty)
                            _InfoTag(
                              text: employee.employeeCode,
                              color: const Color(0xFF64748B),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),
                Icon(
                  isAr
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  color: const Color(0xFFCBD5E1),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final EmployeeDetails employee;
  final bool isAr;

  const _StatusBadge({required this.employee, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: employee.statusBadgeColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: employee.statusBadgeColor.withValues(alpha: 0.2),
          width: 0.8,
        ),
      ),
      child: Text(
        employee.statusDisplayName(isAr),
        style: EmporaTheme.font(
          isArabic: isAr,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: employee.statusTextColor,
        ),
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  final String text;
  final Color color;

  const _InfoTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color.withValues(alpha: 0.85),
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  AVATAR
// ─────────────────────────────────────────────────────────────
class _CleanAvatar extends StatelessWidget {
  final String photoUrl;
  final String initial;
  final double size;
  final bool showActiveBadge;
  final bool isArabic;

  const _CleanAvatar({
    required this.photoUrl,
    required this.initial,
    this.size = 52,
    this.showActiveBadge = false,
    this.isArabic = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl.trim().isNotEmpty && photoUrl.startsWith('http');

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFF1F5F9),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 1.5),
          ),
          child: ClipOval(
            child: hasPhoto
                ? Image.network(
                    photoUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallback(),
                  )
                : _fallback(),
          ),
        ),
        if (showActiveBadge)
          Positioned(
            bottom: 0,
            right: isArabic ? null : 0,
            left: isArabic ? 0 : null,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF10B981),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.5),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _fallback() {
    return Container(
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEEF2FF), Color(0xFFC7D2FE)],
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: const Color(0xFF4338CA),
          fontWeight: FontWeight.w800,
          fontSize: size * 0.40,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  EMPLOYEE PROFILE SHEET
// ─────────────────────────────────────────────────────────────

/// Full Stunning Employee Profile Modal Sheet with Liquid Luxury Glass Design
class EmployeeProfileSheet extends StatelessWidget {
  final EmployeeDetails employee;

  const EmployeeProfileSheet({super.key, required this.employee});

  static Future<void> show(BuildContext context, EmployeeDetails employee) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(ctx).pop(),
            ),
          ),
          Directionality(
            textDirection: appLanguageController.textDirection,
            child: Theme(
              data: EmporaTheme.themeFor(
                isArabic: appLanguageController.value == AppLanguage.ar,
              ),
              child: EmployeeProfileSheet(employee: employee),
            ),
          ),
        ],
      ),
    );
  }

  static String _loc(String raw, bool isAr) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '—';

    final coordMatch = RegExp(r'(-?\d+\.\d+)\s*[, ]\s*(-?\d+\.\d+)')
        .firstMatch(trimmed);
    if (coordMatch != null) {
      return formatLocationAddress(trimmed, isArabic: isAr);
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
      'sudan': 'السودان',
      'sudanese': 'سوداني',
      'saudi arabia': 'المملكة العربية السعودية',
      'saudi arabic': 'المملكة العربية السعودية',
      'saudi': 'سعودي',
      'egypt': 'مصر',
      'islam': 'الإسلام',
      'al qassim': 'القصيم',
      'unaizah': 'عنيزة',
      'information technology': 'تقنية المعلومات',
      'it': 'تقنية المعلومات',
      'management': 'الإدارة',
      'administration': 'الإدارة',
      'technical support': 'الدعم الفني',
      'technical support manager': 'مدير الدعم الفني',
      'technical support staff': 'فريق الدعم الفني',
      'it department manager': 'مدير قسم تقنية المعلومات',
      'software developer': 'مطور برامج',
      'programmer': 'مبرمج',
      'developer': 'مطور',
      'riad judai': 'رياض جضيع',
      'arun': 'أرون',
      'unaizah branch': 'فرع عنيزة',
      'saturday – thursday': 'السبت – الخميس',
      'saturday - thursday': 'السبت – الخميس',
      'sunday – thursday': 'الأحد – الخميس',
      'sunday - thursday': 'الأحد – الخميس',
      '9:00 am – 6:00 pm': 'من 9:00 ص إلى 6:00 م',
      '9:00 am - 6:00 pm': 'من 9:00 ص إلى 6:00 م',
      'human resources': 'الموارد البشرية',
      'finance': 'المالية',
      'marketing': 'التسويق',
      'sales': 'المبيعات',
      'operations': 'العمليات',
      'alinma bank': 'بنك الإنماء',
      'al rajhi bank': 'مصرف الراجحي',
      'tawuniya': 'شركة التعاونية للتأمين',
      'tawuniya insurance': 'شركة التعاونية للتأمين',
      'fit and healthy': 'سليم ومعافى ولله الحمد',
      'fit & healthy': 'سليم ومعافى ولله الحمد',
      'no known allergies': 'لا يوجد تحسس',
      'none': 'لا يوجد',
      'brother': 'أخ',
      'father': 'أب',
      'mother': 'أم',
      'sister': 'أخت',
      'sar': 'ر.س',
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
      'ادارة': 'Management',
      'إدارة': 'Management',
      'الدعم الفني': 'Technical Support',
      'دعم فني': 'Technical Support',
      'مدير الدعم الفني': 'Technical Support Manager',
      'فريق الدعم الفني': 'Technical Support Staff',
      'مدير قسم تقنية المعلومات': 'IT Department Manager',
      'مطور برامج': 'Software Developer',
      'مطور': 'Developer',
      'مبرمج': 'Software Developer',
      'من 9 ل6': '9:00 AM – 6:00 PM',
      'من 9:00 ص إلى 6:00 م': '9:00 AM – 6:00 PM',
      'السبت للخميس': 'Saturday – Thursday',
      'السبت – الخميس': 'Saturday – Thursday',
      'السبت - الخميس': 'Saturday – Thursday',
      'الأحد – الخميس': 'Sunday – Thursday',
      'الأحد - الخميس': 'Sunday – Thursday',
      'سكن': 'Housing Allowance',
      'مواصلات': 'Transportation',
      'ترفيه': 'Entertainment & Wellness',
      'إعاشة': 'Food Allowance',
      'سليم ومعافى ولله الحمد': 'Fit & Healthy',
      'سليم معافاة ولله الحمد': 'Fit & Healthy',
      'لا يوجد تحسس': 'No known allergies',
      'لا يوجد': 'None',
      'رياض جضيع': 'Riad Judai',
      'رياض': 'Riad',
      'أرون': 'Arun',
      'فرع عنيزة': 'Unaizah Branch',
      'ر.س': 'SAR',
      'أخ': 'Brother',
      'اخي': 'Brother',
      'أخي': 'Brother',
      'أب': 'Father',
      'أم': 'Mother',
      'أخت': 'Sister',
      'بنك الإنماء': 'Alinma Bank',
      'مصرف الراجحي': 'Al Rajhi Bank',
      'شركة التعاونية للتأمين': 'Tawuniya Insurance',
      'التعاونية': 'Tawuniya Insurance',
    };

    final lower = trimmed.toLowerCase();
    if (isAr) {
      if (enToAr.containsKey(lower)) return enToAr[lower]!;
      return trimmed;
    } else {
      if (lower == 'it') return 'Information Technology';
      if (lower == 'saudi arabic') return 'Saudi Arabia';
      if (lower == 'full-time' || lower == 'fulltime') return 'Full-Time';
      if (lower == 'part-time') return 'Part-Time';
      if (arToEn.containsKey(trimmed)) return arToEn[trimmed]!;
      if (arToEn.containsKey(lower)) return arToEn[lower]!;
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

  static String formatLocationAddress(
    String raw, {
    String? city,
    String? country,
    double? lat,
    double? lng,
    required bool isArabic,
  }) {
    final trimmed = raw.trim();

    double? resolvedLat = lat;
    double? resolvedLng = lng;

    if ((resolvedLat == null || resolvedLng == null) && trimmed.isNotEmpty) {
      final match = RegExp(r'(-?\d+\.\d+)\s*[, ]\s*(-?\d+\.\d+)')
          .firstMatch(trimmed);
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

      if (resolvedLat >= 25.95 &&
          resolvedLat <= 26.25 &&
          resolvedLng >= 43.85 &&
          resolvedLng <= 44.15) {
        return isArabic
            ? 'عنيزة، منطقة القصيم، المملكة العربية السعودية'
            : 'Unaizah, Al Qassim, Saudi Arabia';
      }
      if (resolvedLat >= 26.25 &&
          resolvedLat <= 26.50 &&
          resolvedLng >= 43.80 &&
          resolvedLng <= 44.15) {
        return isArabic
            ? 'بريدة، منطقة القصيم، المملكة العربية السعودية'
            : 'Buraydah, Al Qassim, Saudi Arabia';
      }
      if (resolvedLat >= 25.4 &&
          resolvedLat <= 26.8 &&
          resolvedLng >= 43.2 &&
          resolvedLng <= 44.8) {
        return isArabic
            ? 'منطقة القصيم، المملكة العربية السعودية'
            : 'Al Qassim Region, Saudi Arabia';
      }
      if (resolvedLat >= 24.2 &&
          resolvedLat <= 25.4 &&
          resolvedLng >= 46.2 &&
          resolvedLng <= 47.4) {
        return isArabic
            ? 'الرياض، المملكة العربية السعودية'
            : 'Riyadh, Saudi Arabia';
      }
      if (resolvedLat >= 21.1 &&
          resolvedLat <= 22.0 &&
          resolvedLng >= 38.8 &&
          resolvedLng <= 39.8) {
        return isArabic
            ? 'جدة، منطقة مكة المكرمة، المملكة العربية السعودية'
            : 'Jeddah, Makkah Province, Saudi Arabia';
      }
      if (resolvedLat >= 21.2 &&
          resolvedLat <= 21.6 &&
          resolvedLng >= 39.6 &&
          resolvedLng <= 40.1) {
        return isArabic
            ? 'مكة المكرمة، المملكة العربية السعودية'
            : 'Mecca, Saudi Arabia';
      }
      if (resolvedLat >= 24.2 &&
          resolvedLat <= 24.8 &&
          resolvedLng >= 39.2 &&
          resolvedLng <= 40.0) {
        return isArabic
            ? 'المدينة المنورة، المملكة العربية السعودية'
            : 'Medina, Saudi Arabia';
      }
      if (resolvedLat >= 26.0 &&
          resolvedLat <= 26.8 &&
          resolvedLng >= 49.8 &&
          resolvedLng <= 50.5) {
        return isArabic
            ? 'الدمام، المنطقة الشرقية، المملكة العربية السعودية'
            : 'Dammam, Eastern Province, Saudi Arabia';
      }
      if (resolvedLat >= 25.2 &&
          resolvedLat <= 25.6 &&
          resolvedLng >= 49.4 &&
          resolvedLng <= 49.8) {
        return isArabic
            ? 'الأحساء، المنطقة الشرقية، المملكة العربية السعودية'
            : 'Al Ahsa, Eastern Province, Saudi Arabia';
      }
      if (resolvedLat >= 28.2 &&
          resolvedLat <= 28.6 &&
          resolvedLng >= 36.4 &&
          resolvedLng <= 36.8) {
        return isArabic ? 'تبوك، المملكة العربية السعودية' : 'Tabuk, Saudi Arabia';
      }
      if (resolvedLat >= 18.1 &&
          resolvedLat <= 18.5 &&
          resolvedLng >= 42.4 &&
          resolvedLng <= 42.9) {
        return isArabic
            ? 'أبها، منطقة عسير، المملكة العربية السعودية'
            : 'Abha, Asir Region, Saudi Arabia';
      }
      if (resolvedLat >= 21.2 &&
          resolvedLat <= 21.5 &&
          resolvedLng >= 40.3 &&
          resolvedLng <= 40.6) {
        return isArabic
            ? 'الطائف، المملكة العربية السعودية'
            : 'Taif, Saudi Arabia';
      }
      if (resolvedLat >= 29.5 &&
          resolvedLat <= 31.5 &&
          resolvedLng >= 30.5 &&
          resolvedLng <= 32.5) {
        return isArabic ? 'القاهرة، جمهورية مصر العربية' : 'Cairo, Egypt';
      }
      if (resolvedLat >= 31.0 &&
          resolvedLat <= 31.4 &&
          resolvedLng >= 29.7 &&
          resolvedLng <= 30.2) {
        return isArabic
            ? 'الإسكندرية، جمهورية مصر العربية'
            : 'Alexandria, Egypt';
      }
      if (resolvedLat >= 16.0 &&
          resolvedLat <= 32.5 &&
          resolvedLng >= 34.5 &&
          resolvedLng <= 55.8) {
        return isArabic
            ? 'المملكة العربية السعودية (${resolvedLat.toStringAsFixed(4)}, ${resolvedLng.toStringAsFixed(4)})'
            : 'Saudi Arabia (${resolvedLat.toStringAsFixed(4)}, ${resolvedLng.toStringAsFixed(4)})';
      }
      if (resolvedLat >= 22.0 &&
          resolvedLat <= 31.8 &&
          resolvedLng >= 25.0 &&
          resolvedLng <= 35.0) {
        return isArabic
            ? 'جمهورية مصر العربية (${resolvedLat.toStringAsFixed(4)}, ${resolvedLng.toStringAsFixed(4)})'
            : 'Egypt (${resolvedLat.toStringAsFixed(4)}, ${resolvedLng.toStringAsFixed(4)})';
      }

      return '${resolvedLat.toStringAsFixed(4)}, ${resolvedLng.toStringAsFixed(4)}';
    }

    final isRawCoords =
        RegExp(r'^-?\d+(\.\d+)?\s*[, ]\s*-?\d+(\.\d+)?$').hasMatch(trimmed);
    if (!isRawCoords && trimmed.isNotEmpty && trimmed != '—') {
      return _loc(trimmed, isArabic);
    }

    final cName =
        (city != null && city.trim().isNotEmpty && city != '—')
            ? _loc(city.trim(), isArabic)
            : '';
    final countryName =
        (country != null && country.trim().isNotEmpty && country != '—')
            ? _loc(country.trim(), isArabic)
            : '';

    if (cName.isNotEmpty && countryName.isNotEmpty) {
      return isArabic ? '$cName، $countryName' : '$cName, $countryName';
    }
    if (cName.isNotEmpty) return cName;
    if (countryName.isNotEmpty) return countryName;

    return trimmed.isNotEmpty ? trimmed : '—';
  }

  String _formatDate(String iso) {
    if (iso.isEmpty) return '—';
    final p = DateTime.tryParse(iso);
    if (p == null) return iso;
    return '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(appLanguageController.value);
    final isAr = strings.isAr;
    final name = isAr
        ? (employee.fullNameArabic.isNotEmpty
              ? employee.fullNameArabic
              : employee.displayName)
        : (employee.fullNameEnglish.isNotEmpty
              ? employee.fullNameEnglish
              : employee.displayName);
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'E';

    final jobTitleRaw =
        employee.positionInfo?.titleEnglish.isNotEmpty == true && !isAr
        ? employee.positionInfo!.titleEnglish
        : (employee.positionInfo?.titleArabic.isNotEmpty == true && isAr
              ? employee.positionInfo!.titleArabic
              : (employee.jobTitle.isNotEmpty
                    ? employee.jobTitle
                    : employee.position));
    final jobTitle = _loc(jobTitleRaw, isAr);

    final deptRaw =
        employee.departmentInfo?.departmentNameEnglish.isNotEmpty == true &&
            !isAr
        ? employee.departmentInfo!.departmentNameEnglish
        : (employee.departmentInfo?.departmentNameArabic.isNotEmpty == true &&
                  isAr
              ? employee.departmentInfo!.departmentNameArabic
              : employee.department);
    final department = _loc(deptRaw, isAr);

    final isActive = employee.isActive;

    String roleLabel = jobTitle;
    if (department.isNotEmpty) {
      final jNorm =
          jobTitle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      final dNorm =
          department.toLowerCase().replaceAll(RegExp(r'[^a-z0-9؀-ۿ]'), '');
      if (roleLabel.isEmpty) {
        roleLabel = department;
      } else if (jNorm.isNotEmpty &&
          dNorm.isNotEmpty &&
          !jNorm.contains(dNorm) &&
          !dNorm.contains(jNorm)) {
        roleLabel =
            roleLabel.isNotEmpty ? '$roleLabel • $department' : department;
      }
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.45,
      maxChildSize: 0.96,
      builder: (ctx, scrollController) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFFF4F7FB),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              children: [
                // ── PROFILE HERO HEADER ──────────────────────────────────
                _ProfileHeroHeader(
                  ctx: ctx,
                  isAr: isAr,
                  name: name,
                  initial: initial,
                  roleLabel: roleLabel,
                  isActive: isActive,
                  employee: employee,
                ),

                // ── PROFILE BODY ─────────────────────────────────────────
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    children: [
                      // Quick key stats bar
                      _ProfileStatBar(
                        isAr: isAr,
                        employee: employee,
                      ),
                      const SizedBox(height: 14),

                      // Work Details card
                      _ProfileCard(
                        title: isAr ? 'بيانات العمل والوظيفة' : 'Work Details',
                        icon: Icons.business_center_rounded,
                        accentColor: const Color(0xFF2563EB),
                        isAr: isAr,
                        rows: [
                          _ProfileRow(
                            isAr ? 'القسم' : 'Department',
                            department,
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'المسمى الوظيفي' : 'Job Title',
                            jobTitle,
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'المنصب' : 'Position',
                            jobTitle,
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'نوع التوظيف' : 'Employment Type',
                            _loc(employee.employmentType, isAr),
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'الحالة' : 'Status',
                            employee.statusDisplayName(isAr),
                            isAr: isAr,
                            isBadge: true,
                            badgeColor: employee.statusBadgeColor,
                            badgeTextColor: employee.statusTextColor,
                          ),
                          _ProfileRow(
                            isAr ? 'اكتمال الملف' : 'Profile Completeness',
                            '${employee.profileCompleteness ?? 100}%',
                            isAr: isAr,
                            isBadge: true,
                          ),
                          _ProfileRow(
                            isAr ? 'المكتب والفرع' : 'Office',
                            formatLocationAddress(
                              employee.office,
                              city: employee.city,
                              country: employee.country,
                              isArabic: isAr,
                            ),
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'أوقات العمل' : 'Work Timing',
                            employee.workTiming.isNotEmpty
                                ? _loc(employee.workTiming, isAr)
                                : '—',
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'أيام العمل' : 'Work Week',
                            employee.workWeek.isNotEmpty
                                ? _loc(employee.workWeek, isAr)
                                : '—',
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'المدير المباشر' : 'Reports To',
                            employee.reportsTo.isNotEmpty
                                ? _loc(employee.reportsTo, isAr)
                                : '—',
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'تاريخ المباشرة' : 'Joining Date',
                            _formatDate(employee.joiningDate),
                            isAr: isAr,
                          ),
                          if (employee.probationEnd.isNotEmpty)
                            _ProfileRow(
                              isAr ? 'نهاية التجربة' : 'Probation End',
                              _formatDate(employee.probationEnd),
                              isAr: isAr,
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Contact & Address card
                      _ProfileCard(
                        title: isAr ? 'الاتصال والعنوان' : 'Contact & Address',
                        icon: Icons.contact_phone_rounded,
                        accentColor: const Color(0xFF0284C7),
                        isAr: isAr,
                        rows: [
                          _ProfileRow(
                            isAr ? 'البريد الإلكتروني' : 'Email',
                            employee.email.isNotEmpty ? employee.email : '—',
                            isAr: isAr,
                            canCopy: employee.email.isNotEmpty,
                          ),
                          _ProfileRow(
                            isAr ? 'رقم الجوال' : 'Mobile',
                            employee.mobile.isNotEmpty
                                ? employee.mobile
                                : (employee.phone.isNotEmpty
                                      ? employee.phone
                                      : '—'),
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'الدولة' : 'Country',
                            employee.country.isNotEmpty
                                ? _loc(employee.country, isAr)
                                : '—',
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'المدينة' : 'City',
                            formatLocationAddress(
                              employee.city,
                              country: employee.country,
                              isArabic: isAr,
                            ),
                            isAr: isAr,
                          ),
                          _ProfileRow(
                            isAr ? 'العنوان الوطني' : 'Address',
                            formatLocationAddress(
                              employee.address,
                              city: employee.city,
                              country: employee.country,
                              isArabic: isAr,
                            ),
                            isAr: isAr,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PROFILE HERO HEADER
// ─────────────────────────────────────────────────────────────
class _ProfileHeroHeader extends StatelessWidget {
  final BuildContext ctx;
  final bool isAr;
  final String name;
  final String initial;
  final String roleLabel;
  final bool isActive;
  final EmployeeDetails employee;

  const _ProfileHeroHeader({
    required this.ctx,
    required this.isAr,
    required this.name,
    required this.initial,
    required this.roleLabel,
    required this.isActive,
    required this.employee,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Stack(
          children: [
            // Gradient base
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: EmporaTheme.liquidHeroGradient,
                ),
              ),
            ),

            // Decorative orbs
            Positioned(
              top: -50,
              right: isAr ? null : -50,
              left: isAr ? -50 : null,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -30,
              left: isAr ? null : -30,
              right: isAr ? -30 : null,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF1E40AF).withValues(alpha: 0.22),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                children: [
                  // Top bar: drag handle + close
                  Row(
                    children: [
                      const SizedBox(width: 36),
                      Expanded(
                        child: Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.50),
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
                            color: Colors.white.withValues(alpha: 0.18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Avatar + info
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Ringed avatar
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Colors.white, Color(0xFF93C5FD)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.3),
                                  blurRadius: 16,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: _CleanAvatar(
                              photoUrl: employee.photo,
                              initial: initial,
                              size: 70,
                            ),
                          ),
                          if (isActive)
                            Positioned(
                              bottom: 2,
                              right: isAr ? null : 2,
                              left: isAr ? 2 : null,
                              child: Container(
                                width: 15,
                                height: 15,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFF10B981),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.6),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 16),

                      // Name + role + email
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: isAr ? 0.0 : 0.3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            if (roleLabel.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.26),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.verified_user_rounded,
                                      size: 12,
                                      color: Color(0xFF93C5FD),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        roleLabel,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.visible,
                                        softWrap: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (employee.email.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.mail_outline_rounded,
                                    size: 13,
                                    color: Colors.white60,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      employee.email,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w500,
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
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PROFILE STAT BAR (key numbers below hero)
// ─────────────────────────────────────────────────────────────
class _ProfileStatBar extends StatelessWidget {
  final bool isAr;
  final EmployeeDetails employee;

  const _ProfileStatBar({required this.isAr, required this.employee});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEDF0F7)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _MiniStat(
              icon: Icons.badge_outlined,
              label: isAr ? 'الرقم الوظيفي' : 'EMP #',
              value: employee.employeeNumber.isNotEmpty
                  ? employee.employeeNumber
                  : '—',
              color: EmporaTheme.royalBlue,
            ),
            _Divider(),
            _MiniStat(
              icon: Icons.qr_code_rounded,
              label: isAr ? 'الكود' : 'Code',
              value: employee.employeeCode.isNotEmpty
                  ? employee.employeeCode
                  : '—',
              color: const Color(0xFF7C3AED),
            ),
            _Divider(),
            _MiniStat(
              icon: Icons.work_outline_rounded,
              label: isAr ? 'النوع' : 'Type',
              value: EmployeeProfileSheet._loc(
                employee.employmentType.isNotEmpty
                    ? employee.employmentType
                    : 'full-time',
                isAr,
              ),
              color: const Color(0xFF059669),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color.withValues(alpha: 0.7)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF0F172A),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF94A3B8),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      color: const Color(0xFFEDF0F7),
      margin: const EdgeInsets.symmetric(vertical: 10),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PROFILE CARD (bento card)
// ─────────────────────────────────────────────────────────────
class _ProfileCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final bool isAr;
  final List<Widget> rows;

  const _ProfileCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.isAr,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEDF0F7), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Card header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: accentColor.withValues(alpha: 0.08),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: accentColor),
                ),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),

          // Rows
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: rows),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  PROFILE ROW
// ─────────────────────────────────────────────────────────────
class _ProfileRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isAr;
  final bool isBadge;
  final Color? badgeColor;
  final Color? badgeTextColor;
  final bool canCopy;

  const _ProfileRow(
    this.label,
    this.value, {
    required this.isAr,
    this.isBadge = false,
    this.badgeColor,
    this.badgeTextColor,
    this.canCopy = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Color(0xFFF4F7FB), width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment:
                  isAr ? Alignment.centerLeft : Alignment.centerRight,
              child: isBadge
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (badgeColor ?? const Color(0xFF10B981))
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: (badgeColor ?? const Color(0xFF10B981))
                              .withValues(alpha: 0.2),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        value,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color:
                              badgeTextColor ?? const Color(0xFF059669),
                        ),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            value.isNotEmpty ? value : '—',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: isAr
                                ? TextAlign.left
                                : TextAlign.right,
                          ),
                        ),
                        if (canCopy) ...[
                          const SizedBox(width: 6),
                          Builder(
                            builder: (context) => GestureDetector(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: value),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isAr
                                          ? 'تم نسخ $label'
                                          : 'Copied $label to clipboard',
                                    ),
                                    duration: const Duration(seconds: 2),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
