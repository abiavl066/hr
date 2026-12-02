import 'dart:ui';
import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class GoalsManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final AuthService? authService;
  final VoidCallback? onBack;

  const GoalsManagementScreen({
    super.key,
    required this.session,
    this.authService,
    this.onBack,
  });

  @override
  State<GoalsManagementScreen> createState() => _GoalsManagementScreenState();
}

class _GoalsManagementScreenState extends State<GoalsManagementScreen> {
  late final AuthService _authService;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _titleFilterController = TextEditingController();

  GoalsListResponse? _goalsResponse;
  List<GoalItem> _goals = [];
  bool _loading = true;

  // Filters
  String _statusFilter = 'all'; // 'all', 'pending', 'in_progress', 'completed', 'cancelled'
  RangeValues _progressRange = const RangeValues(0, 100);
  bool _myGoalsOnly = false;

  @override
  void initState() {
    super.initState();
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _authService = widget.authService ?? AuthService();
    _loadGoals();
  }

  @override
  void dispose() {
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _searchController.dispose();
    _titleFilterController.dispose();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.goals || type == HrUpdateType.all) {
      _loadGoals();
    }
  }

  Future<void> _loadGoals() async {
    final token = widget.session.tokens?.accessToken ?? '';
    final userEmpId = widget.session.user?.employeeId ?? widget.session.user?.employee?.id;
    final companyId = widget.session.user?.companyId;

    setState(() => _loading = true);

    final res = await _authService.fetchGoals(
      accessToken: token,
      page: 1,
      limit: 20,
      search: _searchController.text.trim(),
      title: _titleFilterController.text.trim(),
      companyId: companyId,
      employeeId: _myGoalsOnly && userEmpId != null && userEmpId.isNotEmpty
          ? userEmpId
          : null,
      status: _statusFilter != 'all' ? _statusFilter : null,
      minProgress: _progressRange.start.round() > 0
          ? _progressRange.start.round()
          : null,
      maxProgress: _progressRange.end.round() < 100
          ? _progressRange.end.round()
          : null,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _goalsResponse = res;
      _goals = List<GoalItem>.from(res.data);
    });
  }

  Future<void> _lookupGoalById(String id, bool isAr) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return;
    final token = widget.session.tokens?.accessToken ?? '';

    final goal = await _authService.fetchGoalById(
      goalId: trimmed,
      accessToken: token,
    );
    if (!mounted) return;

    if (goal != null) {
      _openGoalDetailSheet(goal, isAr);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'لم يتم العثور على الهدف (٤٠٤)'
                : 'Goal not found (404 Not Found).',
          ),
          backgroundColor: const Color(0xFFE11D48),
        ),
      );
    }
  }

  void _openGoalDetailSheet(GoalItem initialGoal, bool isAr) {
    GoalItem goal = initialGoal;
    final token = widget.session.tokens?.accessToken ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        bool triggered = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!triggered) {
              triggered = true;
              _authService
                  .fetchGoalById(goalId: initialGoal.id, accessToken: token)
                  .then((fresh) {
                if (ctx.mounted && fresh != null) {
                  setSheetState(() => goal = fresh);
                }
              });
            }

            final statusColor = _statusColor(goal.status);

            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.45,
              maxChildSize: 0.94,
              builder: (ctx, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: Column(
                    children: [
                      // Liquid Gradient Header
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32)),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF064E3B),
                              Color(0xFF0D9488),
                              Color(0xFF0284C7),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0D9488)
                                  .withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                                        color: Colors.white
                                            .withValues(alpha: 0.35),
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
                                      color:
                                          Colors.white.withValues(alpha: 0.16),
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
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${goal.progress}%',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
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
                                        goal.title.isNotEmpty
                                            ? goal.titleLocalized(isAr)
                                            : (isAr
                                                ? 'هدف تشغيلي'
                                                : 'Performance Goal'),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        goal.employeeDisplayName(isAr).isNotEmpty
                                            ? goal.employeeDisplayName(isAr)
                                            : (isAr
                                                ? 'أهداف الأداء المؤسسي'
                                                : 'Corporate OKR & KPI Target'),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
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

                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Progress Bar Card
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: statusColor.withValues(alpha: 0.25)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        isAr
                                            ? 'نسبة الإنجاز الحالية'
                                            : 'Completion Progress',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      Text(
                                        '${goal.progress}%',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          color: statusColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: LinearProgressIndicator(
                                      value:
                                          (goal.progress / 100).clamp(0.0, 1.0),
                                      minHeight: 10,
                                      backgroundColor: const Color(0xFFE2E8F0),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          statusColor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            if (goal.description.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: const Color(0xFFE2E8F0)),
                                ),
                                child: Text(
                                  goal.descriptionLocalized(isAr),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 13,
                                    color: const Color(0xFF334155),
                                    height: 1.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _openAdvancedGoalSearchSheet(bool isAr) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: Color(0xFF0D9488),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isAr ? 'تصفية الأهداف ومؤشرات الأداء' : 'Advanced Goals Filter',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              _titleFilterController.clear();
                              _statusFilter = 'all';
                              _myGoalsOnly = false;
                              _progressRange = const RangeValues(0, 100);
                            });
                          },
                          child: Text(
                            isAr ? 'إعادة ضبط' : 'Reset',
                            style: const TextStyle(
                              color: Color(0xFF0D9488),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 1. Goal Title / Search Keyword
                    Text(
                      isAr ? 'عنوان الهدف أو الكلمة المفتاحية' : 'Goal Title or Keyword',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _titleFilterController,
                      style: EmporaTheme.font(isArabic: isAr, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'مثال: المبيعات، التطوير، الربع الأول...'
                            : 'e.g. Sales, Marketing, Q1 Objectives...',
                        prefixIcon: const Icon(Icons.flag_outlined, size: 20, color: Color(0xFF0D9488)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                          borderSide: const BorderSide(color: Color(0xFF0D9488), width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. Goal Status Filter (API: status=pending/in_progress/completed/cancelled)
                    Text(
                      isAr ? 'حالة الهدف' : 'Goal Status',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildFilterPill(
                          label: isAr ? 'الكل' : 'All',
                          isSelected: _statusFilter == 'all',
                          color: const Color(0xFF0F172A),
                          onTap: () => setSheetState(() => _statusFilter = 'all'),
                        ),
                        _buildFilterPill(
                          label: isAr ? 'قيد التنفيذ' : 'In Progress',
                          isSelected: _statusFilter == 'in_progress' || _statusFilter == 'inprogress',
                          color: const Color(0xFF0284C7),
                          onTap: () => setSheetState(() => _statusFilter = 'in_progress'),
                        ),
                        _buildFilterPill(
                          label: isAr ? 'مكتمل' : 'Completed',
                          isSelected: _statusFilter == 'completed',
                          color: const Color(0xFF10B981),
                          onTap: () => setSheetState(() => _statusFilter = 'completed'),
                        ),
                        _buildFilterPill(
                          label: isAr ? 'معلق' : 'Pending',
                          isSelected: _statusFilter == 'pending',
                          color: const Color(0xFFF59E0B),
                          onTap: () => setSheetState(() => _statusFilter = 'pending'),
                        ),
                        _buildFilterPill(
                          label: isAr ? 'ملغي' : 'Cancelled',
                          isSelected: _statusFilter == 'cancelled',
                          color: const Color(0xFFEF4444),
                          onTap: () => setSheetState(() => _statusFilter = 'cancelled'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 3. Goal Scope (API: employeeId=...)
                    Text(
                      isAr ? 'نطاق الأهداف' : 'Goal Scope',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF334155),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildFilterPill(
                            label: isAr ? 'جميع أهداف الشركة' : 'All Goals',
                            isSelected: !_myGoalsOnly,
                            color: const Color(0xFF0D9488),
                            isExpanded: true,
                            onTap: () => setSheetState(() => _myGoalsOnly = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildFilterPill(
                            label: isAr ? 'أهدافي فقط' : 'My Goals',
                            isSelected: _myGoalsOnly,
                            color: const Color(0xFF0D9488),
                            isExpanded: true,
                            onTap: () => setSheetState(() => _myGoalsOnly = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // 4. Progress Range Slider (API: minProgress=... & maxProgress=...)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isAr ? 'نسبة الإنجاز' : 'Progress Range',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF334155),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_progressRange.start.round()}% - ${_progressRange.end.round()}%',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0D9488),
                            ),
                          ),
                        ),
                      ],
                    ),
                    RangeSlider(
                      values: _progressRange,
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: const Color(0xFF0D9488),
                      inactiveColor: const Color(0xFFE2E8F0),
                      onChanged: (v) => setSheetState(() => _progressRange = v),
                    ),

                    // Quick Progress Presets
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildPresetChip(
                          label: isAr ? 'الكل (٠-١٠٠٪)' : 'All (0–100%)',
                          active: _progressRange.start == 0 && _progressRange.end == 100,
                          onTap: () => setSheetState(() => _progressRange = const RangeValues(0, 100)),
                        ),
                        _buildPresetChip(
                          label: isAr ? 'لم تبدأ (٠٪)' : 'Not Started (0%)',
                          active: _progressRange.start == 0 && _progressRange.end == 0,
                          onTap: () => setSheetState(() => _progressRange = const RangeValues(0, 0)),
                        ),
                        _buildPresetChip(
                          label: isAr ? 'قيد العمل (١-٩٩٪)' : 'In Progress (1–99%)',
                          active: _progressRange.start == 1 && _progressRange.end == 99,
                          onTap: () => setSheetState(() => _progressRange = const RangeValues(1, 99)),
                        ),
                        _buildPresetChip(
                          label: isAr ? 'مكتملة (١٠٠٪)' : 'Finished (100%)',
                          active: _progressRange.start == 100 && _progressRange.end == 100,
                          onTap: () => setSheetState(() => _progressRange = const RangeValues(100, 100)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // 5. Apply Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0D9488), Color(0xFF064E3B)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _loadGoals();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                isAr ? 'تطبيق الفلاتر' : 'Apply Goal Filters',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 14.5,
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
            );
          },
        );
      },
    );
  }

  Widget _buildFilterPill({
    required String label,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
    bool isExpanded = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        alignment: isExpanded ? Alignment.center : null,
        decoration: BoxDecoration(
          color: isSelected ? color : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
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

  Widget _buildPresetChip({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF0D9488).withValues(alpha: 0.12)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? const Color(0xFF0D9488) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w800 : FontWeight.w500,
            color: active ? const Color(0xFF0D9488) : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return const Color(0xFF10B981);
      case 'in_progress':
      case 'inprogress':
        return const Color(0xFF0284C7);
      case 'cancelled':
        return const Color(0xFFEF4444);
      case 'pending':
      default:
        return const Color(0xFFF59E0B);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final counts = _goalsResponse?.counts ?? const GoalsCounts();

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: const Color(0xFFF4F7FE),
            body: RefreshIndicator(
              onRefresh: _loadGoals,
              color: const Color(0xFF0D9488),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // Liquid Glass SliverAppBar
                  SliverAppBar(
                    expandedHeight: 205,
                    pinned: true,
                    elevation: 0,
                    backgroundColor: const Color(0xFF064E3B),
                    leadingWidth: 54,
                    leading: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 12),
                      child: IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isAr
                                ? Icons.arrow_forward_ios_rounded
                                : Icons.arrow_back_ios_rounded,
                            color: Colors.white,
                            size: 15,
                          ),
                        ),
                        onPressed: () {
                          if (widget.onBack != null) {
                            widget.onBack!();
                          } else {
                            Navigator.of(context).maybePop();
                          }
                        },
                      ),
                    ),
                    title: Text(
                      isAr
                          ? 'الأهداف ومؤشرات الأداء'
                          : 'Goals & OKR Performance',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    actions: [
                      IconButton(
                        onPressed: () => _openAdvancedGoalSearchSheet(isAr),
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _loadGoals,
                        icon: Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF064E3B),
                                  Color(0xFF0D9488),
                                  Color(0xFF0284C7),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            top: -35,
                            right: -25,
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFF34D399)
                                        .withValues(alpha: 0.42),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 56, 16, 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                          sigmaX: 12, sigmaY: 12),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.28),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceAround,
                                          children: [
                                            _buildStatColumn(
                                              label: isAr ? 'الإجمالي' : 'Total',
                                              value: '${counts.total}',
                                              color: Colors.white,
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatColumn(
                                              label: isAr
                                                  ? 'قيد التنفيذ'
                                                  : 'In Progress',
                                              value: '${counts.inProgress}',
                                              color: const Color(0xFF67E8F9),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatColumn(
                                              label: isAr
                                                  ? 'مكتمل'
                                                  : 'Completed',
                                              value: '${counts.completed}',
                                              color: const Color(0xFF6EE7B7),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatColumn(
                                              label: isAr
                                                  ? 'معلق'
                                                  : 'Pending',
                                              value: '${counts.pending}',
                                              color: const Color(0xFFFDE68A),
                                              isAr: isAr,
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
                    ),
                  ),

                  // Search & Status Filter Pills
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                      child: Column(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border:
                                  Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0D9488)
                                      .withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) => _loadGoals(),
                              style:
                                  EmporaTheme.font(isArabic: isAr, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: isAr
                                    ? 'البحث في الأهداف بالعنوان أو الكلمة المفتاحية...'
                                    : 'Search goals by title or keyword (e.g. sales)...',
                                hintStyle: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF0D9488),
                                  size: 20,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadGoals();
                                        },
                                      )
                                    : IconButton(
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: Color(0xFF0D9488),
                                        ),
                                        onPressed: _loadGoals,
                                      ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 13),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildStatusPill(
                                  label: isAr ? 'الكل' : 'All Goals',
                                  count: counts.total,
                                  isActive: _statusFilter == 'all',
                                  onTap: () {
                                    setState(() => _statusFilter = 'all');
                                    _loadGoals();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'قيد التنفيذ' : 'In Progress',
                                  count: counts.inProgress,
                                  isActive: _statusFilter == 'in_progress',
                                  badgeColor: const Color(0xFF0284C7),
                                  onTap: () {
                                    setState(
                                        () => _statusFilter = 'in_progress');
                                    _loadGoals();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'مكتمل' : 'Completed',
                                  count: counts.completed,
                                  isActive: _statusFilter == 'completed',
                                  badgeColor: const Color(0xFF10B981),
                                  onTap: () {
                                    setState(
                                        () => _statusFilter = 'completed');
                                    _loadGoals();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'معلق' : 'Pending',
                                  count: counts.pending,
                                  isActive: _statusFilter == 'pending',
                                  badgeColor: const Color(0xFFF59E0B),
                                  onTap: () {
                                    setState(() => _statusFilter = 'pending');
                                    _loadGoals();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'ملغي' : 'Cancelled',
                                  count: counts.cancelled,
                                  isActive: _statusFilter == 'cancelled',
                                  badgeColor: const Color(0xFFEF4444),
                                  onTap: () {
                                    setState(
                                        () => _statusFilter = 'cancelled');
                                    _loadGoals();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Goals List or Liquid Empty Showcase
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0D9488),
                        ),
                      ),
                    )
                  else if (_goals.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(26),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: const Color(0xFF0D9488)
                                    .withValues(alpha: 0.22),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0D9488)
                                      .withValues(alpha: 0.08),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF0D9488),
                                        Color(0xFF0284C7),
                                      ],
                                    ),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0D9488)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.track_changes_rounded,
                                    color: Colors.white,
                                    size: 36,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  isAr
                                      ? 'لا توجد أهداف مسجلة حالياً'
                                      : 'No Performance Goals Assigned Yet',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF0F172A),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAr
                                      ? 'تم استرجاع بيانات الأهداف بنجاح من الخادم (٠ أهداف نشطة)'
                                      : (_goalsResponse?.message.isNotEmpty == true
                                          ? _goalsResponse!.message
                                          : 'Goals retrieved successfully from live server (0 active records).'),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12.5,
                                    color: const Color(0xFF64748B),
                                    height: 1.45,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 18),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          _openAdvancedGoalSearchSheet(isAr),
                                      icon: const Icon(Icons.search_rounded,
                                          size: 16),
                                      label: Text(
                                        isAr
                                            ? 'بحث متقدم / فحص معرف'
                                            : 'Search / Lookup Goal ID',
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFF0D9488),
                                        side: const BorderSide(
                                            color: Color(0xFF0D9488)),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      onPressed: _loadGoals,
                                      icon: const Icon(Icons.sync_rounded,
                                          size: 16),
                                      label: Text(
                                          isAr ? 'مزامنة الآن' : 'Sync Goals'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF0D9488),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, idx) {
                            final g = _goals[idx];
                            final color = _statusColor(g.status);
                            return GestureDetector(
                              onTap: () => _openGoalDetailSheet(g, isAr),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                      color: color.withValues(alpha: 0.25)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: color.withValues(alpha: 0.06),
                                      blurRadius: 14,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color:
                                                color.withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            Icons.flag_rounded,
                                            color: color,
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
                                                g.titleLocalized(isAr),
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  isHeading: true,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      const Color(0xFF0F172A),
                                                ),
                                              ),
                                              if (g
                                                  .employeeDisplayName(isAr)
                                                  .isNotEmpty)
                                                Text(
                                                  g.employeeDisplayName(isAr),
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    fontSize: 11.5,
                                                    color: const Color(0xFF64748B),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${g.progress}%',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                            color: color,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value:
                                            (g.progress / 100).clamp(0.0, 1.0),
                                        minHeight: 7,
                                        backgroundColor:
                                            const Color(0xFFE2E8F0),
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                color),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          childCount: _goals.length,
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
  }

  Widget _buildStatColumn({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildVertDivider() {
    return Container(
      width: 1,
      height: 26,
      color: Colors.white.withValues(alpha: 0.22),
    );
  }

  Widget _buildStatusPill({
    required String label,
    required int count,
    required bool isActive,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF0D9488) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isActive ? const Color(0xFF0D9488) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isActive ? Colors.white : const Color(0xFF334155),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isActive
                    ? Colors.white.withValues(alpha: 0.25)
                    : (badgeColor ?? const Color(0xFF64748B))
                        .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isActive
                      ? Colors.white
                      : (badgeColor ?? const Color(0xFF475569)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
