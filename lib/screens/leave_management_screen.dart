import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';
import 'notifications_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// LEAVE VISUAL PROFILE (DISTINCT ICONS & LIQUID GRADIENTS PER LEAVE TYPE)
// ─────────────────────────────────────────────────────────────────────────────

class LeaveVisualProfile {
  final IconData icon;
  final List<Color> gradient;
  final Color primaryColor;
  final Color bgTint;
  final Color badgeColor;

  const LeaveVisualProfile({
    required this.icon,
    required this.gradient,
    required this.primaryColor,
    required this.bgTint,
    required this.badgeColor,
  });
}

LeaveVisualProfile getLeaveVisualProfile({
  required String nameAr,
  required String nameEn,
  String code = '',
}) {
  final combined = '$nameAr $nameEn $code'
      .replaceAll('إ', 'ا')
      .replaceAll('أ', 'ا')
      .replaceAll('آ', 'ا')
      .toLowerCase();

  // Annual Leave -> Vacation / Sun / Flight
  if (code == '1' || combined.contains('سنو') || combined.contains('annual')) {
    return const LeaveVisualProfile(
      icon: Icons.flight_takeoff_rounded,
      gradient: [Color(0xFF0284C7), Color(0xFF06B6D4)],
      primaryColor: Color(0xFF0284C7),
      bgTint: Color(0xFFF0F9FF),
      badgeColor: Color(0xFF0369A1),
    );
  }
  // Sick Leave -> Medical / Healing
  if (code == '2' || combined.contains('مرض') || combined.contains('sick')) {
    return const LeaveVisualProfile(
      icon: Icons.medical_services_rounded,
      gradient: [Color(0xFFE11D48), Color(0xFFF43F5E)],
      primaryColor: Color(0xFFE11D48),
      bgTint: Color(0xFFFFF1F2),
      badgeColor: Color(0xFFBE123C),
    );
  }
  // Marriage Leave -> Rings / Heart / Celebration
  if (code == '4' || combined.contains('زواج') || combined.contains('marr')) {
    return const LeaveVisualProfile(
      icon: Icons.favorite_rounded,
      gradient: [Color(0xFFD946EF), Color(0xFFA855F7)],
      primaryColor: Color(0xFFC026D3),
      bgTint: Color(0xFFFDF4FF),
      badgeColor: Color(0xFFA21CAF),
    );
  }
  // Paternity Leave -> Baby / Family
  if (code == '5' || combined.contains('ابو') || combined.contains('patern')) {
    return const LeaveVisualProfile(
      icon: Icons.family_restroom_rounded,
      gradient: [Color(0xFF07152B), Color(0xFF0C2340), Color(0xFF133863)],
      primaryColor: Color(0xFF0C2340),
      bgTint: Color(0xFFEEF2FF),
      badgeColor: Color(0xFF0C2340),
    );
  }
  // Maternity Leave
  if (combined.contains('اموم') || combined.contains('matern')) {
    return const LeaveVisualProfile(
      icon: Icons.child_friendly_rounded,
      gradient: [Color(0xFFEC4899), Color(0xFFF472B6)],
      primaryColor: Color(0xFFDB2777),
      bgTint: Color(0xFFFDF2F8),
      badgeColor: Color(0xFFBE185D),
    );
  }
  // Hajj / Religious Leave -> Mosque / Spiritual
  if (code == '6' ||
      combined.contains('حج') ||
      combined.contains('hajj') ||
      combined.contains('عمر')) {
    return const LeaveVisualProfile(
      icon: Icons.mosque_rounded,
      gradient: [Color(0xFF059669), Color(0xFF10B981)],
      primaryColor: Color(0xFF059669),
      bgTint: Color(0xFFECFDF5),
      badgeColor: Color(0xFF047857),
    );
  }
  // Bereavement / Death Leave -> Heart Care / Compassion
  if (code == '3' ||
      combined.contains('وفا') ||
      combined.contains('bereav') ||
      combined.contains('death')) {
    return const LeaveVisualProfile(
      icon: Icons.volunteer_activism_rounded,
      gradient: [Color(0xFF475569), Color(0xFF64748B)],
      primaryColor: Color(0xFF475569),
      bgTint: Color(0xFFF8FAFC),
      badgeColor: Color(0xFF334155),
    );
  }

  // Default / Other
  return const LeaveVisualProfile(
    icon: Icons.beach_access_rounded,
    gradient: [Color(0xFF07152B), Color(0xFF0C2340), Color(0xFF133863)],
    primaryColor: Color(0xFF0C2340),
    bgTint: Color(0xFFF8FAFC),
    badgeColor: Color(0xFF0C2340),
  );
}

class LeaveManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final EmployeeDetails? currentEmployee;
  final VoidCallback? onBack;

  const LeaveManagementScreen({
    super.key,
    required this.session,
    this.currentEmployee,
    this.onBack,
  });

  @override
  State<LeaveManagementScreen> createState() => _LeaveManagementScreenState();
}

