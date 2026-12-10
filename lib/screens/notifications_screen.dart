import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/auth_service.dart';
import '../theme/empora_theme.dart';

class NotificationsScreen extends StatefulWidget {
  final LoginResponse session;
  final VoidCallback? onBack;

  const NotificationsScreen({super.key, required this.session, this.onBack});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final AuthService _authService = AuthService();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  bool _loadingMore = false;
  String _activeFilter = 'all'; // 'all', 'mine', 'unread', 'read'
  int _currentPage = 1;

  NotificationsListResponse? _notificationsResponse;
  final List<NotificationItem> _notifications = [];
  int? _myNotificationsCount;

  @override
  void initState() {
    super.initState();
    _loadNotifications(page: 1, reset: true);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_loadingMore &&
          (_notificationsResponse?.pagination.hasNextPage ?? false)) {
        _loadNotifications(page: _currentPage + 1, reset: false);
      }
    }
  }

  String _resolveUserId() {
    return widget.session.user?.id ?? '';
  }

  String _readDynamicString(dynamic target, String Function(dynamic d) getter) {
    if (target == null) return '';
    try {
      final value = getter(target);
      return value?.toString().trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  Set<String> _resolveCurrentUserIds() {
    final ids = <String>{};
    final baseId = _resolveUserId().trim().toLowerCase();
    if (baseId.isNotEmpty) ids.add(baseId);

    final user = widget.session.user;
    if (user != null) {
      for (final candidate in [
        _readDynamicString(user, (u) => u.employeeId),
        _readDynamicString(user, (u) => u.empId),
        _readDynamicString(user, (u) => u.employee?.id),
      ]) {
        final normalized = candidate.toLowerCase();
        if (normalized.isNotEmpty) ids.add(normalized);
      }
    }
    return ids;
  }

  Set<String> _resolveCurrentUserNamesAndEmails() {
    final terms = <String>{};
    final user = widget.session.user;
    if (user == null) return terms;

    final firstName = _readDynamicString(user, (u) => u.firstName);
    final lastName = _readDynamicString(user, (u) => u.lastName);
    final combinedName = '$firstName $lastName'.trim();

    for (final candidate in [
      _readDynamicString(user, (u) => u.name),
      _readDynamicString(user, (u) => u.fullName),
      combinedName,
      _readDynamicString(user, (u) => u.username),
      _readDynamicString(user, (u) => u.email),
    ]) {
      final normalized = candidate.toLowerCase();
      if (normalized.length >= 3) terms.add(normalized);
    }
    return terms;
  }

  bool _isMyNotification(NotificationItem item) {
    final myIds = _resolveCurrentUserIds();
    if (myIds.isNotEmpty) {
      for (final targetId in [
        _readDynamicString(item, (n) => n.userId),
        _readDynamicString(item, (n) => n.recipientId),
        _readDynamicString(item, (n) => n.targetUserId),
        _readDynamicString(item, (n) => n.employeeId),
        _readDynamicString(item, (n) => n.empId),
        _readDynamicString(item, (n) => n.toUserId),
        _readDynamicString(item, (n) => n.assignedTo),
      ]) {
        final normalized = targetId.toLowerCase();
        if (normalized.isNotEmpty && myIds.contains(normalized)) {
          return true;
        }
      }
    }

    final myTerms = _resolveCurrentUserNamesAndEmails();
    if (myTerms.isNotEmpty) {
      final empName = item.employeeName.trim().toLowerCase();
      if (empName.isNotEmpty) {
        for (final term in myTerms) {
          if (empName == term ||
              empName.contains(term) ||
              term.contains(empName)) {
            return true;
          }
        }
      }

      final titleEn = item.localizedTitle(false).toLowerCase();
      final titleAr = item.localizedTitle(true).toLowerCase();
      final msgEn = item.localizedMessage(false).toLowerCase();
      final msgAr = item.localizedMessage(true).toLowerCase();

      for (final term in myTerms) {
        if (titleEn.contains(term) ||
            titleAr.contains(term) ||
            msgEn.contains(term) ||
            msgAr.contains(term)) {
          return true;
        }
      }
    }

    return false;
  }

  List<NotificationItem> get _visibleNotifications {
    if (_activeFilter != 'mine') return _notifications;
    return _notifications.where(_isMyNotification).toList();
  }

  void _recalculateMyCountFromLoaded() {
    final mineIds = _notifications
        .where(_isMyNotification)
        .map((n) => n.id)
        .toSet();
    if (_activeFilter == 'all' || _activeFilter == 'mine') {
      final hasMore = _notificationsResponse?.pagination.hasNextPage ?? false;
      final currentMine = mineIds.length;
      if (!hasMore) {
        _myNotificationsCount = currentMine;
      } else if (_myNotificationsCount == null ||
          currentMine > _myNotificationsCount!) {
        _myNotificationsCount = currentMine;
      }
    }
  }

  Future<void> _loadNotifications({int page = 1, bool reset = false}) async {
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    if (reset) {
      setState(() {
        _loading = true;
        _currentPage = 1;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    bool? filterIsRead;
    if (_activeFilter == 'unread') filterIsRead = false;
    if (_activeFilter == 'read') filterIsRead = true;

    final querySearch = _searchController.text.trim();

    final res = await _authService.fetchNotifications(
      accessToken: token,
      page: page,
      limit: 15,
      isRead: filterIsRead,
      search: querySearch.isNotEmpty ? querySearch : null,
    );

    if (!mounted) return;

    setState(() {
      _loading = false;
      _loadingMore = false;
      _notificationsResponse = res;
      _currentPage = page;

      if (reset) {
        _notifications
          ..clear()
          ..addAll(res.data);
      } else {
        final existingIds = _notifications.map((n) => n.id).toSet();
        for (final item in res.data) {
          if (!existingIds.contains(item.id)) {
            _notifications.add(item);
            existingIds.add(item.id);
          }
        }
      }
      _recalculateMyCountFromLoaded();
    });

    if (_activeFilter == 'mine' &&
        _visibleNotifications.length < 15 &&
        res.pagination.hasNextPage) {
      await _loadNotifications(page: page + 1, reset: false);
    }
  }

  Future<void> _markSingleAsRead(NotificationItem item) async {
    if (item.isRead) return;
    final token = widget.session.tokens?.accessToken ?? '';
    if (token.isEmpty) return;

    // Optimistically update locally
    setState(() {
      final index = _notifications.indexWhere((n) => n.id == item.id);
      if (index != -1 && !_notifications[index].isRead) {
        _notifications[index] = item.copyWith(
          isRead: true,
          readAt: DateTime.now().toIso8601String(),
        );
        if (_notificationsResponse != null) {
          final prev = _notificationsResponse!.counts;
          _notificationsResponse = NotificationsListResponse(
            success: _notificationsResponse!.success,
            message: _notificationsResponse!.message,
            counts: NotificationCounts(
              total: prev.total,
              unread: prev.unread > 0 ? prev.unread - 1 : 0,
              read: prev.read + 1,
            ),
            pagination: _notificationsResponse!.pagination,
            data: List<NotificationItem>.from(_notifications),
            raw: _notificationsResponse!.raw,
          );
        }
      }
    });

    await _authService.markNotificationAsRead(item.id, accessToken: token);
  }

  Future<void> _markAllAsRead(bool isAr) async {
    final token = widget.session.tokens?.accessToken ?? '';
    final uId = _resolveUserId();
    if (token.isEmpty || uId.isEmpty) return;

    // Optimistically mark all in current list
    setState(() {
      for (var i = 0; i < _notifications.length; i++) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    });

    final res = await _authService.markAllNotificationsAsRead(
      uId,
      accessToken: token,
    );
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res.message.isNotEmpty
              ? res.message
              : (isAr
                    ? 'تم تحديد جميع الإشعارات كمقروءة'
                    : 'All notifications marked as read'),
          style: EmporaTheme.font(isArabic: isAr),
        ),
        backgroundColor: const Color(0xFF10B981),
      ),
    );

    _loadNotifications(page: 1, reset: true);
  }

  void _openNotificationDetailsSheet(NotificationItem item, bool isAr) {
    _markSingleAsRead(item);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final profile = _getNotificationVisual(item);

        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
              const SizedBox(height: 16),
              Row(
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
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: profile.primaryColor.withValues(alpha: 0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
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
                          item.localizedTitle(isAr),
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isHeading: true,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.timeAgo(isAr),
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 11,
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
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  item.localizedMessage(isAr),
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13.5,
                    color: const Color(0xFF334155),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _buildDetailBadge(
                    label: isAr ? 'القسم: ' : 'Module: ',
                    value: item.moduleLabel(isAr),
                    color: profile.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  _buildDetailBadge(
                    label: isAr ? 'الأولوية: ' : 'Priority: ',
                    value: item.priority,
                    color: item.priority == 'HIGH' || item.priority == 'URGENT'
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF64748B),
                  ),
                ],
              ),
              if (item.employeeName.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 14,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${isAr ? "الموظف: " : "Employee: "}${item.employeeName}',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: EmporaTheme.buttonGradient,
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                      width: 1.1,
                    ),
                  ),
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      isAr ? 'إغلاق' : 'Close',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailBadge({
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label$value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  _NotificationVisual _getNotificationVisual(NotificationItem item) {
    if (item.priority == 'HIGH' || item.priority == 'URGENT') {
      return const _NotificationVisual(
        icon: Icons.priority_high_rounded,
        gradient: [Color(0xFFDC2626), Color(0xFFEF4444)],
        primaryColor: Color(0xFFDC2626),
      );
    }

    switch (item.relatedModule) {
      case 'employee':
        return const _NotificationVisual(
          icon: Icons.badge_rounded,
          gradient: [Color(0xFF07152B), Color(0xFF0C2340), Color(0xFF133863)],
          primaryColor: Color(0xFF0C2340),
        );
      case 'leave':
        return const _NotificationVisual(
          icon: Icons.beach_access_rounded,
          gradient: [Color(0xFF059669), Color(0xFF10B981)],
          primaryColor: Color(0xFF059669),
        );
      case 'attendance':
        return const _NotificationVisual(
          icon: Icons.fingerprint_rounded,
          gradient: [Color(0xFFD97706), Color(0xFFF59E0B)],
          primaryColor: Color(0xFFD97706),
        );
      case 'company':
      case 'contract':
        return const _NotificationVisual(
          icon: Icons.business_rounded,
          gradient: [Color(0xFF0284C7), Color(0xFF38BDF8)],
          primaryColor: Color(0xFF0284C7),
        );
      case 'loan':
        return const _NotificationVisual(
          icon: Icons.account_balance_wallet_rounded,
          gradient: [Color(0xFF07152B), Color(0xFF0C2340), Color(0xFF133863)],
          primaryColor: Color(0xFF0C2340),
        );
      default:
        return const _NotificationVisual(
          icon: Icons.notifications_active_rounded,
          gradient: [Color(0xFF7C3AED), Color(0xFF8B5CF6)],
          primaryColor: Color(0xFF7C3AED),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;
        final counts =
            _notificationsResponse?.counts ?? const NotificationCounts();
        final visibleNotifications = _visibleNotifications;
        final myCount =
            _myNotificationsCount ??
            _notifications.where(_isMyNotification).length;

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: const Color(0xFFF8FAFC),
            body: SafeArea(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  // Top Sliver App Bar
                  SliverAppBar(
                    expandedHeight: 180,
                    pinned: true,
                    floating: false,
                    elevation: 0,
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    leadingWidth: 60,
                    titleSpacing: 10,
                    leading: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 28),
                      child: IconButton(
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
                    ),
                    title: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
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
                                isAr ? 'الإشعارات' : 'Notifications',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  isHeading: true,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                isAr
                                    ? 'مركز الإشعارات والتنبيهات المباشرة'
                                    : 'Live updates and announcements',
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
                      ],
                    ),
                    actions: [
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.done_all_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        tooltip: isAr ? 'تحديد الكل كمقروء' : 'Mark all read',
                        onPressed: () => _markAllAsRead(isAr),
                      ),
                      IconButton(
                        icon: Container(
                          padding: const EdgeInsets.all(7),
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
                        tooltip: isAr ? 'تحديث' : 'Refresh',
                        onPressed: () =>
                            _loadNotifications(page: 1, reset: true),
                      ),
                      const SizedBox(width: 24),
                    ],
                    flexibleSpace: Container(
                      // Left/right margin for the blue header box only
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0C2340),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: FlexibleSpaceBar(
                        background: Container(
                          decoration: BoxDecoration(
                            gradient: EmporaTheme.liquidHeroGradient,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 44),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _buildSummaryStat(
                                        label: isAr ? 'الإجمالي' : 'Total',
                                        value: counts.total.toString(),
                                        icon: Icons.notifications_none_rounded,
                                        isAr: isAr,
                                      ),
                                      Container(
                                        width: 1,
                                        height: 24,
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                      _buildSummaryStat(
                                        label: isAr ? 'غير مقروءة' : 'Unread',
                                        value: counts.unread.toString(),
                                        icon: Icons.mark_email_unread_rounded,
                                        highlightColor: const Color(0xFFFCA5A5),
                                        isAr: isAr,
                                      ),
                                      Container(
                                        width: 1,
                                        height: 24,
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                      _buildSummaryStat(
                                        label: isAr ? 'مقروءة' : 'Read',
                                        value: counts.read.toString(),
                                        icon: Icons.mark_email_read_rounded,
                                        highlightColor: const Color(0xFF86EFAC),
                                        isAr: isAr,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Filters & Search Sticky Header
                  SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Search Box
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _searchController,
                              onSubmitted: (_) =>
                                  _loadNotifications(page: 1, reset: true),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 13,
                              ),
                              decoration: InputDecoration(
                                hintText: isAr
                                    ? 'البحث في الإشعارات...'
                                    : 'Search notifications...',
                                hintStyle: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 12.5,
                                  color: const Color(0xFF94A3B8),
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  size: 19,
                                  color: Color(0xFF6366F1),
                                ),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                          color: Color(0xFF94A3B8),
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          _loadNotifications(
                                            page: 1,
                                            reset: true,
                                          );
                                        },
                                      )
                                    : null,
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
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
                                _buildFilterPill(
                                  label: isAr ? 'الكل' : 'All',
                                  count: counts.total,
                                  isActive: _activeFilter == 'all',
                                  onTap: () {
                                    setState(() => _activeFilter = 'all');
                                    _loadNotifications(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'إشعاراتي' : 'My Notifications',
                                  count: myCount,
                                  isActive: _activeFilter == 'mine',
                                  badgeColor: const Color(0xFF6366F1),
                                  onTap: () {
                                    setState(() => _activeFilter = 'mine');
                                    _loadNotifications(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'غير مقروءة' : 'Unread',
                                  count: counts.unread,
                                  isActive: _activeFilter == 'unread',
                                  badgeColor: const Color(0xFFEF4444),
                                  onTap: () {
                                    setState(() => _activeFilter = 'unread');
                                    _loadNotifications(page: 1, reset: true);
                                  },
                                ),
                                const SizedBox(width: 8),
                                _buildFilterPill(
                                  label: isAr ? 'مقروءة' : 'Read',
                                  count: counts.read,
                                  isActive: _activeFilter == 'read',
                                  badgeColor: const Color(0xFF10B981),
                                  onTap: () {
                                    setState(() => _activeFilter = 'read');
                                    _loadNotifications(page: 1, reset: true);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Notifications List
                  if (_loading)
                    const SliverFillRemaining(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF0C2340),
                        ),
                      ),
                    )
                  else if (visibleNotifications.isEmpty)
                    SliverFillRemaining(
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEEF2FF),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.notifications_off_rounded,
                                size: 40,
                                color: Color(0xFF0C2340),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _activeFilter == 'mine'
                                  ? (isAr
                                        ? 'لا توجد إشعارات خاصة بك حالياً'
                                        : 'No notifications related to you')
                                  : (isAr
                                        ? 'لا توجد إشعارات حالياً'
                                        : 'No notifications found'),
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF334155),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAr
                                  ? 'سيتم إشعارك فور حدوث أي تحديث جديد'
                                  : 'You will be notified when updates occur',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (listCtx, index) {
                            if (index == visibleNotifications.length) {
                              return _loadingMore
                                  ? const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(16),
                                        child: CircularProgressIndicator(
                                          color: Color(0xFF0C2340),
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink();
                            }

                            final item = visibleNotifications[index];
                            final visual = _getNotificationVisual(item);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: item.isRead
                                    ? Colors.white
                                    : const Color(0xFFF0F5FF),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: item.isRead
                                      ? const Color(0xFFF1F5F9)
                                      : const Color(0xFFD4AF37)
                                            .withValues(alpha: 0.45),
                                  width: item.isRead ? 1 : 1.3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: item.isRead ? 0.02 : 0.05,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  onTap: () =>
                                      _openNotificationDetailsSheet(item, isAr),
                                  borderRadius: BorderRadius.circular(16),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // Module Icon
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: visual.gradient,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: visual.primaryColor
                                                    .withValues(alpha: 0.25),
                                                blurRadius: 6,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            visual.icon,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),

                                        // Content Column
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      item.localizedTitle(isAr),
                                                      style: EmporaTheme.font(
                                                        isArabic: isAr,
                                                        fontSize: 13.5,
                                                        fontWeight: item.isRead
                                                            ? FontWeight.w700
                                                            : FontWeight.w900,
                                                        color: const Color(
                                                          0xFF0F172A,
                                                        ),
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  if (!item.isRead)
                                                    Container(
                                                      width: 9,
                                                      height: 9,
                                                      decoration: BoxDecoration(
                                                        gradient:
                                                            const LinearGradient(
                                                              colors: [
                                                                Color(
                                                                  0xFFD4AF37,
                                                                ),
                                                                Color(
                                                                  0xFFF9DC7A,
                                                                ),
                                                              ],
                                                            ),
                                                        shape: BoxShape.circle,
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color:
                                                                const Color(
                                                                  0xFFD4AF37,
                                                                ).withValues(
                                                                  alpha: 0.6,
                                                                ),
                                                            blurRadius: 4,
                                                            spreadRadius: 1,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                item.localizedMessage(isAr),
                                                style: EmporaTheme.font(
                                                  isArabic: isAr,
                                                  fontSize: 12,
                                                  color: const Color(
                                                    0xFF475569,
                                                  ),
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: visual.primaryColor
                                                          .withValues(
                                                            alpha: 0.10,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      item.moduleLabel(isAr),
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            visual.primaryColor,
                                                      ),
                                                    ),
                                                  ),
                                                  if (item.priority == 'HIGH' ||
                                                      item.priority ==
                                                          'URGENT') ...[
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                          0xFFFEF2F2,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        item.priority,
                                                        style: const TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: Color(
                                                            0xFFDC2626,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                  const Spacer(),
                                                  Text(
                                                    item.timeAgo(isAr),
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: Color(0xFF94A3B8),
                                                      fontWeight:
                                                          FontWeight.w600,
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
                            );
                          },
                          childCount:
                              visibleNotifications.length +
                              (_notificationsResponse?.pagination.hasNextPage ??
                                      false
                                  ? 1
                                  : 0),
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

  Widget _buildSummaryStat({
    required String label,
    required String value,
    required IconData icon,
    Color? highlightColor,
    required bool isAr,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: highlightColor ?? Colors.white.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.85),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: EmporaTheme.font(
            isArabic: isAr,
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: highlightColor ?? Colors.white,
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPill({
    required String label,
    required int count,
    required bool isActive,
    Color? badgeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: isActive ? EmporaTheme.buttonGradient : null,
          color: isActive ? null : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? const Color(0xFFD4AF37).withValues(alpha: 0.65)
                : const Color(0xFFE2E8F0),
            width: isActive ? 1.1 : 1.0,
          ),
          boxShadow: [
            if (isActive) ...[
              BoxShadow(
                color: const Color(0xFF07152B).withValues(alpha: 0.30),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 1),
              ),
            ] else
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
          ],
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
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isActive
                      ? Colors.white.withValues(alpha: 0.25)
                      : (badgeColor?.withValues(alpha: 0.15) ??
                            const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  count > 99 ? '99+' : count.toString(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: isActive
                        ? Colors.white
                        : (badgeColor ?? const Color(0xFF475569)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationVisual {
  final IconData icon;
  final List<Color> gradient;
  final Color primaryColor;

  const _NotificationVisual({
    required this.icon,
    required this.gradient,
    required this.primaryColor,
  });
}
