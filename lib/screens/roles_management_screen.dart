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

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _roleNameFilterController.text.trim().isNotEmpty ||
      _statusFilter != 'all' ||
      _isSystemFilter != null ||
      _createdFrom.isNotEmpty ||
      _createdTo.isNotEmpty;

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

  void _resetAllFilters() {
    setState(() {
      _searchController.clear();
      _roleNameFilterController.clear();
      _statusFilter = 'all';
      _isSystemFilter = null;
      _createdFrom = '';
      _createdTo = '';
    });
    _loadRoles(page: 1, reset: true);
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

            return Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: DraggableScrollableSheet(
                initialChildSize: 0.86,
                minChildSize: 0.50,
                maxChildSize: 0.95,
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
                                blurRadius: 22,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                top: -36,
                                right: isAr ? null : -28,
                                left: isAr ? -28 : null,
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
                                  22,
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
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Container(
                                          width: 56,
                                          height: 56,
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.10,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(18),
                                            border: EmporaTheme.goldBorder,
                                          ),
                                          child: Icon(
                                            role.isSystem
                                                ? Icons.security_rounded
                                                : Icons
                                                    .admin_panel_settings_rounded,
                                            color: EmporaTheme.goldLight,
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
                                                role.roleNameLocalized(isAr),
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  isHeading: true,
                                                  fontSize: 19,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                role
                                                        .companyDisplayName(isAr)
                                                        .isNotEmpty
                                                    ? role.companyDisplayName(
                                                        isAr,
                                                      )
                                                    : (isAr
                                                        ? 'صلاحيات النظام والأدوار'
                                                        : 'Enterprise Access Role'),
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: EmporaTheme.goldLight
                                                      .withValues(alpha: 0.90),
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
                                              color: EmporaTheme.goldLight,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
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
                                              : EmporaTheme.goldLight,
                                          isAr: isAr,
                                        ),
                                        _buildGlassBadge(
                                          icon: role.isSystem
                                              ? Icons.security_rounded
                                              : Icons.tune_rounded,
                                          label: role.isSystem
                                              ? (isAr
                                                  ? 'دور نظام'
                                                  : 'SYSTEM ROLE')
                                              : (isAr
                                                  ? 'دور مخصص'
                                                  : 'CUSTOM ROLE'),
                                          color: EmporaTheme.goldLight,
                                          isAr: isAr,
                                        ),
                                        _buildGlassBadge(
                                          icon: Icons.vpn_key_rounded,
                                          label: isAr
                                              ? '${role.permissions.length} صلاحيات'
                                              : '${role.permissions.length} Permissions',
                                          color: Colors.white,
                                          isAr: isAr,
                                        ),
                                        if (role.companyCode.isNotEmpty)
                                          _buildGlassBadge(
                                            icon: Icons.tag_rounded,
                                            label: isAr
                                                ? 'الرمز: ${role.companyCode}'
                                                : 'Code: ${role.companyCode}',
                                            color: Colors.white.withValues(
                                              alpha: 0.90,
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

                        // ── Body Content ──
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                            children: [
                              if (role
                                  .descriptionLocalized(isAr)
                                  .isNotEmpty) ...[
                                _buildSectionCard(
                                  title: isAr
                                      ? 'وصف الدور والمسؤوليات'
                                      : 'Role Description & Scope',
                                  icon: Icons.description_rounded,
                                  accent: EmporaTheme.navyMidnight,
                                  isAr: isAr,
                                  child: Text(
                                    role.descriptionLocalized(isAr),
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: EmporaTheme.textSecondary,
                                      height: 1.55,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],

                              // Assigned Permissions Section
                              _buildSectionCard(
                                title: isAr
                                    ? 'الصلاحيات الممنوحة (${role.permissions.length})'
                                    : 'Assigned Permissions (${role.permissions.length})',
                                icon: Icons.verified_user_rounded,
                                accent: EmporaTheme.goldDark,
                                isAr: isAr,
                                child: role.permissions.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.lock_outline_rounded,
                                              size: 18,
                                              color: EmporaTheme.textMuted,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                isAr
                                                    ? 'لا توجد صلاحيات مرتبطة بهذا الدور'
                                                    : 'No permissions assigned to this role',
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 13,
                                                  color: EmporaTheme.textMuted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : Column(
                                        children: role.permissions.map((perm) {
                                          return Container(
                                            margin: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: EmporaTheme.bgSurface,
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                              border: Border.all(
                                                color: EmporaTheme.borderSubtle,
                                              ),
                                            ),
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(
                                                    9,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    gradient: EmporaTheme
                                                        .brandGradient,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      12,
                                                    ),
                                                    border: Border.all(
                                                      color: EmporaTheme
                                                          .goldPrimary
                                                          .withValues(
                                                        alpha: 0.45,
                                                      ),
                                                    ),
                                                  ),
                                                  child: const Icon(
                                                    Icons.key_rounded,
                                                    color:
                                                        EmporaTheme.goldLight,
                                                    size: 16,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              perm.permissionNameLocalized(
                                                                isAr,
                                                              ),
                                                              style: EmporaTheme
                                                                  .font(
                                                                isArabic: isAr,
                                                                isHeading: true,
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color: EmporaTheme
                                                                    .textPrimary,
                                                              ),
                                                            ),
                                                          ),
                                                          if (perm.module
                                                              .isNotEmpty) ...[
                                                            const SizedBox(
                                                              width: 8,
                                                            ),
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                horizontal: 8,
                                                                vertical: 3,
                                                              ),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: EmporaTheme
                                                                    .goldPrimary
                                                                    .withValues(
                                                                  alpha: 0.14,
                                                                ),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                  8,
                                                                ),
                                                                border:
                                                                    Border.all(
                                                                  color: EmporaTheme
                                                                      .goldPrimary
                                                                      .withValues(
                                                                    alpha: 0.35,
                                                                  ),
                                                                ),
                                                              ),
                                                              child: Text(
                                                                isAr
                                                                    ? perm
                                                                        .moduleLocalized(
                                                                        true,
                                                                      )
                                                                    : perm
                                                                        .moduleLocalized(
                                                                        false,
                                                                      )
                                                                        .toUpperCase(),
                                                                style:
                                                                    EmporaTheme
                                                                        .font(
                                                                  isArabic:
                                                                      isAr,
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color: EmporaTheme
                                                                      .goldDark,
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                      if (perm.permissionCode
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 8,
                                                            vertical: 3,
                                                          ),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: Colors.white,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                              7,
                                                            ),
                                                            border: Border.all(
                                                              color: EmporaTheme
                                                                  .borderSubtle,
                                                            ),
                                                          ),
                                                          child: Text(
                                                            isAr
                                                                ? 'الرمز: ${perm.codeLocalized(true)}'
                                                                : 'Code: ${perm.codeLocalized(false)}',
                                                            style: EmporaTheme
                                                                .font(
                                                              isArabic: isAr,
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color: EmporaTheme
                                                                  .navyRoyal,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                      if (perm.description
                                                          .isNotEmpty) ...[
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        Text(
                                                          perm.descriptionLocalized(
                                                            isAr,
                                                          ),
                                                          style:
                                                              EmporaTheme.font(
                                                            isArabic: isAr,
                                                            fontSize: 12,
                                                            height: 1.45,
                                                            color: EmporaTheme
                                                                .textSecondary,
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
                              const SizedBox(height: 14),

                              // Audit & Metadata Info
                              _buildSectionCard(
                                title: isAr
                                    ? 'معلومات التدقيق والإنشاء'
                                    : 'Audit & Enterprise Metadata',
                                icon: Icons.info_outline_rounded,
                                accent: EmporaTheme.navySapphire,
                                isAr: isAr,
                                child: Column(
                                  children: [
                                    _buildMetaRow(
                                      label: isAr ? 'معرف الدور' : 'Role ID',
                                      value: role.id,
                                      isAr: isAr,
                                      onCopy: () {
                                        Clipboard.setData(
                                          ClipboardData(text: role.id),
                                        );
                                        if (mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isAr
                                                    ? 'تم نسخ معرف الدور'
                                                    : 'Role ID copied to clipboard',
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              duration: const Duration(
                                                seconds: 2,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                    if (role.createdByEmail.isNotEmpty) ...[
                                      const Divider(
                                        height: 16,
                                        color: EmporaTheme.borderSubtle,
                                      ),
                                      _buildMetaRow(
                                        label: isAr
                                            ? 'أنشئ بواسطة'
                                            : 'Created By',
                                        value: role.createdByEmail,
                                        isAr: isAr,
                                      ),
                                    ],
                                    if (role.updatedByEmail.isNotEmpty) ...[
                                      const Divider(
                                        height: 16,
                                        color: EmporaTheme.borderSubtle,
                                      ),
                                      _buildMetaRow(
                                        label: isAr
                                            ? 'حُدّث بواسطة'
                                            : 'Updated By',
                                        value: role.updatedByEmail,
                                        isAr: isAr,
                                      ),
                                    ],
                                    if (role.createdAt.isNotEmpty) ...[
                                      const Divider(
                                        height: 16,
                                        color: EmporaTheme.borderSubtle,
                                      ),
                                      _buildMetaRow(
                                        label: isAr
                                            ? 'تاريخ الإنشاء'
                                            : 'Created Date',
                                        value: _formatIsoDate(role.createdAt),
                                        isAr: isAr,
                                      ),
                                    ],
                                    if (role.updatedAt.isNotEmpty) ...[
                                      const Divider(
                                        height: 16,
                                        color: EmporaTheme.borderSubtle,
                                      ),
                                      _buildMetaRow(
                                        label: isAr
                                            ? 'آخر تحديث'
                                            : 'Last Updated',
                                        value: _formatIsoDate(role.updatedAt),
                                        isAr: isAr,
                                      ),
                                    ],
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
              ),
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
            return Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: Container(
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: EmporaTheme.borderSubtle,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: EmporaTheme.brandGradient,
                            borderRadius: BorderRadius.circular(12),
                            border: EmporaTheme.goldBorder,
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: EmporaTheme.goldLight,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isAr
                                ? 'تصفية وبحث متقدم في الأدوار'
                                : 'Advanced Roles Search & Filter',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: EmporaTheme.textPrimary,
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
                          style: TextButton.styleFrom(
                            foregroundColor: EmporaTheme.goldDark,
                          ),
                          child: Text(
                            isAr ? 'إعادة ضبط' : 'Reset',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: EmporaTheme.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _roleNameFilterController,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 13.5,
                        color: EmporaTheme.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: isAr
                            ? 'اسم الدور المحدد'
                            : 'Specific Role Name',
                        labelStyle: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 13,
                          color: EmporaTheme.textMuted,
                        ),
                        prefixIcon: const Icon(
                          Icons.badge_outlined,
                          size: 19,
                          color: EmporaTheme.navyMidnight,
                        ),
                        filled: true,
                        fillColor: EmporaTheme.bgInput,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: EmporaTheme.borderSubtle,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: EmporaTheme.navyMidnight,
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'حالة الدور' : 'Role Status',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: EmporaTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildChoiceChip(
                          label: isAr ? 'الكل' : 'All',
                          selected: _statusFilter == 'all',
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _statusFilter = 'all'),
                        ),
                        const SizedBox(width: 8),
                        _buildChoiceChip(
                          label: isAr ? 'نشط' : 'Active',
                          selected: _statusFilter == 'active',
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _statusFilter = 'active'),
                        ),
                        const SizedBox(width: 8),
                        _buildChoiceChip(
                          label: isAr ? 'غير نشط' : 'Inactive',
                          selected: _statusFilter == 'inactive',
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _statusFilter = 'inactive'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'نوع الدور' : 'Role Type (System / Custom)',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: EmporaTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildChoiceChip(
                          label: isAr ? 'الكل' : 'All',
                          selected: _isSystemFilter == null,
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _isSystemFilter = null),
                        ),
                        const SizedBox(width: 8),
                        _buildChoiceChip(
                          label: isAr ? 'مخصص' : 'Custom',
                          selected: _isSystemFilter == false,
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _isSystemFilter = false),
                        ),
                        const SizedBox(width: 8),
                        _buildChoiceChip(
                          label: isAr ? 'نظام' : 'System',
                          selected: _isSystemFilter == true,
                          isAr: isAr,
                          onTap: () =>
                              setSheetState(() => _isSystemFilter = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: EmporaTheme.buttonGradient,
                          borderRadius: BorderRadius.circular(16),
                          border: EmporaTheme.goldBorder,
                          boxShadow: [
                            BoxShadow(
                              color: EmporaTheme.navyDeep.withValues(
                                alpha: 0.22,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            _loadRoles(page: 1, reset: true);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            isAr ? 'تطبيق الفلتر' : 'Apply Filters',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 14.5,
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
        final counts =
            _rolesResponse?.counts ?? RolesCounts.fromJson({}, _roles);

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            color: EmporaTheme.bgSurface,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: RefreshIndicator(
                onRefresh: () => _loadRoles(page: 1, reset: true),
                color: EmporaTheme.goldPrimary,
                backgroundColor: EmporaTheme.navyMidnight,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    // ── Executive Midnight Navy + Liquid Gold SliverAppBar ──
                    SliverAppBar(
                      expandedHeight: 214,
                      pinned: true,
                      elevation: 0,
                      backgroundColor: EmporaTheme.navyDeep,
                      leadingWidth: 56,
                      leading: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 12),
                        child: IconButton(
                          icon: Container(
                            padding: const EdgeInsets.all(7.5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EmporaTheme.goldPrimary.withValues(
                                  alpha: 0.35,
                                ),
                              ),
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
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      actions: [
                        IconButton(
                          onPressed: () => _openAdvancedSearchSheet(isAr),
                          tooltip: isAr ? 'تصفية متقدمة' : 'Advanced Filters',
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7.5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: EmporaTheme.goldPrimary.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: const Icon(
                                  Icons.tune_rounded,
                                  color: EmporaTheme.goldLight,
                                  size: 18,
                                ),
                              ),
                              if (_hasActiveFilters)
                                Positioned(
                                  top: -1,
                                  right: -1,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: EmporaTheme.goldPrimary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: EmporaTheme.navyDeep,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _loadRoles(page: 1, reset: true),
                          tooltip: isAr ? 'تحديث' : 'Refresh',
                          icon: Container(
                            padding: const EdgeInsets.all(7.5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EmporaTheme.goldPrimary.withValues(
                                  alpha: 0.35,
                                ),
                              ),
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
                                gradient: EmporaTheme.liquidHeroGradient,
                              ),
                            ),
                            // Subtle Liquid Gold & Sapphire Ambient Orbs
                            Positioned(
                              top: -42,
                              right: isAr ? null : -32,
                              left: isAr ? -32 : null,
                              child: Container(
                                width: 175,
                                height: 175,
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
                              bottom: -36,
                              left: isAr ? null : -24,
                              right: isAr ? -24 : null,
                              child: Container(
                                width: 165,
                                height: 165,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      EmporaTheme.navySapphire.withValues(
                                        alpha: 0.45,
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
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  58,
                                  16,
                                  16,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                        left: 2,
                                        right: 2,
                                      ),
                                      child: Text(
                                        isAr
                                            ? 'إدارة صلاحيات الوصول والأدوار المؤسسية'
                                            : 'Enterprise access control & privilege matrix',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: EmporaTheme.goldLight
                                              .withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(
                                          sigmaX: 12,
                                          sigmaY: 12,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.09,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            border: Border.all(
                                              color: EmporaTheme.goldPrimary
                                                  .withValues(alpha: 0.42),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceAround,
                                            children: [
                                              _buildLiquidStatItem(
                                                label: isAr
                                                    ? 'الإجمالي'
                                                    : 'Total',
                                                value: '${counts.total}',
                                                icon: Icons.shield_rounded,
                                                color: Colors.white,
                                                isAr: isAr,
                                              ),
                                              _buildVertDivider(),
                                              _buildLiquidStatItem(
                                                label: isAr ? 'نشط' : 'Active',
                                                value: '${counts.active}',
                                                icon:
                                                    Icons.check_circle_rounded,
                                                color: const Color(0xFF6EE7B7),
                                                isAr: isAr,
                                              ),
                                              _buildVertDivider(),
                                              _buildLiquidStatItem(
                                                label:
                                                    isAr ? 'مخصص' : 'Custom',
                                                value: '${counts.custom}',
                                                icon: Icons.tune_rounded,
                                                color: const Color(0xFF93C5FD),
                                                isAr: isAr,
                                              ),
                                              _buildVertDivider(),
                                              _buildLiquidStatItem(
                                                label:
                                                    isAr ? 'نظام' : 'System',
                                                value: '${counts.system}',
                                                icon: Icons.security_rounded,
                                                color: EmporaTheme.goldLight,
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

                    // ── Search & Filter Bar ──
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                        child: Column(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: EmporaTheme.bgCard,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: EmporaTheme.borderSubtle,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: EmporaTheme.navyDeep.withValues(
                                      alpha: 0.06,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) =>
                                    _loadRoles(page: 1, reset: true),
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 13.5,
                                  color: EmporaTheme.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: isAr
                                      ? 'ابحث باسم الدور أو الوصف أو الصلاحية...'
                                      : 'Search by role name, description or permission...',
                                  hintStyle: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12.5,
                                    color: EmporaTheme.textMuted,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    color: EmporaTheme.navyMidnight,
                                    size: 20,
                                  ),
                                  suffixIcon: _searchController.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                            color: EmporaTheme.textMuted,
                                          ),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() {});
                                            _loadRoles(page: 1, reset: true);
                                          },
                                        )
                                      : IconButton(
                                          icon: const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 18,
                                            color: EmporaTheme.goldDark,
                                          ),
                                          onPressed: () =>
                                              _loadRoles(page: 1, reset: true),
                                        ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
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
                                    isAr: isAr,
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
                                    badgeColor: const Color(0xFF059669),
                                    isAr: isAr,
                                    onTap: () {
                                      setState(() {
                                        _statusFilter =
                                            _statusFilter == 'active'
                                                ? 'all'
                                                : 'active';
                                      });
                                      _loadRoles(page: 1, reset: true);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterPill(
                                    label: isAr ? 'غير نشط' : 'Inactive',
                                    count: counts.inactive,
                                    isActive: _statusFilter == 'inactive',
                                    badgeColor: EmporaTheme.goldDark,
                                    isAr: isAr,
                                    onTap: () {
                                      setState(() {
                                        _statusFilter =
                                            _statusFilter == 'inactive'
                                                ? 'all'
                                                : 'inactive';
                                      });
                                      _loadRoles(page: 1, reset: true);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterPill(
                                    label: isAr ? 'أدوار مخصصة' : 'Custom',
                                    count: counts.custom,
                                    isActive: _isSystemFilter == false,
                                    badgeColor: EmporaTheme.navySapphire,
                                    isAr: isAr,
                                    onTap: () {
                                      setState(() {
                                        _isSystemFilter =
                                            _isSystemFilter == false
                                                ? null
                                                : false;
                                      });
                                      _loadRoles(page: 1, reset: true);
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  _buildFilterPill(
                                    label: isAr ? 'أدوار النظام' : 'System',
                                    count: counts.system,
                                    isActive: _isSystemFilter == true,
                                    badgeColor: EmporaTheme.navyMidnight,
                                    isAr: isAr,
                                    onTap: () {
                                      setState(() {
                                        _isSystemFilter =
                                            _isSystemFilter == true
                                                ? null
                                                : true;
                                      });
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

                    // ── Roles List ──
                    if (_loading)
                      const SliverFillRemaining(
                        child: Center(
                          child: CircularProgressIndicator(
                            color: EmporaTheme.navyMidnight,
                          ),
                        ),
                      )
                    else if (_roles.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 28,
                            ),
                            decoration: BoxDecoration(
                              color: EmporaTheme.bgCard,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: EmporaTheme.borderSubtle,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: EmporaTheme.navyDeep.withValues(
                                    alpha: 0.06,
                                  ),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    gradient: EmporaTheme.brandGradient,
                                    shape: BoxShape.circle,
                                    border: EmporaTheme.goldBorder,
                                  ),
                                  child: const Icon(
                                    Icons.admin_panel_settings_outlined,
                                    size: 36,
                                    color: EmporaTheme.goldLight,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  isAr
                                      ? 'لا توجد أدوار مطابقة للبحث'
                                      : 'No roles found matching criteria',
                                  textAlign: TextAlign.center,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: EmporaTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAr
                                      ? 'جرّب تعديل كلمات البحث أو إعادة ضبط الفلاتر.'
                                      : 'Try adjusting your search keywords or resetting filters.',
                                  textAlign: TextAlign.center,
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 12.5,
                                    color: EmporaTheme.textMuted,
                                  ),
                                ),
                                if (_hasActiveFilters) ...[
                                  const SizedBox(height: 16),
                                  OutlinedButton.icon(
                                    onPressed: _resetAllFilters,
                                    icon: const Icon(
                                      Icons.restart_alt_rounded,
                                      size: 17,
                                    ),
                                    label: Text(
                                      isAr
                                          ? 'إعادة ضبط الفلاتر'
                                          : 'Reset Filters',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: EmporaTheme.navyMidnight,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: EmporaTheme.navyMidnight,
                                      side: const BorderSide(
                                        color: EmporaTheme.goldPrimary,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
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
          ),
        );
      },
    );
  }

  Widget _buildRoleLiquidCard(RoleItem role, bool isAr) {
    final isActive = role.status.toLowerCase() == 'active';
    final isAdmin =
        role.isSystem || role.roleName.toLowerCase().contains('admin');

    return GestureDetector(
      onTap: () => _openRoleDetailsById(role, isAr),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: EmporaTheme.bgCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isAdmin
                ? EmporaTheme.goldPrimary.withValues(alpha: 0.45)
                : EmporaTheme.borderSubtle,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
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
                    gradient: isAdmin
                        ? EmporaTheme.liquidHeroGradient
                        : const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              EmporaTheme.navyMidnight,
                              EmporaTheme.navySapphire,
                            ],
                          ),
                    borderRadius: BorderRadius.circular(15),
                    border: isAdmin ? EmporaTheme.goldBorder : null,
                    boxShadow: [
                      BoxShadow(
                        color: EmporaTheme.navyDeep.withValues(alpha: 0.22),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isAdmin
                        ? Icons.security_rounded
                        : Icons.verified_user_rounded,
                    color: isAdmin ? EmporaTheme.goldLight : Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 13),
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
                                fontWeight: FontWeight.w800,
                                color: EmporaTheme.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? const Color(0xFF059669)
                                      .withValues(alpha: 0.12)
                                  : EmporaTheme.goldPrimary
                                      .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isActive
                                    ? const Color(0xFF059669)
                                        .withValues(alpha: 0.28)
                                    : EmporaTheme.goldPrimary
                                        .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isActive
                                        ? const Color(0xFF059669)
                                        : EmporaTheme.goldDark,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  isActive
                                      ? (isAr ? 'نشط' : 'ACTIVE')
                                      : (isAr ? 'غير نشط' : 'INACTIVE'),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isActive
                                        ? const Color(0xFF047857)
                                        : EmporaTheme.goldDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: role.isSystem
                                  ? EmporaTheme.goldPrimary
                                      .withValues(alpha: 0.14)
                                  : EmporaTheme.navyMidnight
                                      .withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              role.isSystem
                                  ? (isAr ? 'نظام' : 'SYSTEM')
                                  : (isAr ? 'مخصص' : 'CUSTOM'),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: role.isSystem
                                    ? EmporaTheme.goldDark
                                    : EmporaTheme.navyRoyal,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              role.companyDisplayName(isAr).isNotEmpty
                                  ? '${role.companyDisplayName(isAr)} (${role.companyCode})'
                                  : (isAr
                                      ? 'منشأة الموارد البشرية'
                                      : 'Enterprise Role'),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 11.5,
                                color: EmporaTheme.textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: EmporaTheme.bgSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: EmporaTheme.borderSubtle),
                ),
                child: Text(
                  role.descriptionLocalized(isAr),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12,
                    height: 1.45,
                    color: EmporaTheme.textSecondary,
                  ),
                ),
              ),
            ],
            if (role.permissions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...role.permissions.take(3).map((p) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: EmporaTheme.navyMidnight.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: EmporaTheme.navyMidnight.withValues(
                            alpha: 0.14,
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.vpn_key_rounded,
                            size: 12,
                            color: EmporaTheme.goldDark,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            p.permissionNameLocalized(isAr),
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: EmporaTheme.navyMidnight,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (role.permissions.length > 3)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4.5,
                      ),
                      decoration: BoxDecoration(
                        gradient: EmporaTheme.brandGradient,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: EmporaTheme.goldPrimary.withValues(
                            alpha: 0.50,
                          ),
                        ),
                      ),
                      child: Text(
                        '+${role.permissions.length - 3}',
                        style: EmporaTheme.font(
                          isArabic: false,
                          isNumber: true,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: EmporaTheme.goldLight,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, color: EmporaTheme.borderSubtle),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 14,
                  color: EmporaTheme.textMuted,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    role.createdByEmail.isNotEmpty
                        ? role.createdByEmail
                        : (isAr ? 'النظام' : 'System'),
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 11.5,
                      color: EmporaTheme.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  _formatIsoDate(role.createdAt),
                  style: EmporaTheme.font(
                    isArabic: false,
                    isNumber: true,
                    fontSize: 11,
                    color: EmporaTheme.textMuted,
                    fontWeight: FontWeight.w600,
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
                    isAr
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 16,
                    color: EmporaTheme.navyMidnight,
                  ),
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
            Icon(icon, size: 13.5, color: color),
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
          style: EmporaTheme.font(
            isArabic: false,
            isNumber: true,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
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
      color: EmporaTheme.goldPrimary.withValues(alpha: 0.25),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required int count,
    required bool isActive,
    Color? badgeColor,
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: isActive ? EmporaTheme.brandGradient : null,
          color: isActive ? null : EmporaTheme.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: isActive
              ? EmporaTheme.goldBorder
              : Border.all(color: EmporaTheme.borderSubtle),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: EmporaTheme.navyDeep.withValues(alpha: 0.20),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: EmporaTheme.navyDeep.withValues(alpha: 0.03),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: isActive ? Colors.white : EmporaTheme.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
              decoration: BoxDecoration(
                color: isActive
                    ? EmporaTheme.goldPrimary.withValues(alpha: 0.24)
                    : (badgeColor ?? EmporaTheme.textMuted)
                        .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: EmporaTheme.font(
                  isArabic: false,
                  isNumber: true,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: isActive
                      ? EmporaTheme.goldLight
                      : (badgeColor ?? EmporaTheme.textSecondary),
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
    required bool isAr,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: EmporaTheme.goldPrimary.withValues(alpha: 0.35),
        ),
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
                  border: Border.all(color: accent.withValues(alpha: 0.22)),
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
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: EmporaTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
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
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 12,
                color: EmporaTheme.textMuted,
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
                    style: EmporaTheme.font(
                      isArabic: false,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: EmporaTheme.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onCopy != null) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: onCopy,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: EmporaTheme.goldPrimary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.copy_rounded,
                        size: 13,
                        color: EmporaTheme.goldDark,
                      ),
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
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8.5),
        decoration: BoxDecoration(
          gradient: selected ? EmporaTheme.brandGradient : null,
          color: selected ? null : EmporaTheme.bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? EmporaTheme.goldBorder
              : Border.all(color: EmporaTheme.borderSubtle),
        ),
        child: Text(
          label,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? Colors.white : EmporaTheme.textSecondary,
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