class _LeaveManagementScreenState extends State<LeaveManagementScreen>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();

  late TabController _tabController;

  // Data states
  bool _loading = true;
  LeaveTypesListResponse? _leaveTypesList;
  LeaveBalancesListResponse? _leaveBalancesList;
  LeaveRequestsListResponse? _leaveRequestsList;

  // Request filter state
  String _requestsFilter = 'all'; // 'all', 'pending', 'approved', 'rejected'
  DateTimeRange? _requestsDateRange; // date filter for the requests tab
  String? _requestsTypeKey; // leave type filter (null = all types)
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _tabController = TabController(length: 3, vsync: this);
    _loadAllLeaveData();
  }

  @override
  void dispose() {
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.leaves || type == HrUpdateType.all) {
      _loadAllLeaveData();
    }
  }

  String _resolveEmployeeId() {
    return widget.currentEmployee?.id ??
        widget.session.user?.employee?.id ??
        widget.session.user?.employeeId ??
        '';
  }

  Future<void> _loadAllLeaveData() async {
    final accessToken = widget.session.tokens?.accessToken ?? '';
    if (accessToken.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    setState(() => _loading = true);
    final empId = _resolveEmployeeId();

    try {
      final results = await Future.wait([
        // 1. Leave Types: Fetch all organization leave types (cleanly mapped)
        _authService.fetchLeaveTypes(
          page: 1,
          limit: 50,
          accessToken: accessToken,
        ),
        // 2. Leave Balances: Fetch balances (with fallback for entire org if current user empty)
        _authService.fetchLeaveBalances(
          page: 1,
          limit: 100,
          employeeId: empId.isNotEmpty ? empId : null,
          year: DateTime.now().year,
          accessToken: accessToken,
        ),
        // 3. Leave Requests: Fetch user leave requests as per employeeId
        _authService.fetchLeaveRequests(
          page: 1,
          limit: 50,
          employeeId: empId.isNotEmpty ? empId : null,
          accessToken: accessToken,
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _leaveTypesList = results[0] as LeaveTypesListResponse;
        _leaveBalancesList = results[1] as LeaveBalancesListResponse;
        _leaveRequestsList = results[2] as LeaveRequestsListResponse;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Calculation Helpers ──
  num _calcTotalRemainingDays() {
    final balances = _leaveBalancesList?.data ?? const [];
    if (balances.isEmpty) return 0;
    return balances.fold<num>(0, (sum, b) => sum + b.remaining);
  }

  num _calcTotalUsedDays() {
    final balances = _leaveBalancesList?.data ?? const [];
    if (balances.isEmpty) return 0;
    return balances.fold<num>(0, (sum, b) => sum + b.used);
  }

  int _countPendingRequests() {
    final currentEmpId = _resolveEmployeeId();
    final requests = (_leaveRequestsList?.data ?? const []).where((r) {
      if (currentEmpId.isNotEmpty &&
          r.employeeId.isNotEmpty &&
          r.employeeId != currentEmpId) {
        return false;
      }
      return true;
    });
    return requests.where((r) => r.status.toLowerCase() == 'pending').length;
  }

  String _formatDate(String iso) {
    if (iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso.split('T').first;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQUESTS DATE FILTER HELPERS
  // ─────────────────────────────────────────────────────────────────────────
  DateTime? _toDate(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    return DateTime.tryParse(v.toString());
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// A request matches when its leave period overlaps the selected range.
  bool _overlapsRange(dynamic start, dynamic end, DateTimeRange range) {
    final s = _toDate(start);
    if (s == null) return true; // unparseable date: don't hide the request
    final e = _toDate(end) ?? s;
    final rs = _dateOnly(range.start);
    final re = _dateOnly(range.end);
    return !_dateOnly(s).isAfter(re) && !_dateOnly(e).isBefore(rs);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, currentLang, _) {
        final isAr = appLanguageController.isArabic;
        final strings = AppStrings(appLanguageController.value);

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: EmporaTheme.bgSurface,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                    decoration: BoxDecoration(
                      gradient: EmporaTheme.liquidHeroGradient,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: EmporaTheme.navyDeep.withValues(alpha: 0.16),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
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
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                  width: 1,
                                ),
                              ),
                              child: const Icon(
                                Icons.beach_access_rounded,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    strings.leaveManagementTitle,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    strings.leaveManagementSubtitle,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11,
                                      color: Colors.white.withValues(alpha: 0.85),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Container(
                                padding: const EdgeInsets.all(7.5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.notifications_outlined,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => NotificationsScreen(
                                      session: widget.session,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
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
                              onPressed: _loadAllLeaveData,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Expanded(
                                child: _buildHeroMetric(
                                  label: strings.remainingDaysLabel,
                                  value:
                                      '${_calcTotalRemainingDays().toStringAsFixed(1)}d',
                                  icon: Icons.hourglass_top_rounded,
                                  isAr: isAr,
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 24,
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                              Expanded(
                                child: _buildHeroMetric(
                                  label: strings.usedDaysLabel,
                                  value:
                                      '${_calcTotalUsedDays().toStringAsFixed(1)}d',
                                  icon: Icons.check_circle_outline_rounded,
                                  isAr: isAr,
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 24,
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                              Expanded(
                                child: _buildHeroMetric(
                                  label: isAr ? 'معلق' : 'Pending',
                                  value: '${_countPendingRequests()}',
                                  icon: Icons.pending_actions_rounded,
                                  isAr: isAr,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: EmporaTheme.borderSubtle),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorColor: Colors.transparent,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        gradient: EmporaTheme.buttonGradient,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                          width: 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF07152B).withValues(
                              alpha: 0.25,
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      indicatorSize: TabBarIndicatorSize.tab,
                      labelColor: Colors.white,
                      unselectedLabelColor: const Color(0xFF64748B),
                      labelStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                      unselectedLabelStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      tabs: [
                        Tab(text: strings.leaveBalancesTab),
                        Tab(text: strings.leaveRequestsTab),
                        Tab(text: strings.leaveTypesTab),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        _buildBalancesTabView(strings, isAr),
                        _buildRequestsTabView(strings, isAr),
                        _buildTypesTabView(strings, isAr),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          floatingActionButton: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: EmporaTheme.buttonGradient,
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.70),
                width: 1.3,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF07152B).withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _openCreateLeaveModal(strings, isAr),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.add_rounded,
                        size: 22,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        strings.newLeaveRequestBtn,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 13.5,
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
        );
      },
    );
  }

  Widget _buildHeroMetric({
    required String label,
    required String value,
    required IconData icon,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.9)),
            const SizedBox(width: 4),
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 1: LEAVE BALANCES (STUNNING LIQUID CARDS WITH DISTINCT ICONS)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildBalancesTabView(AppStrings strings, bool isAr) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0C2340)),
      );
    }

    final balances = _leaveBalancesList?.data ?? const [];
    if (balances.isEmpty) {
      return _buildEmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: strings.noLeaveBalancesFound,
        subtitle: isAr
            ? 'لم يتم تعيين أرصدة إجازات لهذا الحساب حتى الآن'
            : 'No leave balances allocated for your account yet.',
        isAr: isAr,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAllLeaveData,
      color: const Color(0xFF0C2340),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
        itemCount: balances.length,
        itemBuilder: (context, index) {
          final b = balances[index];
          final profile = getLeaveVisualProfile(
            nameAr: b.leaveTypeNameArabic,
            nameEn: b.leaveTypeNameEnglish,
            code: b.leaveTypeCode,
          );

          final leaveTitle = b.leaveTypeDisplayName(isAr);
          final employeeName = b.employeeFullName();

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: profile.primaryColor.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with unique icon & days left pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: profile.gradient,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: profile.primaryColor.withValues(alpha: 0.28),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Icon(profile.icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            leaveTitle,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${isAr ? "سنة" : "Year"} ${b.year}',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (employeeName.isNotEmpty ||
                              b.employeeNumber.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.badge_outlined,
                                  size: 12,
                                  color: profile.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    b.employeeNumber.isNotEmpty
                                        ? '${b.employeeNumber} • $employeeName'
                                        : employeeName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11,
                                      color: const Color(0xFF475569),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${b.remaining.toStringAsFixed(1)} ${isAr ? "يوم متبقي" : "days left"}',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 4 Metric Badges in Soft Liquid Pills (No harsh divider lines!)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: profile.bgTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _buildBalanceMiniStat(
                          label: strings.allocatedDaysLabel,
                          value: '${b.allocated.toStringAsFixed(0)}d',
                          color: const Color(0xFF0284C7),
                          isAr: isAr,
                        ),
                      ),
                      Expanded(
                        child: _buildBalanceMiniStat(
                          label: strings.usedDaysLabel,
                          value: '${b.used.toStringAsFixed(1)}d',
                          color: const Color(0xFFF43F5E),
                          isAr: isAr,
                        ),
                      ),
                      Expanded(
                        child: _buildBalanceMiniStat(
                          label: strings.remainingDaysLabel,
                          value: '${b.remaining.toStringAsFixed(1)}d',
                          color: const Color(0xFF10B981),
                          isAr: isAr,
                        ),
                      ),
                      Expanded(
                        child: _buildBalanceMiniStat(
                          label: strings.carriedForwardLabel,
                          value: '${b.carriedForward.toStringAsFixed(1)}d',
                          color: const Color(0xFF0C2340),
                          isAr: isAr,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildBalanceMiniStat({
    required String label,
    required String value,
    required Color color,
    required bool isAr,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 10,
            color: const Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 2: LEAVE REQUESTS (STUNNING LIQUID CARDS WITH DISTINCT ICONS)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildRequestsTabView(AppStrings strings, bool isAr) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0C2340)),
      );
    }

    final currentEmpId = _resolveEmployeeId();

    // 1) Only this employee's requests.
    final employeeRequests = (_leaveRequestsList?.data ?? const []).where((r) {
      if (currentEmpId.isNotEmpty &&
          r.employeeId.isNotEmpty &&
          r.employeeId != currentEmpId) {
        return false;
      }
      return true;
    }).toList();

    // 2) Date range filter.
    final dateFiltered = employeeRequests.where((r) {
      if (_requestsDateRange != null &&
          !_overlapsRange(r.startDate, r.endDate, _requestsDateRange!)) {
        return false;
      }
      return true;
    }).toList();

    // 3) Leave type filter. Options come from the requests themselves.
    final typeOptions = _buildTypeOptions(employeeRequests, dateFiltered, isAr);
    final activeTypeKey = typeOptions.any((o) => o.key == _requestsTypeKey)
        ? _requestsTypeKey
        : null;

    // Status counts on the chips use this list, so they always reflect the
    // selected dates and type.
    final allRequests = dateFiltered.where((r) {
      if (activeTypeKey != null && _requestTypeKey(r) != activeTypeKey) {
        return false;
      }
      return true;
    }).toList();
    final filtered = allRequests.where((r) {
      if (_requestsFilter == 'all') return true;
      return r.status.toLowerCase() == _requestsFilter;
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAllLeaveData,
      color: const Color(0xFF0C2340),
      child: Column(
        children: [
          // Filter Chips (Pill shaped, no harsh lines)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                _buildFilterIconButton(isAr, typeOptions, activeTypeKey),
                const SizedBox(width: 8),
                _buildFilterChip(
                  label: isAr
                      ? 'الكل (${allRequests.length})'
                      : 'All (${allRequests.length})',
                  filterKey: 'all',
                  isAr: isAr,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  label: isAr
                      ? 'قيد الانتظار (${allRequests.where((r) => r.status.toLowerCase() == "pending").length})'
                      : 'Pending (${allRequests.where((r) => r.status.toLowerCase() == "pending").length})',
                  filterKey: 'pending',
                  color: const Color(0xFFF59E0B),
                  isAr: isAr,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  label: isAr
                      ? 'مقبول (${allRequests.where((r) => r.status.toLowerCase() == "approved").length})'
                      : 'Approved (${allRequests.where((r) => r.status.toLowerCase() == "approved").length})',
                  filterKey: 'approved',
                  color: const Color(0xFF10B981),
                  isAr: isAr,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  label: isAr
                      ? 'مرفوض (${allRequests.where((r) => r.status.toLowerCase() == "rejected").length})'
                      : 'Rejected (${allRequests.where((r) => r.status.toLowerCase() == "rejected").length})',
                  filterKey: 'rejected',
                  color: const Color(0xFFEF4444),
                  isAr: isAr,
                ),
              ],
            ),
          ),

          // Requests List
          Expanded(
            child: filtered.isEmpty
                ? _buildEmptyState(
                    icon: Icons.history_rounded,
                    title: strings.noLeaveRequestsFound,
                    subtitle:
                        (_requestsDateRange != null || activeTypeKey != null)
                        ? (isAr
                              ? 'لا توجد طلبات إجازة مطابقة للتصفية المحددة'
                              : 'No leave requests match the selected filters.')
                        : (isAr
                              ? 'لم يتم تقديم أي طلبات إجازة بهذه الحالة'
                              : 'No leave requests recorded with this status.'),
                    isAr: isAr,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final req = filtered[index];
                      final isApproved = req.status.toLowerCase() == 'approved';
                      final isRejected = req.status.toLowerCase() == 'rejected';
                      final statusColor = isApproved
                          ? const Color(0xFF10B981)
                          : (isRejected
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFF59E0B));

                      final profile = getLeaveVisualProfile(
                        nameAr: req.leaveTypeNameArabic,
                        nameEn: req.leaveTypeNameEnglish,
                        code: req.leaveTypeCode,
                      );

                      final leaveTitle =
                          req.leaveTypeDisplayName(isAr).isNotEmpty
                          ? req.leaveTypeDisplayName(isAr)
                          : (isAr ? 'طلب إجازة' : 'Leave Request');

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: profile.primaryColor.withValues(
                                alpha: 0.05,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Row with distinct icon
                            Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: profile.gradient,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: profile.primaryColor.withValues(
                                          alpha: 0.25,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    profile.icon,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    leaveTitle,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isHeading: true,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    req.statusDisplayName(isAr),
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Applicant Name Tag
                            if (req.employeeFullName.isNotEmpty ||
                                req.employeeNumber.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    Icons.person_outline_rounded,
                                    size: 13,
                                    color: profile.primaryColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      req.employeeNumber.isNotEmpty
                                          ? '${req.employeeNumber} • ${req.employeeFullName}'
                                          : req.employeeFullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),

                            // Dates & Duration Liquid Pill
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: profile.bgTint,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.calendar_today_rounded,
                                          size: 13,
                                          color: profile.primaryColor,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            '${_formatDate(req.startDate)} → ${_formatDate(req.endDate)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: const Color(0xFF334155),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    flex: 0,
                                    child: Text(
                                      '${req.days} ${isAr ? "يوم" : (req.days == 1 ? "day" : "days")}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: profile.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            if (req.reason.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.notes_rounded,
                                    size: 13,
                                    color: const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${isAr ? "السبب: " : "Reason: "}${req.reason}',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11.5,
                                        color: const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],

                            if (req.approverName.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 13,
                                    color: Color(0xFF059669),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${isAr ? "المعتمد: " : "Approver: "}${req.approverName}',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required String filterKey,
    Color color = const Color(0xFF0C2340),
    required bool isAr,
  }) {
    final isSelected = _requestsFilter == filterKey;
    return GestureDetector(
      onTap: () => setState(() => _requestsFilter = filterKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: isSelected ? EmporaTheme.buttonGradient : null,
          color: isSelected ? null : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                : const Color(0xFFE2E8F0),
            width: isSelected ? 1.1 : 1.0,
          ),
          boxShadow: [
            if (isSelected) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ],
        ),
        child: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // REQUESTS TYPE FILTER
  // ─────────────────────────────────────────────────────────────────────────
  String _requestTypeKey(dynamic r) {
    final code = (r.leaveTypeCode ?? '').toString().trim();
    if (code.isNotEmpty) return code;
    final en = (r.leaveTypeNameEnglish ?? '').toString().trim().toLowerCase();
    if (en.isNotEmpty) return en;
    return (r.leaveTypeNameArabic ?? '').toString().trim();
  }

  List<_ReqTypeOption> _buildTypeOptions(
    List employeeRequests,
    List dateFiltered,
    bool isAr,
  ) {
    final map = <String, _ReqTypeOption>{};
    for (final r in employeeRequests) {
      final key = _requestTypeKey(r);
      if (key.isEmpty || map.containsKey(key)) continue;
      final title = r.leaveTypeDisplayName(isAr).toString();
      map[key] = _ReqTypeOption(
        key: key,
        title: title.isNotEmpty
            ? title
            : (isAr ? 'طلب إجازة' : 'Leave Request'),
        profile: getLeaveVisualProfile(
          nameAr: r.leaveTypeNameArabic,
          nameEn: r.leaveTypeNameEnglish,
          code: r.leaveTypeCode,
        ),
        count: dateFiltered.where((x) => _requestTypeKey(x) == key).length,
      );
    }
    final list = map.values.toList()
      ..sort((a, b) => a.title.compareTo(b.title));
    return list;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // FILTER ICON + FILTERS SHEET (date range + leave type)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildFilterIconButton(
    bool isAr,
    List<_ReqTypeOption> options,
    String? activeTypeKey,
  ) {
    final activeCount =
        (_requestsDateRange != null ? 1 : 0) + (activeTypeKey != null ? 1 : 0);
    final isActive = activeCount > 0;

    return GestureDetector(
      onTap: () => _openFiltersSheet(isAr, options, activeTypeKey),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              gradient: isActive ? EmporaTheme.buttonGradient : null,
              color: isActive ? null : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isActive
                    ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                    : const Color(0xFFE2E8F0),
                width: isActive ? 1.1 : 1.0,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: const Color(0xFF07152B).withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              Icons.tune_rounded,
              size: 18,
              color: isActive ? Colors.white : const Color(0xFF64748B),
            ),
          ),
          if (isActive)
            PositionedDirectional(
              top: -5,
              end: -5,
              child: Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  '$activeCount',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF07152B),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openFiltersSheet(
    bool isAr,
    List<_ReqTypeOption> options,
    String? activeTypeKey,
  ) {
    // Temporary selections: only committed when "Apply Filters" is tapped.
    DateTimeRange? tempRange = _requestsDateRange;
    String? tempType = activeTypeKey;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            TextStyle label(double size, FontWeight w, Color c) =>
                EmporaTheme.font(
                  isArabic: isAr,
                  fontSize: size,
                  fontWeight: w,
                  color: c,
                );

            Widget sectionTitle(String text) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                text,
                style: label(12, FontWeight.w800, const Color(0xFF64748B)),
              ),
            );

            // Leave type pill
            Widget typePill({
              required String text,
              required IconData icon,
              required bool selected,
              required VoidCallback onTap,
            }) {
              return GestureDetector(
                onTap: onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: selected ? EmporaTheme.buttonGradient : null,
                    color: selected ? null : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                          : const Color(0xFFE2E8F0),
                      width: selected ? 1.1 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icon,
                        size: 15,
                        color: selected
                            ? const Color(0xFFD4AF37)
                            : const Color(0xFF64748B),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        text,
                        style: label(
                          12,
                          selected ? FontWeight.w800 : FontWeight.w600,
                          selected ? Colors.white : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final hasRange = tempRange != null;
            final today = _dateOnly(DateTime.now());

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.85,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.of(sheetCtx).padding.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'تصفية الطلبات' : 'Filter Requests',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAr
                                  ? 'حدد الفترة ونوع الإجازة لتضييق النتائج'
                                  : 'Narrow down by date range and leave type',
                              style: label(
                                11.5,
                                FontWeight.w500,
                                const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Date range ──
                          sectionTitle(isAr ? 'نطاق التاريخ' : 'Date Range'),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _openLiquidDateRangePicker(
                                context: sheetCtx,
                                isAr: isAr,
                                allowPastDates: true,
                                initialStart: tempRange?.start ?? today,
                                initialEnd: tempRange?.end ?? today,
                                onRangeSelected: (start, end) {
                                  setSheet(() {
                                    tempRange = DateTimeRange(
                                      start: _dateOnly(start),
                                      end: _dateOnly(end),
                                    );
                                  });
                                },
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                gradient: hasRange
                                    ? const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFFF0F7FF),
                                          Color(0xFFE2EBF6),
                                        ],
                                      )
                                    : null,
                                color: hasRange ? null : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: hasRange
                                      ? const Color(0xFFBAE6FD)
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFF07152B),
                                          Color(0xFF0C2340),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.date_range_rounded,
                                      color: Colors.white,
                                      size: 19,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hasRange
                                              ? '${_formatDate(tempRange!.start.toIso8601String())} → ${_formatDate(tempRange!.end.toIso8601String())}'
                                              : (isAr
                                                    ? 'أي تاريخ'
                                                    : 'Any date'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: label(
                                            13,
                                            FontWeight.w800,
                                            const Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          isAr
                                              ? 'اضغط لاختيار الفترة'
                                              : 'Tap to choose dates',
                                          style: label(
                                            11,
                                            FontWeight.w500,
                                            const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (hasRange)
                                    GestureDetector(
                                      onTap: () =>
                                          setSheet(() => tempRange = null),
                                      child: const Padding(
                                        padding: EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Color(0xFF94A3B8),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // ── Leave type ──
                          sectionTitle(isAr ? 'نوع الإجازة' : 'Leave Type'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              typePill(
                                text: isAr ? 'كل الأنواع' : 'All Types',
                                icon: Icons.apps_rounded,
                                selected: tempType == null,
                                onTap: () => setSheet(() => tempType = null),
                              ),
                              for (final o in options)
                                typePill(
                                  text: o.title,
                                  icon: o.profile.icon,
                                  selected: tempType == o.key,
                                  onTap: () => setSheet(() => tempType = o.key),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Actions
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setSheet(() {
                          tempRange = null;
                          tempType = null;
                        }),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            isAr ? 'إعادة تعيين' : 'Reset',
                            style: label(
                              13.5,
                              FontWeight.w800,
                              const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _requestsDateRange = tempRange;
                                _requestsTypeKey = tempType;
                              });
                              Navigator.of(sheetCtx).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0C2340),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 2,
                            ),
                            child: Text(
                              isAr ? 'تطبيق التصفية' : 'Apply Filters',
                              style: label(14, FontWeight.w800, Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // TAB 3: LEAVE TYPES (STUNNING LIQUID CARDS WITH DISTINCT ICONS)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildTypesTabView(AppStrings strings, bool isAr) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0C2340)),
      );
    }

    final types = _leaveTypesList?.data ?? const [];
    if (types.isEmpty) {
      return _buildEmptyState(
        icon: Icons.list_alt_rounded,
        title: strings.noLeaveTypesFound,
        subtitle: isAr
            ? 'لا توجد أنواع إجازات مهيئة في المنشأة'
            : 'No leave types configured for your organization.',
        isAr: isAr,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAllLeaveData,
      color: const Color(0xFF0C2340),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
        itemCount: types.length,
        itemBuilder: (context, index) {
          final t = types[index];
          final isPaid = t.isPaid;
          final profile = getLeaveVisualProfile(
            nameAr: t.nameArabic,
            nameEn: t.nameEnglish,
            code: t.code,
          );

          final leaveTitle = t.displayName(isAr);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: profile.primaryColor.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: profile.gradient,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: profile.primaryColor.withValues(alpha: 0.25),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(profile.icon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        leaveTitle,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          isHeading: true,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isPaid
                                    ? const Color(0xFF10B981)
                                    : const Color(0xFFF59E0B))
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isPaid
                            ? strings.paidLeaveLabel
                            : strings.unpaidLeaveLabel,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isPaid
                              ? const Color(0xFF059669)
                              : const Color(0xFFD97706),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Specs Wrap in Soft Liquid Chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildSpecChip(
                      icon: Icons.timelapse_rounded,
                      label: '${strings.maxDaysAllowedLabel}: ${t.maxDays}d',
                      color: profile.primaryColor,
                      isAr: isAr,
                    ),
                    _buildSpecChip(
                      icon: t.requiresAttachment
                          ? Icons.attach_file_rounded
                          : Icons.attachment_rounded,
                      label: t.requiresAttachment
                          ? strings.requiresAttachmentLabel
                          : strings.attachmentNotRequiredLabel,
                      color: t.requiresAttachment
                          ? const Color(0xFFD97706)
                          : const Color(0xFF64748B),
                      isAr: isAr,
                    ),
                    if (t.carryForward)
                      _buildSpecChip(
                        icon: Icons.forward_rounded,
                        label: isAr ? 'قابلة للترحيل' : 'Carry Forward',
                        color: const Color(0xFF0284C7),
                        isAr: isAr,
                      ),
                    if (t.genderRestriction.toLowerCase() != 'both' &&
                        t.genderRestriction.isNotEmpty)
                      _buildSpecChip(
                        icon: t.genderRestriction.toLowerCase() == 'male'
                            ? Icons.male_rounded
                            : Icons.female_rounded,
                        label: t.genderRestriction.toLowerCase() == 'male'
                            ? (isAr ? 'للذكور فقط' : 'Male Only')
                            : (isAr ? 'للإناث فقط' : 'Female Only'),
                        color: const Color(0xFF0C2340),
                        isAr: isAr,
                      ),
                    if (t.code.isNotEmpty)
                      _buildSpecChip(
                        icon: Icons.tag_rounded,
                        label: '${isAr ? "رمز" : "Code"} ${t.code}',
                        color: const Color(0xFF475569),
                        isAr: isAr,
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpecChip({
    required IconData icon,
    required String label,
    required Color color,
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isAr,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF0C2340).withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: const Color(0xFF0C2340)),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: EmporaTheme.font(
                isArabic: isAr,
                isHeading: true,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF1E293B),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12.5,
                color: const Color(0xFF64748B),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // SEARCHABLE LIQUID LEAVE TYPE SELECTOR BOTTOM SHEET
  // ─────────────────────────────────────────────────────────────────────────
  void _openLeaveTypeSelectorBottomSheet({
    required BuildContext context,
    required bool isAr,
    required List<LeaveType> types,
    required String selectedId,
    required ValueChanged<String> onSelected,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (pickerCtx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (pickerCtx, setPickerState) {
            final query = searchQuery.trim().toLowerCase();
            final filteredTypes = types.where((t) {
              if (query.isEmpty) return true;
              final nameAr = t.nameArabic.toLowerCase();
              final nameEn = t.displayName(false).toLowerCase();
              final code = t.code.toLowerCase();
              return nameAr.contains(query) ||
                  nameEn.contains(query) ||
                  code.contains(query);
            }).toList();

            return Container(
              height: MediaQuery.of(pickerCtx).size.height * 0.72,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(pickerCtx).viewInsets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr ? 'اختر نوع الإجازة' : 'Select Leave Type',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAr ? 'ابحث واختر نوع الإجازة المناسب' : 'Search and choose the appropriate leave type',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.of(pickerCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Search Bar
                  TextField(
                    onChanged: (val) => setPickerState(() => searchQuery = val),
                    style: EmporaTheme.font(isArabic: isAr, fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: isAr
                          ? 'ابحث عن نوع الإجازة...'
                          : 'Search leave type...',
                      hintStyle: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 13,
                        color: const Color(0xFF94A3B8),
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF0C2340),
                        size: 20,
                      ),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Color(0xFF94A3B8),
                              ),
                              onPressed: () =>
                                  setPickerState(() => searchQuery = ''),
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Results List
                  Expanded(
                    child: filteredTypes.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 44,
                                  color: Color(0xFFCBD5E1),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  isAr
                                      ? 'لم يتم العثور على أنواع مطابقة'
                                      : 'No matching leave types',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 13,
                                    color: const Color(0xFF64748B),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: filteredTypes.length,
                            separatorBuilder: (ctx, index) =>
                                const SizedBox(height: 8),
                            itemBuilder: (itemCtx, index) {
                              final type = filteredTypes[index];
                              final isSelected = type.id == selectedId;
                              final profile = getLeaveVisualProfile(
                                nameAr: type.nameArabic,
                                nameEn: type.nameEnglish,
                                code: type.code,
                              );

                              final matchingBalance = _leaveBalancesList?.data
                                  .firstWhere(
                                    (b) => b.leaveTypeId == type.id,
                                    orElse: () => const LeaveBalance(id: ''),
                                  );

                              return InkWell(
                                onTap: () {
                                  onSelected(type.id);
                                  Navigator.of(pickerCtx).pop();
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? profile.primaryColor.withValues(
                                            alpha: 0.08,
                                          )
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected
                                          ? profile.primaryColor
                                          : const Color(0xFFE2E8F0),
                                      width: isSelected ? 1.5 : 1,
                                    ),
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
                                            colors: profile.gradient,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: profile.primaryColor
                                                  .withValues(alpha: 0.25),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Icon(
                                          profile.icon,
                                          color: Colors.white,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              type.displayName(isAr),
                                              style: EmporaTheme.font(
                                                isArabic: isAr,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: type.isPaid
                                                        ? const Color(
                                                            0xFFECFDF5,
                                                          )
                                                        : const Color(
                                                            0xFFFEF2F2,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    type.isPaid
                                                        ? (isAr
                                                              ? 'مدفوعة'
                                                              : 'Paid')
                                                        : (isAr
                                                              ? 'غير مدفوعة'
                                                              : 'Unpaid'),
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: type.isPaid
                                                          ? const Color(
                                                              0xFF059669,
                                                            )
                                                          : const Color(
                                                              0xFFDC2626,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                                if (type.maxDays > 0)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFF1F5F9,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      '${isAr ? "الحد الأقصى:" : "Max:"} ${type.maxDays}d',
                                                      style: EmporaTheme.font(
                                                        isArabic: isAr,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: const Color(
                                                          0xFF475569,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                if (matchingBalance != null &&
                                                    matchingBalance
                                                        .id
                                                        .isNotEmpty)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFEEF2FF,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      '${isAr ? "المتاح:" : "Available:"} ${matchingBalance.remaining.toStringAsFixed(1)}d',
                                                      style: EmporaTheme.font(
                                                        isArabic: isAr,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: const Color(
                                                          0xFF0C2340,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: BoxDecoration(
                                            color: profile.primaryColor,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check_rounded,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                        ),
                                      ],
                                    ],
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
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // STUNNING LIQUID DATE RANGE CALENDAR PICKER (CONTINUOUS SELECTION & PREVIEW)
  // ─────────────────────────────────────────────────────────────────────────
  void _openLiquidDateRangePicker({
    required BuildContext context,
    required bool isAr,
    required DateTime initialStart,
    required DateTime initialEnd,
    required Function(DateTime start, DateTime end) onRangeSelected,
    bool allowPastDates = false, // true for filtering existing requests
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (pickerCtx) {
        DateTime tempStart = initialStart;
        DateTime? tempEnd = initialEnd;
        DateTime displayedMonth = DateTime(
          initialStart.year,
          initialStart.month,
          1,
        );
        final today = DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
        );

        return StatefulBuilder(
          builder: (pickerCtx, setCalendarState) {
            final effectiveEnd = tempEnd ?? tempStart;
            final totalDays = effectiveEnd.difference(tempStart).inDays + 1;

            final daysInMonth = DateTime(
              displayedMonth.year,
              displayedMonth.month + 1,
              0,
            ).day;
            final firstWeekday =
                DateTime(displayedMonth.year, displayedMonth.month, 1).weekday %
                7; // 0=Sun, 6=Sat

            final weekdaysEn = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
            final weekdaysAr = [
              'أحد',
              'إثنين',
              'ثلاثاء',
              'أربعاء',
              'خميس',
              'جمعة',
              'سبت',
            ];

            return Container(
              height: MediaQuery.of(pickerCtx).size.height * 0.78,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                MediaQuery.of(pickerCtx).viewInsets.bottom + 16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header with Close
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'تحديد فترة الإجازة'
                                  : 'Select Leave Period',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAr
                                  ? 'حدد تاريخ البداية ثم تابع لتحديد تاريخ النهاية'
                                  : 'Tap start date, then tap to extend end date',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 11.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.of(pickerCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Live Preview Card (Continuous Dates + Total Days Badge)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFF0F7FF), Color(0xFFE2EBF6)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFBAE6FD)),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0C2340)
                              .withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Start Date Box
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'البداية' : 'Start Date',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0C2340),
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                _formatDate(tempStart.toIso8601String()),
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF1E1B4B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Arrow
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isAr
                                ? Icons.arrow_back_rounded
                                : Icons.arrow_forward_rounded,
                            size: 15,
                            color: const Color(0xFF0C2340),
                          ),
                        ),
                        const SizedBox(width: 10),
                        // End Date Box
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAr ? 'النهاية' : 'End Date',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0C2340),
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                tempEnd != null
                                    ? _formatDate(tempEnd!.toIso8601String())
                                    : (isAr ? 'اختر النهاية' : 'Choose End'),
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF06152D),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Days Preview Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: EmporaTheme.buttonGradient,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFD4AF37)
                                  .withValues(alpha: 0.6),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF07152B)
                                    .withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            '$totalDays ${isAr ? "أيام" : (totalDays == 1 ? "day" : "days")}',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Month Navigation Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: Color(0xFF334155),
                          ),
                        ),
                        onPressed: () {
                          setCalendarState(() {
                            displayedMonth = DateTime(
                              displayedMonth.year,
                              displayedMonth.month - 1,
                              1,
                            );
                          });
                        },
                      ),
                      Flexible(
                        child: Text(
                          _formatMonthYear(displayedMonth, isAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: Color(0xFF334155),
                          ),
                        ),
                        onPressed: () {
                          setCalendarState(() {
                            displayedMonth = DateTime(
                              displayedMonth.year,
                              displayedMonth.month + 1,
                              1,
                            );
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Weekdays Header Row
                  Row(
                    children: List.generate(7, (index) {
                      return Expanded(
                        child: Center(
                          child: Text(
                            isAr ? weekdaysAr[index] : weekdaysEn[index],
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF94A3B8),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 6),

                  // Calendar Days Grid (with connected selection highlight)
                  Expanded(
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 0,
                            childAspectRatio: 1.1,
                          ),
                      itemCount: firstWeekday + daysInMonth,
                      itemBuilder: (gridCtx, index) {
                        if (index < firstWeekday) {
                          return const SizedBox();
                        }
                        final dayNumber = index - firstWeekday + 1;
                        final cellDate = DateTime(
                          displayedMonth.year,
                          displayedMonth.month,
                          dayNumber,
                        );
                        final isPast =
                            !allowPastDates && cellDate.isBefore(today);

                        final isStart =
                            cellDate.year == tempStart.year &&
                            cellDate.month == tempStart.month &&
                            cellDate.day == tempStart.day;

                        final isEnd =
                            tempEnd != null &&
                            cellDate.year == tempEnd!.year &&
                            cellDate.month == tempEnd!.month &&
                            cellDate.day == tempEnd!.day;

                        final isInBetween =
                            tempEnd != null &&
                            cellDate.isAfter(tempStart) &&
                            cellDate.isBefore(tempEnd!);

                        final hasMultiDayRange =
                            tempEnd != null &&
                            !tempEnd!.isAtSameMomentAs(tempStart);

                        final col = index % 7;
                        final isStartOfRow = col == 0;
                        final isEndOfRow = col == 6;
                        final isFirstDayOfMonth = dayNumber == 1;
                        final isLastDayOfMonth = dayNumber == daysInMonth;

                        return GestureDetector(
                          onTap: isPast
                              ? null
                              : () {
                                  setCalendarState(() {
                                    if (tempEnd == null) {
                                      if (cellDate.isBefore(tempStart)) {
                                        tempStart = cellDate;
                                        tempEnd = null;
                                      } else {
                                        tempEnd = cellDate;
                                      }
                                    } else {
                                      // Restart selection
                                      tempStart = cellDate;
                                      tempEnd = null;
                                    }
                                  });
                                },
                          behavior: HitTestBehavior.opaque,
                          child: LayoutBuilder(
                            builder: (cellCtx, constraints) {
                              final halfWidth = constraints.maxWidth / 2;

                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  // CONTINUOUS RANGE TRACK WITH RICH VISIBLE TINT
                                  if (hasMultiDayRange) ...[
                                    if (isStart)
                                      PositionedDirectional(
                                        start: halfWidth,
                                        end: 0,
                                        top: 3,
                                        bottom: 3,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCE7FE),
                                            borderRadius: isEndOfRow
                                                ? const BorderRadiusDirectional.horizontal(
                                                    end: Radius.circular(20),
                                                  )
                                                : BorderRadius.zero,
                                          ),
                                        ),
                                      ),
                                    if (isEnd)
                                      PositionedDirectional(
                                        start: 0,
                                        end: halfWidth,
                                        top: 3,
                                        bottom: 3,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCE7FE),
                                            borderRadius: isStartOfRow
                                                ? const BorderRadiusDirectional.horizontal(
                                                    start: Radius.circular(20),
                                                  )
                                                : BorderRadius.zero,
                                          ),
                                        ),
                                      ),
                                    if (isInBetween)
                                      PositionedDirectional(
                                        start: 0,
                                        end: 0,
                                        top: 3,
                                        bottom: 3,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCE7FE),
                                            borderRadius:
                                                BorderRadiusDirectional.horizontal(
                                                  start:
                                                      (isStartOfRow ||
                                                          isFirstDayOfMonth)
                                                      ? const Radius.circular(
                                                          20,
                                                        )
                                                      : Radius.zero,
                                                  end:
                                                      (isEndOfRow ||
                                                          isLastDayOfMonth)
                                                      ? const Radius.circular(
                                                          20,
                                                        )
                                                      : Radius.zero,
                                                ),
                                          ),
                                        ),
                                      ),
                                  ],

                                  // DAY NUMBER PILL / CIRCLE
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      gradient: (isStart || isEnd)
                                          ? const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                Color(0xFF07152B),
                                                Color(0xFF0C2340),
                                                Color(0xFF133863),
                                              ],
                                            )
                                          : null,
                                      shape: BoxShape.circle,
                                      boxShadow: (isStart || isEnd)
                                          ? [
                                              BoxShadow(
                                                color: const Color(0xFF07152B)
                                                    .withValues(alpha: 0.35),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Center(
                                      child: Text(
                                        '$dayNumber',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13,
                                          fontWeight:
                                              (isStart || isEnd || isInBetween)
                                              ? FontWeight.w900
                                              : FontWeight.w600,
                                          color: (isStart || isEnd)
                                              ? Colors.white
                                              : (isPast
                                                    ? const Color(0xFFCBD5E1)
                                                    : (isInBetween
                                                          ? const Color(
                                                              0xFF1E1B4B,
                                                            )
                                                          : const Color(
                                                              0xFF1E293B,
                                                            ))),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),

                  // Quick Duration Presets Row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildPresetChip(
                          label: isAr ? 'يوم واحد' : '1 Day',
                          onTap: () {
                            setCalendarState(() {
                              tempEnd = tempStart;
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildPresetChip(
                          label: isAr ? '٣ أيام' : '3 Days',
                          onTap: () {
                            setCalendarState(() {
                              tempEnd = tempStart.add(const Duration(days: 2));
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildPresetChip(
                          label: isAr ? 'أسبوع (٧ أيام)' : '1 Week',
                          onTap: () {
                            setCalendarState(() {
                              tempEnd = tempStart.add(const Duration(days: 6));
                            });
                          },
                        ),
                        const SizedBox(width: 8),
                        _buildPresetChip(
                          label: isAr ? 'أسبوعين (١٤ يوم)' : '2 Weeks',
                          onTap: () {
                            setCalendarState(() {
                              tempEnd = tempStart.add(const Duration(days: 13));
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Apply Range Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        onRangeSelected(tempStart, tempEnd ?? tempStart);
                        Navigator.of(pickerCtx).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0C2340),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 2,
                      ),
                      child: Text(
                        '${isAr ? "تأكيد الفترة" : "Apply Range"} • $totalDays ${isAr ? "أيام" : (totalDays == 1 ? "day" : "days")}',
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
            );
          },
        );
      },
    );
  }

  Widget _buildPresetChip({
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  /*
  Widget _buildAttachmentPresetChip({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: const Color(0xFF0C2340)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1E293B),
              ),
            ),
          ],
        ),
      ),
    );
  }
  */

  // ─────────────────────────────────────────────────────────────────────────
  // ATTACHMENT / DOCUMENT CHOOSER BOTTOM SHEET
  // ─────────────────────────────────────────────────────────────────────────
  void _openAttachmentPickerBottomSheet({
    required BuildContext context,
    required bool isAr,
    required LeaveType selectedType,
    required Function({
      required String name,
      required String url,
      required String size,
      required String type,
      String? localPath,
      Uint8List? bytes,
    })
    onDocumentSelected,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (pickerCtx) {
        /*
        final customUrlController = TextEditingController();

        final options = [
          {
            'name': isAr ? 'تقرير طبي - مستشفى د. سليمان الحبيب.pdf' : 'Medical_Report_Dr_Sulaiman_AlHabib.pdf',
            'url': 'https://company.internal/uploads/leave-documents/medical_report_EMP-37.pdf',
            'size': '1.8 MB',
            'type': 'pdf',
            'title': isAr ? 'تقرير طبي معتمد' : 'Verified Medical Certificate',
            'subtitle': isAr ? 'مستشفى د. سليمان الحبيب • معتمد رسمياً' : 'Dr. Sulaiman Al-Habib Hospital • Certified',
            'icon': Icons.medical_services_rounded,
            'color': const Color(0xFFEF4444),
          },
          {
            'name': isAr ? 'إشعار إجازة مرضية - منصة صحتي.pdf' : 'Sehhaty_Sick_Leave_Verification.pdf',
            'url': 'https://company.internal/uploads/leave-documents/sehhaty_sick_leave_EMP-37.pdf',
            'size': '850 KB',
            'type': 'pdf',
            'title': isAr ? 'إشعار إجازة مرضية (صحتي)' : 'Sehhaty Sick Leave Notice',
            'subtitle': isAr ? 'وزارة الصحة السعودية • منصة صحتي' : 'Ministry of Health • Digital Report',
            'icon': Icons.health_and_safety_rounded,
            'color': const Color(0xFF059669),
          },
          {
            'name': isAr ? 'تذكرة سفر وصعود الطائرة - الخطوط السعودية.pdf' : 'Saudia_Boarding_Pass_Ticket.pdf',
            'url': 'https://company.internal/uploads/leave-documents/flight_ticket_EMP-37.pdf',
            'size': '2.1 MB',
            'type': 'pdf',
            'title': isAr ? 'تذكرة سفر / حجز طيران' : 'Flight Ticket / Boarding Pass',
            'subtitle': isAr ? 'الخطوط الجوية السعودية • مؤكد' : 'Saudia Airlines • Confirmed',
            'icon': Icons.flight_takeoff_rounded,
            'color': const Color(0xFF0284C7),
          },
          {
            'name': isAr ? 'شهادة ومستند رسمي معتمد.pdf' : 'Official_Government_Certificate.pdf',
            'url': 'https://company.internal/uploads/leave-documents/official_document_EMP-37.pdf',
            'size': '1.2 MB',
            'type': 'pdf',
            'title': isAr ? 'شهادة / مستند رسمي' : 'Official Proof / Document',
            'subtitle': isAr ? 'مستند حكومي أو إداري رسمي' : 'Official Government or Company Document',
            'icon': Icons.verified_user_rounded,
            'color': const Color(0xFF0C2340),
          },
        ];
        */

        bool isPreparingFile = false;
        String? pickerError;

        return StatefulBuilder(
          builder: (pickerCtx, setPickerState) {
            Future<void> handlePickedMedia({
              required String name,
              required String type,
              required Future<Uint8List> Function() readBytes,
              String? localPath,
            }) async {
              setPickerState(() {
                isPreparingFile = true;
                pickerError = null;
              });
              try {
                final bytes = await readBytes();
                const maxBytes = 10 * 1024 * 1024;
                if (bytes.length > maxBytes) {
                  if (pickerCtx.mounted) {
                    setPickerState(() {
                      isPreparingFile = false;
                      pickerError = isAr
                          ? 'حجم الملف يتجاوز الحد الأقصى (10 ميجابايت)'
                          : 'File size exceeds the 10 MB limit';
                    });
                  }
                  return;
                }
                final len = bytes.length;
                final sizeStr = len >= 1024 * 1024
                    ? '${(len / (1024 * 1024)).toStringAsFixed(1)} MB'
                    : '${(len / 1024).clamp(1, 1024).toStringAsFixed(0)} KB';
                if (pickerCtx.mounted) Navigator.of(pickerCtx).pop();
                onDocumentSelected(
                  name: name,
                  url: '',
                  size: sizeStr,
                  type: type,
                  localPath: localPath,
                  bytes: bytes,
                );
              } catch (e) {
                debugPrint('Media preparation error: $e');
                if (pickerCtx.mounted) {
                  setPickerState(() {
                    isPreparingFile = false;
                    pickerError = isAr
                        ? 'تعذر قراءة الملف المختار. حاول مرة أخرى.'
                        : 'Could not read the selected file. Please try again.';
                  });
                }
              }
            }

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(pickerCtx).viewInsets.bottom + 28,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'إرفاق مستند الإجازة'
                                  : 'Attach Leave Document',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isAr
                                  ? 'التقط صورة، اختر ملفاً من جهازك، أو حدد نموذجاً'
                                  : 'Take photo, choose file, or select verified preset',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: isPreparingFile
                            ? null
                            : () => Navigator.of(pickerCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (isPreparingFile) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FF),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF93C5FD)),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              isAr
                                  ? 'جارِ تجهيز ومعالجة الملف المختار...'
                                  : 'Processing selected media...',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0C2340),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (pickerError != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 16,
                            color: Color(0xFFDC2626),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              pickerError!,
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFB91C1C),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // REAL DEVICE UPLOAD SOURCES (CAMERA, GALLERY, DEVICE FILES)
                  Opacity(
                    opacity: isPreparingFile ? 0.55 : 1.0,
                    child: IgnorePointer(
                      ignoring: isPreparingFile,
                      child: Row(
                        children: [
                          // Camera Option
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                try {
                                  final picker = ImagePicker();
                                  final photo = await picker.pickImage(
                                    source: ImageSource.camera,
                                    imageQuality: 85,
                                  );
                                  if (photo != null) {
                                    final name = photo.name.isNotEmpty
                                        ? photo.name
                                        : 'camera_${DateTime.now().millisecondsSinceEpoch}.jpg';
                                    await handlePickedMedia(
                                      name: name,
                                      type: 'image',
                                      localPath: photo.path,
                                      readBytes: photo.readAsBytes,
                                    );
                                  }
                                } catch (e) {
                                  debugPrint('Camera pick error: $e');
                                }
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.camera_alt_rounded,
                                      color: Color(0xFF0C2340),
                                      size: 22,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isAr ? 'الكاميرا' : 'Camera',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1E293B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Gallery Option
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                try {
                                  final picker = ImagePicker();
                                  final photo = await picker.pickImage(
                                    source: ImageSource.gallery,
                                    imageQuality: 85,
                                  );
                                  if (photo != null) {
                                    final name = photo.name.isNotEmpty
                                        ? photo.name
                                        : 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
                                    await handlePickedMedia(
                                      name: name,
                                      type: 'image',
                                      localPath: photo.path,
                                      readBytes: photo.readAsBytes,
                                    );
                                  }
                                } catch (e) {
                                  debugPrint('Gallery pick error: $e');
                                }
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.photo_library_rounded,
                                      color: Color(0xFF0284C7),
                                      size: 22,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isAr ? 'المعرض' : 'Gallery',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1E293B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Device Files Option
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                try {
                                  final file = await FilePicker.pickFile(
                                    type: FileType.custom,
                                    allowedExtensions: [
                                      'pdf',
                                      'doc',
                                      'docx',
                                      'jpg',
                                      'jpeg',
                                      'png',
                                      'webp',
                                    ],
                                  );
                                  if (file != null) {
                                    final ext =
                                        file.extension?.toLowerCase() ?? '';
                                    final isImg = [
                                      'jpg',
                                      'jpeg',
                                      'png',
                                      'webp',
                                    ].contains(ext);
                                    await handlePickedMedia(
                                      name: file.name,
                                      type: isImg ? 'image' : 'pdf',
                                      localPath: file.path,
                                      readBytes: file.readAsBytes,
                                    );
                                  }
                                } catch (e) {
                                  debugPrint('File pick error: $e');
                                }
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.folder_open_rounded,
                                      color: Color(0xFF059669),
                                      size: 22,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      isAr ? 'ملف / PDF' : 'Files/PDF',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF1E293B),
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
                  const SizedBox(height: 14),

                  // ── Commented Out Presets and Direct Link (Per User Request) ──
                  /*
              // Divider between upload sources & presets
              Row(
                children: [
                  const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      isAr ? 'أو نماذج جاهزة ومعتمدة' : 'Or verified document presets',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                  const Expanded(child: Divider(color: Color(0xFFE2E8F0))),
                ],
              ),
              const SizedBox(height: 12),

              Expanded(
                child: ListView(
                  children: [
                    ...options.map((opt) {
                      final color = opt['color'] as Color;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          onTap: () {
                            if (pickerCtx.mounted) Navigator.of(pickerCtx).pop();
                            onDocumentSelected(
                              name: opt['name'] as String,
                              url: opt['url'] as String,
                              size: opt['size'] as String,
                              type: opt['type'] as String,
                            );
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(opt['icon'] as IconData, color: color, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        opt['title'] as String,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        opt['subtitle'] as String,
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 11,
                                          color: const Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: Text(
                                    opt['size'] as String,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),

                    // Custom URL Entry Option
                    Text(
                      isAr ? 'أو أدخل رابط مستند مباشر:' : 'Or enter direct document link:',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: customUrlController,
                            style: EmporaTheme.font(isArabic: isAr, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'https://...',
                              hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            final text = customUrlController.text.trim();
                            if (text.isNotEmpty) {
                              if (pickerCtx.mounted) Navigator.of(pickerCtx).pop();
                              onDocumentSelected(
                                name: text.split('/').last.isNotEmpty
                                    ? text.split('/').last
                                    : 'document.pdf',
                                url: text,
                                size: 'Custom Link',
                                type: text.toLowerCase().endsWith('.png') ||
                                        text.toLowerCase().endsWith('.jpg')
                                    ? 'image'
                                    : 'pdf',
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0C2340),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          child: Text(
                            isAr ? 'إرفاق' : 'Attach',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 12.5,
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
              */
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // IN-PLACE ATTACHMENT PREVIEW WIDGET (SAME PAGE PREVIEW)
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildInPlaceAttachmentPreview({
    required bool isAr,
    required String fileName,
    required String fileType,
    String? localPath,
    Uint8List? bytes,
    required String remoteUrl,
    required bool isUploading,
    required VoidCallback onClose,
  }) {
    final isImage =
        fileType == 'image' ||
        fileName.toLowerCase().endsWith('.jpg') ||
        fileName.toLowerCase().endsWith('.jpeg') ||
        fileName.toLowerCase().endsWith('.png') ||
        fileName.toLowerCase().endsWith('.webp');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isImage
                            ? Icons.image_rounded
                            : Icons.picture_as_pdf_rounded,
                        color: const Color(0xFF0C2340),
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        isAr ? 'معاينة المرفق' : 'Attachment Preview',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onClose,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAr ? 'إخفاء' : 'Hide',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: Color(0xFF64748B),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (isImage) ...[
            // Image Preview (Interactive Zoomable)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 220),
                width: double.infinity,
                color: Colors.white,
                child: InteractiveViewer(
                  maxScale: 3.5,
                  child: Center(
                    child: bytes != null
                        ? Image.memory(
                            bytes,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildPreviewPlaceholder(isAr, fileName),
                          )
                        : (localPath != null && File(localPath).existsSync())
                        ? Image.file(
                            File(localPath),
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildPreviewPlaceholder(isAr, fileName),
                          )
                        : remoteUrl.isNotEmpty && remoteUrl.startsWith('http')
                        ? Image.network(
                            remoteUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildPreviewPlaceholder(isAr, fileName),
                          )
                        : _buildPreviewPlaceholder(isAr, fileName),
                  ),
                ),
              ),
            ),
          ] else ...[
            // PDF or Document Card Preview
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: Color(0xFFEF4444),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fileName,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: Color(0xFF059669),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isAr
                                  ? 'مستند رسمي معتمد جاهز للإرسال'
                                  : 'Verified document ready for submission',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 10.5,
                                color: const Color(0xFF059669),
                                fontWeight: FontWeight.w600,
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
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewPlaceholder(bool isAr, String fileName) {
    return Container(
      padding: const EdgeInsets.all(20),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.insert_drive_file_rounded,
            size: 36,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 6),
          Text(
            fileName,
            style: const TextStyle(
              fontSize: 12,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _formatMonthYear(DateTime date, bool isAr) {
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const arMonths = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final monthName = isAr
        ? arMonths[date.month - 1]
        : enMonths[date.month - 1];
    return '$monthName ${date.year}';
  }

  // ─────────────────────────────────────────────────────────────────────────
  // CREATE LEAVE REQUEST MODAL SHEET (LIQUID REDESIGN, NO HARSH DIVIDERS)
  // ─────────────────────────────────────────────────────────────────────────
  void _openCreateLeaveModal(AppStrings strings, bool isAr) {
    final types = _leaveTypesList?.data ?? const [];
    if (types.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'لا توجد أنواع إجازات متاحة للتقديم'
                : 'No leave types available',
            style: EmporaTheme.font(isArabic: isAr),
          ),
        ),
      );
      return;
    }

    String selectedTypeId = types.first.id;
    DateTime startDate = DateTime.now().add(const Duration(days: 1));
    DateTime endDate = DateTime.now().add(const Duration(days: 3));
    final reasonController = TextEditingController();
    final attachmentController = TextEditingController();
    final commentsController = TextEditingController();
    bool isSubmitting = false;
    String? inlineValidationError;
    String? attachedFileName;
    String? attachedFileSize;
    String? attachedFileType;
    String? localAttachmentPath;
    Uint8List? localAttachmentBytes;
    bool showInPlacePreview = false;
    bool isUploadingAttachment = false;
    int uploadRequestId = 0;
    // bool showManualUrlField = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final days = endDate.difference(startDate).inDays + 1;
            final selectedType = types.firstWhere(
              (t) => t.id == selectedTypeId,
              orElse: () => types.first,
            );

            final profile = getLeaveVisualProfile(
              nameAr: selectedType.nameArabic,
              nameEn: selectedType.nameEnglish,
              code: selectedType.code,
            );

            // Find matching balance if available
            final matchingBalance = _leaveBalancesList?.data.firstWhere(
              (b) => b.leaveTypeId == selectedTypeId,
              orElse: () => const LeaveBalance(id: ''),
            );

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: profile.gradient,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: profile.primaryColor.withValues(
                                alpha: 0.25,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          profile.icon,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          strings.newLeaveRequestBtn,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Color(0xFF64748B),
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Expanded(
                    child: ListView(
                      children: [
                        // Leave Type Selector
                        Text(
                          strings.selectLeaveTypeHint,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Custom Searchable Liquid Leave Type Selector Button
                        GestureDetector(
                          onTap: () {
                            _openLeaveTypeSelectorBottomSheet(
                              context: ctx,
                              isAr: isAr,
                              types: types,
                              selectedId: selectedTypeId,
                              onSelected: (newId) {
                                setModalState(() {
                                  selectedTypeId = newId;
                                  if (inlineValidationError != null) {
                                    inlineValidationError = null;
                                  }
                                });
                              },
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: profile.gradient,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: profile.primaryColor.withValues(
                                          alpha: 0.25,
                                        ),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    profile.icon,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selectedType.displayName(isAr),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selectedType.isPaid
                                                  ? const Color(0xFFECFDF5)
                                                  : const Color(0xFFFEF2F2),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              selectedType.isPaid
                                                  ? (isAr ? 'مدفوعة' : 'Paid')
                                                  : (isAr
                                                        ? 'غير مدفوعة'
                                                        : 'Unpaid'),
                                              style: EmporaTheme.font(
                                                isArabic: isAr,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: selectedType.isPaid
                                                    ? const Color(0xFF059669)
                                                    : const Color(0xFFDC2626),
                                              ),
                                            ),
                                          ),
                                          if (selectedType.maxDays > 0) ...[
                                            const SizedBox(width: 6),
                                            Text(
                                              '${isAr ? "الحد الأقصى:" : "Max:"} ${selectedType.maxDays}d',
                                              style: EmporaTheme.font(
                                                isArabic: isAr,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF64748B),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: Color(0xFF64748B),
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Balance Tip if available
                        if (matchingBalance != null &&
                            matchingBalance.id.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 13,
                                color: Color(0xFF059669),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${isAr ? "الرصيد المتاح: " : "Available Balance: "}${matchingBalance.remaining.toStringAsFixed(1)} ${isAr ? "يوم" : "days"}',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF059669),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Unified Liquid Date Range Card (Continuous Selection & Live Days Preview)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                isAr ? 'فترة الإجازة' : 'Leave Period & Dates',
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
                            InkWell(
                              onTap: () {
                                _openLiquidDateRangePicker(
                                  context: ctx,
                                  isAr: isAr,
                                  initialStart: startDate,
                                  initialEnd: endDate,
                                  onRangeSelected: (s, e) {
                                    setModalState(() {
                                      startDate = s;
                                      endDate = e;
                                      if (inlineValidationError != null) {
                                        inlineValidationError = null;
                                      }
                                    });
                                  },
                                );
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.edit_calendar_rounded,
                                      size: 14,
                                      color: Color(0xFF0C2340),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isAr
                                          ? 'تعديل بالتقويم'
                                          : 'Edit in Calendar',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF0C2340),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        GestureDetector(
                          onTap: () {
                            _openLiquidDateRangePicker(
                              context: ctx,
                              isAr: isAr,
                              initialStart: startDate,
                              initialEnd: endDate,
                              onRangeSelected: (s, e) {
                                setModalState(() {
                                  startDate = s;
                                  endDate = e;
                                  if (inlineValidationError != null) {
                                    inlineValidationError = null;
                                  }
                                });
                              },
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    // Start Date Box
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFF1F5F9),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.calendar_today_rounded,
                                              size: 16,
                                              color: Color(0xFF0C2340),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    strings.startDateLabel,
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: const Color(
                                                        0xFF64748B,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    _formatDate(
                                                      startDate
                                                          .toIso8601String(),
                                                    ),
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: const Color(
                                                        0xFF0F172A,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Icon(
                                        isAr
                                            ? Icons.arrow_back_rounded
                                            : Icons.arrow_forward_rounded,
                                        size: 16,
                                        color: const Color(0xFF94A3B8),
                                      ),
                                    ),
                                    // End Date Box
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFF1F5F9),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.event_available_rounded,
                                              size: 16,
                                              color: Color(0xFF0C2340),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    strings.endDateLabel,
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: const Color(
                                                        0xFF64748B,
                                                      ),
                                                    ),
                                                  ),
                                                  Text(
                                                    _formatDate(
                                                      endDate.toIso8601String(),
                                                    ),
                                                    style: EmporaTheme.font(
                                                      isArabic: isAr,
                                                      fontSize: 12.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: const Color(
                                                        0xFF0F172A,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Total Days Banner
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEEF2FF),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.date_range_rounded,
                                              size: 14,
                                              color: Color(0xFF0C2340),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                isAr
                                                    ? 'إجمالي أيام الإجازة:'
                                                    : 'Total Leave Days:',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(
                                                    0xFF0C2340,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        flex: 0,
                                        child: Text(
                                          '$days ${isAr ? "يوم" : (days == 1 ? "day" : "days")}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: EmporaTheme.font(
                                            isArabic: isAr,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w900,
                                            color: const Color(0xFF0C2340),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Reason Input
                        Text(
                          isAr ? 'سبب الإجازة' : 'Reason for Leave',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: reasonController,
                          maxLines: 3,
                          onChanged: (_) {
                            if (inlineValidationError != null) {
                              setModalState(() => inlineValidationError = null);
                            }
                          },
                          style: EmporaTheme.font(isArabic: isAr, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: isAr
                                ? 'أدخل سبب الإجازة...'
                                : 'Enter reason for leave...',
                            hintStyle: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 12.5,
                              color: const Color(0xFF94A3B8),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: inlineValidationError != null
                                  ? const BorderSide(
                                      color: Color(0xFFEF4444),
                                      width: 1.5,
                                    )
                                  : BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: inlineValidationError != null
                                  ? const BorderSide(
                                      color: Color(0xFFEF4444),
                                      width: 1.5,
                                    )
                                  : BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: inlineValidationError != null
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF0C2340),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // API-DRIVEN ATTACHMENT SECTION (MANDATORY vs OPTIONAL PER LEAVE TYPE)
                        Row(
                          children: [
                            Text(
                              selectedType.requiresAttachment
                                  ? (isAr
                                        ? 'المستند المطلوب *'
                                        : 'Required Document *')
                                  : (isAr
                                        ? 'مرفق المستند (اختياري)'
                                        : 'Document Attachment (Optional)'),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: selectedType.requiresAttachment
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: selectedType.requiresAttachment
                                    ? const Color(0xFFFEF2F2)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: selectedType.requiresAttachment
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Text(
                                selectedType.requiresAttachment
                                    ? (isAr
                                          ? 'إلزامي حسب نوع الإجازة'
                                          : 'Mandatory by policy')
                                    : (isAr ? 'اختياري' : 'Optional'),
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: selectedType.requiresAttachment
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (selectedType.requiresAttachment) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFFDE68A),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  size: 14,
                                  color: Color(0xFFD97706),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isAr
                                        ? 'نوع هذه الإجازة (${selectedType.displayName(isAr)}) يتطلب إرفاق تقرير رسمي أو رابط مستند لإتمام الطلب.'
                                        : 'This leave type (${selectedType.displayName(isAr)}) requires an official medical report or document link.',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),

                        // IF A DOCUMENT IS UPLOADING OR ATTACHED: SHOW PROMINENT STATUS CARD
                        if (isUploadingAttachment ||
                            attachmentController.text.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: isUploadingAttachment
                                  ? const Color(0xFFF0F7FF)
                                  : const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isUploadingAttachment
                                    ? const Color(0xFF93C5FD)
                                    : const Color(0xFF86EFAC),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      (isUploadingAttachment
                                              ? const Color(0xFF0284C7)
                                              : const Color(0xFF10B981))
                                          .withValues(alpha: 0.10),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      decoration: BoxDecoration(
                                        color: (attachedFileType == 'image')
                                            ? const Color(0xFF0284C7)
                                            : const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        (attachedFileType == 'image')
                                            ? Icons.image_rounded
                                            : Icons.picture_as_pdf_rounded,
                                        color: Colors.white,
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
                                            attachedFileName ??
                                                (attachmentController
                                                        .text
                                                        .isNotEmpty
                                                    ? attachmentController.text
                                                          .split('/')
                                                          .last
                                                    : (isAr
                                                          ? 'مستند مرفق'
                                                          : 'Attachment')),
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: const Color(0xFF0F172A),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              if (attachedFileSize != null &&
                                                  attachedFileSize!
                                                      .isNotEmpty) ...[
                                                Text(
                                                  attachedFileSize!,
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: const Color(
                                                      0xFF64748B,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                              ],
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1.5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: isUploadingAttachment
                                                      ? const Color(0xFFDBEAFE)
                                                      : const Color(0xFFDCFCE7),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      isUploadingAttachment
                                                          ? Icons
                                                                .cloud_sync_rounded
                                                          : Icons
                                                                .check_circle_rounded,
                                                      size: 11,
                                                      color:
                                                          isUploadingAttachment
                                                          ? const Color(
                                                              0xFF1D4ED8,
                                                            )
                                                          : const Color(
                                                              0xFF059669,
                                                            ),
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      isUploadingAttachment
                                                          ? (isAr
                                                                ? 'جارِ الرفع...'
                                                                : 'Uploading...')
                                                          : (isAr
                                                                ? 'تم الإرفاق بنجاح'
                                                                : 'Attached & Ready'),
                                                      style: EmporaTheme.font(
                                                        isArabic: isAr,
                                                        fontSize: 9.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            isUploadingAttachment
                                                            ? const Color(
                                                                0xFF1D4ED8,
                                                              )
                                                            : const Color(
                                                                0xFF059669,
                                                              ),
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
                                    IconButton(
                                      icon: Icon(
                                        showInPlacePreview
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: const Color(0xFF0C2340),
                                        size: 20,
                                      ),
                                      tooltip: isAr
                                          ? 'معاينة المرفق'
                                          : 'Preview Attachment',
                                      onPressed: () {
                                        setModalState(() {
                                          showInPlacePreview =
                                              !showInPlacePreview;
                                        });
                                      },
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: Color(0xFFEF4444),
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        setModalState(() {
                                          uploadRequestId++;
                                          attachmentController.clear();
                                          attachedFileName = null;
                                          attachedFileSize = null;
                                          attachedFileType = null;
                                          localAttachmentPath = null;
                                          localAttachmentBytes = null;
                                          showInPlacePreview = false;
                                          isUploadingAttachment = false;
                                        });
                                      },
                                    ),
                                  ],
                                ),
                                if (isUploadingAttachment) ...[
                                  const SizedBox(height: 10),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: const LinearProgressIndicator(
                                      minHeight: 3.5,
                                      backgroundColor: Color(0xFFDBEAFE),
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Color(0xFF0284C7),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          // IN-PLACE PREVIEW CARD (ON THE SAME PAGE)
                          if (showInPlacePreview) ...[
                            const SizedBox(height: 10),
                            _buildInPlaceAttachmentPreview(
                              isAr: isAr,
                              fileName:
                                  attachedFileName ??
                                  attachmentController.text.split('/').last,
                              fileType:
                                  attachedFileType ??
                                  (attachmentController.text.endsWith('.pdf')
                                      ? 'pdf'
                                      : 'image'),
                              localPath: localAttachmentPath,
                              bytes: localAttachmentBytes,
                              remoteUrl: attachmentController.text.trim(),
                              isUploading: isUploadingAttachment,
                              onClose: () {
                                setModalState(() {
                                  showInPlacePreview = false;
                                });
                              },
                            ),
                          ],
                        ] else ...[
                          // EMPTY STATE: INTERACTIVE UPLOAD DROPZONE
                          GestureDetector(
                            onTap: () {
                              _openAttachmentPickerBottomSheet(
                                context: ctx,
                                isAr: isAr,
                                selectedType: selectedType,
                                onDocumentSelected:
                                    ({
                                      required String name,
                                      required String url,
                                      required String size,
                                      required String type,
                                      String? localPath,
                                      Uint8List? bytes,
                                    }) async {
                                      final currentUploadId = ++uploadRequestId;
                                      setModalState(() {
                                        attachedFileName = name;
                                        attachedFileSize = size;
                                        attachedFileType = type;
                                        localAttachmentPath = localPath;
                                        localAttachmentBytes = bytes;
                                        showInPlacePreview = true;
                                        if (inlineValidationError != null)
                                          inlineValidationError = null;
                                      });

                                      if (url.isNotEmpty) {
                                        attachmentController.text = url;
                                      } else if (localPath != null ||
                                          bytes != null) {
                                        setModalState(() {
                                          isUploadingAttachment = true;
                                        });
                                        String? uploadedUrl;
                                        try {
                                          uploadedUrl = await _authService
                                              .uploadFile(
                                                accessToken:
                                                    widget
                                                        .session
                                                        .tokens
                                                        ?.accessToken ??
                                                    '',
                                                filePath: localPath,
                                                bytes: bytes,
                                                fileName: name,
                                              );
                                        } catch (e) {
                                          debugPrint(
                                            'Upload leave file error: $e',
                                          );
                                        }
                                        if (!ctx.mounted ||
                                            currentUploadId !=
                                                uploadRequestId) {
                                          return;
                                        }
                                        setModalState(() {
                                          isUploadingAttachment = false;
                                          if (uploadedUrl != null &&
                                              uploadedUrl.isNotEmpty) {
                                            attachmentController.text =
                                                uploadedUrl;
                                          } else {
                                            attachmentController.clear();
                                            attachedFileName = null;
                                            attachedFileSize = null;
                                            attachedFileType = null;
                                            localAttachmentPath = null;
                                            localAttachmentBytes = null;
                                            showInPlacePreview = false;
                                            inlineValidationError = isAr
                                                ? 'فشل رفع الملف إلى السحابة. يرجى المحاولة مرة أخرى.'
                                                : 'Failed to upload file. Please try again.';
                                          }
                                        });
                                      }
                                    },
                              );
                            },
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color:
                                      (selectedType.requiresAttachment &&
                                          inlineValidationError != null)
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFCBD5E1),
                                  width:
                                      (selectedType.requiresAttachment &&
                                          inlineValidationError != null)
                                      ? 1.5
                                      : 1,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEEF2FF),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.cloud_upload_rounded,
                                      color: Color(0xFF0C2340),
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    isAr
                                        ? 'اضغط لاختيار وإرفاق المستند'
                                        : 'Tap to Browse or Attach Document',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isAr
                                        ? 'يدعم ملفات PDF، صور JPG، PNG (حتى 10 ميجابايت)'
                                        : 'Supports PDF, JPG, PNG files (up to 10 MB)',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 11,
                                      color: const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),

                          /*
                          // Quick Action Chips with guaranteed tap handling
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildAttachmentPresetChip(
                                  label: isAr ? 'تقرير طبي' : 'Medical Report',
                                  icon: Icons.medical_services_rounded,
                                  onTap: () {
                                    setModalState(() {
                                      attachedFileName = isAr
                                          ? 'تقرير طبي - مستشفى د. سليمان الحبيب.pdf'
                                          : 'Medical_Report_Sulaiman_AlHabib.pdf';
                                      attachedFileSize = '1.8 MB';
                                      attachedFileType = 'pdf';
                                      localAttachmentPath = null;
                                      localAttachmentBytes = null;
                                      showInPlacePreview = true;
                                      attachmentController.text =
                                          'https://company.internal/uploads/leave-documents/medical_report_EMP-37.pdf';
                                      if (inlineValidationError != null) inlineValidationError = null;
                                    });
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildAttachmentPresetChip(
                                  label: isAr ? 'تذكرة سفر' : 'Travel Ticket',
                                  icon: Icons.flight_takeoff_rounded,
                                  onTap: () {
                                    setModalState(() {
                                      attachedFileName = isAr
                                          ? 'تذكرة سفر - الخطوط السعودية.pdf'
                                          : 'Saudia_Airlines_Boarding_Pass.pdf';
                                      attachedFileSize = '2.1 MB';
                                      attachedFileType = 'pdf';
                                      localAttachmentPath = null;
                                      localAttachmentBytes = null;
                                      showInPlacePreview = true;
                                      attachmentController.text =
                                          'https://company.internal/uploads/leave-documents/flight_ticket_EMP-37.pdf';
                                      if (inlineValidationError != null) inlineValidationError = null;
                                    });
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildAttachmentPresetChip(
                                  label: isAr ? 'شهادة رسمية' : 'Official Cert',
                                  icon: Icons.verified_user_rounded,
                                  onTap: () {
                                    setModalState(() {
                                      attachedFileName = isAr
                                          ? 'شهادة ومستند رسمي معتمد.pdf'
                                          : 'Official_Government_Certificate.pdf';
                                      attachedFileSize = '1.2 MB';
                                      attachedFileType = 'pdf';
                                      localAttachmentPath = null;
                                      localAttachmentBytes = null;
                                      showInPlacePreview = true;
                                      attachmentController.text =
                                          'https://company.internal/uploads/leave-documents/official_document_EMP-37.pdf';
                                      if (inlineValidationError != null) inlineValidationError = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Toggle for manual URL input if needed
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () {
                            setModalState(() => showManualUrlField = !showManualUrlField);
                          },
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Icon(
                                  showManualUrlField ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isAr ? 'أو كتابة رابط المستند يدوياً' : 'Or enter document URL manually',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (showManualUrlField) ...[
                          const SizedBox(height: 6),
                          TextField(
                            controller: attachmentController,
                            onChanged: (val) {
                              if (val.trim().isNotEmpty && attachedFileName == null) {
                                setModalState(() {
                                  attachedFileName = val.trim().split('/').last.isNotEmpty
                                      ? val.trim().split('/').last
                                      : 'Document';
                                  attachedFileSize = 'URL Link';
                                  attachedFileType = val.toLowerCase().endsWith('.png') || val.toLowerCase().endsWith('.jpg')
                                      ? 'image'
                                      : 'pdf';
                                });
                              }
                              if (inlineValidationError != null) {
                                setModalState(() => inlineValidationError = null);
                              }
                            },
                            style: EmporaTheme.font(isArabic: isAr, fontSize: 13),
                            decoration: InputDecoration(
                              hintText: isAr
                                  ? 'https://example.com/document.pdf'
                                  : 'https://example.com/document.pdf',
                              hintStyle: EmporaTheme.font(isArabic: isAr, fontSize: 12, color: const Color(0xFF94A3B8)),
                              prefixIcon: const Icon(Icons.link_rounded, size: 18, color: Color(0xFF64748B)),
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                              ),
                            ),
                          ),
                        ],
                        */
                        ],
                        const SizedBox(height: 14),

                        // Comments Input (optional)
                        Text(
                          isAr
                              ? 'ملاحظات إضافية (اختياري)'
                              : 'Additional Comments (Optional)',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: commentsController,
                          maxLines: 2,
                          style: EmporaTheme.font(isArabic: isAr, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: isAr
                                ? 'أي ملاحظات للمعتمد...'
                                : 'Any comments for approver...',
                            hintStyle: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 12.5,
                              color: const Color(0xFF94A3B8),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // INLINE VALIDATION ERROR BANNER (SHOWN IN FRONT OF POPUP)
                        if (inlineValidationError != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFFCA5A5),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 18,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    inlineValidationError!,
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFB91C1C),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Submit Button
                        Container(
                          width: double.infinity,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: EmporaTheme.buttonGradient,
                            border: Border.all(
                              color: const Color(0xFFD4AF37)
                                  .withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF07152B)
                                    .withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                              BoxShadow(
                                color: const Color(0xFFD4AF37)
                                    .withValues(alpha: 0.20),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: (isSubmitting || isUploadingAttachment)
                                ? null
                                : () async {
                                    if (reasonController.text.trim().isEmpty) {
                                      setModalState(() {
                                        inlineValidationError = isAr
                                            ? 'يرجى كتابة سبب الإجازة'
                                            : 'Please provide a reason for leave';
                                      });
                                      return;
                                    }

                                    // Check mandatory attachment per API requirements
                                    if (selectedType.requiresAttachment &&
                                        attachmentController.text
                                            .trim()
                                            .isEmpty) {
                                      setModalState(() {
                                        inlineValidationError = isAr
                                            ? 'نوع الإجازة (${selectedType.displayName(isAr)}) يتطلب إرفاق تقرير أو مستند رسمي'
                                            : 'Attachment is mandatory for ${selectedType.displayName(isAr)}';
                                      });
                                      return;
                                    }

                                    setModalState(() {
                                      isSubmitting = true;
                                      inlineValidationError = null;
                                    });

                                    final empId = _resolveEmployeeId();
                                    final accessToken =
                                        widget.session.tokens?.accessToken ??
                                        '';
                                    final companyId =
                                        widget.session.user?.companyId ??
                                        '6accf276c8c53f184c04879f';

                                    final payload = <String, dynamic>{
                                      'companyId': companyId,
                                      'employeeId': empId,
                                      'leaveTypeId': selectedTypeId,
                                      'startDate': startDate
                                          .toUtc()
                                          .toIso8601String(),
                                      'endDate': endDate
                                          .toUtc()
                                          .toIso8601String(),
                                      'days': days,
                                      'reason': reasonController.text.trim(),
                                      if (attachmentController.text
                                          .trim()
                                          .isNotEmpty)
                                        'attachment': attachmentController.text
                                            .trim(),
                                      if (commentsController.text
                                          .trim()
                                          .isNotEmpty)
                                        'comments': commentsController.text
                                            .trim(),
                                      'status': 'pending',
                                      'createdBy': empId,
                                      'updatedBy': empId,
                                    };

                                    final res = await _authService
                                        .createLeaveRequest(
                                          payload,
                                          accessToken: accessToken,
                                        );

                                    if (!mounted || !ctx.mounted) return;

                                    if (res.success) {
                                      Navigator.of(ctx).pop();
                                      _loadAllLeaveData();
                                      AppUpdateBus.notify(HrUpdateType.leaves);
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            res.message.isNotEmpty
                                                ? res.message
                                                : strings.leaveRequestSuccess,
                                            style: EmporaTheme.font(
                                              isArabic: isAr,
                                            ),
                                          ),
                                          backgroundColor: const Color(
                                            0xFF10B981,
                                          ),
                                        ),
                                      );
                                    } else {
                                      // Show error in front of popup without closing it
                                      setModalState(() {
                                        isSubmitting = false;
                                        inlineValidationError =
                                            res.message.isNotEmpty
                                            ? res.message
                                            : (isAr
                                                  ? 'فشل إرسال طلب الإجازة'
                                                  : 'Failed to submit leave request');
                                      });
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 0,
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Opacity(
                                    opacity: isUploadingAttachment ? 0.65 : 1.0,
                                    child: Text(
                                      strings.submitLeaveRequestBtn,
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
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
  }
}

/// One selectable leave type in the requests "Filter by type" sheet.
class _ReqTypeOption {
  final String key;
  final String title;
  final LeaveVisualProfile profile;
  final int count;

  const _ReqTypeOption({
    required this.key,
    required this.title,
    required this.profile,
    required this.count,
  });
}
