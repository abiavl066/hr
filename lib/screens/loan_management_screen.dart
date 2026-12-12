import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../models/loan_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../services/loan_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/liquid_alert.dart';

class LoanManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final String baseUrl;

  const LoanManagementScreen({
    super.key,
    required this.session,
    this.baseUrl = AuthService.baseUrl,
  });

  @override
  State<LoanManagementScreen> createState() => _LoanManagementScreenState();
}

class _LoanManagementScreenState extends State<LoanManagementScreen>
    with SingleTickerProviderStateMixin {
  late final LoanService _loanService;
  TabController? _tabController;

  bool _loading = true;
  String? _error;
  LoanConfig _config = const LoanConfig();

  List<LoanItem> _myLoans = const [];
  List<LoanItem> _approverLoans = const [];
  List<LoanItem> _disbursementLoans = const [];
  List<LoanRepaymentItem> _repayments = const [];

  String _statusFilter = 'list';
  String _loanTypeFilter = 'all';
  DateTime? _fromDate;
  DateTime? _toDate;
  final TextEditingController _searchCtrl = TextEditingController();

  bool get _hasDateFilter => _fromDate != null || _toDate != null;
  bool get _hasLoanTypeFilter => _loanTypeFilter != 'all';
  String _isoYmd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  bool get _isAr => appLanguageController.value == AppLanguage.ar;
  AuthUser? get _user => widget.session.user;
  bool get _canApprove => LoanAccessControl.canApproveLoans(_user);
  bool get _canDisburse => LoanAccessControl.canDisburseLoans(_user);
  bool get _canRepay => LoanAccessControl.canManageRepayments(_user);

  List<_LoanTabSpec> get _tabs => [
    _LoanTabSpec(
      'my',
      _isAr ? 'قروضي' : 'My Loans',
      Icons.account_balance_wallet_rounded,
    ),
    if (_canApprove)
      _LoanTabSpec(
        'approver',
        _isAr ? 'الموافقات' : 'Approvals',
        Icons.fact_check_rounded,
      ),
    if (_canDisburse)
      _LoanTabSpec(
        'disbursement',
        _isAr ? 'الصرف' : 'Disbursement',
        Icons.payments_rounded,
      ),
    if (_canRepay)
      _LoanTabSpec(
        'repayment',
        _isAr ? 'السداد' : 'Repayments',
        Icons.receipt_long_rounded,
      ),
  ];

  @override
  void initState() {
    super.initState();
    _loanService = LoanService(
      baseUrl: widget.baseUrl,
      token: widget.session.tokens?.accessToken ?? '',
    );
    _tabController = TabController(length: _tabs.length, vsync: this);
    _tabController?.addListener(() {
      if (mounted && !_tabController!.indexIsChanging) {
        setState(() {});
      }
    });
    _loadAll();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final cfg = await _loanService.fetchLoanConfig();
      // Fetch full sets (status: 'list', limit: 100) so status, loanType,
      // date range, search & top-bar counts all work reliably.
      final myRes = await _loanService.fetchLoans(status: 'list', limit: 100);

      LoanListResponse? appRes;
      LoanListResponse? disbRes;
      List<LoanRepaymentItem> repList = const [];

      if (_canApprove) {
        appRes = await _loanService.fetchLoans(status: 'list', limit: 100);
      }
      if (_canDisburse) {
        disbRes = await _loanService.fetchDisbursements(
          status: 'list',
          limit: 100,
        );
      }
      if (_canRepay) {
        try {
          repList = await _loanService.fetchRepayments();
        } catch (_) {}
      }

      if (!mounted) return;
      final currentEmpIds = <String>{
        if ((_user?.employee?.id ?? '').trim().isNotEmpty)
          _user!.employee!.id.trim(),
        if ((_user?.employeeId ?? '').trim().isNotEmpty)
          _user!.employeeId.trim(),
        if ((cfg.employee?.employeeId ?? '').trim().isNotEmpty)
          cfg.employee!.employeeId.trim(),
      };
      final filteredMy = currentEmpIds.isEmpty
          ? myRes.items
          : myRes.items
                .where(
                  (l) =>
                      l.employeeId.isEmpty ||
                      currentEmpIds.contains(l.employeeId.trim()),
                )
                .toList();

      setState(() {
        _config = cfg;
        _myLoans = filteredMy.isEmpty && !_canApprove
            ? myRes.items
            : filteredMy;
        _approverLoans = appRes?.items ?? const [];
        _disbursementLoans = disbRes?.items ?? const [];
        _repayments = repList;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('AuthException: ', '');
        _loading = false;
      });
    }
  }

  String _fmtMoney(double? value, [String? currency]) {
    final c = (currency == null || currency.isEmpty)
        ? _config.currency
        : currency;
    final val = value ?? 0;
    return '${val.toStringAsFixed(val % 1 == 0 ? 0 : 2)} $c';
  }

  String _fmtDate(DateTime? d) =>
      d == null ? '—' : DateFormat('dd MMM yyyy').format(d);

  String _statusLabel(String raw) {
    switch (raw.toLowerCase()) {
      case 'pending':
        return _isAr ? 'قيد الانتظار' : 'Pending';
      case 'approved':
        return _isAr ? 'معتمد' : 'Approved';
      case 'partial_approved':
        return _isAr ? 'معتمد جزئياً' : 'Partial Approved';
      case 'rejected':
        return _isAr ? 'مرفوض' : 'Rejected';
      case 'paid':
        return _isAr ? 'تم الصرف / مدفوع' : 'Disbursed / Paid';
      case 'partial_paid':
        return _isAr ? 'مدفوع جزئياً' : 'Partially Paid';
      default:
        return raw;
    }
  }

  Color _statusColor(String raw) {
    switch (raw.toLowerCase()) {
      case 'approved':
      case 'paid':
        return const Color(0xFF15803D);
      case 'partial_approved':
      case 'partial_paid':
        return const Color(0xFFB45309);
      case 'rejected':
        return const Color(0xFFB91C1C);
      default:
        return const Color(0xFF1D4ED8);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final currentTabKey =
        (tabs.length > 1 &&
            _tabController != null &&
            _tabController!.index < tabs.length)
        ? tabs[_tabController!.index].key
        : 'my';

    final List<LoanItem> activeSummaryList;
    switch (currentTabKey) {
      case 'approver':
        activeSummaryList = _filterLoansBySearch(_approverLoans);
        break;
      case 'disbursement':
        activeSummaryList = _filterLoansBySearch(_disbursementLoans);
        break;
      default:
        activeSummaryList = _filterLoansBySearch(_myLoans);
    }

    final int totalCount;
    final int pendingCount;
    final int approvedCount;
    if (currentTabKey == 'repayment') {
      final filteredReps = _filterRepayments(_repayments);
      totalCount = filteredReps.length;
      pendingCount = 0;
      approvedCount = filteredReps.length;
    } else {
      totalCount = activeSummaryList.length;
      pendingCount = activeSummaryList
          .where((l) => l.status.toLowerCase().trim() == 'pending')
          .length;
      approvedCount = activeSummaryList.where((l) {
        final s = l.status.toLowerCase().trim();
        return s == 'approved' ||
            s == 'paid' ||
            s == 'partial_approved' ||
            s == 'partial_paid';
      }).length;
    }

    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: EmporaTheme.bgSurface,
        floatingActionButton: DecoratedBox(
          decoration: BoxDecoration(
            gradient: EmporaTheme.buttonGradient,
            borderRadius: BorderRadius.circular(28),
            border: EmporaTheme.goldBorder,
            boxShadow: [
              BoxShadow(
                color: EmporaTheme.navyDeep.withValues(alpha: 0.30),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: FloatingActionButton.extended(
            onPressed: _openApplyLoanSheet,
            backgroundColor: Colors.transparent,
            elevation: 0,
            highlightElevation: 0,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded, color: EmporaTheme.goldLight),
            label: Text(
              _isAr ? 'طلب قرض' : 'Apply Loan',
              style: EmporaTheme.font(
                isArabic: _isAr,
                isHeading: true,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildNotificationsStyleHeader(
                total: totalCount,
                pending: pendingCount,
                approved: approvedCount,
              ),
              if (tabs.length > 1)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  decoration: BoxDecoration(
                    color: EmporaTheme.bgCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: EmporaTheme.borderSubtle),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicatorColor: EmporaTheme.goldPrimary,
                    indicatorWeight: 2.5,
                    dividerColor: Colors.transparent,
                    labelColor: EmporaTheme.navyMidnight,
                    unselectedLabelColor: EmporaTheme.textMuted,
                    labelStyle: EmporaTheme.font(
                      isArabic: _isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                    unselectedLabelStyle: EmporaTheme.font(
                      isArabic: _isAr,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                    tabs: tabs
                        .map(
                          (t) => Tab(
                            height: 40,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(t.icon, size: 16),
                                const SizedBox(width: 6),
                                Text(t.label),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              _buildFilterHeader(),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: EmporaTheme.navyMidnight,
                        ),
                      )
                    : _error != null
                    ? _buildErrorView()
                    : tabs.length == 1
                    ? _buildLoanListView(_myLoans, mode: 'my')
                    : TabBarView(
                        controller: _tabController,
                        children: tabs.map((t) {
                          switch (t.key) {
                            case 'approver':
                              return _buildLoanListView(
                                _approverLoans,
                                mode: 'approver',
                              );
                            case 'disbursement':
                              return _buildLoanListView(
                                _disbursementLoans,
                                mode: 'disbursement',
                              );
                            case 'repayment':
                              return _buildRepaymentTab();
                            default:
                              return _buildLoanListView(_myLoans, mode: 'my');
                          }
                        }).toList(),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationsStyleHeader({
    required int total,
    required int pending,
    required int approved,
  }) {
    return Container(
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
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Container(
                  padding: const EdgeInsets.all(7.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isAr
                        ? Icons.arrow_forward_ios_rounded
                        : Icons.arrow_back_ios_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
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
                  Icons.account_balance_wallet_rounded,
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
                      _isAr ? 'إدارة القروض' : 'Loan Management',
                      style: EmporaTheme.font(
                        isArabic: _isAr,
                        isHeading: true,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      _isAr
                          ? 'الطلبات، الموافقات وجداول السداد'
                          : 'Requests, approvals & repayment schedules',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EmporaTheme.font(
                        isArabic: _isAr,
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: _isAr ? 'تحديث' : 'Refresh',
                onPressed: () => _loadAll(),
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
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryKpi(
                  label: _isAr ? 'الإجمالي' : 'Total',
                  value: '$total',
                  icon: Icons.account_balance_wallet_outlined,
                  color: Colors.white,
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                _buildSummaryKpi(
                  label: _isAr ? 'قيد الانتظار' : 'Pending',
                  value: '$pending',
                  icon: Icons.hourglass_top_rounded,
                  color: const Color(0xFFFDE68A),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                _buildSummaryKpi(
                  label: _isAr ? 'معتمد' : 'Approved',
                  value: '$approved',
                  icon: Icons.verified_rounded,
                  color: const Color(0xFF86EFAC),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryKpi({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: _isAr,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: EmporaTheme.font(
              isArabic: false,
              isNumber: true,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  String _formatMonthYear(DateTime d, bool isAr) {
    const monthsEn = [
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
    const monthsAr = [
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
    return isAr
        ? '${monthsAr[d.month - 1]} ${d.year}'
        : '${monthsEn[d.month - 1]} ${d.year}';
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
          style: EmporaTheme.font(
            isArabic: _isAr,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime tempStart = _fromDate != null
        ? DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day)
        : today;
    if (tempStart.isAfter(today)) tempStart = today;
    DateTime? tempEnd = _toDate != null
        ? DateTime(_toDate!.year, _toDate!.month, _toDate!.day)
        : today;
    if (tempEnd.isAfter(today)) tempEnd = today;
    if (tempEnd.isBefore(tempStart)) tempEnd = tempStart;
    DateTime displayedMonth = DateTime(tempStart.year, tempStart.month, 1);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (pickerCtx, setCalendarState) {
            final isAr = _isAr;
            final canGoNextMonth =
                displayedMonth.year < today.year ||
                (displayedMonth.year == today.year &&
                    displayedMonth.month < today.month);
            final effectiveEnd = tempEnd ?? tempStart;
            final totalDays = effectiveEnd.difference(tempStart).inDays + 1;

            void applyPresetDays(int days) {
              setCalendarState(() {
                if (days == 1) {
                  tempEnd = tempStart;
                  return;
                }
                final candidateEnd = tempStart.add(Duration(days: days - 1));
                if (candidateEnd.isAfter(today)) {
                  tempEnd = today;
                  tempStart = today.subtract(Duration(days: days - 1));
                  displayedMonth = DateTime(tempStart.year, tempStart.month, 1);
                } else {
                  tempEnd = candidateEnd;
                }
              });
            }

            final daysInMonth = DateTime(
              displayedMonth.year,
              displayedMonth.month + 1,
              0,
            ).day;
            final firstWeekday =
                DateTime(displayedMonth.year, displayedMonth.month, 1).weekday %
                7;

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

            return Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: Container(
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
                    // Drag Handle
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
                                    ? 'تصفية حسب التاريخ'
                                    : 'Filter by Date Range',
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
                                  _isoYmd(tempStart),
                                  style: EmporaTheme.font(
                                    isArabic: false,
                                    isNumber: true,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF1E1B4B),
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                                      ? _isoYmd(tempEnd!)
                                      : (isAr ? 'اختر النهاية' : 'Choose End'),
                                  style: EmporaTheme.font(
                                    isArabic: false,
                                    isNumber: true,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: const Color(0xFF06152D),
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                            decoration: const BoxDecoration(
                              color: Color(0xFFF1F5F9),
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
                            decoration: const BoxDecoration(
                              color: Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: canGoNextMonth
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          onPressed: canGoNextMonth
                              ? () {
                                  setCalendarState(() {
                                    displayedMonth = DateTime(
                                      displayedMonth.year,
                                      displayedMonth.month + 1,
                                      1,
                                    );
                                  });
                                }
                              : null,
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
                          final isFuture = cellDate.isAfter(today);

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
                            onTap: isFuture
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
                                                      start: Radius.circular(
                                                        20,
                                                      ),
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
                                                (isStart ||
                                                    isEnd ||
                                                    isInBetween)
                                                ? FontWeight.w900
                                                : FontWeight.w600,
                                            color: (isStart || isEnd)
                                                ? Colors.white
                                                : (isFuture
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
                            onTap: () => applyPresetDays(1),
                          ),
                          const SizedBox(width: 8),
                          _buildPresetChip(
                            label: isAr ? '٣ أيام' : '3 Days',
                            onTap: () => applyPresetDays(3),
                          ),
                          const SizedBox(width: 8),
                          _buildPresetChip(
                            label: isAr ? 'أسبوع (٧ أيام)' : '1 Week',
                            onTap: () => applyPresetDays(7),
                          ),
                          const SizedBox(width: 8),
                          _buildPresetChip(
                            label: isAr ? 'أسبوعين (١٤ يوم)' : '2 Weeks',
                            onTap: () => applyPresetDays(14),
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
                          Navigator.of(pickerCtx).pop();
                          if (!mounted) return;
                          setState(() {
                            _fromDate = tempStart;
                            _toDate = tempEnd ?? tempStart;
                          });
                          _loadAll();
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
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickLoanTypeFilter() async {
    final options = <LoanFieldOption>[
      LoanFieldOption(
        key: 'all',
        nameEnglish: 'all',
        nameArabic: 'جميع أنواع القروض',
      ),
      ..._config.loanTypes,
    ];
    final selected = await _openLoanOptionPicker(
      sheetContext: context,
      title: _isAr ? 'تصفية حسب نوع القرض' : 'Filter by Loan Type',
      icon: Icons.filter_alt_sharp,
      options: options
          .map(
            (o) => o.nameEnglish == 'all'
                ? const LoanFieldOption(
                    key: 'all',
                    nameEnglish: 'all',
                    nameArabic: 'جميع أنواع القروض',
                  )
                : o,
          )
          .toList(),
      selectedValue: _loanTypeFilter,
    );
    if (selected != null && mounted) {
      setState(() => _loanTypeFilter = selected);
      _loadAll();
    }
  }

  String _loanTypeFilterLabel() {
    if (!_hasLoanTypeFilter) {
      return _isAr ? 'جميع الأنواع' : 'All Types';
    }
    final match = _config.loanTypes.where(
      (t) => t.nameEnglish == _loanTypeFilter,
    );
    if (match.isNotEmpty) return match.first.label(_isAr);
    return _loanTypeFilter;
  }

  Widget _buildFilterHeader() {
    final statuses = <MapEntry<String, String>>[
      MapEntry('list', _isAr ? 'الكل' : 'All'),
      MapEntry('pending', _isAr ? 'قيد الانتظار' : 'Pending'),
      MapEntry('approved', _isAr ? 'معتمد' : 'Approved'),
      MapEntry('partial_approved', _isAr ? 'معتمد جزئياً' : 'Partial'),
      MapEntry('consent_pending', _isAr ? 'بانتظار الموافقة' : 'Consent'),
      MapEntry('paid', _isAr ? 'مصروف' : 'Paid'),
      MapEntry('rejected', _isAr ? 'مرفوض' : 'Rejected'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: EmporaTheme.bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: EmporaTheme.borderSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.navyDeep.withValues(alpha: 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _loadAll(),
                    style: EmporaTheme.font(
                      isArabic: _isAr,
                      fontSize: 13.5,
                      color: EmporaTheme.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: _isAr
                          ? 'بحث بالاسم، نوع القرض، المبلغ، رقم العملية...'
                          : 'Search loan type, amount, transaction ref...',
                      hintStyle: EmporaTheme.font(
                        isArabic: _isAr,
                        fontSize: 12.5,
                        color: EmporaTheme.textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: EmporaTheme.navyMidnight,
                      ),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: EmporaTheme.textMuted,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                                _loadAll();
                              },
                            )
                          : IconButton(
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: EmporaTheme.goldDark,
                              ),
                              onPressed: () => _loadAll(),
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _pickLoanTypeFilter,
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 48,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: _hasLoanTypeFilter
                        ? EmporaTheme.brandGradient
                        : null,
                    color: _hasLoanTypeFilter ? null : EmporaTheme.bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: _hasLoanTypeFilter
                        ? EmporaTheme.goldBorder
                        : Border.all(color: EmporaTheme.borderSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.filter_alt_sharp,
                        size: 20,
                        color: _hasLoanTypeFilter
                            ? EmporaTheme.goldLight
                            : EmporaTheme.navyMidnight,
                      ),
                      if (_hasLoanTypeFilter)
                        Positioned(
                          top: 9,
                          right: 9,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: EmporaTheme.goldPrimary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _pickDateRange,
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 48,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: _hasDateFilter ? EmporaTheme.brandGradient : null,
                    color: _hasDateFilter ? null : EmporaTheme.bgCard,
                    borderRadius: BorderRadius.circular(16),
                    border: _hasDateFilter
                        ? EmporaTheme.goldBorder
                        : Border.all(color: EmporaTheme.borderSubtle),
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.date_range_rounded,
                        size: 20,
                        color: _hasDateFilter
                            ? EmporaTheme.goldLight
                            : EmporaTheme.navyMidnight,
                      ),
                      if (_hasDateFilter)
                        Positioned(
                          top: 9,
                          right: 9,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: EmporaTheme.goldPrimary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_hasDateFilter || _hasLoanTypeFilter) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (_hasLoanTypeFilter)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: EmporaTheme.bgCard,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.filter_alt_sharp,
                          size: 15,
                          color: EmporaTheme.goldDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _loanTypeFilterLabel(),
                          style: EmporaTheme.font(
                            isArabic: _isAr,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: EmporaTheme.navyMidnight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            setState(() => _loanTypeFilter = 'all');
                            _loadAll();
                          },
                          child: const Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: EmporaTheme.navyMidnight,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_hasDateFilter)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: EmporaTheme.bgCard,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          size: 15,
                          color: EmporaTheme.goldDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${_fromDate != null ? _isoYmd(_fromDate!) : '...'}  →  ${_toDate != null ? _isoYmd(_toDate!) : '...'}',
                          style: EmporaTheme.font(
                            isArabic: false,
                            isNumber: true,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: EmporaTheme.navyMidnight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _fromDate = null;
                              _toDate = null;
                            });
                            _loadAll();
                          },
                          child: const Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: EmporaTheme.navyMidnight,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: statuses.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final entry = statuses[idx];
                final selected = _statusFilter == entry.key;
                return GestureDetector(
                  onTap: () => setState(() => _statusFilter = entry.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: selected ? EmporaTheme.brandGradient : null,
                      color: selected ? null : EmporaTheme.bgCard,
                      borderRadius: BorderRadius.circular(14),
                      border: selected
                          ? EmporaTheme.goldBorder
                          : Border.all(color: EmporaTheme.borderSubtle),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: EmporaTheme.navyDeep.withValues(
                                  alpha: 0.18,
                                ),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      entry.value,
                      style: EmporaTheme.font(
                        isArabic: _isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? EmporaTheme.goldLight
                            : EmporaTheme.textSecondary,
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
  }

  Widget _buildErrorView() {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: EmporaTheme.bgCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: EmporaTheme.borderSubtle),
          boxShadow: [
            BoxShadow(
              color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: EmporaTheme.errorRose.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 36,
                color: EmporaTheme.errorRose,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: EmporaTheme.font(
                isArabic: _isAr,
                fontSize: 13.5,
                color: EmporaTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: EmporaTheme.buttonGradient,
                borderRadius: BorderRadius.circular(14),
                border: EmporaTheme.goldBorder,
              ),
              child: ElevatedButton.icon(
                onPressed: () => _loadAll(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 11,
                  ),
                ),
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: EmporaTheme.goldLight,
                ),
                label: Text(
                  _isAr ? 'إعادة المحاولة' : 'Retry',
                  style: EmporaTheme.font(
                    isArabic: _isAr,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _matchesAmount(double? amount, String rawQ, double? parsedQ) {
    if (amount == null) return false;
    if (parsedQ != null && (amount - parsedQ).abs() < 0.01) return true;
    final clean = rawQ.replaceAll(',', '');
    return amount.toStringAsFixed(0).contains(clean) ||
        amount.toStringAsFixed(2).contains(clean);
  }

  bool _matchesLoanType(String rawLoanType) {
    if (!_hasLoanTypeFilter) return true;
    final target = _loanTypeFilter.trim().toLowerCase();
    final actual = rawLoanType.trim().toLowerCase();
    if (actual == target) return true;
    for (final opt in _config.loanTypes) {
      if (opt.nameEnglish.trim().toLowerCase() == target ||
          opt.key.trim().toLowerCase() == target) {
        return actual == opt.nameEnglish.trim().toLowerCase() ||
            actual == opt.key.trim().toLowerCase() ||
            actual == opt.nameArabic.trim().toLowerCase();
      }
    }
    return false;
  }

  bool _matchesDateRange(DateTime? dt) {
    if (!_hasDateFilter) return true;
    if (dt == null) return false;
    final local = dt.toLocal();
    if (_fromDate != null) {
      final start = DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day);
      if (local.isBefore(start)) return false;
    }
    if (_toDate != null) {
      final end = DateTime(
        _toDate!.year,
        _toDate!.month,
        _toDate!.day,
        23,
        59,
        59,
      );
      if (local.isAfter(end)) return false;
    }
    return true;
  }

  List<LoanRepaymentItem> _filterRepayments(List<LoanRepaymentItem> items) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final parsedNum = q.isEmpty ? null : double.tryParse(q.replaceAll(',', ''));
    return items.where((r) {
      if (!_matchesLoanType(r.loanType)) return false;
      if (!_matchesDateRange(r.paymentDate)) return false;
      if (q.isEmpty) return true;
      return r.loanType.toLowerCase().contains(q) ||
          r.employeeName(false).toLowerCase().contains(q) ||
          r.employeeName(true).toLowerCase().contains(q) ||
          r.paymentMode.toLowerCase().contains(q) ||
          _matchesAmount(r.amount, q, parsedNum);
    }).toList();
  }

  List<LoanItem> _filterLoansBySearch(List<LoanItem> items) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final parsedNum = q.isEmpty ? null : double.tryParse(q.replaceAll(',', ''));

    return items.where((loan) {
      if (!_matchesLoanType(loan.loanType)) return false;
      if (!_matchesDateRange(
        loan.createdAt ?? loan.requesterFirstDeductionMonth,
      )) {
        return false;
      }
      if (q.isEmpty) return true;
      if (loan.loanType.toLowerCase().contains(q) ||
          loan.employeeName(false).toLowerCase().contains(q) ||
          loan.employeeName(true).toLowerCase().contains(q) ||
          loan.departmentName(false).toLowerCase().contains(q) ||
          loan.departmentName(true).toLowerCase().contains(q) ||
          loan.transactionReference.toLowerCase().contains(q) ||
          loan.repaymentMethod.toLowerCase().contains(q) ||
          loan.requesterReason.toLowerCase().contains(q)) {
        return true;
      }
      return _matchesAmount(loan.requestedAmount, q, parsedNum) ||
          _matchesAmount(loan.approverFilledAmount, q, parsedNum) ||
          _matchesAmount(loan.disbursedAmount, q, parsedNum) ||
          _matchesAmount(loan.effectiveMonthlyDeduction, q, parsedNum) ||
          _matchesAmount(loan.requesterMonthlyDeductionAmount, q, parsedNum) ||
          _matchesAmount(
            loan.approverFilledMonthlyDeductionAmount,
            q,
            parsedNum,
          );
    }).toList();
  }

  Widget _buildLoanListView(List<LoanItem> items, {required String mode}) {
    final searched = _filterLoansBySearch(items);
    final visibleItems = _statusFilter == 'list'
        ? searched
        : _statusFilter == 'consent_pending'
        ? searched
              .where(
                (l) =>
                    l.status.toLowerCase().trim() == 'partial_approved' &&
                    l.employeeConsentStatus.toLowerCase().trim() == 'pending',
              )
              .toList()
        : _statusFilter == 'partial_approved'
        ? searched
              .where(
                (l) =>
                    l.status.toLowerCase().trim() == 'partial_approved' &&
                    l.employeeConsentStatus.toLowerCase().trim() == 'accepted',
              )
              .toList()
        : searched
              .where((l) => l.status.toLowerCase().trim() == _statusFilter)
              .toList();
    if (visibleItems.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: EmporaTheme.bgCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: EmporaTheme.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: EmporaTheme.brandGradient,
                  shape: BoxShape.circle,
                  border: EmporaTheme.goldBorder,
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 32,
                  color: EmporaTheme.goldLight,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isAr ? 'لا توجد طلبات قروض حالياً' : 'No loan records found',
                textAlign: TextAlign.center,
                style: EmporaTheme.font(
                  isArabic: _isAr,
                  isHeading: true,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: EmporaTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _isAr
                    ? 'اضغط على "طلب قرض" لتقديم طلب جديد'
                    : 'Tap "Apply Loan" below to submit a new request',
                textAlign: TextAlign.center,
                style: EmporaTheme.font(
                  isArabic: _isAr,
                  fontSize: 12.5,
                  color: EmporaTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadAll(silent: true),
      color: EmporaTheme.goldPrimary,
      backgroundColor: EmporaTheme.navyMidnight,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        itemCount: visibleItems.length,
        itemBuilder: (context, idx) =>
            _buildLoanCard(visibleItems[idx], mode: mode),
      ),
    );
  }

  _LoanTypeVisual _loanTypeVisual(String rawType) {
    final t = rawType.trim().toLowerCase();
    if (t.contains('medical') || t.contains('health') || t.contains('طب')) {
      return const _LoanTypeVisual(
        icon: Icons.medical_services_rounded,
        colors: [Color(0xFFBE123C), Color(0xFFE11D48)],
        tint: Color(0xFFFDA4AF),
      );
    }
    if (t.contains('emergency') || t.contains('طار')) {
      return const _LoanTypeVisual(
        icon: Icons.emergency_rounded,
        colors: [Color(0xFFB45309), Color(0xFFD97706)],
        tint: Color(0xFFFDE68A),
      );
    }
    if (t.contains('education') || t.contains('study') || t.contains('تعليم')) {
      return const _LoanTypeVisual(
        icon: Icons.school_rounded,
        colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
        tint: Color(0xFFC7D2FE),
      );
    }
    if (t.contains('housing') || t.contains('home') || t.contains('سكن')) {
      return const _LoanTypeVisual(
        icon: Icons.home_work_rounded,
        colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
        tint: Color(0xFF99F6E4),
      );
    }
    if (t.contains('car') || t.contains('vehicle') || t.contains('سيار')) {
      return const _LoanTypeVisual(
        icon: Icons.directions_car_rounded,
        colors: [Color(0xFF0369A1), Color(0xFF0284C7)],
        tint: Color(0xFFBAE6FD),
      );
    }
    if (t.contains('travel') || t.contains('سفر')) {
      return const _LoanTypeVisual(
        icon: Icons.flight_takeoff_rounded,
        colors: [Color(0xFF6D28D9), Color(0xFF8B5CF6)],
        tint: Color(0xFFDDD6FE),
      );
    }
    return const _LoanTypeVisual(
      icon: Icons.account_balance_wallet_rounded,
      colors: [EmporaTheme.navyMidnight, EmporaTheme.navySapphire],
      tint: EmporaTheme.goldLight,
    );
  }

  Widget _buildLoanCard(LoanItem loan, {required String mode}) {
    final statusColor = _statusColor(loan.status);
    final empName = loan.employeeName(_isAr);
    final typeVisual = _loanTypeVisual(loan.loanType);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: EmporaTheme.bgCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: loan.needsEmployeeConsent
              ? EmporaTheme.goldPrimary.withValues(alpha: 0.70)
              : EmporaTheme.borderSubtle,
          width: loan.needsEmployeeConsent ? 1.4 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openLoanDetailSheet(loan, mode: mode),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                        colors: typeVisual.colors,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: typeVisual.colors.first.withValues(
                            alpha: 0.28,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(typeVisual.icon, color: Colors.white, size: 21),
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
                                loan.loanType,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: EmporaTheme.font(
                                  isArabic: _isAr,
                                  isHeading: true,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: EmporaTheme.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.11),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.28),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _statusLabel(loan.status),
                                    style: EmporaTheme.font(
                                      isArabic: _isAr,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: statusColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (empName.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            '$empName${loan.departmentName(_isAr).isNotEmpty ? ' • ${loan.departmentName(_isAr)}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EmporaTheme.font(
                              isArabic: _isAr,
                              fontSize: 12,
                              color: EmporaTheme.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _metricChip(
                    _isAr ? 'المبلغ المطلوب' : 'Requested',
                    _fmtMoney(loan.requestedAmount, loan.currency),
                  ),
                  const SizedBox(width: 8),
                  _metricChip(
                    _isAr ? 'المعتمد' : 'Approved',
                    loan.approverFilledAmount != null
                        ? _fmtMoney(loan.approverFilledAmount, loan.currency)
                        : '—',
                  ),
                  const SizedBox(width: 8),
                  _metricChip(
                    _isAr ? 'القسط الشهري' : 'Monthly',
                    _fmtMoney(loan.effectiveMonthlyDeduction, loan.currency),
                    highlight: true,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: EmporaTheme.borderSubtle),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: EmporaTheme.navyMidnight.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${loan.effectiveMonths} ${_isAr ? 'أشهر' : 'mo'} • ${loan.repaymentMethod}',
                      style: EmporaTheme.font(
                        isArabic: _isAr,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: EmporaTheme.navyRoyal,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 12.5,
                    color: EmporaTheme.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _fmtDate(loan.createdAt),
                    style: EmporaTheme.font(
                      isArabic: false,
                      isNumber: true,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: EmporaTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: EmporaTheme.navyMidnight.withValues(alpha: 0.06),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isAr
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 15,
                      color: EmporaTheme.navyMidnight,
                    ),
                  ),
                ],
              ),
              if (loan.needsEmployeeConsent) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: EmporaTheme.goldPrimary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.notification_important_rounded,
                        size: 17,
                        color: EmporaTheme.goldDark,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isAr
                              ? 'مطلوب موافقتك على التعديل الجزئي للقرض — اضغط للمراجعة'
                              : 'Action Required: Review & accept/reject revised loan terms',
                          style: EmporaTheme.font(
                            isArabic: _isAr,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: EmporaTheme.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricChip(String label, String value, {bool highlight = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: highlight
              ? EmporaTheme.navyMidnight.withValues(alpha: 0.05)
              : EmporaTheme.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlight
                ? EmporaTheme.goldPrimary.withValues(alpha: 0.35)
                : EmporaTheme.borderSubtle,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmporaTheme.font(
                isArabic: _isAr,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: EmporaTheme.textMuted,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmporaTheme.font(
                isArabic: false,
                isNumber: true,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: highlight
                    ? EmporaTheme.navyMidnight
                    : EmporaTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRepaymentTab() {
    final filteredReps = _filterRepayments(_repayments);
    return RefreshIndicator(
      onRefresh: () => _loadAll(silent: true),
      color: EmporaTheme.goldPrimary,
      backgroundColor: EmporaTheme.navyMidnight,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 92),
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: EmporaTheme.buttonGradient,
              borderRadius: BorderRadius.circular(16),
              border: EmporaTheme.goldBorder,
              boxShadow: [
                BoxShadow(
                  color: EmporaTheme.navyDeep.withValues(alpha: 0.20),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: _openManualRepaymentSheet,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(
                Icons.add_card_rounded,
                color: EmporaTheme.goldLight,
              ),
              label: Text(
                _isAr ? 'تسجيل سداد يدوي' : 'Record Manual Repayment',
                style: EmporaTheme.font(
                  isArabic: _isAr,
                  isHeading: true,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (filteredReps.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                color: EmporaTheme.bgCard,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: EmporaTheme.borderSubtle),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: EmporaTheme.navyMidnight.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.receipt_long_rounded,
                      size: 30,
                      color: EmporaTheme.navyMidnight,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isAr
                        ? 'لا توجد عمليات سداد مسجلة'
                        : 'No manual repayment records yet',
                    style: EmporaTheme.font(
                      isArabic: _isAr,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: EmporaTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            ...filteredReps.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: EmporaTheme.bgCard,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: EmporaTheme.borderSubtle),
                  boxShadow: [
                    BoxShadow(
                      color: EmporaTheme.navyDeep.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: EmporaTheme.brandGradient,
                        borderRadius: BorderRadius.circular(13),
                        border: EmporaTheme.goldBorder,
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: EmporaTheme.goldLight,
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
                              Expanded(
                                child: Text(
                                  _fmtMoney(r.amount, r.currency),
                                  style: EmporaTheme.font(
                                    isArabic: false,
                                    isNumber: true,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: EmporaTheme.textPrimary,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: EmporaTheme.goldPrimary.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  r.paymentMode,
                                  style: EmporaTheme.font(
                                    isArabic: _isAr,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: EmporaTheme.goldDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (r.employeeName(_isAr).isNotEmpty)
                                r.employeeName(_isAr),
                              if (r.loanType.isNotEmpty) r.loanType,
                              if (r.outstandingBalance != null)
                                '${_isAr ? 'المتبقي' : 'Balance'}: ${_fmtMoney(r.outstandingBalance, r.currency)}',
                            ].join(' • '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: EmporaTheme.font(
                              isArabic: _isAr,
                              fontSize: 12,
                              color: EmporaTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _fmtDate(r.paymentDate),
                            style: EmporaTheme.font(
                              isArabic: false,
                              isNumber: true,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: EmporaTheme.textMuted,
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
    );
  }

  // ── 1. Apply Loan Bottom Sheet (Empora Executive Design) ─────────────────
  Widget _applyFieldLabel(String label, {bool isRequired = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmporaTheme.font(
                isArabic: _isAr,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: EmporaTheme.textSecondary,
              ),
            ),
          ),
          if (isRequired)
            const Text(
              ' *',
              style: TextStyle(
                color: EmporaTheme.errorRose,
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _applyInputDecoration({
    String? hint,
    IconData? prefixIcon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: EmporaTheme.font(
        isArabic: _isAr,
        fontSize: 13,
        color: EmporaTheme.textMuted.withValues(alpha: 0.78),
      ),
      prefixIcon: prefixIcon != null
          ? Padding(
              padding: const EdgeInsetsDirectional.only(start: 10, end: 8),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: EmporaTheme.navyMidnight.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  prefixIcon,
                  size: 17,
                  color: EmporaTheme.navyMidnight,
                ),
              ),
            )
          : null,
      prefixIconConstraints: prefixIcon != null
          ? const BoxConstraints(minWidth: 46, minHeight: 38)
          : null,
      suffixIcon: suffix,
      filled: true,
      fillColor: EmporaTheme.bgInput,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.borderSubtle),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.borderSubtle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: EmporaTheme.navyMidnight,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.errorRose),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: EmporaTheme.errorRose, width: 1.5),
      ),
    );
  }

  Widget _applySelectorTile({
    required String label,
    required String valueText,
    required IconData icon,
    bool isRequired = false,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _applyFieldLabel(label, isRequired: isRequired),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: EmporaTheme.bgInput,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: EmporaTheme.borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: EmporaTheme.navyMidnight.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: EmporaTheme.navyMidnight),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    valueText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EmporaTheme.font(
                      isArabic: _isAr,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: EmporaTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: EmporaTheme.goldPrimary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: EmporaTheme.goldDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<String?> _openLoanOptionPicker({
    required BuildContext sheetContext,
    required String title,
    required IconData icon,
    required List<LoanFieldOption> options,
    required String selectedValue,
  }) {
    return showModalBottomSheet<String>(
      context: sheetContext,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (pickerCtx) {
        return Directionality(
          textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(pickerCtx).size.height * 0.60,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                  decoration: const BoxDecoration(
                    gradient: EmporaTheme.liquidHeroGradient,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: EmporaTheme.goldLight.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(11),
                              border: EmporaTheme.goldBorder,
                            ),
                            child: Icon(
                              icon,
                              size: 18,
                              color: EmporaTheme.goldLight,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              title,
                              style: EmporaTheme.font(
                                isArabic: _isAr,
                                isHeading: true,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(pickerCtx),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                    itemCount: options.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final opt = options[idx];
                      final isSelected = opt.nameEnglish == selectedValue;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(pickerCtx, opt.nameEnglish),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? EmporaTheme.navyMidnight.withValues(
                                    alpha: 0.06,
                                  )
                                : EmporaTheme.bgSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? EmporaTheme.goldPrimary
                                  : EmporaTheme.borderSubtle,
                              width: isSelected ? 1.4 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  opt.label(_isAr),
                                  style: EmporaTheme.font(
                                    isArabic: _isAr,
                                    fontSize: 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? EmporaTheme.navyMidnight
                                        : EmporaTheme.textPrimary,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    gradient: EmporaTheme.brandGradient,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: EmporaTheme.goldLight,
                                  ),
                                )
                              else
                                Icon(
                                  Icons.radio_button_unchecked_rounded,
                                  size: 19,
                                  color: EmporaTheme.textMuted.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _applySectionCard({
    required String title,
    required IconData icon,
    required Color accent,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EmporaTheme.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EmporaTheme.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: EmporaTheme.navyDeep.withValues(alpha: 0.05),
            blurRadius: 14,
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
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: accent.withValues(alpha: 0.24)),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: _isAr,
                    isHeading: true,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: EmporaTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _applyHeroMetric({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EmporaTheme.font(
              isArabic: _isAr,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EmporaTheme.font(
              isArabic: false,
              isNumber: true,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openApplyLoanSheet() async {
    final formKey = GlobalKey<FormState>();
    LoanConfig activeCfg = _config;
    LoanRequestEmployee? emp = activeCfg.employee;
    List<LoanFieldOption> types = activeCfg.loanTypes;
    List<LoanFieldOption> methods = activeCfg.repaymentMethods;
    String selectedType = types.isNotEmpty ? types.first.nameEnglish : '';
    String selectedMethod = methods.isNotEmpty ? methods.first.nameEnglish : '';

    final amountCtrl = TextEditingController();
    final monthsCtrl = TextEditingController(text: '6');
    final monthlyCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final bankAccCtrl = TextEditingController(text: emp?.accountNumber ?? '');
    final bankBranchCtrl = TextEditingController(text: emp?.bankName ?? '');
    final ibanCtrl = TextEditingController(text: emp?.iban ?? '');

    DateTime firstDeductionDate = DateTime(
      DateTime.now().year,
      DateTime.now().month + 1,
      1,
    );
    final List<LoanAttachment> uploadedFiles = [];
    bool submitting = false;
    bool uploadingFile = false;
    bool loadingInit = true;
    bool triggeredInit = false;

    void recalcMonthly() {
      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
      final m = int.tryParse(monthsCtrl.text.trim()) ?? 0;
      if (amt > 0 && m > 0) {
        monthlyCtrl.text = (amt / m).toStringAsFixed(2);
      } else {
        monthlyCtrl.text = '';
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          if (!triggeredInit) {
            triggeredInit = true;
            _loanService
                .fetchLoanConfig()
                .then((freshCfg) {
                  if (mounted) {
                    setState(() => _config = freshCfg);
                  }
                  if (!ctx.mounted) return;
                  setModalState(() {
                    activeCfg = freshCfg;
                    emp = freshCfg.employee;
                    types = freshCfg.loanTypes;
                    methods = freshCfg.repaymentMethods;
                    if (types.isNotEmpty &&
                        !types.any((t) => t.nameEnglish == selectedType)) {
                      selectedType = types.first.nameEnglish;
                    } else if (types.isEmpty) {
                      selectedType = '';
                    }
                    if (methods.isNotEmpty &&
                        !methods.any((m) => m.nameEnglish == selectedMethod)) {
                      selectedMethod = methods.first.nameEnglish;
                    } else if (methods.isEmpty) {
                      selectedMethod = '';
                    }
                    if (bankAccCtrl.text.trim().isEmpty &&
                        (emp?.accountNumber.isNotEmpty ?? false)) {
                      bankAccCtrl.text = emp!.accountNumber;
                    }
                    if (bankBranchCtrl.text.trim().isEmpty &&
                        (emp?.bankName.isNotEmpty ?? false)) {
                      bankBranchCtrl.text = emp!.bankName;
                    }
                    if (ibanCtrl.text.trim().isEmpty &&
                        (emp?.iban.isNotEmpty ?? false)) {
                      ibanCtrl.text = emp!.iban;
                    }
                    final minM =
                        freshCfg.requestScreen
                            ?.field('numberOfInstallments')
                            ?.minMonths ??
                        1;
                    final maxM =
                        freshCfg.requestScreen
                            ?.field('numberOfInstallments')
                            ?.maxMonths ??
                        36;
                    final curM = int.tryParse(monthsCtrl.text.trim()) ?? 6;
                    if (curM < minM || curM > maxM) {
                      monthsCtrl.text = '${curM.clamp(minM, maxM)}';
                      recalcMonthly();
                    }
                    loadingInit = false;
                  });
                })
                .catchError((_) {
                  if (ctx.mounted) {
                    setModalState(() => loadingInit = false);
                  }
                });
          }

          final reqCfg = activeCfg.requestScreen;
          String fieldLabel(String key, String fallbackEn, String fallbackAr) {
            if (_isAr) return fallbackAr;
            final cfgLabel = reqCfg?.field(key)?.label.trim() ?? '';
            return cfgLabel.isNotEmpty ? cfgLabel : fallbackEn;
          }

          final minMonths =
              reqCfg?.field('numberOfInstallments')?.minMonths ?? 1;
          final maxMonths =
              reqCfg?.field('numberOfInstallments')?.maxMonths ?? 36;
          final quickMonths = [
            3,
            6,
            12,
            18,
            24,
          ].where((m) => m >= minMonths && m <= maxMonths).toList();

          final parsedAmt = double.tryParse(amountCtrl.text.trim()) ?? 0;
          final parsedMonths = int.tryParse(monthsCtrl.text.trim()) ?? 0;
          final parsedMonthly =
              double.tryParse(monthlyCtrl.text.trim()) ??
              (parsedAmt > 0 && parsedMonths > 0
                  ? parsedAmt / parsedMonths
                  : 0);

          final showEmpSection =
              (reqCfg?.isVisible('employeeName') ?? true) && emp != null;
          final empLocked = reqCfg?.field('employeeName')?.locked ?? true;

          final showLoanType = reqCfg?.isVisible('loanType') ?? true;
          final reqLoanType =
              reqCfg?.isRequired('loanType', fallback: true) ?? true;
          final showRequestedAmount =
              reqCfg?.isVisible('requestedAmount') ?? true;
          final reqRequestedAmount =
              reqCfg?.isRequired('requestedAmount', fallback: true) ?? true;
          final showInstallments =
              reqCfg?.isVisible('numberOfInstallments') ?? true;
          final reqInstallments =
              reqCfg?.isRequired('numberOfInstallments', fallback: true) ??
              true;
          final showMonthlyDeduction =
              reqCfg?.isVisible('requesterMonthlyDeductionAmount') ?? true;
          final reqMonthlyDeduction =
              reqCfg?.isRequired('requesterMonthlyDeductionAmount') ?? false;
          final showLoanDetailsSection =
              showLoanType ||
              showRequestedAmount ||
              showInstallments ||
              showMonthlyDeduction;

          final showRepaymentMethod =
              reqCfg?.isVisible('repaymentMethod') ?? true;
          final reqRepaymentMethod =
              reqCfg?.isRequired('repaymentMethod', fallback: true) ?? true;
          final showFirstDeduction =
              reqCfg?.isVisible('requesterFirstDeductionMonth') ?? true;
          final reqFirstDeduction =
              reqCfg?.isRequired('requesterFirstDeductionMonth') ?? false;
          final showScheduleSection = showRepaymentMethod || showFirstDeduction;

          final showBankSection =
              (reqCfg?.isVisible('bankAccountNumber') ?? true) ||
              (reqCfg?.isVisible('bankBranch') ?? true) ||
              (reqCfg?.isVisible('requesterIBAN') ?? true);
          final showReason = reqCfg?.isVisible('requesterReason') ?? true;
          final reqReason = reqCfg?.isRequired('requesterReason') ?? false;
          final showAttachment =
              reqCfg?.isVisible('requesterAttachment') ?? true;
          final reqAttachment =
              reqCfg?.isRequired('requesterAttachment') ?? false;
          final showPurposeSection = showReason || showAttachment;

          return Directionality(
            textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
            child: DraggableScrollableSheet(
              initialChildSize: 0.90,
              minChildSize: 0.60,
              maxChildSize: 0.96,
              builder: (ctx, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: EmporaTheme.bgSurface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    children: [
                      // ── Executive Midnight Navy & Liquid Gold Header ──
                      Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(30),
                          ),
                          gradient: EmporaTheme.liquidHeroGradient,
                          boxShadow: [
                            BoxShadow(
                              color: EmporaTheme.navyDeep.withValues(
                                alpha: 0.28,
                              ),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: -36,
                              right: _isAr ? null : -28,
                              left: _isAr ? -28 : null,
                              child: Container(
                                width: 150,
                                height: 150,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      EmporaTheme.goldPrimary.withValues(
                                        alpha: 0.24,
                                      ),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                height: 2,
                                decoration: const BoxDecoration(
                                  gradient: EmporaTheme.goldGradient,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                12,
                                20,
                                18,
                              ),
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
                                              color: EmporaTheme.goldLight
                                                  .withValues(alpha: 0.45),
                                              borderRadius:
                                                  BorderRadius.circular(4),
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
                                              alpha: 0.12,
                                            ),
                                            border: Border.all(
                                              color: EmporaTheme.goldPrimary
                                                  .withValues(alpha: 0.40),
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
                                  Row(
                                    children: [
                                      Container(
                                        width: 50,
                                        height: 50,
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.10,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: EmporaTheme.goldBorder,
                                        ),
                                        child: const Icon(
                                          Icons.account_balance_wallet_rounded,
                                          color: EmporaTheme.goldLight,
                                          size: 25,
                                        ),
                                      ),
                                      const SizedBox(width: 13),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _isAr
                                                  ? 'تقديم طلب قرض جديد'
                                                  : 'Apply for New Loan',
                                              style: EmporaTheme.font(
                                                isArabic: _isAr,
                                                isHeading: true,
                                                fontSize: 18.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              _isAr
                                                  ? 'أكمل تفاصيل القرض وجدول الاستقطاع الشهري'
                                                  : 'Configure loan amount, schedule & details',
                                              style: EmporaTheme.font(
                                                isArabic: _isAr,
                                                fontSize: 12,
                                                color: EmporaTheme.goldLight
                                                    .withValues(alpha: 0.88),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  // Live Repayment Preview Bar
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.08,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: EmporaTheme.goldPrimary
                                            .withValues(alpha: 0.38),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        _applyHeroMetric(
                                          label: _isAr
                                              ? 'المبلغ المطلوب'
                                              : 'Requested',
                                          value: parsedAmt > 0
                                              ? _fmtMoney(parsedAmt)
                                              : '0 ${_config.currency}',
                                          valueColor: Colors.white,
                                        ),
                                        Container(
                                          width: 1,
                                          height: 24,
                                          color: EmporaTheme.goldPrimary
                                              .withValues(alpha: 0.25),
                                        ),
                                        _applyHeroMetric(
                                          label: _isAr ? 'الأقساط' : 'Tenure',
                                          value: parsedMonths > 0
                                              ? (_isAr
                                                    ? '$parsedMonths شهر'
                                                    : '$parsedMonths mo')
                                              : '—',
                                          valueColor: const Color(0xFF93C5FD),
                                        ),
                                        Container(
                                          width: 1,
                                          height: 24,
                                          color: EmporaTheme.goldPrimary
                                              .withValues(alpha: 0.25),
                                        ),
                                        _applyHeroMetric(
                                          label: _isAr
                                              ? 'الاستقطاع / شهر'
                                              : 'Monthly',
                                          value: parsedMonthly > 0
                                              ? _fmtMoney(parsedMonthly)
                                              : '—',
                                          valueColor: EmporaTheme.goldLight,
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

                      // ── Form Body ──
                      if (loadingInit)
                        const LinearProgressIndicator(
                          minHeight: 2.5,
                          color: EmporaTheme.goldPrimary,
                          backgroundColor: Colors.transparent,
                        ),
                      Expanded(
                        child: Form(
                          key: formKey,
                          child: ListView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            children: [
                              if (showEmpSection) ...[
                                _applySectionCard(
                                  title: _isAr
                                      ? 'بيانات الموظف'
                                      : 'Employee Details',
                                  icon: Icons.badge_outlined,
                                  accent: EmporaTheme.navyMidnight,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: EmporaTheme.bgInput,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: EmporaTheme.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              gradient:
                                                  EmporaTheme.brandGradient,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: EmporaTheme.goldBorder,
                                            ),
                                            child: const Icon(
                                              Icons.person_rounded,
                                              color: EmporaTheme.goldLight,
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
                                                  emp!
                                                          .displayName(_isAr)
                                                          .isEmpty
                                                      ? '—'
                                                      : emp!.displayName(_isAr),
                                                  style: EmporaTheme.font(
                                                    isArabic: _isAr,
                                                    isHeading: true,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        EmporaTheme.textPrimary,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  [
                                                    if (emp!
                                                        .employeeNumber
                                                        .isNotEmpty)
                                                      emp!.employeeNumber,
                                                    if (emp!
                                                        .departmentName(_isAr)
                                                        .isNotEmpty)
                                                      emp!.departmentName(
                                                        _isAr,
                                                      ),
                                                  ].join(' • '),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: EmporaTheme.font(
                                                    isArabic: _isAr,
                                                    fontSize: 11.5,
                                                    color:
                                                        EmporaTheme.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (empLocked)
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: EmporaTheme.goldPrimary
                                                    .withValues(alpha: 0.14),
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                              child: const Icon(
                                                Icons.lock_outline_rounded,
                                                size: 15,
                                                color: EmporaTheme.goldDark,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                              ],

                              if (showLoanDetailsSection) ...[
                                // Section 1: Loan Details
                                _applySectionCard(
                                  title: _isAr
                                      ? 'تفاصيل القرض'
                                      : 'Loan Details',
                                  icon: Icons.request_quote_rounded,
                                  accent: EmporaTheme.navyMidnight,
                                  children: [
                                    if (showLoanType) ...[
                                      _applySelectorTile(
                                        label: fieldLabel(
                                          'loanType',
                                          'Loan Type',
                                          'نوع القرض',
                                        ),
                                        valueText: types.isEmpty
                                            ? (loadingInit
                                                  ? (_isAr
                                                        ? 'جاري التحميل...'
                                                        : 'Loading...')
                                                  : (_isAr
                                                        ? 'لا توجد خيارات متاحة'
                                                        : 'No options available'))
                                            : types
                                                  .firstWhere(
                                                    (t) =>
                                                        t.nameEnglish ==
                                                        selectedType,
                                                    orElse: () => types.first,
                                                  )
                                                  .label(_isAr),
                                        icon: Icons.category_rounded,
                                        isRequired: reqLoanType,
                                        onTap: () async {
                                          if (types.isEmpty) return;
                                          final chosen =
                                              await _openLoanOptionPicker(
                                                sheetContext: ctx,
                                                title: _isAr
                                                    ? 'اختر نوع القرض'
                                                    : 'Select Loan Type',
                                                icon: Icons.category_rounded,
                                                options: types,
                                                selectedValue: selectedType,
                                              );
                                          if (chosen != null) {
                                            setModalState(
                                              () => selectedType = chosen,
                                            );
                                          }
                                        },
                                      ),
                                      if (showRequestedAmount ||
                                          showInstallments ||
                                          showMonthlyDeduction)
                                        const SizedBox(height: 14),
                                    ],
                                    if (showRequestedAmount) ...[
                                      _applyFieldLabel(
                                        '${fieldLabel('requestedAmount', 'Requested Amount', 'المبلغ المطلوب')} (${activeCfg.currency})',
                                        isRequired: reqRequestedAmount,
                                      ),
                                      TextFormField(
                                        controller: amountCtrl,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        style: EmporaTheme.font(
                                          isArabic: false,
                                          isNumber: true,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                        onChanged: (_) =>
                                            setModalState(recalcMonthly),
                                        decoration: _applyInputDecoration(
                                          hint: _isAr
                                              ? 'مثال: 10000'
                                              : 'e.g. 10000',
                                          prefixIcon: Icons.payments_rounded,
                                          suffix: Container(
                                            margin: const EdgeInsets.all(7),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: EmporaTheme.goldPrimary
                                                  .withValues(alpha: 0.14),
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              border: Border.all(
                                                color: EmporaTheme.goldPrimary
                                                    .withValues(alpha: 0.35),
                                              ),
                                            ),
                                            child: Text(
                                              activeCfg.currency,
                                              style: EmporaTheme.font(
                                                isArabic: false,
                                                isNumber: true,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: EmporaTheme.goldDark,
                                              ),
                                            ),
                                          ),
                                        ),
                                        validator: (v) {
                                          if (!reqRequestedAmount &&
                                              (v ?? '').trim().isEmpty) {
                                            return null;
                                          }
                                          final val = double.tryParse(
                                            (v ?? '').trim(),
                                          );
                                          if (val == null || val <= 0) {
                                            return _isAr
                                                ? 'أدخل مبلغاً صحيحاً'
                                                : 'Enter valid amount';
                                          }
                                          return null;
                                        },
                                      ),
                                      if (showInstallments ||
                                          showMonthlyDeduction)
                                        const SizedBox(height: 14),
                                    ],
                                    if (showInstallments ||
                                        showMonthlyDeduction) ...[
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (showInstallments)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  _applyFieldLabel(
                                                    _isAr
                                                        ? 'الأقساط ($minMonths-$maxMonths)'
                                                        : 'Installments ($minMonths-$maxMonths)',
                                                    isRequired: reqInstallments,
                                                  ),
                                                  TextFormField(
                                                    controller: monthsCtrl,
                                                    autovalidateMode:
                                                        AutovalidateMode
                                                            .onUserInteraction,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    style: EmporaTheme.font(
                                                      isArabic: false,
                                                      isNumber: true,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: EmporaTheme
                                                          .textPrimary,
                                                    ),
                                                    onChanged: (_) =>
                                                        setModalState(
                                                          recalcMonthly,
                                                        ),
                                                    decoration:
                                                        _applyInputDecoration(
                                                          hint: '6',
                                                          prefixIcon: Icons
                                                              .calendar_view_month_rounded,
                                                        ),
                                                    validator: (v) {
                                                      if (!reqInstallments &&
                                                          (v ?? '')
                                                              .trim()
                                                              .isEmpty) {
                                                        return null;
                                                      }
                                                      final m = int.tryParse(
                                                        (v ?? '').trim(),
                                                      );
                                                      if (m == null ||
                                                          m < minMonths ||
                                                          m > maxMonths) {
                                                        return '$minMonths - $maxMonths';
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                          if (showInstallments &&
                                              showMonthlyDeduction)
                                            const SizedBox(width: 10),
                                          if (showMonthlyDeduction)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  _applyFieldLabel(
                                                    _isAr
                                                        ? 'الاستقطاع الشهري'
                                                        : 'Monthly Deduction',
                                                    isRequired:
                                                        reqMonthlyDeduction,
                                                  ),
                                                  TextFormField(
                                                    controller: monthlyCtrl,
                                                    keyboardType:
                                                        const TextInputType.numberWithOptions(
                                                          decimal: true,
                                                        ),
                                                    style: EmporaTheme.font(
                                                      isArabic: false,
                                                      isNumber: true,
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: EmporaTheme
                                                          .navyMidnight,
                                                    ),
                                                    onChanged: (_) =>
                                                        setModalState(() {}),
                                                    decoration:
                                                        _applyInputDecoration(
                                                          hint: '0.00',
                                                          prefixIcon: Icons
                                                              .trending_down_rounded,
                                                        ),
                                                    validator: (v) {
                                                      if (reqMonthlyDeduction &&
                                                          (v ?? '')
                                                              .trim()
                                                              .isEmpty) {
                                                        return _isAr
                                                            ? 'حقل مطلوب'
                                                            : 'Required field';
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    if (showInstallments &&
                                        quickMonths.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: quickMonths.map((m) {
                                          final isSelected = parsedMonths == m;
                                          return GestureDetector(
                                            onTap: () {
                                              setModalState(() {
                                                monthsCtrl.text = '$m';
                                                recalcMonthly();
                                              });
                                            },
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 160,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 11,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                gradient: isSelected
                                                    ? EmporaTheme.brandGradient
                                                    : null,
                                                color: isSelected
                                                    ? null
                                                    : EmporaTheme.bgSurface,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: isSelected
                                                    ? EmporaTheme.goldBorder
                                                    : Border.all(
                                                        color: EmporaTheme
                                                            .borderSubtle,
                                                      ),
                                              ),
                                              child: Text(
                                                _isAr ? '$m أشهر' : '$m Months',
                                                style: EmporaTheme.font(
                                                  isArabic: _isAr,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: isSelected
                                                      ? EmporaTheme.goldLight
                                                      : EmporaTheme
                                                            .textSecondary,
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 14),
                              ],

                              if (showScheduleSection) ...[
                                // Section 2: Repayment Schedule
                                _applySectionCard(
                                  title: _isAr
                                      ? 'جدول السداد'
                                      : 'Repayment Schedule',
                                  icon: Icons.event_repeat_rounded,
                                  accent: EmporaTheme.goldDark,
                                  children: [
                                    if (showRepaymentMethod) ...[
                                      _applySelectorTile(
                                        label: fieldLabel(
                                          'repaymentMethod',
                                          'Repayment Method',
                                          'طريقة السداد',
                                        ),
                                        valueText: methods.isEmpty
                                            ? (loadingInit
                                                  ? (_isAr
                                                        ? 'جاري التحميل...'
                                                        : 'Loading...')
                                                  : (_isAr
                                                        ? 'لا توجد خيارات متاحة'
                                                        : 'No options available'))
                                            : methods
                                                  .firstWhere(
                                                    (m) =>
                                                        m.nameEnglish ==
                                                        selectedMethod,
                                                    orElse: () => methods.first,
                                                  )
                                                  .label(_isAr),
                                        icon: Icons.account_balance_rounded,
                                        isRequired: reqRepaymentMethod,
                                        onTap: () async {
                                          if (methods.isEmpty) return;
                                          final chosen =
                                              await _openLoanOptionPicker(
                                                sheetContext: ctx,
                                                title: _isAr
                                                    ? 'اختر طريقة السداد'
                                                    : 'Select Repayment Method',
                                                icon: Icons
                                                    .account_balance_rounded,
                                                options: methods,
                                                selectedValue: selectedMethod,
                                              );
                                          if (chosen != null) {
                                            setModalState(
                                              () => selectedMethod = chosen,
                                            );
                                          }
                                        },
                                      ),
                                      if (showFirstDeduction)
                                        const SizedBox(height: 14),
                                    ],
                                    if (showFirstDeduction) ...[
                                      _applyFieldLabel(
                                        _isAr
                                            ? 'شهر أول استقطاع'
                                            : 'First Deduction Month',
                                        isRequired: reqFirstDeduction,
                                      ),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () async {
                                          final picked = await showDatePicker(
                                            context: ctx,
                                            initialDate: firstDeductionDate,
                                            firstDate: DateTime.now(),
                                            lastDate: DateTime.now().add(
                                              const Duration(days: 730),
                                            ),
                                            builder: (context, child) {
                                              return Theme(
                                                data: Theme.of(context).copyWith(
                                                  colorScheme:
                                                      const ColorScheme.light(
                                                        primary: EmporaTheme
                                                            .navyMidnight,
                                                        onPrimary: Colors.white,
                                                        secondary: EmporaTheme
                                                            .goldPrimary,
                                                        surface: Colors.white,
                                                        onSurface: EmporaTheme
                                                            .textPrimary,
                                                      ),
                                                  datePickerTheme: DatePickerThemeData(
                                                    backgroundColor:
                                                        Colors.white,
                                                    headerBackgroundColor:
                                                        EmporaTheme
                                                            .navyMidnight,
                                                    headerForegroundColor:
                                                        Colors.white,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            24,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                child: child!,
                                              );
                                            },
                                          );
                                          if (picked != null) {
                                            setModalState(
                                              () => firstDeductionDate = picked,
                                            );
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: EmporaTheme.bgInput,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: EmporaTheme.borderSubtle,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color: EmporaTheme
                                                      .navyMidnight
                                                      .withValues(alpha: 0.07),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: const Icon(
                                                  Icons.calendar_month_rounded,
                                                  color:
                                                      EmporaTheme.navyMidnight,
                                                  size: 17,
                                                ),
                                              ),
                                              const SizedBox(width: 11),
                                              Expanded(
                                                child: Text(
                                                  DateFormat(
                                                    'dd MMM yyyy',
                                                  ).format(firstDeductionDate),
                                                  style: EmporaTheme.font(
                                                    isArabic: false,
                                                    isNumber: true,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        EmporaTheme.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: EmporaTheme.goldPrimary
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                ),
                                                child: Text(
                                                  _isAr ? 'تغيير' : 'Change',
                                                  style: EmporaTheme.font(
                                                    isArabic: _isAr,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: EmporaTheme.goldDark,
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
                              ],

                              // Section 3: Banking Details (conditional)
                              if (showBankSection) ...[
                                const SizedBox(height: 14),
                                _applySectionCard(
                                  title: _isAr
                                      ? 'البيانات البنكية'
                                      : 'Banking Details',
                                  icon: Icons.account_balance_outlined,
                                  accent: EmporaTheme.navySapphire,
                                  children: [
                                    if (reqCfg?.isVisible(
                                          'bankAccountNumber',
                                        ) ??
                                        true) ...[
                                      _applyFieldLabel(
                                        _isAr
                                            ? 'رقم الحساب البنكي'
                                            : 'Bank Account Number',
                                        isRequired:
                                            reqCfg?.isRequired(
                                              'bankAccountNumber',
                                            ) ??
                                            false,
                                      ),
                                      TextFormField(
                                        controller: bankAccCtrl,
                                        style: EmporaTheme.font(
                                          isArabic: false,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                        decoration: _applyInputDecoration(
                                          hint: _isAr
                                              ? 'أدخل رقم الحساب البنكي'
                                              : 'Enter bank account number',
                                          prefixIcon: Icons.numbers_rounded,
                                        ),
                                        validator: (v) {
                                          if ((reqCfg?.isRequired(
                                                    'bankAccountNumber',
                                                  ) ??
                                                  false) &&
                                              (v ?? '').trim().isEmpty) {
                                            return _isAr
                                                ? 'حقل مطلوب'
                                                : 'Required field';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 14),
                                    ],
                                    if (reqCfg?.isVisible('bankBranch') ??
                                        true) ...[
                                      _applyFieldLabel(
                                        _isAr ? 'فرع البنك' : 'Bank Branch',
                                        isRequired:
                                            reqCfg?.isRequired('bankBranch') ??
                                            false,
                                      ),
                                      TextFormField(
                                        controller: bankBranchCtrl,
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                        decoration: _applyInputDecoration(
                                          hint: _isAr
                                              ? 'أدخل اسم الفرع'
                                              : 'Enter bank branch name',
                                          prefixIcon:
                                              Icons.location_city_rounded,
                                        ),
                                        validator: (v) {
                                          if ((reqCfg?.isRequired(
                                                    'bankBranch',
                                                  ) ??
                                                  false) &&
                                              (v ?? '').trim().isEmpty) {
                                            return _isAr
                                                ? 'حقل مطلوب'
                                                : 'Required field';
                                          }
                                          return null;
                                        },
                                      ),
                                      if (reqCfg?.isVisible('requesterIBAN') ??
                                          true)
                                        const SizedBox(height: 14),
                                    ],
                                    if (reqCfg?.isVisible('requesterIBAN') ??
                                        true) ...[
                                      _applyFieldLabel(
                                        'IBAN',
                                        isRequired:
                                            reqCfg?.isRequired(
                                              'requesterIBAN',
                                            ) ??
                                            false,
                                      ),
                                      TextFormField(
                                        controller: ibanCtrl,
                                        style: EmporaTheme.font(
                                          isArabic: false,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                        decoration: _applyInputDecoration(
                                          hint: 'SA00 0000 0000 0000 0000 0000',
                                          prefixIcon: Icons.credit_card_rounded,
                                        ),
                                        validator: (v) {
                                          if ((reqCfg?.isRequired(
                                                    'requesterIBAN',
                                                  ) ??
                                                  false) &&
                                              (v ?? '').trim().isEmpty) {
                                            return _isAr
                                                ? 'حقل مطلوب'
                                                : 'Required field';
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                              if (showPurposeSection) ...[
                                const SizedBox(height: 14),
                                // Section 4: Purpose & Attachments
                                _applySectionCard(
                                  title: _isAr
                                      ? 'السبب والمستندات الداعمة'
                                      : 'Purpose & Documents',
                                  icon: Icons.description_outlined,
                                  accent: EmporaTheme.navyMidnight,
                                  children: [
                                    if (showReason) ...[
                                      _applyFieldLabel(
                                        _isAr ? 'سبب القرض' : 'Loan Reason',
                                        isRequired: reqReason,
                                      ),
                                      TextFormField(
                                        controller: reasonCtrl,
                                        maxLines: 3,
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 13.5,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                        decoration: _applyInputDecoration(
                                          hint: _isAr
                                              ? 'اشرح سبب طلب القرض باختصار...'
                                              : 'Briefly explain the purpose of this loan...',
                                        ),
                                        validator: (v) {
                                          if (reqReason &&
                                              (v ?? '').trim().isEmpty) {
                                            return _isAr
                                                ? 'حقل مطلوب'
                                                : 'Required field';
                                          }
                                          return null;
                                        },
                                      ),
                                      if (showAttachment)
                                        const SizedBox(height: 12),
                                    ],
                                    if (showAttachment) ...[
                                      if (reqAttachment)
                                        _applyFieldLabel(
                                          _isAr ? 'المرفقات' : 'Attachment',
                                          isRequired: true,
                                        ),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: uploadingFile
                                            ? null
                                            : () async {
                                                final file =
                                                    await FilePicker.pickFile(
                                                      type: FileType.custom,
                                                      allowedExtensions: const [
                                                        'pdf',
                                                        'jpg',
                                                        'jpeg',
                                                        'png',
                                                        'webp',
                                                      ],
                                                    );
                                                final path = file?.path;
                                                if (path == null) return;
                                                final ext = path
                                                    .split('.')
                                                    .last
                                                    .toLowerCase();
                                                const allowedExts = {
                                                  'pdf',
                                                  'jpg',
                                                  'jpeg',
                                                  'png',
                                                  'webp',
                                                };
                                                if (!allowedExts.contains(
                                                  ext,
                                                )) {
                                                  if (mounted) {
                                                    LiquidAlert.error(
                                                      context,
                                                      message: _isAr
                                                          ? 'يُسمح فقط بملفات PDF و JPG و PNG و WEBP'
                                                          : 'Only PDF, JPG, PNG, and WEBP files are allowed',
                                                      isArabic: _isAr,
                                                    );
                                                  }
                                                  return;
                                                }
                                                final fileObj = File(path);
                                                final fileSize = await fileObj
                                                    .length();
                                                const maxBytes =
                                                    10 * 1024 * 1024;
                                                if (fileSize > maxBytes) {
                                                  if (mounted) {
                                                    LiquidAlert.error(
                                                      context,
                                                      message: _isAr
                                                          ? 'يجب ألا يتجاوز حجم الملف 10 ميجابايت'
                                                          : 'File size must not exceed 10 MB',
                                                      isArabic: _isAr,
                                                    );
                                                  }
                                                  return;
                                                }
                                                setModalState(
                                                  () => uploadingFile = true,
                                                );
                                                try {
                                                  final att = await _loanService
                                                      .uploadAttachment(
                                                        fileObj,
                                                      );
                                                  setModalState(() {
                                                    uploadedFiles
                                                      ..clear()
                                                      ..add(att);
                                                  });
                                                } catch (e) {
                                                  if (mounted) {
                                                    LiquidAlert.error(
                                                      context,
                                                      message: e.toString(),
                                                      isArabic: _isAr,
                                                    );
                                                  }
                                                } finally {
                                                  setModalState(
                                                    () => uploadingFile = false,
                                                  );
                                                }
                                              },
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: EmporaTheme.navyMidnight
                                                .withValues(alpha: 0.04),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: EmporaTheme.goldPrimary
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  9,
                                                ),
                                                decoration: BoxDecoration(
                                                  gradient:
                                                      EmporaTheme.brandGradient,
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                  border:
                                                      EmporaTheme.goldBorder,
                                                ),
                                                child: uploadingFile
                                                    ? const SizedBox(
                                                        width: 16,
                                                        height: 16,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color: EmporaTheme
                                                                  .goldLight,
                                                            ),
                                                      )
                                                    : const Icon(
                                                        Icons
                                                            .upload_file_rounded,
                                                        color: EmporaTheme
                                                            .goldLight,
                                                        size: 18,
                                                      ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      uploadingFile
                                                          ? (_isAr
                                                                ? 'جاري رفع المستند...'
                                                                : 'Uploading document...')
                                                          : uploadedFiles
                                                                .isNotEmpty
                                                          ? (_isAr
                                                                ? 'استبدال المستند المرفق'
                                                                : 'Replace Attached Document')
                                                          : (_isAr
                                                                ? 'إرفاق مستند داعم'
                                                                : 'Attach Supporting Document'),
                                                      style: EmporaTheme.font(
                                                        isArabic: _isAr,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: EmporaTheme
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      _isAr
                                                          ? 'ملف واحد فقط • PDF, JPG, PNG, WEBP (حد أقصى 10 MB)'
                                                          : '1 file only • PDF, JPG, PNG, WEBP (Max 10 MB)',
                                                      style: EmporaTheme.font(
                                                        isArabic: _isAr,
                                                        fontSize: 11.5,
                                                        color: EmporaTheme
                                                            .textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                uploadedFiles.isNotEmpty
                                                    ? Icons.swap_horiz_rounded
                                                    : Icons
                                                          .add_circle_outline_rounded,
                                                color: EmporaTheme.navyMidnight,
                                                size: 20,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (uploadedFiles.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: uploadedFiles.asMap().entries.map((
                                            entry,
                                          ) {
                                            final att = entry.value;
                                            return Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: EmporaTheme.bgSurface,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color:
                                                      EmporaTheme.borderSubtle,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons
                                                        .insert_drive_file_rounded,
                                                    size: 14,
                                                    color: EmporaTheme.goldDark,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                          maxWidth: 160,
                                                        ),
                                                    child: Text(
                                                      att.fileName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: EmporaTheme.font(
                                                        isArabic: false,
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: EmporaTheme
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  GestureDetector(
                                                    onTap: () => setModalState(
                                                      () => uploadedFiles
                                                          .removeAt(entry.key),
                                                    ),
                                                    child: const Icon(
                                                      Icons.close_rounded,
                                                      size: 15,
                                                      color:
                                                          EmporaTheme.textMuted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ],
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // ── Sticky Bottom Executive CTA Bar ──
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          12,
                          16,
                          MediaQuery.of(ctx).viewInsets.bottom + 16,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: const Border(
                            top: BorderSide(color: EmporaTheme.borderSubtle),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: EmporaTheme.navyDeep.withValues(
                                alpha: 0.08,
                              ),
                              blurRadius: 16,
                              offset: const Offset(0, -4),
                            ),
                          ],
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: submitting
                                  ? null
                                  : EmporaTheme.buttonGradient,
                              color: submitting
                                  ? EmporaTheme.navyMidnight.withValues(
                                      alpha: 0.55,
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(16),
                              border: EmporaTheme.goldBorder,
                              boxShadow: submitting
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: EmporaTheme.navyDeep.withValues(
                                          alpha: 0.24,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: ElevatedButton(
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      if (!formKey.currentState!.validate()) {
                                        return;
                                      }
                                      if ((showLoanType &&
                                              selectedType.trim().isEmpty) ||
                                          (showRepaymentMethod &&
                                              selectedMethod.trim().isEmpty)) {
                                        LiquidAlert.error(
                                          context,
                                          message: _isAr
                                              ? 'يرجى تحديد نوع القرض وطريقة السداد'
                                              : 'Please select loan type and repayment method',
                                          isArabic: _isAr,
                                        );
                                        return;
                                      }
                                      if (reqAttachment &&
                                          uploadedFiles.isEmpty) {
                                        LiquidAlert.error(
                                          context,
                                          message: _isAr
                                              ? 'يرجى إرفاق مستند داعم'
                                              : 'Please attach a supporting document',
                                          isArabic: _isAr,
                                        );
                                        return;
                                      }
                                      setModalState(() => submitting = true);
                                      try {
                                        final amt = double.parse(
                                          amountCtrl.text.trim(),
                                        );
                                        final months = int.parse(
                                          monthsCtrl.text.trim(),
                                        );
                                        final monthly =
                                            double.tryParse(
                                              monthlyCtrl.text.trim(),
                                            ) ??
                                            (amt / months);

                                        await _loanService.createLoanRequest(
                                          loanType: selectedType,
                                          requestedAmount: amt,
                                          numberOfInstallments: months,
                                          requesterMonthlyDeductionAmount:
                                              monthly,
                                          repaymentMethod: selectedMethod,
                                          requesterFirstDeductionMonth:
                                              DateFormat('yyyy-MM-dd')
                                                  .format(firstDeductionDate),
                                          requesterReason: reasonCtrl.text,
                                          bankAccountNumber: bankAccCtrl.text,
                                          bankBranch: bankBranchCtrl.text,
                                          requesterIBAN: ibanCtrl.text,
                                          attachments: uploadedFiles,
                                        );

                                        if (ctx.mounted) {
                                          Navigator.pop(ctx);
                                        }
                                        if (!mounted) return;
                                        AppUpdateBus.notify(HrUpdateType.all);
                                        LiquidAlert.success(
                                          context,
                                          message: _isAr
                                              ? 'تم إرسال طلب القرض بنجاح'
                                              : 'Loan request submitted successfully',
                                          isArabic: _isAr,
                                        );
                                        _loadAll(silent: true);
                                      } catch (e) {
                                        setModalState(() => submitting = false);
                                        if (mounted) {
                                          LiquidAlert.error(
                                            context,
                                            message: e.toString().replaceFirst(
                                              'AuthException: ',
                                              '',
                                            ),
                                            isArabic: _isAr,
                                          );
                                        }
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                disabledBackgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (submitting) ...[
                                    const SizedBox(
                                      width: 17,
                                      height: 17,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: EmporaTheme.goldLight,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ] else ...[
                                    const Icon(
                                      Icons.send_rounded,
                                      size: 18,
                                      color: EmporaTheme.goldLight,
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Text(
                                    submitting
                                        ? (_isAr
                                              ? 'جاري الإرسال...'
                                              : 'Submitting...')
                                        : (_isAr
                                              ? 'إرسال طلب القرض'
                                              : 'Submit Loan Request'),
                                    style: EmporaTheme.font(
                                      isArabic: _isAr,
                                      isHeading: true,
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
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // ── 2. Loan Detail + Consent / Approver / Disbursement Actions ────────────
  Future<void> _openLoanDetailSheet(
    LoanItem loan, {
    required String mode,
  }) async {
    final statusColor = _statusColor(loan.status);
    final typeVisual = _loanTypeVisual(loan.loanType);
    final empName = loan.employeeName(_isAr);
    final deptName = loan.departmentName(_isAr);
    final hasApprovalOrDisb =
        loan.approverFilledAmount != null ||
        loan.approverFilledDueMonth != null ||
        loan.approverFilledMonthlyDeductionAmount != null ||
        loan.partialApprovalReason.isNotEmpty ||
        loan.rejectionReason.isNotEmpty ||
        loan.disbursedAmount != null ||
        loan.transactionReference.isNotEmpty;

    final hasAction =
        loan.needsEmployeeConsent ||
        (mode == 'approver' && loan.status.toLowerCase() == 'pending') ||
        (mode == 'disbursement' && loan.isReadyForDisbursement);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.50,
          maxChildSize: 0.94,
          builder: (ctx, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: EmporaTheme.bgSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  // ── Executive Midnight Navy & Liquid Gold Header ──
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(30),
                      ),
                      gradient: EmporaTheme.liquidHeroGradient,
                      boxShadow: [
                        BoxShadow(
                          color: EmporaTheme.navyDeep.withValues(alpha: 0.28),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: -36,
                          right: _isAr ? null : -28,
                          left: _isAr ? -28 : null,
                          child: Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  EmporaTheme.goldPrimary.withValues(
                                    alpha: 0.24,
                                  ),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            height: 2,
                            decoration: const BoxDecoration(
                              gradient: EmporaTheme.goldGradient,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                                          color: EmporaTheme.goldLight
                                              .withValues(alpha: 0.45),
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
                                          alpha: 0.12,
                                        ),
                                        border: Border.all(
                                          color: EmporaTheme.goldPrimary
                                              .withValues(alpha: 0.40),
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
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: typeVisual.colors,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: typeVisual.tint.withValues(
                                          alpha: 0.65,
                                        ),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      typeVisual.icon,
                                      color: Colors.white,
                                      size: 25,
                                    ),
                                  ),
                                  const SizedBox(width: 13),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                loan.loanType,
                                                style: EmporaTheme.font(
                                                  isArabic: _isAr,
                                                  isHeading: true,
                                                  fontSize: 18.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white.withValues(
                                                  alpha: 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: EmporaTheme.goldPrimary
                                                      .withValues(alpha: 0.45),
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    width: 6.5,
                                                    height: 6.5,
                                                    decoration: BoxDecoration(
                                                      color: statusColor,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    _statusLabel(loan.status),
                                                    style: EmporaTheme.font(
                                                      isArabic: _isAr,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          empName.isNotEmpty
                                              ? '$empName${deptName.isNotEmpty ? ' • $deptName' : ''}'
                                              : _fmtDate(loan.createdAt),
                                          style: EmporaTheme.font(
                                            isArabic: _isAr,
                                            fontSize: 12,
                                            color: EmporaTheme.goldLight
                                                .withValues(alpha: 0.88),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: EmporaTheme.goldPrimary.withValues(
                                      alpha: 0.38,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    _applyHeroMetric(
                                      label: _isAr
                                          ? 'المبلغ المطلوب'
                                          : 'Requested',
                                      value: _fmtMoney(
                                        loan.requestedAmount,
                                        loan.currency,
                                      ),
                                      valueColor: Colors.white,
                                    ),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      color: EmporaTheme.goldPrimary.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                    _applyHeroMetric(
                                      label: _isAr ? 'المدة' : 'Tenure',
                                      value: _isAr
                                          ? '${loan.effectiveMonths} شهر'
                                          : '${loan.effectiveMonths} mo',
                                      valueColor: const Color(0xFF93C5FD),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      color: EmporaTheme.goldPrimary.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                    _applyHeroMetric(
                                      label: _isAr
                                          ? 'الاستقطاع / شهر'
                                          : 'Monthly',
                                      value: _fmtMoney(
                                        loan.effectiveMonthlyDeduction,
                                        loan.currency,
                                      ),
                                      valueColor: EmporaTheme.goldLight,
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

                  // ── Body Sections ──
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        _applySectionCard(
                          title: _isAr
                              ? 'تفاصيل طلب القرض'
                              : 'Loan Request Details',
                          icon: Icons.receipt_long_rounded,
                          accent: EmporaTheme.navyMidnight,
                          children: [
                            if (empName.isNotEmpty) ...[
                              _detailRow(
                                _isAr ? 'الموظف' : 'Employee',
                                empName,
                              ),
                              const Divider(
                                height: 14,
                                color: EmporaTheme.borderSubtle,
                              ),
                            ],
                            _detailRow(
                              _isAr ? 'المبلغ المطلوب' : 'Requested Amount',
                              _fmtMoney(loan.requestedAmount, loan.currency),
                            ),
                            const Divider(
                              height: 14,
                              color: EmporaTheme.borderSubtle,
                            ),
                            _detailRow(
                              _isAr ? 'عدد الأقساط' : 'Installments',
                              '${loan.numberOfInstallments}',
                            ),
                            const Divider(
                              height: 14,
                              color: EmporaTheme.borderSubtle,
                            ),
                            _detailRow(
                              _isAr ? 'طريقة السداد' : 'Repayment Method',
                              loan.repaymentMethod,
                            ),
                            if (loan.createdAt != null) ...[
                              const Divider(
                                height: 14,
                                color: EmporaTheme.borderSubtle,
                              ),
                              _detailRow(
                                _isAr ? 'تاريخ التقديم' : 'Submitted On',
                                _fmtDate(loan.createdAt),
                              ),
                            ],
                          ],
                        ),

                        if (hasApprovalOrDisb) ...[
                          const SizedBox(height: 14),
                          _applySectionCard(
                            title: _isAr
                                ? 'الموافقة والصرف'
                                : 'partial Approval ',
                            icon: Icons.verified_user_rounded,
                            accent: EmporaTheme.goldDark,
                            children: [
                              if (loan.approverFilledAmount != null) ...[
                                _detailRow(
                                  _isAr ? 'المبلغ المعتمد' : 'Approved Amount',
                                  _fmtMoney(
                                    loan.approverFilledAmount,
                                    loan.currency,
                                  ),
                                ),
                                const Divider(
                                  height: 14,
                                  color: EmporaTheme.borderSubtle,
                                ),
                              ],
                              if (loan.approverFilledDueMonth != null) ...[
                                _detailRow(
                                  _isAr ? 'الأشهر المعتمدة' : 'Approved Months',
                                  '${loan.approverFilledDueMonth}',
                                ),
                                const Divider(
                                  height: 14,
                                  color: EmporaTheme.borderSubtle,
                                ),
                              ],
                              if (loan.approverFilledMonthlyDeductionAmount !=
                                  null) ...[
                                _detailRow(
                                  _isAr
                                      ? 'الاستقطاع الشهري المعتمد'
                                      : 'Approved Monthly Deduction',
                                  _fmtMoney(
                                    loan.approverFilledMonthlyDeductionAmount,
                                    loan.currency,
                                  ),
                                ),
                                const Divider(
                                  height: 14,
                                  color: EmporaTheme.borderSubtle,
                                ),
                              ],
                              if (loan.disbursedAmount != null) ...[
                                _detailRow(
                                  _isAr ? 'المبلغ المصروف' : 'Disbursed Amount',
                                  _fmtMoney(
                                    loan.disbursedAmount,
                                    loan.currency,
                                  ),
                                ),
                                const Divider(
                                  height: 14,
                                  color: EmporaTheme.borderSubtle,
                                ),
                              ],
                              if (loan.transactionReference.isNotEmpty)
                                _detailRow(
                                  _isAr ? 'مرجع العملية' : 'Transaction Ref',
                                  loan.transactionReference,
                                ),
                              if (loan.partialApprovalReason.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: EmporaTheme.goldPrimary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: EmporaTheme.goldPrimary.withValues(
                                        alpha: 0.40,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _isAr
                                            ? 'سبب الموافقة الجزئية'
                                            : 'Partial Approval Reason',
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: EmporaTheme.goldDark,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        loan.partialApprovalReason,
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 12.5,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (loan.rejectionReason.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: EmporaTheme.errorRose.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: EmporaTheme.errorRose.withValues(
                                        alpha: 0.30,
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _isAr
                                            ? 'سبب الرفض'
                                            : 'Rejection Reason',
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: EmporaTheme.errorRose,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        loan.rejectionReason,
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontSize: 12.5,
                                          color: EmporaTheme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],

                        if (loan.requesterReason.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _applySectionCard(
                            title: _isAr ? 'سبب القرض' : 'Loan Reason',
                            icon: Icons.description_outlined,
                            accent: EmporaTheme.navySapphire,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: EmporaTheme.bgSurface,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: EmporaTheme.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  loan.requesterReason,
                                  style: EmporaTheme.font(
                                    isArabic: _isAr,
                                    fontSize: 13,
                                    height: 1.5,
                                    color: EmporaTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  // ── Sticky Action Bar (when applicable) ──
                  if (hasAction)
                    Container(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        MediaQuery.of(ctx).viewInsets.bottom + 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: const Border(
                          top: BorderSide(color: EmporaTheme.borderSubtle),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: EmporaTheme.navyDeep.withValues(alpha: 0.08),
                            blurRadius: 14,
                            offset: const Offset(0, -4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (loan.needsEmployeeConsent)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openEmployeeConsentDialog(
                                        loan,
                                        decision: 'rejected',
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: EmporaTheme.errorRose,
                                      side: const BorderSide(
                                        color: EmporaTheme.errorRose,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(
                                      _isAr ? 'رفض التعديل' : 'Reject',
                                      style: EmporaTheme.font(
                                        isArabic: _isAr,
                                        fontWeight: FontWeight.w800,
                                        color: EmporaTheme.errorRose,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: EmporaTheme.buttonGradient,
                                      borderRadius: BorderRadius.circular(14),
                                      border: EmporaTheme.goldBorder,
                                    ),
                                    child: ElevatedButton(
                                      onPressed: () {
                                        Navigator.pop(ctx);
                                        _openEmployeeConsentDialog(
                                          loan,
                                          decision: 'accepted',
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        _isAr ? 'قبول الشروط' : 'proceed',
                                        style: EmporaTheme.font(
                                          isArabic: _isAr,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (mode == 'approver' &&
                              loan.status.toLowerCase() == 'pending')
                            SizedBox(
                              width: double.infinity,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: EmporaTheme.buttonGradient,
                                  borderRadius: BorderRadius.circular(16),
                                  border: EmporaTheme.goldBorder,
                                ),
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _openApproverActionSheet(loan);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.fact_check_rounded,
                                    color: EmporaTheme.goldLight,
                                  ),
                                  label: Text(
                                    _isAr
                                        ? 'اتخاذ قرار الموافقة'
                                        : 'Review & Approve / Reject',
                                    style: EmporaTheme.font(
                                      isArabic: _isAr,
                                      isHeading: true,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (mode == 'disbursement' &&
                              loan.isReadyForDisbursement)
                            SizedBox(
                              width: double.infinity,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: EmporaTheme.buttonGradient,
                                  borderRadius: BorderRadius.circular(16),
                                  border: EmporaTheme.goldBorder,
                                ),
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _openDisbursementActionSheet(loan);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.payments_rounded,
                                    color: EmporaTheme.goldLight,
                                  ),
                                  label: Text(
                                    _isAr
                                        ? 'صرف القرض'
                                        : 'Process Disbursement',
                                    style: EmporaTheme.font(
                                      isArabic: _isAr,
                                      isHeading: true,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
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
            );
          },
        ),
      ),
    );
  }

  Widget _detailRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              k,
              style: EmporaTheme.font(
                isArabic: _isAr,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: EmporaTheme.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: EmporaTheme.font(
                isArabic: _isAr,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: EmporaTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEmployeeConsentDialog(
    LoanItem loan, {
    required String decision,
  }) async {
    final isAccept = decision == 'accepted';
    final remarkCtrl = TextEditingController();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      barrierColor: EmporaTheme.navyDeep.withValues(alpha: 0.62),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: EmporaTheme.goldPrimary.withValues(alpha: 0.42),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: EmporaTheme.navyDeep.withValues(alpha: 0.30),
                      blurRadius: 28,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Executive Midnight Navy & Liquid Gold Header ──
                      Container(
                        decoration: const BoxDecoration(
                          gradient: EmporaTheme.liquidHeroGradient,
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              top: -32,
                              right: -24,
                              child: Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      EmporaTheme.goldLight.withValues(
                                        alpha: 0.22,
                                      ),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                18,
                                16,
                                18,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: isAccept
                                          ? const Color(0xFF10B981)
                                                .withValues(alpha: 0.18)
                                          : const Color(0xFFEF4444)
                                                .withValues(alpha: 0.20),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isAccept
                                            ? EmporaTheme.goldPrimary
                                                  .withValues(alpha: 0.65)
                                            : const Color(0xFFFCA5A5)
                                                  .withValues(alpha: 0.55),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      isAccept
                                          ? Icons.verified_rounded
                                          : Icons.cancel_rounded,
                                      color: isAccept
                                          ? EmporaTheme.goldLight
                                          : const Color(0xFFFCA5A5),
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isAccept
                                              ? (_isAr
                                                    ? 'قبول الشروط المعدلة'
                                                    : 'Accept Revised Loan Terms')
                                              : (_isAr
                                                    ? 'رفض الشروط المعدلة'
                                                    : 'Reject Revised Loan Terms'),
                                          style: EmporaTheme.font(
                                            isArabic: _isAr,
                                            isHeading: true,
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isAccept
                                              ? (_isAr
                                                    ? 'تأكيد موافقتك على مبلغ وخطة الاستقطاع المعتمدة'
                                                    : 'Confirm your consent to the revised approval schedule')
                                              : (_isAr
                                                    ? 'سيتم إلغاء الموافقة الجزئية وإغلاق الطلب'
                                                    : 'Decline the revised offer and close this loan request'),
                                          style: EmporaTheme.font(
                                            isArabic: _isAr,
                                            fontSize: 11.5,
                                            color: Colors.white.withValues(
                                              alpha: 0.76,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: submitting
                                        ? null
                                        : () => Navigator.pop(ctx),
                                    borderRadius: BorderRadius.circular(20),
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.12,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.20,
                                          ),
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        height: 2,
                        decoration: const BoxDecoration(
                          gradient: EmporaTheme.goldGradient,
                        ),
                      ),

                      // ── Opaque White Body ──
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Revised Loan Terms Summary Card
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: EmporaTheme.bgSurface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: EmporaTheme.goldPrimary.withValues(
                                    alpha: 0.38,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: EmporaTheme.navyMidnight
                                              .withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          loan.loanType,
                                          style: EmporaTheme.font(
                                            isArabic: _isAr,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: EmporaTheme.navyMidnight,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: EmporaTheme.goldPrimary
                                              .withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          _isAr
                                              ? 'الشروط المعدلة'
                                              : 'Revised Terms',
                                          style: EmporaTheme.font(
                                            isArabic: _isAr,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: EmporaTheme.goldDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      _metricChip(
                                        _isAr ? 'المطلوب' : 'Requested',
                                        _fmtMoney(
                                          loan.requestedAmount,
                                          loan.currency,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _metricChip(
                                        _isAr ? 'المعتمد' : 'Approved',
                                        _fmtMoney(
                                          loan.effectiveApprovedAmount,
                                          loan.currency,
                                        ),
                                        highlight: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      _metricChip(
                                        _isAr ? 'الأقساط' : 'Tenure',
                                        '${loan.effectiveMonths} ${_isAr ? 'أشهر' : 'mo'}',
                                      ),
                                      const SizedBox(width: 8),
                                      _metricChip(
                                        _isAr ? 'القسط الشهري' : 'Monthly',
                                        _fmtMoney(
                                          loan.effectiveMonthlyDeduction,
                                          loan.currency,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (loan
                                      .partialApprovalReason
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                          color: EmporaTheme.borderSubtle,
                                        ),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            size: 15,
                                            color: EmporaTheme.goldDark,
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Text(
                                              loan.partialApprovalReason,
                                              style: EmporaTheme.font(
                                                isArabic: _isAr,
                                                fontSize: 12,
                                                height: 1.4,
                                                color:
                                                    EmporaTheme.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            const SizedBox(height: 16),

                            // Employee Remark Input
                            _applyFieldLabel(
                              _isAr ? 'ملاحظات الموظف' : 'Employee Remark',
                              isRequired: !isAccept,
                            ),
                            TextField(
                              controller: remarkCtrl,
                              enabled: !submitting,
                              maxLines: 3,
                              minLines: 2,
                              style: EmporaTheme.font(
                                isArabic: _isAr,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: EmporaTheme.textPrimary,
                              ),
                              decoration: _applyInputDecoration(
                                hint: isAccept
                                    ? (_isAr
                                          ? 'أضف ملاحظة موافقة (اختياري)...'
                                          : 'Add an optional confirmation note...')
                                    : (_isAr
                                          ? 'يرجى توضيح سبب رفض الشروط المعدلة...'
                                          : 'Share why you are declining the revised terms...'),
                                prefixIcon: Icons.rate_review_outlined,
                              ),
                            ),

                            const SizedBox(height: 18),

                            // Action Buttons Row
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: submitting
                                        ? null
                                        : () => Navigator.pop(ctx),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor:
                                          EmporaTheme.textSecondary,
                                      side: const BorderSide(
                                        color: EmporaTheme.borderSubtle,
                                        width: 1.3,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13.5,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: Text(
                                      _isAr ? 'إلغاء' : 'Cancel',
                                      style: EmporaTheme.font(
                                        isArabic: _isAr,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: EmporaTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: isAccept
                                          ? EmporaTheme.buttonGradient
                                          : null,
                                      color: isAccept
                                          ? null
                                          : EmporaTheme.errorRose,
                                      borderRadius: BorderRadius.circular(14),
                                      border: isAccept
                                          ? EmporaTheme.goldBorder
                                          : null,
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                              (isAccept
                                                      ? EmporaTheme.navyDeep
                                                      : EmporaTheme.errorRose)
                                                  .withValues(alpha: 0.24),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: ElevatedButton(
                                      onPressed: submitting
                                          ? null
                                          : () async {
                                              setDialogState(
                                                () => submitting = true,
                                              );
                                              try {
                                                final remark = remarkCtrl.text
                                                    .trim();
                                                await _loanService
                                                    .confirmPartialApproval(
                                                      loanId: loan.id,
                                                      decision: decision,
                                                      employeeRemark:
                                                          remark.isEmpty
                                                          ? decision
                                                          : remark,
                                                    );
                                                if (ctx.mounted) {
                                                  Navigator.pop(ctx);
                                                }
                                                if (!mounted) return;
                                                AppUpdateBus.notify(
                                                  HrUpdateType.all,
                                                );
                                                LiquidAlert.success(
                                                  context,
                                                  message: isAccept
                                                      ? (_isAr
                                                            ? 'تم قبول الشروط المعدلة بنجاح'
                                                            : 'Revised loan terms accepted')
                                                      : (_isAr
                                                            ? 'تم رفض الشروط المعدلة'
                                                            : 'Revised loan terms rejected'),
                                                  isArabic: _isAr,
                                                );
                                                _loadAll(silent: true);
                                              } catch (e) {
                                                if (ctx.mounted) {
                                                  setDialogState(
                                                    () => submitting = false,
                                                  );
                                                }
                                                if (mounted) {
                                                  LiquidAlert.error(
                                                    context,
                                                    message: e
                                                        .toString()
                                                        .replaceFirst(
                                                          'AuthException: ',
                                                          '',
                                                        ),
                                                    isArabic: _isAr,
                                                  );
                                                }
                                              }
                                            },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.transparent,
                                        disabledBackgroundColor:
                                            Colors.transparent,
                                        shadowColor: Colors.transparent,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13.5,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (submitting) ...[
                                            const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                          ] else ...[
                                            Icon(
                                              isAccept
                                                  ? Icons.check_circle_rounded
                                                  : Icons.cancel_outlined,
                                              size: 17,
                                              color: isAccept
                                                  ? EmporaTheme.goldLight
                                                  : Colors.white,
                                            ),
                                            const SizedBox(width: 7),
                                          ],
                                          Flexible(
                                            child: Text(
                                              submitting
                                                  ? (_isAr
                                                        ? 'جاري الحفظ...'
                                                        : 'Submitting...')
                                                  : (isAccept
                                                        ? (_isAr
                                                              ? 'تأكيد القبول'
                                                              : 'Confirm & Accept')
                                                        : (_isAr
                                                              ? 'تأكيد الرفض'
                                                              : 'Confirm & Reject')),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: EmporaTheme.font(
                                                isArabic: _isAr,
                                                isHeading: true,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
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
        ),
      ),
    );
  }

  Future<void> _openApproverActionSheet(LoanItem loan) async {
    String decision = 'approved';
    final amtCtrl = TextEditingController(
      text: loan.requestedAmount.toStringAsFixed(0),
    );
    final monthsCtrl = TextEditingController(
      text: '${loan.numberOfInstallments}',
    );
    final monthlyCtrl = TextEditingController(
      text: loan.requesterMonthlyDeductionAmount.toStringAsFixed(2),
    );
    final partialReasonCtrl = TextEditingController();
    final rejectReasonCtrl = TextEditingController();
    DateTime firstMonth =
        loan.requesterFirstDeductionMonth ??
        DateTime(DateTime.now().year, DateTime.now().month + 1, 1);
    bool saving = false;

    void recalc() {
      final a = double.tryParse(amtCtrl.text.trim()) ?? 0;
      final m = int.tryParse(monthsCtrl.text.trim()) ?? 0;
      if (a > 0 && m > 0) monthlyCtrl.text = (a / m).toStringAsFixed(2);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isAr ? 'مراجعة طلب القرض' : 'Approve / Reject Loan Request',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: decision,
                  dropdownColor: Colors.white,
                  decoration: InputDecoration(
                    labelText: _isAr ? 'القرار' : 'Decision',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'approved',
                      child: Text(_isAr ? 'موافقة كاملة' : 'Approved'),
                    ),
                    if (_config.allowPartialApproval)
                      DropdownMenuItem(
                        value: 'partial_approved',
                        child: Text(
                          _isAr ? 'موافقة جزئية' : 'Partial Approved',
                        ),
                      ),
                    DropdownMenuItem(
                      value: 'rejected',
                      child: Text(_isAr ? 'رفض' : 'Rejected'),
                    ),
                  ],
                  onChanged: (v) =>
                      setModalState(() => decision = v ?? 'approved'),
                ),
                const SizedBox(height: 12),
                if (decision == 'rejected')
                  TextField(
                    controller: rejectReasonCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: _isAr ? 'سبب الرفض' : 'Rejection Reason',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  )
                else ...[
                  TextField(
                    controller: amtCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setModalState(recalc),
                    decoration: InputDecoration(
                      labelText: _isAr ? 'المبلغ المعتمد' : 'Approved Amount',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: monthsCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setModalState(recalc),
                          decoration: InputDecoration(
                            labelText: _isAr ? 'عدد الأشهر' : 'Due Months',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: monthlyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _isAr
                                ? 'الاستقطاع الشهري'
                                : 'Monthly Deduction',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    title: Text(
                      _isAr ? 'أول شهر استقطاع' : 'First Deduction Month',
                    ),
                    subtitle: Text(DateFormat('yyyy-MM-dd').format(firstMonth)),
                    trailing: const Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                    ),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: firstMonth,
                        firstDate: DateTime.now().subtract(
                          const Duration(days: 30),
                        ),
                        lastDate: DateTime.now().add(const Duration(days: 730)),
                        builder: (pCtx, child) => Theme(
                          data: Theme.of(pCtx).copyWith(
                            colorScheme: const ColorScheme.light(
                              primary: EmporaTheme.navyMidnight,
                              onPrimary: Colors.white,
                              surface: Colors.white,
                              onSurface: EmporaTheme.textPrimary,
                            ),
                            datePickerTheme: const DatePickerThemeData(
                              backgroundColor: Colors.white,
                              surfaceTintColor: Colors.transparent,
                            ),
                          ),
                          child: child!,
                        ),
                      );
                      if (d != null) setModalState(() => firstMonth = d);
                    },
                  ),
                  if (decision == 'partial_approved') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: partialReasonCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: _isAr
                            ? 'سبب الموافقة الجزئية'
                            : 'Partial Approval Reason',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setModalState(() => saving = true);
                            try {
                              await _loanService.submitApproval(
                                loanId: loan.id,
                                status: decision,
                                approverFilledAmount: double.tryParse(
                                  amtCtrl.text.trim(),
                                ),
                                approverFilledDueMonth: int.tryParse(
                                  monthsCtrl.text.trim(),
                                ),
                                approverFilledFirstDeductionMonth: DateFormat(
                                  'yyyy-MM-dd',
                                ).format(firstMonth),
                                approverFilledMonthlyDeductionAmount:
                                    double.tryParse(monthlyCtrl.text.trim()),
                                partialApprovalReason: partialReasonCtrl.text,
                                rejectionReason: rejectReasonCtrl.text,
                              );
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              LiquidAlert.success(
                                context,
                                message: _isAr
                                    ? 'تم حفظ قرار الموافقة'
                                    : 'Approval decision saved',
                                isArabic: _isAr,
                              );
                              _loadAll(silent: true);
                            } catch (e) {
                              setModalState(() => saving = false);
                              if (mounted) {
                                LiquidAlert.error(
                                  context,
                                  message: e.toString().replaceFirst(
                                    'AuthException: ',
                                    '',
                                  ),
                                  isArabic: _isAr,
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: EmporaTheme.navyDeep,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(_isAr ? 'تأكيد القرار' : 'Submit Decision'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openDisbursementActionSheet(LoanItem loan) async {
    String status = 'paid';
    final methods = _config.disbursementMethods;
    String paymentMethod = methods.isNotEmpty ? methods.first.nameEnglish : '';
    final txnCtrl = TextEditingController();
    final rejectCtrl = TextEditingController();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isAr ? 'صرف القرض' : 'Loan Disbursement',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_isAr ? 'المبلغ المعتمد للصرف' : 'Approved Amount'}: ${_fmtMoney(loan.effectiveApprovedAmount, loan.currency)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF15803D),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  dropdownColor: Colors.white,
                  decoration: InputDecoration(
                    labelText: _isAr ? 'حالة الصرف' : 'Disbursement Status',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'paid',
                      child: Text(
                        _isAr ? 'تم الصرف (Paid)' : 'Paid / Disbursed',
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'rejected',
                      child: Text(_isAr ? 'مرفوض (Rejected)' : 'Rejected'),
                    ),
                  ],
                  onChanged: (v) => setModalState(() => status = v ?? 'paid'),
                ),
                const SizedBox(height: 12),
                if (status == 'rejected')
                  TextField(
                    controller: rejectCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: _isAr ? 'سبب الرفض' : 'Rejection Reason',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  )
                else ...[
                  if (methods.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: paymentMethod,
                      dropdownColor: Colors.white,
                      decoration: InputDecoration(
                        labelText: _isAr ? 'وسيلة الدفع' : 'Payment Method',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: methods
                          .map(
                            (m) => DropdownMenuItem(
                              value: m.nameEnglish,
                              child: Text(m.label(_isAr)),
                            ),
                          )
                          .toList(),
                      onChanged: (v) =>
                          setModalState(() => paymentMethod = v ?? paymentMethod),
                    )
                  else
                    TextFormField(
                      initialValue: paymentMethod,
                      decoration: InputDecoration(
                        labelText: _isAr ? 'وسيلة الدفع' : 'Payment Method',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onChanged: (v) => paymentMethod = v.trim(),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: txnCtrl,
                    decoration: InputDecoration(
                      labelText: _isAr
                          ? 'مرجع العملية البنكية'
                          : 'Transaction Reference (e.g. TXN-2026-001)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setModalState(() => saving = true);
                            try {
                              await _loanService.submitDisbursement(
                                loanId: loan.id,
                                status: status,
                                disbursedAmount: loan.effectiveApprovedAmount,
                                disbursementPaymentMethod: paymentMethod,
                                transactionReference: txnCtrl.text,
                                rejectionReason: rejectCtrl.text,
                              );
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              LiquidAlert.success(
                                context,
                                message: _isAr
                                    ? 'تم تحديث حالة الصرف'
                                    : 'Disbursement updated',
                                isArabic: _isAr,
                              );
                              _loadAll(silent: true);
                            } catch (e) {
                              setModalState(() => saving = false);
                              if (mounted) {
                                LiquidAlert.error(
                                  context,
                                  message: e.toString().replaceFirst(
                                    'AuthException: ',
                                    '',
                                  ),
                                  isArabic: _isAr,
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(_isAr ? 'تأكيد الصرف' : 'Confirm Disbursement'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openManualRepaymentSheet() async {
    final repayableLoans =
        (_disbursementLoans.isNotEmpty ? _disbursementLoans : _myLoans)
            .where((l) => l.isActiveRepayable)
            .toList();
    if (repayableLoans.isEmpty) {
      LiquidAlert.warning(
        context,
        message: _isAr
            ? 'لا توجد قروض مصروفة متاحة للسداد'
            : 'No disbursed loans available for repayment',
        isArabic: _isAr,
      );
      return;
    }

    String selectedLoanId = repayableLoans.first.id;
    String paymentMode = 'Cash';
    final amountCtrl = TextEditingController();
    final earlySettlementCtrl = TextEditingController();
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isAr ? 'تسجيل دفعة سداد' : 'Manual Loan Repayment Entry',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedLoanId,
                  dropdownColor: Colors.white,
                  decoration: InputDecoration(
                    labelText: _isAr ? 'اختر القرض' : 'Select Loan',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: repayableLoans
                      .map(
                        (l) => DropdownMenuItem(
                          value: l.id,
                          child: Text(
                            '${l.employeeName(_isAr)} - ${l.loanType} (${_fmtMoney(l.effectiveApprovedAmount, l.currency)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      setModalState(() => selectedLoanId = v ?? selectedLoanId),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _isAr ? 'مبلغ السداد' : 'Payment Amount',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: earlySettlementCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _isAr
                        ? 'مبلغ التسوية المبكرة (اختياري)'
                        : 'Early Settlement Amount (Optional)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: paymentMode,
                  dropdownColor: Colors.white,
                  decoration: InputDecoration(
                    labelText: _isAr ? 'طريقة الدفع' : 'Payment Mode',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(
                      value: 'Bank Transfer',
                      child: Text('Bank Transfer'),
                    ),
                  ],
                  onChanged: (v) =>
                      setModalState(() => paymentMode = v ?? 'Cash'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final amt =
                                double.tryParse(amountCtrl.text.trim()) ?? 0;
                            if (amt <= 0) return;
                            setModalState(() => saving = true);
                            try {
                              await _loanService.recordRepayment(
                                loanId: selectedLoanId,
                                amount: amt,
                                earlySettlementAmount: double.tryParse(
                                  earlySettlementCtrl.text.trim(),
                                ),
                                paymentMode: paymentMode,
                              );
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              LiquidAlert.success(
                                context,
                                message: _isAr
                                    ? 'تم تسجيل السداد بنجاح'
                                    : 'Repayment recorded',
                                isArabic: _isAr,
                              );
                              _loadAll(silent: true);
                            } catch (e) {
                              setModalState(() => saving = false);
                              if (mounted) {
                                LiquidAlert.error(
                                  context,
                                  message: e.toString().replaceFirst(
                                    'AuthException: ',
                                    '',
                                  ),
                                  isArabic: _isAr,
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: EmporaTheme.navyDeep,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text(_isAr ? 'حفظ السداد' : 'Save Repayment'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoanTabSpec {
  final String key;
  final String label;
  final IconData icon;
  const _LoanTabSpec(this.key, this.label, this.icon);
}

class _LoanTypeVisual {
  final IconData icon;
  final List<Color> colors;
  final Color tint;

  const _LoanTypeVisual({
    required this.icon,
    required this.colors,
    required this.tint,
  });
}
