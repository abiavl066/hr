import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../l10n/app_language.dart';
import '../theme/empora_theme.dart';
import '../theme/asset_ui.dart';
import '../models/my_asset_models.dart';
import '../services/app_update_bus.dart';
import '../services/my_asset_service.dart';

/// TODO: unga logo asset path inga podunga (pubspec.yaml la declare pannirukkanum)
const String _kLogoAsset = 'assets/images/logo.png';

class MyAssetScreen extends StatefulWidget {
  final String employeeId;
  final String baseUrl;
  final String token;

  /// Header bell badge count (0 na badge theriyaadhu)
  final int notificationCount;
  final VoidCallback? onNotificationTap;
  final MyAssetData? initialAsset;

  const MyAssetScreen({
    super.key,
    required this.employeeId,
    required this.baseUrl,
    required this.token,
    this.notificationCount = 0,
    this.onNotificationTap,
    this.initialAsset,
  });

  @override
  State<MyAssetScreen> createState() => _MyAssetScreenState();
}

class _MyAssetScreenState extends State<MyAssetScreen>
    with WidgetsBindingObserver {
  late final MyAssetService _service = MyAssetService(
    baseUrl: widget.baseUrl,
    token: widget.token,
  );
  Timer? _autoSyncTimer;
  bool _isSyncing = false;
  late bool _isLoading = widget.initialAsset == null;
  Object? _error;
  late MyAssetData? _data = widget.initialAsset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppUpdateBus.updates.addListener(_onGlobalAppUpdate);
    _load(silent: widget.initialAsset != null);
    _startAutoSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppUpdateBus.updates.removeListener(_onGlobalAppUpdate);
    _autoSyncTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
    }
  }

  void _onGlobalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.assets ||
        type == HrUpdateType.company ||
        type == HrUpdateType.all) {
      _load(silent: true);
    }
  }

  void _startAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || _isSyncing) return;
      _load(silent: true);
    });
  }

  Future<void> _reload() => _load(silent: false);

  Future<void> _load({bool silent = false}) async {
    if (_isSyncing) return;
    _isSyncing = true;
    if (!silent && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      // Token-based endpoint: backend returns only the logged-in user's assets.
      final rows = await _service.fetchMyAssignments();
      final allAssignments = rows.map(MyAssignment.fromJson).toList();

      MyAssetData? result;
      final target = widget.initialAsset?.assignment;

      if (target != null) {
        MyAssignment? matched;
        if (target.id.isNotEmpty) {
          for (final a in allAssignments) {
            if (a.id == target.id) {
              matched = a;
              break;
            }
          }
        }
        matched ??= allAssignments.cast<MyAssignment?>().firstWhere(
          (a) =>
              a != null &&
              a.assetId == target.assetId &&
              a.assignedDate == target.assignedDate &&
              a.returnedDate == target.returnedDate,
          orElse: () => target,
        );

        final current = matched ?? target;
        Map<String, dynamic>? asset =
            widget.initialAsset?.asset ?? current.embeddedAsset;
        if (current.assetId.isNotEmpty) {
          try {
            final fetchedAsset = await _service.fetchAssetById(current.assetId);
            if (fetchedAsset != null && fetchedAsset.isNotEmpty) {
              asset = fetchedAsset;
            }
          } catch (_) {}
        }
        result = MyAssetData(assignment: current, asset: asset);
      } else {
        final active = allAssignments.where((a) => a.isActive).toList()
          ..sort(
            (a, b) => (b.assignedDate ?? DateTime(1900)).compareTo(
              a.assignedDate ?? DateTime(1900),
            ),
          );

        if (active.isNotEmpty) {
          final current = active.first;
          Map<String, dynamic>? asset = current.embeddedAsset;
          if (current.assetId.isNotEmpty) {
            try {
              final fetched = await _service.fetchAssetById(current.assetId);
              if (fetched != null && fetched.isNotEmpty) {
                asset = fetched;
              }
            } catch (_) {}
          }
          result = MyAssetData(assignment: current, asset: asset);
        }
      }

      if (!mounted) return;
      setState(() {
        _data = result;
        _error = null;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent || _data == null) {
        setState(() {
          _error = e;
          _isLoading = false;
        });
      }
    } finally {
      _isSyncing = false;
    }
  }

  void _toggleLanguage(bool isAr) {
    appLanguageController.value = isAr ? AppLanguage.en : AppLanguage.ar;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isAr = lang == AppLanguage.ar;

        return Theme(
          data: EmporaTheme.themeFor(isArabic: isAr),
          child: Directionality(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark.copyWith(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.dark,
                statusBarBrightness: Brightness.light,
              ),
              child: Scaffold(
                backgroundColor: EmporaTheme.bgSurface,
                // No AppBar: custom header lives inside SafeArea
                body: SafeArea(
                  bottom: false,
                  child: Column(
                    children: [
                      _AssetHeader(
                        title: isAr ? 'إدارة الأصول' : 'My Asset',
                        isAr: isAr,
                        notificationCount: widget.notificationCount,
                        onBack: Navigator.canPop(context)
                            ? () => Navigator.maybePop(context)
                            : null,
                        onFlagTap: () => _toggleLanguage(isAr),
                        onBellTap: widget.onNotificationTap,
                      ),
                      Expanded(child: _buildBody(isAr)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(bool isAr) {
    if (_isLoading && _data == null) {
      return const Center(
        child: CircularProgressIndicator(color: EmporaTheme.goldPrimary),
      );
    }
    if (_error != null && _data == null) {
      return _ErrorView(message: '$_error', onRetry: _reload, isAr: isAr);
    }
    final data = _data;
    if (data == null) {
      return _NotFoundView(isAr: isAr, onRefresh: _reload);
    }
    return RefreshIndicator(
      color: EmporaTheme.navyMidnight,
      backgroundColor: EmporaTheme.bgWhite,
      onRefresh: () => _load(silent: true),
      child: _AssetDetail(data: data, isAr: isAr),
    );
  }
}

// ── Header (same style as Employees Directory) ──────────────

class _AssetHeader extends StatelessWidget {
  final String title;
  final bool isAr;
  final int notificationCount;
  final VoidCallback? onBack;
  final VoidCallback? onFlagTap;
  final VoidCallback? onBellTap;

  const _AssetHeader({
    required this.title,
    required this.isAr,
    required this.notificationCount,
    this.onBack,
    this.onFlagTap,
    this.onBellTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: EmporaTheme.bgWhite,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Row(
        children: [
          if (onBack != null) ...[
            _SquareBtn(
              onTap: onBack!,
              child: Icon(
                isAr
                    ? Icons.arrow_forward_ios_rounded
                    : Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: EmporaTheme.navyDeep,
              ),
            ),
            const SizedBox(width: 10),
          ],
          // Logo
          Container(
            width: 38,
            height: 38,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color.fromARGB(255, 255, 255, 255),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: EmporaTheme.goldPrimary.withValues(alpha: 0.7),
              ),
            ),
            child: const Icon(
              Icons.inventory, // ← idhu missing
              size: 20,
              color: Color.fromARGB(255, 86, 86, 94),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmporaTheme.font(
                isArabic: isAr,
                isHeading: true,
                color: EmporaTheme.navyDeep,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          /* const SizedBox(width: 8),
          /// Language flag
          InkWell(
            onTap: onFlagTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: EmporaTheme.bgWhite,
                border: Border.all(
                  color: EmporaTheme.goldPrimary.withValues(alpha: 0.7),
                  width: 1.5,
                ),
              ),
              child: Text(
                isAr ? '🇸🇦' : '🇺🇸',
                style: const TextStyle(fontSize: 22),
              ),
            ),
          ),*/
          const SizedBox(width: 8),
          // Bell + badge
          /*  Stack(
            clipBehavior: Clip.none,
            children: [
              _SquareBtn(
                onTap: onBellTap ?? () {},
                size: 42,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  size: 20,
                  color: EmporaTheme.navyRoyal,
                ),
              ),
              if (notificationCount > 0)
                PositionedDirectional(
                  top: -6,
                  end: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      notificationCount > 99 ? '99+' : '$notificationCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),*/
        ],
      ),
    );
  }
}

class _SquareBtn extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final double size;
  const _SquareBtn({required this.child, required this.onTap, this.size = 38});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFEEF2F8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EmporaTheme.borderSubtle),
        ),
        child: child,
      ),
    );
  }
}

// ── Not found ───────────────────────────────────────────────

class _NotFoundView extends StatelessWidget {
  final bool isAr;
  final VoidCallback onRefresh;
  const _NotFoundView({required this.isAr, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          decoration: BoxDecoration(
            color: EmporaTheme.bgCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: EmporaTheme.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      EmporaTheme.goldLight.withValues(alpha: 0.35),
                      EmporaTheme.goldPrimary.withValues(alpha: 0.14),
                    ],
                  ),
                  border: Border.all(
                    color: EmporaTheme.goldPrimary.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  size: 38,
                  color: EmporaTheme.navyMidnight,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                isAr ? 'لم يتم العثور على أصول' : 'Asset not found',
                style: EmporaTheme.font(
                  isArabic: isAr,
                  isHeading: true,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: EmporaTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isAr
                    ? 'لم يتم تخصيص أي أصل لك حتى الآن.'
                    : 'No asset has been assigned to you yet.',
                textAlign: TextAlign.center,
                style: EmporaTheme.font(
                  isArabic: isAr,
                  color: EmporaTheme.textMuted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 180,
                child: GoldButton(
                  label: isAr ? 'تحديث' : 'Refresh',
                  icon: Icons.refresh_rounded,
                  isArabic: isAr,
                  onPressed: onRefresh,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final bool isAr;
  const _ErrorView({
    required this.message,
    required this.onRetry,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: EmporaTheme.bgCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: EmporaTheme.errorRose.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: EmporaTheme.navyDeep.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: EmporaTheme.errorRose.withValues(alpha: 0.10),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: EmporaTheme.errorRose,
                  size: 36,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: EmporaTheme.font(
                  isArabic: isAr,
                  color: EmporaTheme.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 180,
                child: GoldButton(
                  label: isAr ? 'إعادة المحاولة' : 'Retry',
                  icon: Icons.refresh_rounded,
                  isArabic: isAr,
                  onPressed: onRetry,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Detail ──────────────────────────────────────────────────

class _AssetDetail extends StatelessWidget {
  final MyAssetData data;
  final bool isAr;
  const _AssetDetail({required this.data, required this.isAr});

  static final _fmt = DateFormat('dd MMM yyyy');
  static const _arMonths = [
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

  String _d(DateTime? d) {
    if (d == null) return '—';
    if (!isAr) return _fmt.format(d);
    final day = d.day.toString().padLeft(2, '0');
    final month = _arMonths[d.month - 1];
    return '$day $month ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final a = data.assignment;
    final asset = data.asset ?? <String, dynamic>{};
    final now = DateTime.now();

    final assignedDate = a.assignedDate;
    final expected = a.expectedReturnDate;
    final endRef = a.returnedDate ?? now;
    final daysHeld = assignedDate == null
        ? null
        : endRef.difference(assignedDate).inDays.clamp(0, 999999);
    final overdueDays =
        (a.isActive && expected != null && expected.isBefore(now))
        ? now.difference(expected).inDays
        : 0;

    final warrantyStr = _d(
      DateTime.tryParse('${asset['warrantyEndDate'] ?? ''}'),
    );
    final assetType = data.localizedAssetType(isAr);
    final condition = a.localizedCondition(isAr);
    final location = data.localizedLocation(isAr);
    final statusText = a.localizedStatus(isAr).isNotEmpty
        ? a.localizedStatus(isAr)
        : (!a.isActive ? (isAr ? 'تم الإرجاع' : 'Returned') : '');

    final specTiles = <_AssetSpecItem>[
      _AssetSpecItem(
        icon: Icons.verified_outlined,
        label: isAr ? 'الحالة' : 'Condition',
        value: condition.isEmpty ? '—' : condition,
      ),
      _AssetSpecItem(
        icon: Icons.category_outlined,
        label: isAr ? 'نوع الأصل' : 'Asset Type',
        value: assetType.isEmpty ? '—' : assetType,
      ),
      _AssetSpecItem(
        icon: Icons.qr_code_rounded,
        label: isAr ? 'الرقم التسلسلي / الرمز' : 'Serial / Code',
        value: a.assetCode.isEmpty ? '—' : a.assetCode,
      ),
      _AssetSpecItem(
        icon: Icons.location_on_outlined,
        label: isAr ? 'الموقع' : 'Location',
        value: location.isEmpty ? '—' : location,
      ),
      _AssetSpecItem(
        icon: Icons.shield_outlined,
        label: isAr ? 'انتهاء الضمان' : 'Warranty Ends',
        value: warrantyStr,
      ),
      _AssetSpecItem(
        icon: Icons.person_outline_rounded,
        label: isAr ? 'مُسلَّم من قِبل' : 'Assigned By',
        value: data.localizedAssignedBy(isAr).isEmpty
            ? '—'
            : data.localizedAssignedBy(isAr),
      ),
      if (statusText.isNotEmpty)
        _AssetSpecItem(
          icon: Icons.fact_check_outlined,
          label: isAr ? 'حالة التخصيص' : 'Status',
          value: statusText,
        ),
    ];

    return ListView(
      // Needed so pull-to-refresh works even when content is short.
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: [
        // ── Executive Hero Banner (EmporaTheme Midnight Navy + Liquid Gold) ──
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: EmporaTheme.liquidHeroGradient,
            borderRadius: BorderRadius.circular(24),
            border: EmporaTheme.goldBorder,
            boxShadow: [
              BoxShadow(
                color: EmporaTheme.navyDeep.withValues(alpha: 0.25),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -32,
                right: isAr ? null : -28,
                left: isAr ? -28 : null,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        EmporaTheme.goldPrimary.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.10),
                            border: Border.all(
                              color: EmporaTheme.goldPrimary.withValues(
                                alpha: 0.55,
                              ),
                              width: 1.3,
                            ),
                          ),
                          child: const Icon(
                            Icons.inventory_2_rounded,
                            color: EmporaTheme.goldLight,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data.localizedAssetName(isAr),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  isHeading: true,
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                data.localizedBrandModel(isAr).isEmpty
                                    ? a.assetCode
                                    : data.localizedBrandModel(isAr),
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  color: EmporaTheme.goldLight.withValues(
                                    alpha: 0.90,
                                  ),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (statusText.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          _StatusPill(
                            label: statusText,
                            isAr: isAr,
                            isReturned: !a.isActive,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _HeroChip(
                          icon: Icons.qr_code_2_rounded,
                          label: a.assetCode.isEmpty ? '—' : a.assetCode,
                          isAr: isAr,
                        ),
                        if (assetType.isNotEmpty)
                          _HeroChip(
                            icon: Icons.devices_other_rounded,
                            label: assetType,
                            isAr: isAr,
                          ),
                        if (daysHeld != null)
                          _HeroChip(
                            icon: Icons.schedule_rounded,
                            label: a.isActive
                                ? (isAr
                                      ? (daysHeld == 1
                                            ? 'يوم واحد بحوزتك'
                                            : '$daysHeld يوم بحوزتك')
                                      : '$daysHeld days with you')
                                : (isAr
                                      ? (daysHeld == 1
                                            ? 'مدة الاستخدام: يوم واحد'
                                            : 'مدة الاستخدام: $daysHeld يوم')
                                      : 'Held for $daysHeld days'),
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

        if (overdueDays > 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: EmporaTheme.errorRose.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: EmporaTheme.errorRose.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: EmporaTheme.errorRose.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: EmporaTheme.errorRose,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAr
                        ? 'تأخر موعد الإرجاع بـ $overdueDays يوم'
                        : 'Overdue for return by $overdueDays days',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      color: EmporaTheme.errorRose,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),

        // ── Assignment Dates Card ──
        _AssetSectionCard(
          title: isAr ? 'الجدول الزمني للتخصيص' : 'Assignment Timeline',
          icon: Icons.calendar_month_rounded,
          accent: EmporaTheme.navyMidnight,
          isArabic: isAr,
          child: Column(
            children: [
              _DateRow(
                icon: Icons.event_available_rounded,
                label: isAr ? 'تاريخ التسليم' : 'Assigned Date',
                value: _d(assignedDate),
                isAr: isAr,
              ),
              const Divider(height: 22, color: EmporaTheme.borderSubtle),
              _DateRow(
                icon: Icons.event_rounded,
                label: isAr ? 'تاريخ الإرجاع المتوقع' : 'Expected Return',
                value: _d(expected),
                isAr: isAr,
              ),
              const Divider(height: 22, color: EmporaTheme.borderSubtle),
              _DateRow(
                icon: Icons.assignment_return_rounded,
                label: isAr ? 'تاريخ الإرجاع الفعلي' : 'Returned Date',
                value: _d(a.returnedDate),
                isAr: isAr,
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── Specifications & Handover Details Card ──
        _AssetSectionCard(
          title: isAr ? 'تفاصيل ومواصفات الأصل' : 'Asset Specifications',
          icon: Icons.tune_rounded,
          accent: EmporaTheme.royalBlue,
          isArabic: isAr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SpecTileGrid(items: specTiles, isArabic: isAr),
              if (a.handoverNotes.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                _HandoverNoteBox(
                  label: isAr ? 'ملاحظات التسليم' : 'Handover Notes',
                  note: a.handoverNotes.trim(),
                  isArabic: isAr,
                ),
              ],
              if (a.returnNotes.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                _HandoverNoteBox(
                  label: isAr ? 'ملاحظات الإرجاع' : 'Return Notes',
                  note: a.returnNotes.trim(),
                  isArabic: isAr,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AssetSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accent;
  final bool isArabic;
  final Widget child;

  const _AssetSectionCard({
    required this.title,
    required this.icon,
    required this.accent,
    required this.isArabic,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: EmporaTheme.bgCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.16), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: EmporaTheme.navyDeep.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 5,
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
                  borderRadius: BorderRadius.circular(13),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.15),
                      accent.withValues(alpha: 0.05),
                    ],
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.20)),
                ),
                child: Icon(icon, size: 19, color: accent),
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
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _AssetSpecItem {
  final IconData icon;
  final String label;
  final String value;

  const _AssetSpecItem({
    required this.icon,
    required this.label,
    required this.value,
  });
}

class _SpecTileGrid extends StatelessWidget {
  final List<_AssetSpecItem> items;
  final bool isArabic;

  const _SpecTileGrid({required this.items, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final first = items[i];
      final second = (i + 1 < items.length) ? items[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < items.length ? 10 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SpecTile(item: first, isArabic: isArabic),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: second != null
                    ? _SpecTile(item: second, isArabic: isArabic)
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

class _SpecTile extends StatelessWidget {
  final _AssetSpecItem item;
  final bool isArabic;

  const _SpecTile({required this.item, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: EmporaTheme.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EmporaTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.icon, size: 14, color: EmporaTheme.goldRich),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: EmporaTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EmporaTheme.font(
              isArabic: isArabic,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: EmporaTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HandoverNoteBox extends StatelessWidget {
  final String label;
  final String note;
  final bool isArabic;

  const _HandoverNoteBox({
    required this.label,
    required this.note,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EmporaTheme.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EmporaTheme.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: EmporaTheme.goldPrimary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.sticky_note_2_outlined,
              size: 16,
              color: EmporaTheme.goldDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: EmporaTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  note,
                  style: EmporaTheme.font(
                    isArabic: isArabic,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EmporaTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final bool isAr;
  final bool isReturned;
  const _StatusPill({
    required this.label,
    required this.isAr,
    this.isReturned = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: isReturned
                  ? const Color(0xFFFBBF24)
                  : const Color(0xFF34D399),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isAr;

  const _DateRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: EmporaTheme.goldPrimary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: EmporaTheme.goldDark, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              color: EmporaTheme.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: EmporaTheme.font(
            isArabic: isAr,
            isNumber: !isAr,
            color: EmporaTheme.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _HeroChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isAr;
  const _HeroChip({
    required this.icon,
    required this.label,
    required this.isAr,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: EmporaTheme.goldPrimary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: EmporaTheme.goldLight),
          const SizedBox(width: 6),
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
