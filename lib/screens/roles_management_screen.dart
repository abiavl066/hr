import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class RolesManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final AuthService? authService;
  final VoidCallback? onBack;

  const RolesManagementScreen({
    super.key,
    required this.session,
    this.authService,
    this.onBack,
  });

  @override
  State<RolesManagementScreen> createState() => _RolesManagementScreenState();
}

class _RolesManagementScreenState extends State<RolesManagementScreen> {
  late final AuthService _authService;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _roleNameFilterController =
      TextEditingController();

  RolesListResponse? _rolesResponse;
  List<RoleItem> _roles = [];
  bool _loading = true;

  // Filters
  String _statusFilter = 'all'; // 'all', 'active', 'inactive'
  bool? _isSystemFilter; // null = all, true = system, false = custom
  String _createdFrom = '';
  String _createdTo = '';

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _loadRoles(page: 1, reset: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _roleNameFilterController.dispose();
    super.dispose();
  }

  Future<void> _loadRoles({int page = 1, bool reset = false}) async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (reset) {
      setState(() => _loading = true);
    }

    final res = await _authService.fetchRoles(
      accessToken: token,
      page: page,
      limit: 20,
      search: _searchController.text.trim(),
      roleName: _roleNameFilterController.text.trim(),
      status: _statusFilter != 'all' ? _statusFilter : null,
      isSystem: _isSystemFilter,
      createdFrom: _createdFrom,
      createdTo: _createdTo,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _rolesResponse = res;
      if (reset) {
        _roles = List<RoleItem>.from(res.data);
      } else {
        _roles.addAll(res.data);
      }
    });
  }

  Future<void> _openRoleDetailsById(RoleItem initialRole, bool isAr) async {
    RoleItem role = initialRole;
    final token = widget.session.tokens?.accessToken ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        bool fetchingDetail = true;
        bool triggeredFetch = false;

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!triggeredFetch) {
              triggeredFetch = true;
              _authService
                  .fetchRoleById(roleId: initialRole.id, accessToken: token)
                  .then((fresh) {
                if (ctx.mounted) {
                  setSheetState(() {
                    if (fresh != null) role = fresh;
                    fetchingDetail = false;
                  });
                }
              });
            }

            final isActive = role.status.toLowerCase() == 'active';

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
                      // Liquid Gradient Top Header
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(32)),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF311068),
                              Color(0xFF5B21B6),
                              Color(0xFF2563EB),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF5B21B6)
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
                                      width: 1.2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.admin_panel_settings_rounded,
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
                                        role.roleNameLocalized(isAr),
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          isHeading: true,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        role.companyDisplayName(isAr).isNotEmpty
                                            ? role.companyDisplayName(isAr)
                                            : (isAr
                                                ? 'صلاحيات النظام والأدوار'
                                                : 'Enterprise Access Role'),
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
                                if (fetchingDetail)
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
                                      ? Icons.check_circle_rounded
                                      : Icons.pause_circle_rounded,
                                  label: isActive
                                      ? (isAr ? 'نشط' : 'ACTIVE')
                                      : (isAr ? 'غير نشط' : 'INACTIVE'),
                                  color: isActive
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFCD34D),
                                ),
                                _buildGlassBadge(
                                  icon: role.isSystem
                                      ? Icons.security_rounded
                                      : Icons.tune_rounded,
                                  label: role.isSystem
                                      ? (isAr ? 'دور نظام' : 'SYSTEM ROLE')
                                      : (isAr ? 'دور مخصص' : 'CUSTOM ROLE'),
                                  color: Colors.white,
                                ),
                                _buildGlassBadge(
                                  icon: Icons.vpn_key_rounded,
                                  label: isAr
                                      ? '${role.permissions.length} صلاحيات'
                                      : '${role.permissions.length} Permissions',
                                  color: const Color(0xFF67E8F9),
                                ),
                                if (role.companyCode.isNotEmpty)
                                  _buildGlassBadge(
                                    icon: Icons.tag_rounded,
                                    label: isAr
                                        ? 'الرمز: ${role.companyCode}'
                                        : 'Code: ${role.companyCode}',
                                    color: Colors.white,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Body Content
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (role.descriptionLocalized(isAr).isNotEmpty) ...[
                              _buildSectionCard(
                                title: isAr ? 'وصف الدور والمسؤوليات' : 'Role Description & Scope',
                                icon: Icons.description_rounded,
                                accent: const Color(0xFF6B3DF7),
                                isAr: isAr,
                                child: Text(
                                  role.descriptionLocalized(isAr),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF334155),
                                    height: 1.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            // Assigned Permissions Section
                            _buildSectionCard(
                              title: isAr
                                  ? 'الصلاحيات الممنوحة (${role.permissions.length})'
                                  : 'Assigned Permissions (${role.permissions.length})',
                              icon: Icons.verified_user_rounded,
                              accent: const Color(0xFF2563EB),
                              isAr: isAr,
                              child: role.permissions.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 12),
                                      child: Text(
                                        isAr
                                            ? 'لا توجد صلاحيات مرتبطة بهذا الدور'
                                            : 'No permissions assigned to this role',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 13,
                                          color: const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    )
                                  : Column(
                                      children: role.permissions.map((perm) {
                                        return Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 10),
                                          padding: const EdgeInsets.all(14),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF8FAFC),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: const Color(0xFF2563EB)
                                                  .withValues(alpha: 0.18),
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(9),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF2563EB)
                                                      .withValues(alpha: 0.10),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Icon(
                                                  Icons.key_rounded,
                                                  color: Color(0xFF2563EB),
                                                  size: 18,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            perm.permissionNameLocalized(isAr),
                                                            style:
                                                                EmporaTheme.font(
                                                              isArabic: isAr,
                                                              fontSize: 13.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              color: const Color(
                                                                  0xFF0F172A),
                                                            ),
                                                          ),
                                                        ),
                                                        if (perm.module
                                                            .isNotEmpty)
                                                          Container(
                                                            padding:
                                                                const EdgeInsets
                                                                    .symmetric(
                                                              horizontal: 8,
                                                              vertical: 3,
                                                            ),
                                                            decoration:
                                                                BoxDecoration(
                                                              color: const Color(
                                                                      0xFF6B3DF7)
                                                                  .withValues(
                                                                      alpha:
                                                                          0.12),
                                                              borderRadius:
                                                                  BorderRadius
                                                                      .circular(
                                                                          8),
                                                            ),
                                                            child: Text(
                                                              isAr
                                                                  ? perm.moduleLocalized(true)
                                                                  : perm.moduleLocalized(false).toUpperCase(),
                                                              style: EmporaTheme.font(
                                                                isArabic: isAr,
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color: const Color(
                                                                    0xFF6B3DF7),
                                                              ),
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    if (perm.permissionCode
                                                        .isNotEmpty) ...[
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        isAr
                                                            ? 'الرمز: ${perm.codeLocalized(true)}'
                                                            : 'Code: ${perm.codeLocalized(false)}',
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color:
                                                              const Color(0xFF64748B),
                                                        ),
                                                      ),
                                                    ],
                                                    if (perm.description
                                                        .isNotEmpty) ...[
                                                      const SizedBox(height: 6),
                                                      Text(
                                                        perm.descriptionLocalized(isAr),
                                                        style: EmporaTheme.font(
                                                          isArabic: isAr,
                                                          fontSize: 12,
                                                          color: const Color(
                                                              0xFF475569),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                            const SizedBox(height: 16),

                            // Audit & Metadata Info
                            _buildSectionCard(
                              title: isAr
                                  ? 'معلومات التدقيق والإنشاء'
                                  : 'Audit & Enterprise Metadata',
                              icon: Icons.info_outline_rounded,
                              accent: const Color(0xFF0D9488),
                              isAr: isAr,
                              child: Column(
                                children: [
                                  _buildMetaRow(
                                    label: isAr ? 'معرف الدور' : 'Role ID',
                                    value: role.id,
                                    isAr: isAr,
                                    onCopy: () {
                                      Clipboard.setData(
                                          ClipboardData(text: role.id));
                                    },
                                  ),
                                  if (role.createdByEmail.isNotEmpty)
                                    _buildMetaRow(
                                      label:
                                          isAr ? 'أنشئ بواسطة' : 'Created By',
                                      value: role.createdByEmail,
                                      isAr: isAr,
                                    ),
                                  if (role.updatedByEmail.isNotEmpty)
                                    _buildMetaRow(
                                      label:
                                          isAr ? 'حُدّث بواسطة' : 'Updated By',
                                      value: role.updatedByEmail,
                                      isAr: isAr,
                                    ),
                                  if (role.createdAt.isNotEmpty)
                                    _buildMetaRow(
                                      label: isAr
                                          ? 'تاريخ الإنشاء'
                                          : 'Created Date',
                                      value: _formatIsoDate(role.createdAt),
                                      isAr: isAr,
                                    ),
                                  if (role.updatedAt.isNotEmpty)
                                    _buildMetaRow(
                                      label:
                                          isAr ? 'آخر تحديث' : 'Last Updated',
                                      value: _formatIsoDate(role.updatedAt),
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

  void _openAdvancedSearchSheet(bool isAr) {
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
                          color: const Color(0xFF6B3DF7).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.tune_rounded,
                          color: Color(0xFF6B3DF7),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isAr
                              ? 'تصفية وبحث متقدم في الأدوار'
                              : 'Advanced Roles Search & Filter',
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
                            _roleNameFilterController.clear();
                            _statusFilter = 'all';
                            _isSystemFilter = null;
                            _createdFrom = '';
                            _createdTo = '';
                          });
                        },
                        child: Text(isAr ? 'إعادة ضبط' : 'Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _roleNameFilterController,
                    style: EmporaTheme.font(isArabic: isAr, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: isAr ? 'اسم الدور المحدد' : 'Specific Role Name',
                      prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isAr ? 'نوع الدور' : 'Role Type (System / Custom)',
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
                      _buildChoiceChip(
                        label: isAr ? 'الكل' : 'All',
                        selected: _isSystemFilter == null,
                        onTap: () => setSheetState(() => _isSystemFilter = null),
                      ),
                      const SizedBox(width: 8),
                      _buildChoiceChip(
                        label: isAr ? 'مخصص' : 'Custom',
                        selected: _isSystemFilter == false,
                        onTap: () =>
                            setSheetState(() => _isSystemFilter = false),
                      ),
                      const SizedBox(width: 8),
                      _buildChoiceChip(
                        label: isAr ? 'نظام' : 'System',
                        selected: _isSystemFilter == true,
                        onTap: () =>
                            setSheetState(() => _isSystemFilter = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _loadRoles(page: 1, reset: true);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6B3DF7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        isAr ? 'تطبيق الفلتر' : 'Apply Filters',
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final counts = _rolesResponse?.counts ?? RolesCounts.fromJson({}, _roles);

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: const Color(0xFFF4F7FE),
            body: RefreshIndicator(
              onRefresh: () => _loadRoles(page: 1, reset: true),
              color: const Color(0xFF6B3DF7),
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
                    backgroundColor: const Color(0xFF311068),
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
                      isAr ? 'الأدوار والصلاحيات' : 'Roles & Permissions',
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
                        onPressed: () => _openAdvancedSearchSheet(isAr),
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
                        onPressed: () => _loadRoles(page: 1, reset: true),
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
                                  Color(0xFF230B4E),
                                  Color(0xFF5B21B6),
                                  Color(0xFF2563EB),
                                ],
                              ),
                            ),
                          ),
                          // Liquid Glowing Orbs
                          Positioned(
                            top: -40,
                            right: -30,
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFFEC4899)
                                        .withValues(alpha: 0.42),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: -30,
                            left: -20,
                            child: Container(
                              width: 150,
                              height: 150,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    const Color(0xFF00F5FF)
                                        .withValues(alpha: 0.35),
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
                                              .withValues(alpha: 0.14),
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
                                            _buildLiquidStatItem(
                                              label: isAr ? 'الإجمالي' : 'Total',
                                              value: '${counts.total}',
                                              icon: Icons.shield_rounded,
                                              color: Colors.white,
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildLiquidStatItem(
                                              label: isAr ? 'نشط' : 'Active',
                                              value: '${counts.active}',
                                              icon: Icons.check_circle_rounded,
                                              color: const Color(0xFF6EE7B7),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildLiquidStatItem(
                                              label: isAr ? 'مخصص' : 'Custom',
                                              value: '${counts.custom}',
                                              icon: Icons.tune_rounded,
                                              color: const Color(0xFF67E8F9),
                                              isAr: isAr,
                                            ),
                                            _buildVertDivider(),
                                            _buildLiquidStatItem(
                                              label: isAr ? 'نظام' : 'System',
                                              value: '${counts.system}',
                                              icon: Icons.security_rounded,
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
                                  color: const Color(0xFF5B21B6)
                                      .withValues(alpha: 0.05),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) =>
                                  _loadRoles(page: 1, reset: true),
                              style:
                                  EmporaTheme.font(isArabic: isAr, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: isAr
                                    ? 'ابحث باسم الدور أو الوصف أو الصلاحية...'
                                    : 'Search by role name, description or permission...',
                                hintStyle: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: Color(0xFF6B3DF7),
                                  size: 20,
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.close_rounded,
                                            size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadRoles(page: 1, reset: true);
                                        },
                                      )
                                    : IconButton(
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: Color(0xFF6B3DF7),
                                        ),
                                        onPressed: () =>
                                            _loadRoles(page: 1, reset: true),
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
                                _buildFilterPill(
                                  label: isAr ? 'الكل' : 'All Roles',
                                  count: counts.total,
                                  isActive: _statusFilter == 'all' &&
                                      _isSystemFilter == null,
                                  onTap: () {
                                    setState(() {
                                      _statusFilter = 'all';
                                      _isSystemFilter = null;
                                    });
                                    _loadRoles(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'نشط' : 'Active',
                                  count: counts.active,
                                  isActive: _statusFilter == 'active',
                                  badgeColor: const Color(0xFF10B981),
                                  onTap: () {
                                    setState(() => _statusFilter = 'active');
                                    _loadRoles(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'غير نشط' : 'Inactive',
                                  count: counts.inactive,
                                  isActive: _statusFilter == 'inactive',
                                  badgeColor: const Color(0xFFF59E0B),
                                  onTap: () {
                                    setState(() => _statusFilter = 'inactive');
                                    _loadRoles(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'أدوار مخصصة' : 'Custom',
                                  count: counts.custom,
                                  isActive: _isSystemFilter == false,
                                  badgeColor: const Color(0xFF2563EB),
                                  onTap: () {
                                    setState(() => _isSystemFilter = false);
                                    _loadRoles(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'أدوار النظام' : 'System',
                                  count: counts.system,
                                  isActive: _isSystemFilter == true,
                                  badgeColor: const Color(0xFF7C3AED),
                                  onTap: () {
                                    setState(() => _isSystemFilter = true);
                                    _loadRoles(page: 1, reset: true);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Roles List
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF6B3DF7),
                        ),
                      ),
                    )
                  else if (_roles.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6B3DF7)
                                    .withValues(alpha: 0.10),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 44,
                                color: Color(0xFF6B3DF7),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isAr
                                  ? 'لا توجد أدوار مطابقة للبحث'
                                  : 'No roles found matching criteria',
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
                            final role = _roles[idx];
                            return _buildRoleLiquidCard(role, isAr);
                          },
                          childCount: _roles.length,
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

  Widget _buildRoleLiquidCard(RoleItem role, bool isAr) {
    final isActive = role.status.toLowerCase() == 'active';
    final isAdmin = role.roleName.toLowerCase().contains('admin');
    final accent = isAdmin
        ? const Color(0xFF7C3AED)
        : const Color(0xFF2563EB);

    return GestureDetector(
      onTap: () => _openRoleDetailsById(role, isAr),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: accent.withValues(alpha: 0.22),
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
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isAdmin
                          ? const [Color(0xFF6B21A8), Color(0xFF9333EA)]
                          : const [Color(0xFF1D4ED8), Color(0xFF0284C7)],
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
                  child: Icon(
                    isAdmin
                        ? Icons.security_rounded
                        : Icons.verified_user_rounded,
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
                          Expanded(
                            child: Text(
                              role.roleNameLocalized(isAr),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                isHeading: true,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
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
                              isActive
                                  ? (isAr ? 'نشط' : 'ACTIVE')
                                  : (isAr ? 'غير نشط' : 'INACTIVE'),
                              style: TextStyle(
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
                      const SizedBox(height: 3),
                      Text(
                        role.companyDisplayName(isAr).isNotEmpty
                            ? '${role.companyDisplayName(isAr)} (${role.companyCode})'
                            : (isAr ? 'منشأة الموارد البشرية' : 'Enterprise Role'),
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
              ],
            ),
            if (role.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  role.descriptionLocalized(isAr),
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12,
                    color: const Color(0xFF475569),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...role.permissions.take(3).map((p) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: accent.withValues(alpha: 0.20)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.vpn_key_rounded, size: 12, color: accent),
                        const SizedBox(width: 5),
                        Text(
                          p.permissionNameLocalized(isAr),
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (role.permissions.length > 3)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '+${role.permissions.length - 3}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.person_outline_rounded,
                    size: 13, color: const Color(0xFF94A3B8)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    role.createdByEmail.isNotEmpty
                        ? role.createdByEmail
                        : (isAr ? 'النظام' : 'System'),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  _formatIsoDate(role.createdAt),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF94A3B8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  isAr
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  size: 18,
                  color: accent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiquidStatItem({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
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

  Widget _buildFilterPill({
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
          color: isActive ? const Color(0xFF5B21B6) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color:
                isActive ? const Color(0xFF5B21B6) : const Color(0xFFE2E8F0),
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: const Color(0xFF5B21B6).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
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

  Widget _buildSectionCard({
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
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.05),
            blurRadius: 12,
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

  Widget _buildMetaRow({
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
                fontWeight: FontWeight.w600,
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
                      color: Color(0xFF0D9488),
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

  Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF6B3DF7) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                selected ? const Color(0xFF6B3DF7) : const Color(0xFFCBD5E1),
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

  String _formatIsoDate(String raw) {
    if (raw.isEmpty) return '—';
    try {
      final dt = DateTime.parse(raw).toLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return raw.split('T').first;
    }
  }
}
