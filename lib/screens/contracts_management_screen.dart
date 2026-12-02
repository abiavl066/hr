import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class ContractsManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final AuthService? authService;
  final VoidCallback? onBack;

  const ContractsManagementScreen({
    super.key,
    required this.session,
    this.authService,
    this.onBack,
  });

  @override
  State<ContractsManagementScreen> createState() =>
      _ContractsManagementScreenState();
}

class _ContractsManagementScreenState extends State<ContractsManagementScreen> {
  late final AuthService _authService;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _contractNumController = TextEditingController();
  final TextEditingController _minSalaryController = TextEditingController();
  final TextEditingController _maxSalaryController = TextEditingController();

  ContractsListResponse? _contractsResponse;
  List<ContractDetails> _contracts = [];
  bool _loading = true;

  // Filters
  String _statusFilter = 'all'; // 'all', 'active', 'pending', 'expired'
  String _contractTypeFilter = 'all'; // 'all', 'permanent', 'temporary', 'part_time'
  final String _sortBy = 'createdAt';
  String _order = 'desc';

  @override
  void initState() {
    super.initState();
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _authService = widget.authService ?? AuthService();
    _loadContracts();
  }

  @override
  void dispose() {
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _searchController.dispose();
    _contractNumController.dispose();
    _minSalaryController.dispose();
    _maxSalaryController.dispose();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.contracts || type == HrUpdateType.all) {
      _loadContracts();
    }
  }

  Future<void> _loadContracts() async {
    final token = widget.session.tokens?.accessToken ?? '';
    setState(() => _loading = true);

    final minSal = num.tryParse(_minSalaryController.text.trim());
    final maxSal = num.tryParse(_maxSalaryController.text.trim());

    final res = await _authService.fetchContracts(
      accessToken: token,
      page: 1,
      limit: 25,
      search: _searchController.text.trim(),
      contractNumber: _contractNumController.text.trim(),
      contractType: _contractTypeFilter != 'all' ? _contractTypeFilter : null,
      status: _statusFilter != 'all' ? _statusFilter : null,
      minBasicSalary: minSal,
      maxBasicSalary: maxSal,
      sortBy: _sortBy,
      order: _order,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _contractsResponse = res;
      _contracts = List<ContractDetails>.from(res.data);
    });
  }

  Future<void> _lookupContractById(String id, bool isAr) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return;
    final token = widget.session.tokens?.accessToken ?? '';

    final contract = await _authService.fetchContractById(
      contractId: trimmed,
      accessToken: token,
    );
    if (!mounted) return;

    if (contract != null) {
      _openContractDetailsModal(contract, isAr);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAr
                ? 'العقد غير موجود (٤٠٤)'
                : 'Contract not found (404 Not Found).',
          ),
          backgroundColor: const Color(0xFFE11D48),
        ),
      );
    }
  }

  void _openContractDetailsModal(ContractDetails initialContract, bool isAr) {
    ContractDetails contract = initialContract;
    final token = widget.session.tokens?.accessToken ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        bool fetching = true;
        bool triggered = false;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!triggered) {
              triggered = true;
              _authService
                  .fetchContractById(
                      contractId: initialContract.id, accessToken: token)
                  .then((fresh) {
                if (ctx.mounted) {
                  setSheetState(() {
                    if (fresh != null) contract = fresh;
                    fetching = false;
                  });
                }
              });
            }

            final isActive = contract.status.toLowerCase() == 'active';

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.50,
              maxChildSize: 0.95,
              builder: (ctx, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: Column(
                    children: [
                      // Liquid Gradient Hero Top
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32)),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF0C4A6E),
                              Color(0xFF1D4ED8),
                              Color(0xFF0D9488),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF1D4ED8)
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
                                  child: const Icon(
                                    Icons.assignment_turned_in_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        contract.contractNumber.isNotEmpty
                                            ? contract.contractNumber
                                            : 'CNT-001',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        contract
                                                .employeeDisplayName(isAr)
                                                .isNotEmpty
                                            ? '${contract.employeeDisplayName(isAr)} (${contract.employeeNumber})'
                                            : (isAr
                                                ? 'عقد عمل رسمي موثق'
                                                : 'Certified Employment Contract'),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12.5,
                                          color: Colors.white
                                              .withValues(alpha: 0.90),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (fetching)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildGlassBadge(
                                  icon: isActive
                                      ? Icons.verified_rounded
                                      : Icons.pending_rounded,
                                  label: isAr
                                      ? contract.statusLocalized(true)
                                      : contract.statusLocalized(false).toUpperCase(),
                                  color: isActive
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFDE68A),
                                ),
                                _buildGlassBadge(
                                  icon: Icons.work_history_rounded,
                                  label: isAr
                                      ? contract.contractTypeLocalized(true)
                                      : contract.contractTypeLocalized(false).toUpperCase(),
                                  color: Colors.white,
                                ),
                                // Salary details commented out as requested
                                // if (contract.basicSalary != null)
                                //   _buildGlassBadge(
                                //     icon: Icons.payments_rounded,
                                //     label:
                                //         '${contract.basicSalary} ${isAr ? "ر.س" : "SAR"}',
                                //     color: const Color(0xFF67E8F9),
                                //   ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Details Body
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Financial & Probation Grid
                            _buildDetailCard(
                              title: isAr
                                  ? 'التفاصيل المالية والشروط التعاقدية'
                                  : 'Financial & Contractual Terms',
                              icon: Icons.monetization_on_rounded,
                              accent: const Color(0xFF0D9488),
                              isAr: isAr,
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      // Salary details commented out as requested
                                      // Expanded(
                                      //   child: _buildMetricBox(
                                      //     label: isAr
                                      //         ? 'الراتب الأساسي'
                                      //         : 'Basic Salary',
                                      //     value: contract.basicSalary != null
                                      //         ? '${contract.basicSalary} ${isAr ? "ر.س" : "SAR"}'
                                      //         : '—',
                                      //     icon: Icons.payments_rounded,
                                      //     color: const Color(0xFF0D9488),
                                      //     isAr: isAr,
                                      //   ),
                                      // ),
                                      // const SizedBox(width: 10),
                                      Expanded(
                                        child: _buildMetricBox(
                                          label: isAr
                                              ? 'فترة التجربة'
                                              : 'Probation Period',
                                          value:
                                              '${contract.probationMonths ?? 3} ${isAr ? "أشهر" : "Months"}',
                                          icon: Icons.hourglass_bottom_rounded,
                                          color: const Color(0xFF2563EB),
                                          isAr: isAr,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildMetricBox(
                                          label: isAr
                                              ? 'تاريخ البداية'
                                              : 'Start Date',
                                          value:
                                              _formatDate(contract.startDate),
                                          icon: Icons.event_available_rounded,
                                          color: const Color(0xFF0284C7),
                                          isAr: isAr,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _buildMetricBox(
                                          label: isAr
                                              ? 'تاريخ الانتهاء'
                                              : 'End Date',
                                          value: _formatDate(contract.endDate),
                                          icon: Icons.event_busy_rounded,
                                          color: const Color(0xFF7C3AED),
                                          isAr: isAr,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildMetricBox(
                                          label: isAr
                                              ? 'تاريخ التجديد'
                                              : 'Renewal Date',
                                          value:
                                              _formatDate(contract.renewalDate),
                                          icon: Icons.autorenew_rounded,
                                          color: const Color(0xFFD97706),
                                          isAr: isAr,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: _buildMetricBox(
                                          label: isAr
                                              ? 'الرقم الوظيفي'
                                              : 'Employee Number',
                                          value:
                                              contract.employeeNumber.isNotEmpty
                                                  ? contract.employeeNumber
                                                  : '—',
                                          icon: Icons.badge_rounded,
                                          color: const Color(0xFF0F172A),
                                          isAr: isAr,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Benefits & Allowances
                            _buildDetailCard(
                              title: isAr
                                  ? 'المزايا والبدلات الممنوحة (${contract.benefits.length})'
                                  : 'Benefits & Allowances (${contract.benefits.length})',
                              icon: Icons.card_giftcard_rounded,
                              accent: const Color(0xFF6B3DF7),
                              isAr: isAr,
                              child: contract.benefits.isEmpty
                                  ? Text(
                                      isAr
                                          ? 'لا توجد بدلات إضافية مسجلة'
                                          : 'No benefits listed',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 13,
                                        color: const Color(0xFF94A3B8),
                                      ),
                                    )
                                  : Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: contract.localizedBenefits(isAr).map((b) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [
                                                const Color(0xFF6B3DF7)
                                                    .withValues(alpha: 0.10),
                                                const Color(0xFF2563EB)
                                                    .withValues(alpha: 0.08),
                                              ],
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: const Color(0xFF6B3DF7)
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.check_circle_rounded,
                                                size: 15,
                                                color: Color(0xFF6B3DF7),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                b,
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      const Color(0xFF1E293B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: 16),

                            // System Audit Info
                            _buildDetailCard(
                              title: isAr
                                  ? 'بيانات السجل والتوثيق'
                                  : 'Contract System Record',
                              icon: Icons.verified_user_outlined,
                              accent: const Color(0xFF0284C7),
                              isAr: isAr,
                              child: Column(
                                children: [
                                  _buildAuditRow(
                                    label:
                                        isAr ? 'معرف العقد' : 'Contract ID',
                                    value: contract.id,
                                    isAr: isAr,
                                    onCopy: () => Clipboard.setData(
                                        ClipboardData(text: contract.id)),
                                  ),
                                  _buildAuditRow(
                                    label: isAr
                                        ? 'اسم الموظف'
                                        : 'Employee Name',
                                    value: contract.employeeDisplayName(isAr).isNotEmpty
                                        ? contract.employeeDisplayName(isAr)
                                        : '—',
                                    isAr: isAr,
                                  ),
                                  _buildAuditRow(
                                    label: isAr
                                        ? 'تاريخ الإنشاء'
                                        : 'Created At',
                                    value: _formatDate(contract.createdAt),
                                    isAr: isAr,
                                  ),
                                  _buildAuditRow(
                                    label:
                                        isAr ? 'آخر تحديث' : 'Last Updated',
                                    value: _formatDate(contract.updatedAt),
                                    isAr: isAr,
                                  ),
                                ],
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

  void _openAdvancedContractSearchSheet(bool isAr) {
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
                top: 16,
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
                            color: const Color(0xFF1D4ED8)
                                .withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: Color(0xFF1D4ED8),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'بحث وتصفية متقدمة في العقود'
                                : 'Advanced Contracts Search',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              _contractNumController.clear();
                              _minSalaryController.clear();
                              _maxSalaryController.clear();
                              _contractTypeFilter = 'all';
                              _statusFilter = 'all';
                              _order = 'desc';
                            });
                          },
                          child: Text(isAr ? 'إعادة ضبط' : 'Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _contractNumController,
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'رقم العقد'
                            : 'Contract Number (e.g. CNT-1)',
                        prefixIcon: const Icon(
                            Icons.confirmation_number_outlined,
                            size: 18),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _minSalaryController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isAr
                                  ? 'أقل راتب'
                                  : 'Min Salary',
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _maxSalaryController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isAr
                                  ? 'أعلى راتب'
                                  : 'Max Salary',
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isAr
                          ? 'نوع العقد'
                          : 'Contract Type (permanent / temporary)',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        _buildChipOption(
                          label: isAr ? 'الكل' : 'All',
                          selected: _contractTypeFilter == 'all',
                          onTap: () =>
                              setSheetState(() => _contractTypeFilter = 'all'),
                        ),
                        _buildChipOption(
                          label: isAr ? 'دائم' : 'Permanent',
                          selected: _contractTypeFilter == 'permanent',
                          onTap: () => setSheetState(
                              () => _contractTypeFilter = 'permanent'),
                        ),
                        _buildChipOption(
                          label: isAr ? 'مؤقت' : 'Temporary',
                          selected: _contractTypeFilter == 'temporary',
                          onTap: () => setSheetState(
                              () => _contractTypeFilter = 'temporary'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isAr ? 'حالة العقد' : 'Contract Status',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        _buildChipOption(
                          label: isAr ? 'الكل' : 'All',
                          selected: _statusFilter == 'all',
                          onTap: () => setSheetState(() => _statusFilter = 'all'),
                        ),
                        _buildChipOption(
                          label: isAr ? 'ساري' : 'Active',
                          selected: _statusFilter == 'active',
                          onTap: () => setSheetState(() => _statusFilter = 'active'),
                        ),
                        _buildChipOption(
                          label: isAr ? 'معلق' : 'Pending',
                          selected: _statusFilter == 'pending',
                          onTap: () => setSheetState(() => _statusFilter = 'pending'),
                        ),
                        _buildChipOption(
                          label: isAr ? 'منتهي' : 'Expired',
                          selected: _statusFilter == 'expired',
                          onTap: () => setSheetState(() => _statusFilter = 'expired'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _loadContracts();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1D4ED8),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          isAr ? 'تطبيق البحث' : 'Apply Contract Filters',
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final total = _contractsResponse?.total ?? _contracts.length;
        final activeCount = _contractsResponse?.activeCount ??
            _contracts
                .where((c) => c.status.toLowerCase() == 'active')
                .length;
        final pendingCount = _contractsResponse?.pendingCount ?? 0;

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: const Color(0xFFF4F7FE),
            body: RefreshIndicator(
              onRefresh: _loadContracts,
              color: const Color(0xFF1D4ED8),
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
                    backgroundColor: const Color(0xFF0C4A6E),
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
                          ? 'عقود الموظفين والشروط'
                          : 'Employee Contracts Hub',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    actions: [
                      IconButton(
                        onPressed: () => _openAdvancedContractSearchSheet(isAr),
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
                        onPressed: _loadContracts,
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
                                  Color(0xFF0C4A6E),
                                  Color(0xFF1D4ED8),
                                  Color(0xFF0D9488),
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
                                    const Color(0xFF38BDF8)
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
                                          horizontal: 14,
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
                                            _buildStatItem(
                                              label: isAr
                                                  ? 'إجمالي العقود'
                                                  : 'Total',
                                              value: '$total',
                                              color: Colors.white,
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatItem(
                                              label: isAr ? 'نشط' : 'Active',
                                              value: '$activeCount',
                                              color: const Color(0xFF6EE7B7),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildStatItem(
                                              label: isAr ? 'معلق' : 'Pending',
                                              value: '$pendingCount',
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

                  // Search & Filter Bar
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
                                  color: const Color(0xFF1D4ED8)
                                      .withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) => _loadContracts(),
                              style:
                                  EmporaTheme.font(isArabic: isAr, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: isAr
                                    ? 'ابحث برقم العقد أو الموظف أو البدلات (سكن، مواصلات)...'
                                    : 'Search by contract #, employee or benefit (e.g. Housing)...',
                                hintStyle: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF1D4ED8),
                                  size: 20,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadContracts();
                                        },
                                      )
                                    : IconButton(
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: Color(0xFF1D4ED8),
                                        ),
                                        onPressed: _loadContracts,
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
                                  label: isAr ? 'الكل' : 'All Contracts',
                                  count: total,
                                  isActive: _statusFilter == 'all',
                                  onTap: () {
                                    setState(() => _statusFilter = 'all');
                                    _loadContracts();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'نشط' : 'Active',
                                  count: activeCount,
                                  isActive: _statusFilter == 'active',
                                  badgeColor: const Color(0xFF10B981),
                                  onTap: () {
                                    setState(() => _statusFilter = 'active');
                                    _loadContracts();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildStatusPill(
                                  label: isAr ? 'معلق' : 'Pending',
                                  count: pendingCount,
                                  isActive: _statusFilter == 'pending',
                                  badgeColor: const Color(0xFFF59E0B),
                                  onTap: () {
                                    setState(() => _statusFilter = 'pending');
                                    _loadContracts();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Contracts List
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF1D4ED8),
                        ),
                      ),
                    )
                  else if (_contracts.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1D4ED8)
                                    .withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.assignment_outlined,
                                size: 42,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isAr
                                  ? 'لا توجد عقود مطابقة للبحث'
                                  : 'No contracts found matching criteria',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF334155),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, idx) {
                            final c = _contracts[idx];
                            return _buildContractLiquidCard(c, isAr);
                          },
                          childCount: _contracts.length,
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

  Widget _buildContractLiquidCard(ContractDetails c, bool isAr) {
    final isActive = c.status.toLowerCase() == 'active';
    final accent =
        isActive ? const Color(0xFF0D9488) : const Color(0xFF2563EB);

    return GestureDetector(
      onTap: () => _openContractDetailsModal(c, isAr),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: 0.24),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.07),
              blurRadius: 18,
              offset: const Offset(0, 6),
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
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1D4ED8), Color(0xFF0D9488)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.30),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_rounded,
                    color: Colors.white,
                    size: 24,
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
                            c.contractNumber.isNotEmpty
                                ? c.contractNumber
                                : 'CNT-1',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isAr
                                  ? c.contractTypeLocalized(true)
                                  : c.contractTypeLocalized(false).toUpperCase(),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? const Color(0xFF10B981)
                                      .withValues(alpha: 0.14)
                                  : const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              isAr
                                  ? c.statusLocalized(true)
                                  : c.statusLocalized(false).toUpperCase(),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isActive
                                    ? const Color(0xFF059669)
                                    : const Color(0xFFD97706),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.employeeDisplayName(isAr).isNotEmpty
                            ? '${c.employeeDisplayName(isAr)} • ${c.employeeNumber}'
                            : (isAr
                                ? 'موظف معتمد بالمنشأة'
                                : 'Certified Employee'),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Salary details commented out as requested
                  // _buildInlineMeta(
                  //   label: isAr ? 'الراتب الأساسي' : 'Basic Salary',
                  //   value: c.basicSalary != null
                  //       ? '${c.basicSalary} ${isAr ? "ر.س" : "SAR"}'
                  //       : '—',
                  //   color: const Color(0xFF0D9488),
                  //   isAr: isAr,
                  // ),
                  Flexible(
                    child: _buildInlineMeta(
                      label: isAr ? 'فترة التجربة' : 'Probation',
                      value: '${c.probationMonths ?? 3} ${isAr ? "أشهر" : "Mos"}',
                      color: const Color(0xFF2563EB),
                      isAr: isAr,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: _buildInlineMeta(
                      label: isAr ? 'تاريخ الانتهاء' : 'End Date',
                      value: _formatDate(c.endDate),
                      color: const Color(0xFF475569),
                      isAr: isAr,
                    ),
                  ),
                ],
              ),
            ),
            if (c.benefits.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: c.localizedBenefits(isAr).map((b) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6B3DF7).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF6B3DF7).withValues(alpha: 0.20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 12,
                          color: Color(0xFF6B3DF7),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          b,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF6B3DF7),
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
      ),
    );
  }

  Widget _buildInlineMeta({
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
            fontSize: 10.5,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem({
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
          color: isActive ? const Color(0xFF1D4ED8) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isActive ? const Color(0xFF1D4ED8) : const Color(0xFFE2E8F0),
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

  Widget _buildGlassBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailCard({
    required String title,
    required IconData icon,
    required Color accent,
    required bool isAr,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildMetricBox({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 11,
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuditRow({
    required String label,
    required String value,
    required bool isAr,
    VoidCallback? onCopy,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onCopy != null) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: onCopy,
                    child: const Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: Color(0xFF0284C7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChipOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1D4ED8) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? const Color(0xFF1D4ED8) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : const Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    if (raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw.split('T').first;
    }
  }
}
