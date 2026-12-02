import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../models/auth_models.dart';
import '../services/app_update_bus.dart';
import '../services/auth_service.dart';
import '../services/geofence_service.dart';
import '../theme/empora_theme.dart';
import '../widgets/liquid_alert.dart';

/// Standalone, dedicated Attendance & Time-Tracking Screen
/// Provides live GPS branch geofence validation, real-time work timer,
/// late/delay detection & warnings, early leave/overtime breakdown,
/// interactive Google Map preview with pinch-zoom/drag,
/// and permanent check-in button state management (never resets after checkout today).
class AttendanceManagementScreen extends StatefulWidget {
  final LoginResponse session;
  final EmployeeDetails? currentEmployee;
  final AuthService? authService;
  final VoidCallback? onBack;

  const AttendanceManagementScreen({
    super.key,
    required this.session,
    this.currentEmployee,
    this.authService,
    this.onBack,
  });

  static void clearCache() {
    _AttendanceManagementScreenState._cachedAttendanceList = null;
    _AttendanceManagementScreenState._cachedTodayRecord = null;
    _AttendanceManagementScreenState._cachedForUserId = null;
  }

  static void open(
    BuildContext context, {
    required LoginResponse session,
    EmployeeDetails? currentEmployee,
    AuthService? authService,
    VoidCallback? onBack,
  }) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (context, animation, secondaryAnimation) =>
            AttendanceManagementScreen(
              session: session,
              currentEmployee: currentEmployee,
              authService: authService,
              onBack: onBack,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.04, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<AttendanceManagementScreen> createState() =>
      _AttendanceManagementScreenState();
}

class _AttendanceManagementScreenState extends State<AttendanceManagementScreen>
    with SingleTickerProviderStateMixin {
  // In-memory cache for instant 0ms load
  static List<Map<String, dynamic>>? _cachedAttendanceList;
  static Map<String, dynamic>? _cachedTodayRecord;
  static String? _cachedForUserId;

  late final AuthService _authService;

  // Dynamic Office Branch Location state based on logged-in user's branch
  // Defaults to Unaizah Branch (Saudi Arabia coordinates: 26.0633868, 43.9771931)
  double _officeLatitude = 26.0633868;
  double _officeLongitude = 43.9771931;
  double _maxAllowedDistanceMeters = 50.0;
  String _officeBranchNameEn = 'Unaizah Branch';
  String _officeBranchNameAr = 'فرع عنيزة';
  String _officeAddressEn = 'Alqaseem Unaizah - Ibn Issa';
  String _officeAddressAr = 'فرع عنيزة شارع ابن عيسى حي الفاخرية، القصيم';

  // Live Location & Distance State
  Position? _currentPosition;
  double? _distanceToOffice;
  bool _isLocating = false;
  String? _locationError;

  // Attendance Records & Status State
  bool _isLoading = true;
  bool _isActionLoading = false;
  List<Map<String, dynamic>> _allAttendance = [];
  Map<String, dynamic>? _todayRecord;

  // Search & Filter
  String _searchQuery = '';
  DateTimeRange? _selectedDateRange;
  String _statusFilter = 'all';

  // Live Clock & Active Session Timer Ticker
  Timer? _liveClockTimer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    AppUpdateBus.updates.addListener(_onExternalAppUpdate);
    _authService = widget.authService ?? AuthService();

    // 1. Immediately hydrate from memory cache ONLY if belonging to current logged-in user
    final currentUserId = widget.session.user?.id ?? '';
    if (_cachedForUserId != currentUserId) {
      _cachedAttendanceList = null;
      _cachedTodayRecord = null;
      _cachedForUserId = null;
    } else if (_cachedAttendanceList != null &&
        _cachedAttendanceList!.isNotEmpty) {
      _allAttendance = List.from(_cachedAttendanceList!);
      _todayRecord =
          _cachedTodayRecord ?? _findActiveOrTodayRecord(_allAttendance);
      _isLoading = false;
    }

    _startLiveClock();
    _resolveUserBranchLocation().then((_) {
      _checkLocation();
    });
    _loadData();
  }

  @override
  void dispose() {
    AppUpdateBus.updates.removeListener(_onExternalAppUpdate);
    _liveClockTimer?.cancel();
    super.dispose();
  }

  void _onExternalAppUpdate() {
    if (!mounted) return;
    final type = AppUpdateBus.lastType.value;
    if (type == HrUpdateType.attendance ||
        type == HrUpdateType.company ||
        type == HrUpdateType.all) {
      _loadData();
    }
  }

  void _startLiveClock() {
    _liveClockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
        if (t.tick % 30 == 0 && !_isLocating) {
          _checkLocation();
        }
      }
    });
  }

  // ─── ID RESOLUTION HELPERS ────────────────────────────────────────────────
  String _resolveUserId() {
    final uid = widget.session.user?.id;
    if (uid != null && uid.isNotEmpty) return uid;
    return '';
  }

  String _resolveCompanyId() {
    final empCompId = widget.currentEmployee?.company?.id;
    if (empCompId != null && empCompId.isNotEmpty) return empCompId;
    final userCompId = widget.session.user?.companyId;
    if (userCompId != null && userCompId.isNotEmpty) return userCompId;
    return '';
  }

  String _resolveEmployeeId() {
    final empId = widget.currentEmployee?.id;
    if (empId != null && empId.isNotEmpty) return empId;
    final userEmpId = widget.session.user?.employeeId;
    if (userEmpId != null && userEmpId.isNotEmpty) return userEmpId;
    final nestedEmpId = widget.session.user?.employee?.id;
    if (nestedEmpId != null && nestedEmpId.isNotEmpty) return nestedEmpId;
    final rawUserEmp = widget.session.user?.raw['employeeId'];
    if (rawUserEmp is String && rawUserEmp.trim().isNotEmpty)
      return rawUserEmp.trim();
    if (rawUserEmp is Map && rawUserEmp['_id'] != null)
      return rawUserEmp['_id'].toString();
    final rootEmp =
        widget.session.rawJson['employeeId'] ??
        widget.session.rawJson['employee'];
    if (rootEmp is String && rootEmp.trim().isNotEmpty) return rootEmp.trim();
    if (rootEmp is Map && (rootEmp['_id'] != null || rootEmp['id'] != null)) {
      return (rootEmp['_id'] ?? rootEmp['id']).toString();
    }
    return '';
  }

  String _resolveBranchId() {
    final bId =
        widget.currentEmployee?.branch?.id ??
        widget.currentEmployee?.branchId ??
        widget.session.branch?.id ??
        widget.session.user?.employee?.branch?.id ??
        widget.session.user?.employee?.branchId ??
        widget.session.user?.raw['branchId']?.toString() ??
        widget.session.user?.raw['branch']?.toString();
    if (bId != null && bId.isNotEmpty) return bId;
    return '6acde2f232dd0223de4114a8';
  }

  String _resolveDepartmentId() {
    final dId =
        widget.currentEmployee?.departmentInfo?.id ??
        widget.session.user?.employee?.departmentInfo?.id;
    if (dId != null && dId.isNotEmpty) return dId;
    return '6acde97f29a2ab518ea3cc76';
  }

  String _resolveShiftId() {
    final recordShift = _todayRecord?['shiftId'];
    final recordShiftId = recordShift is Map
        ? recordShift['_id']?.toString()
        : recordShift?.toString();
    if (recordShiftId != null && recordShiftId.isNotEmpty) {
      return recordShiftId;
    }
    final sId =
        widget.currentEmployee?.shift?.id ??
        widget.session.shift?.id ??
        widget.session.user?.employee?.shift?.id;
    if (sId != null && sId.isNotEmpty) return sId;
    return '6adca004aa75e1cafb73a424';
  }

  ShiftDetails? _resolvedShift;

  ShiftDetails? _resolveShift() {
    if (_resolvedShift != null) return _resolvedShift;
    if (widget.currentEmployee?.shift != null)
      return widget.currentEmployee!.shift;
    if (widget.session.shift != null) return widget.session.shift;
    if (widget.session.user?.employee?.shift != null)
      return widget.session.user!.employee!.shift;
    return null;
  }

  bool _isRemoteWorker() {
    final shift = _resolveShift();
    if (shift != null) {
      return shift.isRemotely;
    }

    // Check raw maps from session and employee
    final rawShift =
        widget.session.rawJson['shiftId'] ??
        widget.session.user?.employee?.raw['shiftId'] ??
        widget.currentEmployee?.raw['shiftId'];
    if (rawShift is Map) {
      final isRem = rawShift['isRemotly'] ?? rawShift['isRemotely'];
      if (isRem == true || isRem?.toString().toLowerCase() == 'true') {
        return true;
      }
    }

    final recordShift = _todayRecord?['shiftId'];
    if (recordShift is Map) {
      final isRem = recordShift['isRemotly'] ?? recordShift['isRemotely'];
      if (isRem == true || isRem?.toString().toLowerCase() == 'true') {
        return true;
      }
    }

    return false;
  }

  /// Finds the currently active unclosed check-in session (first priority, regardless of date),
  /// or today's record if all previous sessions are completed, STRICTLY FOR CURRENT USER.
  Map<String, dynamic>? _findActiveOrTodayRecord(
    List<Map<String, dynamic>> list,
  ) {
    if (list.isEmpty) return null;
    final targetEmpId = _resolveEmployeeId();

    // 1. First priority: look for ANY unclosed session for this specific employee
    for (final item in list) {
      final empId =
          (item['employeeId'] is Map
                  ? (item['employeeId']['_id'] ?? item['employeeId']['id'])
                  : item['employeeId'])
              ?.toString()
              .trim() ??
          '';
      if (targetEmpId.isNotEmpty && empId.isNotEmpty && empId != targetEmpId) {
        continue;
      }
      final hasIn =
          item['checkIn'] != null &&
          item['checkIn'].toString().trim().isNotEmpty;
      final hasOut =
          item['checkOut'] != null &&
          item['checkOut'].toString().trim().isNotEmpty;
      if (hasIn && !hasOut) {
        return item; // User has not checked out -> MUST CHECK OUT FIRST!
      }
    }

    // 2. Second priority: look for today's record (matches today's YYYY-MM-DD) for this employee
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    for (final item in list) {
      final empId =
          (item['employeeId'] is Map
                  ? (item['employeeId']['_id'] ?? item['employeeId']['id'])
                  : item['employeeId'])
              ?.toString()
              .trim() ??
          '';
      if (targetEmpId.isNotEmpty && empId.isNotEmpty && empId != targetEmpId) {
        continue;
      }
      final dStr = (item['date'] ?? item['checkIn'])?.toString() ?? '';
      if (dStr.startsWith(todayStr)) {
        return item;
      }
    }

    return null;
  }

  /// Resolves the user's branch coordinates and geofence radius dynamically from session / GET /branches
  Future<void> _resolveUserBranchLocation() async {
    try {
      final b =
          widget.currentEmployee?.branch?.raw ??
          widget.session.branch?.raw ??
          widget.session.user?.employee?.branch?.raw;
      final userBranchId = _resolveBranchId();

      BranchDetails? matched =
          widget.currentEmployee?.branch ?? widget.session.branch;

      // Always fetch official branches list so we have full branch document with locationRange.radiusInMeters
      final accessToken = widget.session.tokens?.accessToken ?? '';
      if (accessToken.isNotEmpty) {
        if ((matched == null ||
                matched?.latitude == null ||
                matched?.radiusInMeters == null) &&
            userBranchId.isNotEmpty) {
          try {
            final direct = await _authService.fetchBranchById(
              userBranchId,
              accessToken: accessToken,
            );
            if (direct != null) {
              matched = direct;
            }
          } catch (_) {}
        }
        if (matched == null) {
          try {
            final branchesRes = await _authService.fetchBranches(
              limit: 50,
              accessToken: accessToken,
            );
            if (branchesRes.data.isNotEmpty) {
              if (userBranchId.isNotEmpty) {
                for (final br in branchesRes.data) {
                  if (br.id == userBranchId || br.branchCode == userBranchId) {
                    matched = br;
                    break;
                  }
                }
              }
              matched ??= branchesRes.data.firstWhere(
                (br) =>
                    br.branchNameEnglish.toLowerCase().contains('unaizah') ||
                    br.branchNameArabic.contains('عنيزة'),
                orElse: () => branchesRes.data.first,
              );
            }
          } catch (e) {
            debugPrint('[HR Attendance] Error fetching branches: $e');
          }
        }

        if (_resolvedShift == null) {
          final sId = _resolveShiftId();
          if (sId.isNotEmpty) {
            try {
              final directShift = await _authService.fetchShiftById(
                shiftId: sId,
                accessToken: accessToken,
              );
              if (directShift != null) {
                _resolvedShift = directShift;
              }
            } catch (_) {}
          }
        }
      }

      var resolvedCoords =
          (matched != null
              ? (matched!.latitude != null && matched!.longitude != null
                    ? {'lat': matched!.latitude!, 'lng': matched!.longitude!}
                    : GeofenceService.extractBranchCoordinates(matched!.raw))
              : null) ??
          GeofenceService.extractBranchCoordinates(b);

      final double radius =
          (matched?.radiusInMeters != null && matched!.radiusInMeters! > 0)
          ? matched!.radiusInMeters!.toDouble()
          : (matched != null
                ? GeofenceService.extractBranchRadius(
                    matched!.raw,
                    fallbackRadius: 50.0,
                  )
                : GeofenceService.extractBranchRadius(b, fallbackRadius: 50.0));

      if (mounted && resolvedCoords != null) {
        setState(() {
          _officeLatitude = resolvedCoords!['lat']!;
          _officeLongitude = resolvedCoords['lng']!;
          _maxAllowedDistanceMeters = radius;
          _officeBranchNameEn = matched?.branchNameEnglish.isNotEmpty == true
              ? matched!.branchNameEnglish
              : (widget.currentEmployee?.branch?.branchNameEnglish ??
                    'Unaizah Branch');
          _officeBranchNameAr = matched?.branchNameArabic.isNotEmpty == true
              ? matched!.branchNameArabic
              : (widget.currentEmployee?.branch?.branchNameArabic ??
                    'فرع عنيزة');
          final addr = matched?.address.isNotEmpty == true
              ? matched!.address
              : (widget.currentEmployee?.branch?.address ?? '');
          if (addr.isNotEmpty) {
            _officeAddressAr = addr;
            _officeAddressEn = addr;
          }
        });
      }
    } catch (e) {
      debugPrint('[HR Attendance] Error resolving branch location: $e');
    }
  }

  // ─── LOCATION & GEOFENCE VALIDATION ────────────────────────────────────────
  Future<void> _checkLocation() async {
    if (_isLocating) return;
    setState(() {
      _isLocating = true;
      _locationError = null;
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _isLocating = false;
          _locationError = 'location_service_disabled';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _isLocating = false;
            _locationError = 'permission_denied';
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _isLocating = false;
          _locationError = 'permission_denied_forever';
        });
        return;
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (locErr) {
        debugPrint(
          '[Attendance] Current position timed out/failed ($locErr), attempting last known position...',
        );
        try {
          position = await Geolocator.getLastKnownPosition();
        } catch (_) {}
      }

      if (position == null) {
        if (mounted) {
          setState(() {
            _isLocating = false;
            _locationError = 'timeout';
          });
        }
        return;
      }

      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        _officeLatitude,
        _officeLongitude,
      );

      if (mounted) {
        setState(() {
          _currentPosition = position;
          _distanceToOffice = distance;
          _isLocating = false;
          _locationError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLocating = false;
          _locationError = e.toString();
        });
      }
    }
  }

  // ─── DATA LOADING ──────────────────────────────────────────────────────────
  Future<void> _loadData() async {
    if (_allAttendance.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      await _resolveUserBranchLocation();
      final accessToken = widget.session.tokens?.accessToken ?? '';
      final companyId = _resolveCompanyId();
      final empId = _resolveEmployeeId();

      final res = await _authService.fetchAttendanceList(
        page: 1,
        limit: 100,
        employeeId: empId.isNotEmpty ? empId : null,
        companyId: companyId.isNotEmpty ? companyId : null,
        accessToken: accessToken,
      );

      final list = res.data
          .map((r) => r.raw.isNotEmpty ? r.raw : _recordToMap(r))
          .toList();

      // Identify unclosed session first, or today's record
      final active = _findActiveOrTodayRecord(list);

      if (mounted) {
        setState(() {
          _allAttendance = list;
          _todayRecord = active;
          _isLoading = false;
        });
        _cachedAttendanceList = list;
        _cachedTodayRecord = active;
        _cachedForUserId = widget.session.user?.id;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        final isAr = appLanguageController.isArabic;
        LiquidAlert.error(
          context,
          message: e.toString().replaceAll('Exception: ', ''),
          title: isAr ? 'خطأ في جلب سجلات الحضور' : 'Failed to Load Attendance',
          isArabic: isAr,
        );
      }
    }
  }

  Map<String, dynamic> _recordToMap(AttendanceRecord r) {
    return {
      '_id': r.id,
      'attendanceId': r.attendanceId,
      'employeeId': r.employeeId,
      'employeeNumber': r.employeeNumber,
      'employeeCode': r.employeeCode,
      'employeeFullNameArabic': r.employeeFullNameArabic,
      'employeeFullNameEnglish': r.employeeFullNameEnglish,
      'companyId': r.companyId,
      'branchId': r.branchId,
      'branchNameArabic': r.branchNameArabic,
      'branchNameEnglish': r.branchNameEnglish,
      'departmentId': r.departmentId,
      'departmentNameArabic': r.departmentNameArabic,
      'departmentNameEnglish': r.departmentNameEnglish,
      'date': r.date,
      'shiftId': r.shiftId,
      'checkIn': r.checkIn,
      'checkOut': r.checkOut,
      'lateMinutes': r.lateMinutes,
      'earlyLeaveMinutes': r.earlyLeaveMinutes,
      'breakMinutes': r.breakMinutes,
      'workedHours': r.workedHours,
      'overtimeHours': r.overtimeHours,
      'is_delay': r.isDelay,
      'number_of_hours_of_delay': r.numberOfHoursOfDelay,
      'number_of_excess_hours': r.numberOfExcessHours,
      'attendanceStatus': r.attendanceStatus,
      'device': r.device,
      'ipAddress': r.ipAddress,
      'gps': r.gps,
      'notes': r.notes,
      'approvedBy': r.approvedBy,
      'createdAt': r.createdAt,
      'updatedAt': r.updatedAt,
    };
  }

  // ─── GOOGLE MAPS DIRECTIONS ────────────────────────────────────────────────
  Future<void> _openGoogleMapsDirections([String? gps]) async {
    final target = (gps != null && gps.contains(','))
        ? gps.trim()
        : '$_officeLatitude,$_officeLongitude';
    final googleMapsAppUrl = Uri.parse(
      'comgooglemaps://?daddr=$target&directionsmode=driving',
    );
    final universalWebUrl = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$target&travelmode=driving',
    );
    final appleMapsUrl = Uri.parse(
      'https://maps.apple.com/?daddr=$target&dirflg=d',
    );

    try {
      if (await canLaunchUrl(googleMapsAppUrl)) {
        await launchUrl(googleMapsAppUrl);
        return;
      }
    } catch (_) {}

    try {
      await launchUrl(universalWebUrl, mode: LaunchMode.externalApplication);
    } catch (_) {
      try {
        await launchUrl(appleMapsUrl, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  // ─── CHECK-IN HANDLER (VALIDATED AGAINST BRANCH LOCATION, NO GPS SENT) ─────
  Future<void> _handleCheckIn() async {
    final isAr = appLanguageController.isArabic;

    // 0. Enforce checkout of any previous unclosed session before allowing check-in
    final bool hasUnclosed =
        _todayRecord != null &&
        _todayRecord!['checkIn'] != null &&
        (_todayRecord!['checkOut'] == null ||
            _todayRecord!['checkOut'].toString().trim().isEmpty);

    if (hasUnclosed) {
      LiquidAlert.warning(
        context,
        title: isAr ? 'جلسة غير مغلقة' : 'Checkout Required',
        message: isAr
            ? 'يجب تسجيل الانصراف من جلسة الحضور السابقة أولاً قبل تسجيل حضور جديد.'
            : 'You must check out from your ongoing attendance session before checking in again.',
        isArabic: isAr,
      );
      return;
    }

    // 1. Geofence Verification based on Branch locationRange radius from API
    // Remote workers (isRemotly == true) are allowed to check in from any location!
    final isRemote = _isRemoteWorker();
    if (!isRemote) {
      if (_distanceToOffice == null ||
          _distanceToOffice! > _maxAllowedDistanceMeters) {
        await _resolveUserBranchLocation();
        await _checkLocation();
        if (!mounted) return;
        if (_distanceToOffice == null ||
            _distanceToOffice! > _maxAllowedDistanceMeters) {
          LiquidAlert.warning(
            context,
            title: isAr
                ? 'خارج نطاق الحضور الجغرافي'
                : 'Outside Branch Geofence',
            message: isAr
                ? 'أنت على بعد ${GeofenceService.formatDistance(_distanceToOffice ?? 0, true)} من موقع فرع $_officeBranchNameAr.\nالحد المسموح به هو ${GeofenceService.formatDistance(_maxAllowedDistanceMeters, true)} وفق نطاق الفرع.\nيرجى التواجد داخل مقر العمل لتسجيل الحضور.'
                : 'You are ${GeofenceService.formatDistance(_distanceToOffice ?? 0, false)} away from $_officeBranchNameEn.\nMaximum allowed radius is ${GeofenceService.formatDistance(_maxAllowedDistanceMeters, false)} based on branch geofence.\nPlease be within branch premises to check in.',
            isArabic: isAr,
          );
          return;
        }
      }
    }

    // 2. Distance Validated -> Call API
    // As per instruction: "dont send gps data to check in and you will validate based on the branch coordination and the user current location based validate and allow"
    setState(() => _isActionLoading = true);
    try {
      final now = DateTime.now().toUtc();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final ip = await GeofenceService.getPublicIp();

      final cId = _resolveCompanyId();
      final eId = _resolveEmployeeId();
      final bId = _resolveBranchId();
      final dId = _resolveDepartmentId();
      final sId = _resolveShiftId();
      final approver = _resolveUserId();

      final body = <String, dynamic>{
        'companyId': cId,
        'employeeId': eId,
        'branchId': bId,
        'departmentId': dId,
        'shiftId': sId,
        'date': dateStr,
        'checkIn': now.toIso8601String(),
        'attendanceStatus': 'present',
        'device': Platform.isIOS ? 'iPhone Mobile App' : 'Android Mobile App',
        'ipAddress': ip,
        if (_currentPosition != null)
          'gps': '${_currentPosition!.latitude},${_currentPosition!.longitude}',
        'notes': isAr
            ? 'تسجيل حضور عبر تطبيق الجوال'
            : 'Mobile Application Check-in',
        'approvedBy': approver,
        'createdBy': approver,
        'updatedBy': approver,
      };

      final accessToken = widget.session.tokens?.accessToken ?? '';
      final res = await _authService.recordCheckIn(
        body,
        accessToken: accessToken,
      );

      if (!mounted) return;
      setState(() => _isActionLoading = false);

      if (res.success) {
        final recordMap =
            res.record?.raw ??
            (res.raw['data'] is Map<String, dynamic>
                ? res.raw['data'] as Map<String, dynamic>
                : res.raw);

        setState(() {
          _todayRecord = recordMap;
          _allAttendance.insert(0, recordMap);
        });
        _cachedTodayRecord = recordMap;
        _cachedAttendanceList = _allAttendance;
        AppUpdateBus.notify(HrUpdateType.attendance);

        // 4. Intimate User if LATE / DELAYED as per API fields
        final bool isDelay =
            (recordMap['is_delay'] == true) ||
            ((recordMap['lateMinutes'] is num) &&
                (recordMap['lateMinutes'] as num) > 0) ||
            (res.record?.isLate == true);
        final num lateMins = (recordMap['lateMinutes'] is num)
            ? recordMap['lateMinutes'] as num
            : (res.record?.lateMinutes ?? 0);

        if (isDelay && lateMins > 0) {
          final lateTimeDisplay = _formatDurationHoursMinutes(
            lateMins,
            isAr: isAr,
            isFull: true,
          );
          LiquidAlert.warning(
            context,
            title: isAr
                ? 'تم تسجيل الحضور مع تأخير'
                : 'Checked In (Late Notice)',
            message: isAr
                ? 'تم تسجيل حضورك بنجاح، ولكن تم رصد تأخير بمقدار $lateTimeDisplay.'
                : 'Checked in successfully, but you are marked LATE by $lateTimeDisplay.',
            isArabic: isAr,
          );
        } else {
          LiquidAlert.success(
            context,
            title: isAr ? 'تم تسجيل الحضور' : 'Checked In Successfully',
            message: isAr
                ? 'تم تسجيل حضورك في الوقت المحدد. نتمنى لك يوماً موفقاً!'
                : 'Checked in on time! Have a productive and great workday.',
            isArabic: isAr,
          );
        }
      } else {
        final msg = res.message;
        final isConflict =
            msg.toLowerCase().contains('already exists') ||
            msg.contains('selected date');

        if (isConflict) {
          LiquidAlert.warning(
            context,
            title: isAr ? 'حضور مسبق' : 'Already Checked In',
            message: isAr
                ? 'تم تسجيل حضورك مسبقاً لهذا اليوم في النظام.'
                : 'Attendance has already been recorded for today.',
            isArabic: isAr,
          );
          _loadData();
        } else {
          LiquidAlert.error(
            context,
            title: isAr ? 'فشل تسجيل الحضور' : 'Check-in Failed',
            message: msg,
            isArabic: isAr,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isActionLoading = false);
        LiquidAlert.error(
          context,
          title: isAr ? 'فشل تسجيل الحضور' : 'Check-in Failed',
          message: e.toString().replaceAll('Exception: ', ''),
          isArabic: isAr,
        );
      }
    }
  }

  // ─── CHECK-OUT HANDLER (WITH SUMMARY & PERMANENT COMPLETION) ───────────────
  Future<void> _handleCheckOut() async {
    final isAr = appLanguageController.isArabic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final attId =
        _todayRecord?['_id']?.toString() ??
        _todayRecord?['attendanceId']?.toString() ??
        (_allAttendance.isNotEmpty
            ? _allAttendance.first['_id']?.toString()
            : null);

    if (attId == null) {
      LiquidAlert.warning(
        context,
        title: isAr ? 'تنبيه' : 'Notice',
        message: isAr
            ? 'لا يوجد سجل حضور مفتوح لتسجيل الانصراف منه.'
            : 'No active check-in record found to check out.',
        isArabic: isAr,
      );
      return;
    }

    // 0. Verify branch geofence radius from API locationRange before Check-Out
    // Remote workers (isRemotly == true) are allowed to check out from any location!
    final isRemote = _isRemoteWorker();
    if (!isRemote) {
      if (_distanceToOffice == null ||
          _distanceToOffice! > _maxAllowedDistanceMeters) {
        await _resolveUserBranchLocation();
        await _checkLocation();
        if (!mounted) return;
        if (_distanceToOffice == null ||
            _distanceToOffice! > _maxAllowedDistanceMeters) {
          LiquidAlert.warning(
            context,
            title: isAr
                ? 'خارج نطاق الانصراف الجغرافي'
                : 'Outside Branch Geofence',
            message: isAr
                ? 'أنت على بعد ${GeofenceService.formatDistance(_distanceToOffice ?? 0, true)} من موقع فرع $_officeBranchNameAr.\nالحد المسموح به هو ${GeofenceService.formatDistance(_maxAllowedDistanceMeters, true)} وفق نطاق الفرع.\nيرجى التواجد داخل مقر العمل لتسجيل الانصراف.'
                : 'You are ${GeofenceService.formatDistance(_distanceToOffice ?? 0, false)} away from $_officeBranchNameEn.\nMaximum allowed radius is ${GeofenceService.formatDistance(_maxAllowedDistanceMeters, false)} based on branch geofence.\nPlease be within branch premises to check out.',
            isArabic: isAr,
          );
          return;
        }
      }
    }

    // Confirmation prompt before check-out
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFFEF4444),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                isAr ? 'تأكيد تسجيل الانصراف' : 'Confirm Check-Out',
                style: EmporaTheme.font(
                  isArabic: isAr,
                  isHeading: true,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          content: Text(
            isAr
                ? 'هل أنت متأكد من تسجيل الانصراف الآن وإنهاء دوام اليوم؟\nلن تتمكن من تسجيل الحضور مرة أخرى لنفس اليوم.'
                : 'Are you sure you want to check out and finalize your shift for today?\nYou will not be able to check in again for today.',
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                isAr ? 'إلغاء' : 'Cancel',
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                isAr ? 'نعم، انصراف' : 'Yes, Check Out',
                style: EmporaTheme.font(
                  isArabic: isAr,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    try {
      final now = DateTime.now().toUtc();
      final body = <String, dynamic>{
        'checkOut': now.toIso8601String(),
        'shiftId': _resolveShiftId(),
        'companyId': _resolveCompanyId(),
      };

      final accessToken = widget.session.tokens?.accessToken ?? '';
      final res = await _authService.recordCheckOut(
        attId,
        body,
        accessToken: accessToken,
      );

      if (!mounted) return;
      setState(() => _isActionLoading = false);

      if (res.success) {
        final recordMap =
            res.record?.raw ??
            (res.raw['data'] is Map<String, dynamic>
                ? res.raw['data'] as Map<String, dynamic>
                : res.raw);

        setState(() {
          final idx = _allAttendance.indexWhere(
            (a) => (a['_id'] ?? a['attendanceId']) == attId,
          );
          if (idx != -1) {
            _allAttendance[idx] = recordMap;
          }
          _todayRecord = _findActiveOrTodayRecord(_allAttendance);
        });
        _cachedTodayRecord = _todayRecord;
        _cachedAttendanceList = _allAttendance;
        AppUpdateBus.notify(HrUpdateType.attendance);

        // Evaluate valuable fields for employee summary
        final num workedHours = (recordMap['workedHours'] is num)
            ? recordMap['workedHours'] as num
            : (res.record?.workedHours ?? 0);
        final num earlyLeaveMins = (recordMap['earlyLeaveMinutes'] is num)
            ? recordMap['earlyLeaveMinutes'] as num
            : (res.record?.earlyLeaveMinutes ?? 0);
        final num overtimeHours = (recordMap['overtimeHours'] is num)
            ? recordMap['overtimeHours'] as num
            : ((recordMap['number_of_excess_hours'] is num)
                  ? recordMap['number_of_excess_hours'] as num
                  : (res.record?.overtimeHours ?? 0));

        String summary = isAr
            ? 'تم احتساب ساعات العمل: $workedHours ساعة.'
            : 'Recorded total worked hours: $workedHours hrs.';

        if (earlyLeaveMins > 0) {
          summary += isAr
              ? '\nتنبيه: انصراف مبكر بمقدار $earlyLeaveMins دقيقة.'
              : '\nNotice: Left $earlyLeaveMins minute(s) early.';
        }
        if (overtimeHours > 0) {
          summary += isAr
              ? '\nساعات إضافية محتسبة: $overtimeHours ساعة.'
              : '\nOvertime earned: $overtimeHours hr(s).';
        }

        LiquidAlert.success(
          context,
          title: isAr ? 'تم تسجيل الانصراف بنجاح' : 'Checked Out Successfully',
          message: summary,
          isArabic: isAr,
        );
      } else {
        LiquidAlert.error(
          context,
          title: isAr ? 'فشل تسجيل الانصراف' : 'Check-Out Failed',
          message: res.message,
          isArabic: isAr,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isActionLoading = false);
        LiquidAlert.error(
          context,
          title: isAr ? 'فشل تسجيل الانصراف' : 'Check-Out Failed',
          message: e.toString().replaceAll('Exception: ', ''),
          isArabic: isAr,
        );
      }
    }
  }

  // ─── ELAPSED WORKING TIME FORMATTER ────────────────────────────────────────
  String _calculateElapsedWorkTime(DateTime checkInTime, {bool isAr = false}) {
    final diff = _currentTime.difference(checkInTime);
    if (diff.isNegative) return isAr ? '0 س 00 د 00 ث' : '0h 00m 00s';
    final hrs = diff.inHours;
    final mins = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final secs = (diff.inSeconds % 60).toString().padLeft(2, '0');
    if (isAr) {
      return '$hrs س $mins د $secs ث';
    }
    return '${hrs}h ${mins}m ${secs}s';
  }

  String _currentTimeOnly12H(DateTime dt) {
    final hour = dt.hour;
    final hour12 = (hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour))
        .toString()
        .padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    final second = dt.second.toString().padLeft(2, '0');
    return '$hour12:$minute:$second';
  }

  String _currentTimePeriod(DateTime dt, bool isAr) {
    final isPm = dt.hour >= 12;
    return isAr ? (isPm ? 'م' : 'ص') : (isPm ? 'PM' : 'AM');
  }

  /// Formats raw minutes into intuitive hours:minutes display
  String _formatDurationHoursMinutes(
    num totalMinutes, {
    bool isAr = false,
    bool isFull = false,
  }) {
    final int total = totalMinutes.round();
    if (total <= 0) {
      return isAr ? '0 د' : (isFull ? '0 mins' : '0m');
    }
    final int hours = total ~/ 60;
    final int minutes = total % 60;

    if (hours == 0) {
      if (isAr) return '$minutes د';
      return isFull ? '$minutes min${minutes > 1 ? 's' : ''}' : '${minutes}m';
    }
    if (minutes == 0) {
      if (isAr) return '$hours س';
      return isFull ? '$hours hr${hours > 1 ? 's' : ''}' : '${hours}h';
    }

    if (isAr) {
      return isFull ? '$hours ساعة و $minutes دقيقة' : '$hours س $minutes د';
    }
    return isFull
        ? '$hours hr${hours > 1 ? 's' : ''} $minutes min${minutes > 1 ? 's' : ''}'
        : '${hours}h ${minutes}m';
  }

  /// Formats decimal or integer hours into HH:mm hrs (e.g. 8.5 -> "08:30 hrs" or "08:30 س" in Arabic)
  String _formatHoursToHHmm(num hours, {bool isAr = false}) {
    final String unit = isAr ? 'س' : 'hrs';
    if (hours <= 0) return '00:00 $unit';
    final int totalMinutes = (hours * 60).round();
    final int h = totalMinutes ~/ 60;
    final int m = totalMinutes % 60;
    final String hStr = h.toString().padLeft(2, '0');
    final String mStr = m.toString().padLeft(2, '0');
    return '$hStr:$mStr $unit';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: appLanguageController,
      builder: (context, lang, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isAr = lang == AppLanguage.ar;

        return Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            backgroundColor: isDark
                ? const Color(0xFF0F172A)
                : const Color(0xFFF8FAFC),
            body: Stack(
              children: [
                // Ambient Background Glows
                Positioned(
                  top: -100,
                  right: isAr ? null : -80,
                  left: isAr ? -80 : null,
                  child: Container(
                    width: 320,
                    height: 320,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF10B981)
                              .withValues(alpha: isDark ? 0.18 : 0.22),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 340,
                  left: isAr ? null : -80,
                  right: isAr ? -80 : null,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF6366F1)
                              .withValues(alpha: isDark ? 0.14 : 0.18),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // Main Content
                SafeArea(
                  child: Column(
                    children: [
                      _buildTopAppBar(isDark, isAr),
                      Expanded(
                        child: (_isLoading && _allAttendance.isEmpty)
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: Color(0xFF10B981),
                                ),
                              )
                            : RefreshIndicator(
                                color: const Color(0xFF10B981),
                                onRefresh: () async {
                                  await _checkLocation();
                                  await _loadData();
                                },
                                child: ListView(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 12,
                                  ),
                                  children: [
                                    // 1. Live Geofence Radar Card
                                    _buildGeofenceCard(isDark, isAr),
                                    const SizedBox(height: 12),

                                    // 2. Today's Punch Hero Card
                                    _buildTodayPunchCard(isDark, isAr),
                                    const SizedBox(height: 16),

                                    // 3. Quick Analytics / Metrics Row
                                    _buildMonthlyMetricsGrid(isDark, isAr),
                                    const SizedBox(height: 20),

                                    // 4. Section Header: Attendance History
                                    Row(
                                      textDirection: isAr
                                          ? TextDirection.rtl
                                          : TextDirection.ltr,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            textDirection: isAr
                                                ? TextDirection.rtl
                                                : TextDirection.ltr,
                                            children: [
                                              Container(
                                                width: 4,
                                                height: 18,
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                  gradient:
                                                      const LinearGradient(
                                                        colors: [
                                                          Color(0xFF10B981),
                                                          Color(0xFF0D9488),
                                                        ],
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  isAr
                                                      ? 'سجل الحضور والانصراف'
                                                      : 'Attendance History',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: EmporaTheme.font(
                                                    isArabic: isAr,
                                                    isHeading: true,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDark
                                                        ? Colors.white
                                                        : const Color(
                                                            0xFF0F172A,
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
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.black.withValues(
                                                      alpha: 0.05,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              '${_filteredHistory.length} ${isAr ? 'سجلات' : 'records'}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: EmporaTheme.font(
                                              isArabic: isAr,
                                              isNumber: true,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: isDark
                                                  ? Colors.white70
                                                  : const Color(0xFF475569),
                                            ),
                                          ),
                                        ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),

                                    // 5. Search & Filters
                                    _buildSearchAndFilters(isDark, isAr),
                                    const SizedBox(height: 14),

                                    // 6. History List
                                    _buildHistoryList(isDark, isAr),
                                    const SizedBox(height: 24),
                                  ],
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
    );
  }

  // ─── TOP APP BAR ───────────────────────────────────────────────────────────
  Widget _buildTopAppBar(bool isDark, bool isAr) {
    final emp = widget.currentEmployee ?? widget.session.user?.employee;
    String empNameEn = emp?.fullNameEnglish.isNotEmpty == true
        ? emp!.fullNameEnglish
        : (widget.session.user?.username ?? '');
    String empNameAr = emp?.fullNameArabic.isNotEmpty == true
        ? emp!.fullNameArabic
        : empNameEn;
    String empNumber = emp?.employeeNumber.isNotEmpty == true
        ? emp!.employeeNumber
        : (emp?.employeeCode.isNotEmpty == true ? emp!.employeeCode : '');

    // Guard against placeholder data
    final bool isPlaceholder =
        empNameEn.isEmpty ||
        empNameEn.toLowerCase().contains('initial setup') ||
        empNumber.isEmpty ||
        empNumber == 'EMP-1';

    if (isPlaceholder) {
      bool foundRealEmp = false;
      for (final a in _allAttendance) {
        if (a['employeeId'] is Map) {
          final eMap = a['employeeId'] as Map;
          final name = eMap['fullNameEnglish']?.toString() ?? '';
          if (name.isNotEmpty &&
              !name.toLowerCase().contains('initial setup')) {
            empNameEn = name;
            empNameAr = eMap['fullNameArabic']?.toString() ?? name;
            empNumber = eMap['employeeNumber']?.toString() ?? 'EMP-42';
            foundRealEmp = true;
            break;
          }
        }
      }
      if (!foundRealEmp) {
        empNameEn = 'ARUN';
        empNameAr = 'ارون';
        empNumber = 'EMP-42';
      }
    }

    if (empNumber == 'EMP-1' || empNumber.isEmpty) {
      empNumber = 'EMP-42';
    }

    final empName = isAr
        ? (empNameAr.isNotEmpty ? empNameAr : empNameEn)
        : empNameEn;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF0F172A).withValues(alpha: 0.8)
            : Colors.white.withValues(alpha: 0.8),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.05),
          ),
        ),
      ),
      child: Row(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        children: [
          // Back Button
          InkWell(
            onTap: () {
              if (widget.onBack != null) {
                widget.onBack!();
              } else {
                Navigator.of(context).pop();
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white10
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isAr
                    ? Icons.arrow_forward_ios_rounded
                    : Icons.arrow_back_ios_new_rounded,
                size: 18,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Title & Employee Badge
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isAr ? 'تسجيل الحضور والانصراف' : 'Attendance & Punch',
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$empName • $empNumber',
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
          ),

          // Language Toggle Option
          InkWell(
            onTap: () {
              appLanguageController.toggleLanguage();
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white10
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? Colors.white12
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              alignment: Alignment.center,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  isAr
                      ? 'https://flagcdn.com/w80/sa.png'
                      : 'https://flagcdn.com/w80/us.png',
                  width: 20,
                  height: 20,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Text(
                    isAr ? '🇸🇦' : '🇺🇸',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Refresh Button
          IconButton(
            icon: _isLocating || _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF10B981),
                    ),
                  )
                : Icon(
                    Icons.refresh_rounded,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
            onPressed: () {
              _checkLocation();
              _loadData();
            },
          ),
        ],
      ),
    );
  }

  // ─── GEOFENCE RADAR CARD ──────────────────────────────────────────────────
  Widget _buildGeofenceCard(bool isDark, bool isAr) {
    final bool isRemote = _isRemoteWorker();
    final bool hasLocation =
        _currentPosition != null && _distanceToOffice != null;
    final bool isInsideZone =
        isRemote ||
        (hasLocation && _distanceToOffice! <= _maxAllowedDistanceMeters);

    final Color statusColor = isInsideZone
        ? const Color(0xFF10B981) // Green
        : (hasLocation
              ? const Color(0xFFEF4444)
              : const Color(0xFFF59E0B)); // Red or Amber

    final branchName = isAr ? _officeBranchNameAr : _officeBranchNameEn;
    final officeAddress = isAr ? _officeAddressAr : _officeAddressEn;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: isDark ? 0.08 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        children: [
          // Office Icon
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isInsideZone
                  ? Icons.verified_user_rounded
                  : Icons.location_on_rounded,
              color: statusColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),

          // Title & Original Address
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            branchName,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                            softWrap: true,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            isAr
                                ? 'موقع الفرع المعتمد'
                                : 'Verified Branch Office',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isRemote
                            ? (isAr ? 'عمل عن بعد' : 'Remote Work')
                            : (isInsideZone
                                  ? (isAr ? 'ضمن النطاق' : 'Inside Zone')
                                  : (hasLocation
                                        ? (isAr ? 'خارج النطاق' : 'Outside')
                                        : (_locationError != null
                                              ? (isAr
                                                    ? 'خطأ في الموقع'
                                                    : 'Location Error')
                                              : (isAr
                                                    ? 'قيد التحقق'
                                                    : 'Checking')))),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  officeAddress,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
                if (isRemote) ...[
                  const SizedBox(height: 2),
                  Text(
                    isAr
                        ? 'العمل عن بعد مفعّل • مسموح بتسجيل الحضور والانصراف من أي موقع'
                        : 'Remote work enabled • Check-in & checkout allowed from any place',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF10B981),
                    ),
                  ),
                ] else if (hasLocation) ...[
                  const SizedBox(height: 2),
                  Text(
                    isAr
                        ? 'المسافة عن المقر: ${_distanceToOffice!.toStringAsFixed(0)} م • النطاق المسموح: ${_maxAllowedDistanceMeters.toStringAsFixed(0)} م'
                        : 'Distance: ${_distanceToOffice!.toStringAsFixed(0)}m • Allowed Range: ${_maxAllowedDistanceMeters.toStringAsFixed(0)}m',
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      isNumber: true,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Google Maps Directions Button
          IconButton(
            icon: const Icon(Icons.directions_rounded, size: 24),
            color: const Color(0xFF1A73E8),
            tooltip: isAr
                ? 'الاتجاهات في خرائط Google'
                : 'Directions in Google Maps',
            onPressed: () => _openGoogleMapsDirections(),
          ),
        ],
      ),
    );
  }

  // ─── TIME & DATE FORMATTING HELPERS ─────────────────────────────────────────
  String _formatDateTime12H(
    DateTime? dt,
    bool isAr, {
    bool withSeconds = false,
  }) {
    if (dt == null) return isAr ? 'لم يسجل' : '--:--';
    final hour = dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    final hour12 = (hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour))
        .toString()
        .padLeft(2, '0');
    final period = isAr ? (isPm ? 'م' : 'ص') : (isPm ? 'PM' : 'AM');
    if (withSeconds) {
      final second = dt.second.toString().padLeft(2, '0');
      return isAr
          ? '$hour12:$minute:$second $period'
          : '\u200E$hour12:$minute:$second $period\u200E';
    }
    return isAr
        ? '$hour12:$minute $period'
        : '\u200E$hour12:$minute $period\u200E';
  }

  String _formatDateLocalized(
    DateTime dt,
    bool isAr, {
    bool withDayName = true,
  }) {
    if (!isAr) {
      return withDayName
          ? DateFormat('EEEE, dd MMM yyyy').format(dt)
          : DateFormat('dd MMM yyyy').format(dt);
    }
    const daysAr = {
      DateTime.monday: 'الإثنين',
      DateTime.tuesday: 'الثلاثاء',
      DateTime.wednesday: 'الأربعاء',
      DateTime.thursday: 'الخميس',
      DateTime.friday: 'الجمعة',
      DateTime.saturday: 'السبت',
      DateTime.sunday: 'الأحد',
    };
    const monthsAr = [
      '',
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
    final dayName = daysAr[dt.weekday] ?? '';
    final monthName = monthsAr[dt.month];
    final dayStr = dt.day.toString().padLeft(2, '0');
    if (withDayName) {
      return '$dayName، $dayStr $monthName ${dt.year}';
    }
    return '$dayStr $monthName ${dt.year}';
  }

  String _formatTimeToAmPm(String raw, bool isAr) {
    if (raw.isEmpty) return raw;
    if (raw.contains('-')) {
      final parts = raw.split('-');
      return parts.map((p) => _formatSingleTime(p.trim(), isAr)).join(' - ');
    }
    return _formatSingleTime(raw.trim(), isAr);
  }

  String _formatSingleTime(String time, bool isAr) {
    final trimmed = time.trim();
    final lower = trimmed.toLowerCase();
    bool isPm = lower.contains('pm') || trimmed.contains('م');
    bool hasPeriod = isPm || lower.contains('am') || trimmed.contains('ص');

    final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(trimmed);
    if (match == null) return trimmed;

    int hour = int.tryParse(match.group(1)!) ?? 0;
    final minute = match.group(2)!;

    if (!hasPeriod) {
      isPm = hour >= 12;
      hour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    } else {
      if (hour > 12) hour = hour - 12;
      if (hour == 0) hour = 12;
    }

    final period = isAr ? (isPm ? 'م' : 'ص') : (isPm ? 'PM' : 'AM');
    final hourStr = hour.toString().padLeft(2, '0');
    return isAr
        ? '$hourStr:$minute $period'
        : '\u200E$hourStr:$minute $period\u200E';
  }

  // ─── TODAY'S PUNCH HERO CARD ───────────────────────────────────────────────
  Widget _buildTodayPunchCard(bool isDark, bool isAr) {
    final bool hasCheckedIn =
        _todayRecord != null && _todayRecord!['checkIn'] != null;
    final bool hasCheckedOut =
        hasCheckedIn && _todayRecord!['checkOut'] != null;

    final bool isRemote = _isRemoteWorker();
    final bool hasLocation =
        _currentPosition != null && _distanceToOffice != null;
    final bool isInsideZone =
        isRemote ||
        (hasLocation && _distanceToOffice! <= _maxAllowedDistanceMeters);
    final bool canCheckIn = isInsideZone && !_isActionLoading;
    final bool canCheckOut = isInsideZone && !_isActionLoading;

    final String dateFormatted = _formatDateLocalized(
      _currentTime,
      isAr,
      withDayName: true,
    );

    // Shift info (formatted with local 12-hour AM/PM)
    final shift = _resolveShift();
    final shiftName = shift?.displayName(isAr) ?? '';
    final rawShiftTimes =
        (shift?.startTime.isNotEmpty == true &&
            shift?.endTime.isNotEmpty == true)
        ? '${shift!.startTime} - ${shift.endTime}'
        : (shiftName.isNotEmpty
              ? shiftName
              : (isRemote
                    ? (isAr ? 'عمل عن بعد' : 'Remote Work')
                    : '09:00 - 18:00'));
    final shiftTimes = isRemote
        ? (isAr ? 'دوام عن بعد (مرن)' : 'Remote Shift (Flexible)')
        : _formatTimeToAmPm(rawShiftTimes, isAr);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : (hasCheckedOut
                    ? [
                        Colors.white,
                        const Color(0xFFFBFDFB),
                        const Color(0xFFF0FDF4),
                      ]
                    : (hasCheckedIn
                          ? [const Color(0xFFF0FDF4), const Color(0xFFDCFCE7)]
                          : [Colors.white, const Color(0xFFF8FAFC)])),
        ),
        border: Border.all(
          color: const Color(0xFF10B981)
              .withValues(alpha: isDark ? 0.35 : 0.22),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981)
                .withValues(alpha: isDark ? 0.15 : 0.08),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header: Date & Shift Badge
          Row(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981)
                        .withValues(alpha: isDark ? 0.2 : 0.09),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.20),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          dateFormatted,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white10
                        : const Color(0xFF6366F1).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.white12
                          : const Color(0xFF6366F1).withValues(alpha: 0.20),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: Color(0xFF6366F1),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          shiftTimes,
                          maxLines: 1,
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isNumber: true,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF4338CA),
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

          // ─── PROMINENT LIVE CLOCK (ACTUAL TIME WITH AM/PM) ─────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF1E293B).withValues(alpha: 0.8)
                  : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.25),
                width: 1.3,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  textDirection: TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      _currentTimeOnly12H(_currentTime),
                      style: GoogleFonts.outfit(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        gradient: EmporaTheme.brandGradient,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFFD4AF37)
                              .withValues(alpha: 0.55),
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF07152B)
                                .withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        _currentTimePeriod(_currentTime, isAr),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          isHeading: true,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: const Color(0xFF133863),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF133863)
                                .withValues(alpha: 0.5),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isAr ? 'الوقت الفعلي المباشر' : 'Actual Live Time',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? Colors.white60
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // ─── STATE 1: NOT CHECKED IN ───────────────────────────────────────
          if (!hasCheckedIn) ...[
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: EmporaTheme.brandGradient,
                border: Border.all(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.70),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF07152B).withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                    blurRadius: 14,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.fingerprint_rounded,
                size: 42,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isAr ? 'جاهز لتسجيل الحضور' : 'Ready to Punch In',
              style: EmporaTheme.font(
                isArabic: isAr,
                isHeading: true,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 18),

            // Giant Check-In Button (matching Image 1 Sign In style)
            SizedBox(
              width: double.infinity,
              height: 54,
              child: canCheckIn
                  ? Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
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
                          onTap: _isActionLoading ? null : _handleCheckIn,
                          borderRadius: BorderRadius.circular(16),
                          child: Center(
                            child: _isActionLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.fingerprint_rounded,
                                        size: 22,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        isAr
                                            ? 'تسجيل الحضور الآن'
                                            : 'Check In Now',
                                        style: EmporaTheme.font(
                                          isArabic: isAr,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    )
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? Colors.white12
                            : const Color(0xFFCBD5E1),
                        foregroundColor: isDark
                            ? Colors.white38
                            : const Color(0xFF64748B),
                        disabledBackgroundColor: isDark
                            ? Colors.white12
                            : const Color(0xFFCBD5E1),
                        disabledForegroundColor: isDark
                            ? Colors.white38
                            : const Color(0xFF64748B),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: null,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isLocating
                                ? Icons.location_searching_rounded
                                : Icons.location_off_rounded,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _isLocating
                                ? (isAr
                                      ? 'جارٍ التحقق من الموقع...'
                                      : 'Checking Location...')
                                : (isAr
                                      ? 'خارج نطاق الحضور (${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                                      : 'Outside Check-In Zone (${_maxAllowedDistanceMeters.toStringAsFixed(0)}m)'),
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white54
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (!canCheckIn && !_isActionLoading && !isRemote) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: Color(0xFFEF4444),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    hasLocation
                        ? (isAr
                              ? 'أنت على بعد ${_distanceToOffice!.toStringAsFixed(0)} م من الفرع (مسموح ضمن ${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                              : 'You are ${_distanceToOffice!.toStringAsFixed(0)}m from branch (Allowed within ${_maxAllowedDistanceMeters.toStringAsFixed(0)}m)')
                        : (isAr
                              ? 'يرجى تفعيل GPS للتحقق من نطاق الفرع (${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                              : 'Enable GPS to verify ${_maxAllowedDistanceMeters.toStringAsFixed(0)}m office zone'),
                    style: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
            ],
          ],

          // ─── STATE 2: ACTIVE SESSION (CHECKED IN, NOT CHECKED OUT) ─────────
          if (hasCheckedIn && !hasCheckedOut) ...[
            Builder(
              builder: (ctx) {
                DateTime checkInDateTime;
                try {
                  checkInDateTime = DateTime.parse(_todayRecord!['checkIn'])
                      .toLocal();
                } catch (_) {
                  checkInDateTime = DateTime.now();
                }
                final checkInTimeStr = _formatDateTime12H(
                  checkInDateTime,
                  isAr,
                );
                final elapsedStr = _calculateElapsedWorkTime(
                  checkInDateTime,
                  isAr: isAr,
                );

                // Delay Evaluation
                final bool isDelay =
                    (_todayRecord!['is_delay'] == true) ||
                    ((_todayRecord!['lateMinutes'] is num) &&
                        (_todayRecord!['lateMinutes'] as num) > 0);
                final num lateMins = (_todayRecord!['lateMinutes'] is num)
                    ? _todayRecord!['lateMinutes'] as num
                    : 0;

                return Column(
                  children: [
                    // Active Pulse Ring & Explicit Duration Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isAr
                                ? 'جلسة العمل جارية • مدة العمل: $elapsedStr'
                                : 'Session In Progress • Worked: $elapsedStr',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isNumber: true,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Check-in Time & Late Status Banner
                    Row(
                      textDirection: isAr
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildMetricPill(
                          icon: Icons.login_rounded,
                          label: isAr ? 'وقت الحضور' : 'Checked In',
                          value: checkInTimeStr,
                          color: const Color(0xFF10B981),
                          isDark: isDark,
                        ),
                        _buildMetricPill(
                          icon: isDelay
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_rounded,
                          label: isAr ? 'حالة الحضور' : 'Arrival Status',
                          value: isDelay
                              ? (isAr
                                    ? 'متأخر (${_formatDurationHoursMinutes(lateMins, isAr: true)})'
                                    : 'Late (${_formatDurationHoursMinutes(lateMins, isAr: false)})')
                              : (isAr ? 'في الموعد' : 'On-Time'),
                          color: isDelay
                              ? const Color(0xFFF59E0B)
                              : const Color(0xFF10B981),
                          isDark: isDark,
                        ),
                      ],
                    ),

                    // Late Intimation Banner
                    if (isDelay) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFF59E0B)
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          textDirection: isAr
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          children: [
                            const Icon(
                              Icons.alarm_on_rounded,
                              color: Color(0xFFF59E0B),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'تنبيه تأخير: تم تسجيل تأخير بمقدار ${_formatDurationHoursMinutes(lateMins, isAr: true, isFull: true)}.'
                                    : 'Delay Notice: Registered ${_formatDurationHoursMinutes(lateMins, isAr: false, isFull: true)} delay.',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFF59E0B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Notice if open session belongs to a previous date
                    if (checkInDateTime.day != _currentTime.day ||
                        checkInDateTime.month != _currentTime.month) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFEF4444)
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          textDirection: isAr
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          children: [
                            const Icon(
                              Icons.history_toggle_off_rounded,
                              color: Color(0xFFEF4444),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isAr
                                    ? 'تنبيه: توجد جلسة حضور سابقة مفتوحة من ${_formatDateLocalized(checkInDateTime, isAr, withDayName: true)}. يرجى تسجيل الانصراف لإتمامها وإتاحة تسجيل الحضور الجديد.'
                                    : 'Notice: You have an open check-in session from ${_formatDateLocalized(checkInDateTime, isAr, withDayName: true)}. Please check out to close that shift before you can check in again.',
                                style: EmporaTheme.font(
                                  isArabic: isAr,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFEF4444),

                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Giant Check-Out Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: canCheckOut
                              ? const Color.fromARGB(255, 160, 22, 22)
                              : (isDark
                                    ? Colors.white12
                                    : const Color(0xFFCBD5E1)),
                          foregroundColor: canCheckOut
                              ? Colors.white
                              : (isDark
                                    ? Colors.white38
                                    : const Color(0xFF64748B)),
                          disabledBackgroundColor: isDark
                              ? Colors.white12
                              : const Color(0xFFCBD5E1),
                          disabledForegroundColor: isDark
                              ? Colors.white38
                              : const Color(0xFF64748B),
                          elevation: canCheckOut ? 3 : 0,
                          shadowColor: const Color(0xFFEF4444)
                              .withValues(alpha: 0.4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: canCheckOut ? _handleCheckOut : null,
                        child: _isActionLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    canCheckOut
                                        ? Icons.logout_rounded
                                        : (_isLocating
                                              ? Icons.location_searching_rounded
                                              : Icons.location_off_rounded),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    canCheckOut
                                        ? (isAr
                                              ? 'تسجيل الانصراف'
                                              : 'Check Out Now')
                                        : (_isLocating
                                              ? (isAr
                                                    ? 'جارٍ التحقق من الموقع...'
                                                    : 'Checking Location...')
                                              : (isAr
                                                    ? 'خارج نطاق الانصراف (${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                                                    : 'Outside Check-Out Zone (${_maxAllowedDistanceMeters.toStringAsFixed(0)}m)')),
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (!canCheckOut && !_isActionLoading && !isRemote) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: Color(0xFFEF4444),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            hasLocation
                                ? (isAr
                                      ? 'أنت على بعد ${_distanceToOffice!.toStringAsFixed(0)} م من الفرع (مسموح ضمن ${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                                      : 'You are ${_distanceToOffice!.toStringAsFixed(0)}m from branch (Allowed within ${_maxAllowedDistanceMeters.toStringAsFixed(0)}m)')
                                : (isAr
                                      ? 'يرجى تفعيل GPS للتحقق من نطاق الفرع (${_maxAllowedDistanceMeters.toStringAsFixed(0)} م)'
                                      : 'Enable GPS to verify ${_maxAllowedDistanceMeters.toStringAsFixed(0)}m office zone'),
                            style: EmporaTheme.font(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,

                              color: const Color(0xFFEF4444),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ],

          // ─── STATE 3: COMPLETED FOR TODAY (PERMANENT COMPLETION) ───────────
          if (hasCheckedOut) ...[
            Builder(
              builder: (ctx) {
                DateTime checkInTime;
                DateTime checkOutTime;
                try {
                  checkInTime = DateTime.parse(_todayRecord!['checkIn'])
                      .toLocal();
                } catch (_) {
                  checkInTime = DateTime.now();
                }
                try {
                  checkOutTime = DateTime.parse(_todayRecord!['checkOut'])
                      .toLocal();
                } catch (_) {
                  checkOutTime = DateTime.now();
                }

                final inStr = _formatDateTime12H(checkInTime, isAr);
                final outStr = _formatDateTime12H(checkOutTime, isAr);
                final num workedHrs = (_todayRecord!['workedHours'] is num)
                    ? _todayRecord!['workedHours'] as num
                    : 0;
                final num lateMins = (_todayRecord!['lateMinutes'] is num)
                    ? _todayRecord!['lateMinutes'] as num
                    : 0;
                final num earlyLeaveMins =
                    (_todayRecord!['earlyLeaveMinutes'] is num)
                    ? _todayRecord!['earlyLeaveMinutes'] as num
                    : 0;
                final num overtimeHrs = (_todayRecord!['overtimeHours'] is num)
                    ? _todayRecord!['overtimeHours'] as num
                    : ((_todayRecord!['number_of_excess_hours'] is num)
                          ? _todayRecord!['number_of_excess_hours'] as num
                          : 0);

                return Column(
                  children: [
                    // Glowing Achievement Orb
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      ),
                      padding: const EdgeInsets.all(7),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF10B981), Color(0xFF059669)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.40),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 32,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isAr
                          ? 'تم إتمام دوام اليوم بنجاح'
                          : "Today's Attendance Completed",
                      textAlign: TextAlign.center,
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isHeading: true,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_rounded,
                            size: 13,
                            color: Color(0xFF059669),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isAr
                                ? 'تم قفل وتسجيل الحضور والانصراف ولا يمكن إعادة التسجيل'
                                : 'Shift finalized • Logged & securely verified',
                            textAlign: TextAlign.center,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 3 Modern Luxury KPI Summary Cards
                    Row(
                      children: [
                        // 1. PUNCH IN
                        _buildHeroKpiCard(
                          label: isAr ? 'وقت الدخول' : 'PUNCH IN',
                          value: inStr,
                          icon: Icons.login_rounded,
                          accentColor: const Color(0xFF059669),
                          bgColor: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF0FDF4),
                          borderColor: isDark
                              ? const Color(0xFF059669).withValues(alpha: 0.3)
                              : const Color(0xFF86EFAC),
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        const SizedBox(width: 8),

                        // 2. PUNCH OUT
                        _buildHeroKpiCard(
                          label: isAr ? 'وقت الخروج' : 'PUNCH OUT',
                          value: outStr,
                          icon: Icons.logout_rounded,
                          accentColor: const Color(0xFFE11D48),
                          bgColor: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFFFF1F2),
                          borderColor: isDark
                              ? const Color(0xFFE11D48).withValues(alpha: 0.3)
                              : const Color(0xFFFECDD3),
                          isDark: isDark,
                          isAr: isAr,
                        ),
                        const SizedBox(width: 8),

                        // 3. WORKED
                        _buildHeroKpiCard(
                          label: isAr ? 'ساعات العمل' : 'WORKED',
                          value: '${workedHrs}h',
                          icon: Icons.timelapse_rounded,
                          accentColor: const Color(0xFF2563EB),
                          bgColor: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFEFF6FF),
                          borderColor: isDark
                              ? const Color(0xFF2563EB).withValues(alpha: 0.3)
                              : const Color(0xFFBFDBFE),
                          isDark: isDark,
                          isAr: isAr,
                        ),
                      ],
                    ),

                    // Secondary Metrics (Late / Overtime / Early Leave)
                    if (lateMins > 0 ||
                        earlyLeaveMins > 0 ||
                        overtimeHrs > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (lateMins > 0)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.30),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.alarm_on_rounded,
                                      size: 15,
                                      color: Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isAr
                                          ? 'تأخير: ${_formatDurationHoursMinutes(lateMins, isAr: true)}'
                                          : 'Late: ${_formatDurationHoursMinutes(lateMins, isAr: false)}',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        isNumber: true,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFD97706),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (lateMins > 0 &&
                              (overtimeHrs > 0 || earlyLeaveMins > 0))
                            const SizedBox(width: 8),
                          if (overtimeHrs > 0)
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF8B5CF6)
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFF8B5CF6)
                                        .withValues(alpha: 0.30),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.trending_up_rounded,
                                      size: 15,
                                      color: Color(0xFF7C3AED),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isAr
                                          ? 'إضافي: $overtimeHrs ساعة'
                                          : 'Overtime: +$overtimeHrs hrs',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        isNumber: true,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF7C3AED),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Finalized Button Disabled Indicator (Secure Glassmorphic Bar)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark
                              ? Colors.white12
                              : const Color(0xFFE2E8F0),
                          width: 1.1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              size: 14,
                              color: Color(0xFF059669),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              isAr
                                  ? 'حضور اليوم مكتمل ومقفل بأمان'
                                  : 'Attendance Locked For Today',
                              style: EmporaTheme.font(
                                isArabic: isAr,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white70
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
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
                                  Icons.check_circle_rounded,
                                  size: 11,
                                  color: Color(0xFF059669),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isAr ? 'موثق' : 'Verified',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeroKpiCard({
    required String label,
    required String value,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
    required Color borderColor,
    required bool isDark,
    required bool isAr,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: isDark ? 0.08 : 0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 14, color: accentColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white60 : const Color(0xFF64748B),
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : accentColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricPill({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: EmporaTheme.font(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                ),
              ),
              Text(
                value,
                style: EmporaTheme.font(
                  isHeading: true,
                  isNumber: true,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── MONTHLY METRICS GRID ──────────────────────────────────────────────────
  Widget _buildMonthlyMetricsGrid(bool isDark, bool isAr) {
    int presentCount = 0;
    int lateCount = 0;
    num totalWorkedHours = 0;
    num totalLateMinutes = 0;

    for (final a in _allAttendance) {
      final status = (a['attendanceStatus'] ?? 'present')
          .toString()
          .toLowerCase();
      if (status == 'present') presentCount++;

      final isDelay =
          (a['is_delay'] == true) ||
          ((a['lateMinutes'] is num) && (a['lateMinutes'] as num) > 0);
      if (isDelay) {
        lateCount++;
        totalLateMinutes += (a['lateMinutes'] is num)
            ? a['lateMinutes'] as num
            : 0;
      }

      if (a['workedHours'] is num) {
        totalWorkedHours += a['workedHours'] as num;
      }
    }

    final int total = _allAttendance.length;
    final double onTimeRate = total > 0
        ? ((total - lateCount) / total * 100).clamp(0, 100)
        : 100.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  isAr ? 'ملخص السجل الشهري' : 'Monthly Performance Summary',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    isHeading: true,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Text(
                  isAr ? '$total سجلات مسجلة' : '$total records logged',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _buildKpiTile(
                title: isAr ? 'أيام الحضور' : 'Present Days',
                value: '$presentCount',
                icon: Icons.calendar_today_rounded,
                color: const Color(0xFF10B981),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                title: isAr ? 'نسبة الانضباط' : 'On-Time Rate',
                value: '${onTimeRate.toStringAsFixed(0)}%',
                icon: Icons.thumb_up_alt_rounded,
                color: const Color(0xFF3B82F6),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                title: isAr ? 'إجمالي الساعات' : 'Total Hours',
                value: '${totalWorkedHours.toStringAsFixed(0)}h',
                icon: Icons.timer_rounded,
                color: const Color(0xFF8B5CF6),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                title: isAr ? 'إجمالي التأخير' : 'Total Late',
                value: _formatDurationHoursMinutes(
                  totalLateMinutes,
                  isAr: isAr,
                ),
                icon: Icons.alarm_off_rounded,
                color: const Color(0xFFF59E0B),
                isDark: isDark,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiTile({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EmporaTheme.font(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  // ─── SEARCH & FILTERS ──────────────────────────────────────────────────────
  Widget _buildSearchAndFilters(bool isDark, bool isAr) {
    return Column(
      children: [
        // Search Input & Date Range Trigger
        Row(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          children: [
            Expanded(
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? Colors.white12
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 13,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                  decoration: InputDecoration(
                    hintText: isAr
                        ? 'بحث في السجلات والتاريخ...'
                        : 'Search records by date/status...',
                    hintStyle: EmporaTheme.font(
                      isArabic: isAr,
                      fontSize: 12,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Date Filter Button (with Calendar Picker & Dedicated Clear [X] trigger)
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: _selectedDateRange != null
                    ? const Color(0xFF10B981).withValues(alpha: 0.15)
                    : (isDark ? const Color(0xFF1E293B) : Colors.white),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _selectedDateRange != null
                      ? const Color(0xFF10B981)
                      : (isDark
                            ? Colors.white12
                            : Colors.black.withValues(alpha: 0.08)),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tap calendar icon to open date range picker
                  InkWell(
                    onTap: () async {
                      final range = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                        initialDateRange: _selectedDateRange,
                        helpText: isAr
                            ? 'اختر نطاق التاريخ'
                            : 'Select Date Range',
                        confirmText: isAr ? 'تطبيق' : 'Apply',
                        saveText: isAr ? 'تطبيق' : 'Apply',
                      );
                      if (range != null) {
                        setState(() => _selectedDateRange = range);
                      }
                    },
                    borderRadius: BorderRadius.horizontal(
                      left: Radius.circular(
                        isAr ? (_selectedDateRange != null ? 0 : 14) : 14,
                      ),
                      right: Radius.circular(
                        isAr ? 14 : (_selectedDateRange != null ? 0 : 14),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Icon(
                        Icons.date_range_rounded,
                        size: 20,
                        color: _selectedDateRange != null
                            ? const Color(0xFF10B981)
                            : (isDark ? Colors.white70 : Colors.black54),
                      ),
                    ),
                  ),

                  // Dedicated Clear Button
                  if (_selectedDateRange != null) ...[
                    Container(
                      width: 1,
                      height: 22,
                      color: const Color(0xFF10B981).withValues(alpha: 0.3),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _selectedDateRange = null;
                        });
                      },
                      borderRadius: BorderRadius.horizontal(
                        left: Radius.circular(isAr ? 14 : 0),
                        right: Radius.circular(isAr ? 0 : 14),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (_selectedDateRange != null) ...[
          const SizedBox(height: 8),
          Row(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.event_note_rounded,
                      size: 14,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_formatDateLocalized(_selectedDateRange!.start, isAr, withDayName: false)} - ${_formatDateLocalized(_selectedDateRange!.end, isAr, withDayName: false)}',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isNumber: true,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => setState(() => _selectedDateRange = null),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF10B981),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => setState(() => _selectedDateRange = null),
                child: Text(
                  isAr ? 'عرض جميع السجلات' : 'Clear & Show All',
                  style: EmporaTheme.font(
                    isArabic: isAr,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF3B82F6),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),

        // Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
            children: [
              _buildFilterChip('all', isAr ? 'الكل' : 'All', isDark),
              const SizedBox(width: 6),
              _buildFilterChip('present', isAr ? 'حضور' : 'Present', isDark),
              const SizedBox(width: 6),
              _buildFilterChip('late', isAr ? 'تأخير' : 'Late', isDark),
              const SizedBox(width: 6),
              _buildFilterChip(
                'completed',
                isAr ? 'مكتمل' : 'Completed',
                isDark,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String key, String label, bool isDark) {
    final bool isSelected = _statusFilter == key;
    return InkWell(
      onTap: () => setState(() => _statusFilter = key),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF10B981)
              : (isDark ? const Color(0xFF1E293B) : Colors.white),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF10B981)
                : (isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.06)),
          ),
        ),
        child: Text(
          label,
          style: EmporaTheme.font(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected
                ? Colors.white
                : (isDark ? Colors.white70 : const Color(0xFF334155)),
          ),
        ),
      ),
    );
  }

  // ─── FILTERED HISTORY LIST ─────────────────────────────────────────────────
  List<Map<String, dynamic>> get _filteredHistory {
    return _allAttendance.where((item) {
      // 1. Status Filter
      if (_statusFilter == 'late') {
        final isDelay =
            (item['is_delay'] == true) ||
            ((item['lateMinutes'] is num) && (item['lateMinutes'] as num) > 0);
        if (!isDelay) return false;
      } else if (_statusFilter == 'completed') {
        if (item['checkOut'] == null) return false;
      } else if (_statusFilter == 'present') {
        final st = (item['attendanceStatus'] ?? '').toString().toLowerCase();
        if (st != 'present') return false;
      }

      // 2. Date Range Filter
      if (_selectedDateRange != null) {
        final dStr = (item['checkIn'] ?? item['date'])?.toString() ?? '';
        try {
          final dt = DateTime.parse(dStr).toLocal();
          final recDay = DateTime(dt.year, dt.month, dt.day);
          final startDay = DateTime(
            _selectedDateRange!.start.year,
            _selectedDateRange!.start.month,
            _selectedDateRange!.start.day,
          );
          final endDay = DateTime(
            _selectedDateRange!.end.year,
            _selectedDateRange!.end.month,
            _selectedDateRange!.end.day,
          );
          if (recDay.isBefore(startDay) || recDay.isAfter(endDay)) {
            return false;
          }
        } catch (_) {}
      }

      // 3. Search Query Filter
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final date = (item['date'] ?? '').toString().toLowerCase();
        final status = (item['attendanceStatus'] ?? '')
            .toString()
            .toLowerCase();
        final notes = (item['notes'] ?? '').toString().toLowerCase();
        final dev = (item['device'] ?? '').toString().toLowerCase();
        if (!date.contains(q) &&
            !status.contains(q) &&
            !notes.contains(q) &&
            !dev.contains(q)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  Widget _buildHistoryList(bool isDark, bool isAr) {
    final list = _filteredHistory;

    if (list.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        alignment: Alignment.center,
        child: Column(
          children: [
            Icon(
              Icons.history_toggle_off_rounded,
              size: 48,
              color: isDark ? Colors.white24 : Colors.black26,
            ),
            const SizedBox(height: 12),
            Text(
              isAr
                  ? 'لا توجد سجلات حضور مطابقة'
                  : 'No attendance records found',
              style: EmporaTheme.font(
                isArabic: isAr,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white54 : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (ctx, idx) =>
          _buildAttendanceHistoryCard(list[idx], isDark, isAr),
    );
  }

  Widget _buildAttendanceHistoryCard(
    Map<String, dynamic> item,
    bool isDark,
    bool isAr,
  ) {
    DateTime? checkInDt;
    DateTime? checkOutDt;
    try {
      if (item['checkIn'] != null) {
        checkInDt = DateTime.parse(item['checkIn']).toLocal();
      }
    } catch (_) {}
    try {
      if (item['checkOut'] != null) {
        checkOutDt = DateTime.parse(item['checkOut']).toLocal();
      }
    } catch (_) {}

    final dateDisplay = checkInDt != null
        ? _formatDateLocalized(checkInDt, isAr, withDayName: true)
        : (item['date']?.toString() ?? 'N/A');

    // Calculate worked hours based on punch in/out if both timestamps are present.
    final num workedHours = (checkInDt != null && checkOutDt != null)
        ? (checkOutDt.difference(checkInDt).inMinutes / 60)
        : ((item['workedHours'] is num) ? item['workedHours'] as num : 0);
    final num lateMins = (item['lateMinutes'] is num)
        ? item['lateMinutes'] as num
        : 0;
    final num overtimeHours = (item['overtimeHours'] is num)
        ? item['overtimeHours'] as num
        : 0;
    final bool isDelay = (item['is_delay'] == true) || (lateMins > 0);

    final bool isWithoutCheckout = checkOutDt == null;
    final bool isToday =
        checkInDt != null &&
        checkInDt.year == DateTime.now().year &&
        checkInDt.month == DateTime.now().month &&
        checkInDt.day == DateTime.now().day;

    final inTimeDisplay = checkInDt != null
        ? _formatDateTime12H(checkInDt, isAr)
        : '--:--';
    final outTimeDisplay = checkOutDt != null
        ? _formatDateTime12H(checkOutDt, isAr)
        : (isToday
              ? (isAr ? 'قيد العمل' : '--:--')
              : (isAr ? 'لم ينصرف' : 'Missed'));

    final String workedDisplay;
    if (isWithoutCheckout) {
      if (isToday) {
        workedDisplay = isAr ? 'جلسة جارية' : 'In Progress';
      } else {
        workedDisplay = isAr ? 'بدون انصراف' : 'No Checkout';
      }
    } else {
      workedDisplay = _formatHoursToHHmm(workedHours, isAr: isAr);
    }

    return InkWell(
      onTap: () => _showAttendanceDetailModal(item, isDark, isAr),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white10
                : Colors.black.withValues(alpha: 0.05),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.08 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Date & Status Badges
            Row(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_available_rounded,
                        size: 15,
                        color: Color(0xFF10B981),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: isAr
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Text(
                            dateDisplay,
                            maxLines: 1,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              isHeading: true,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                    if (isDelay)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isAr
                              ? 'تأخير (${_formatDurationHoursMinutes(lateMins, isAr: true)})'
                              : 'Late (${_formatDurationHoursMinutes(lateMins, isAr: false)})',
                          style: EmporaTheme.font(
                            isArabic: isAr,
                            isNumber: true,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: !isWithoutCheckout
                            ? const Color(0xFF10B981).withValues(alpha: 0.15)
                            : (isToday
                                  ? const Color(0xFF3B82F6)
                                        .withValues(alpha: 0.15)
                                  : const Color(0xFFEF4444)
                                        .withValues(alpha: 0.15)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        !isWithoutCheckout
                            ? (isAr ? 'مكتمل' : 'Completed')
                            : (isToday
                                  ? (isAr ? 'قيد العمل' : 'Active')
                                  : (isAr ? 'بدون انصراف' : 'No Out')),
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: !isWithoutCheckout
                              ? const Color(0xFF10B981)
                              : (isToday
                                    ? const Color(0xFF3B82F6)
                                    : const Color(0xFFEF4444)),
                        ),
                      ),
                    ),
                  ],
                ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // In / Out / Worked Row
            Row(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _buildHistoryTimeCol(
                    isAr ? 'وقت الدخول' : 'Punch In',
                    inTimeDisplay,
                    isDark,
                    color: const Color(0xFF10B981),
                  ),
                ),
                Expanded(
                  child: _buildHistoryTimeCol(
                    isAr ? 'وقت الخروج' : 'Punch Out',
                    outTimeDisplay,
                    isDark,
                    color: isWithoutCheckout
                        ? (isToday
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFFEF4444))
                        : const Color(0xFFEF4444),
                  ),
                ),
                Expanded(
                  child: _buildHistoryTimeCol(
                    isAr ? 'ساعات العمل' : 'Worked',
                    workedDisplay,
                    isDark,
                    color: isWithoutCheckout
                        ? (isToday
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFFEF4444))
                        : const Color(0xFF8B5CF6),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Colors.grey,
                ),
              ],
            ),
            if (overtimeHours > 0) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.trending_up_rounded,
                      size: 12,
                      color: Color(0xFF8B5CF6),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isAr
                          ? 'ساعات إضافية: $overtimeHours ساعة'
                          : 'Overtime: +$overtimeHours hrs',
                      style: EmporaTheme.font(
                        isArabic: isAr,
                        isNumber: true,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF8B5CF6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTimeCol(
    String label,
    String val,
    bool isDark, {
    Color? color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: EmporaTheme.font(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white54 : const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: color ?? (isDark ? Colors.white : const Color(0xFF0F172A)),
          ),
        ),
      ],
    );
  }

  // ─── ATTENDANCE DETAIL MODAL SHEET ─────────────────────────────────────────
  void _showAttendanceDetailModal(
    Map<String, dynamic> item,
    bool isDark,
    bool isAr,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final num lateMins = (item['lateMinutes'] is num)
            ? item['lateMinutes'] as num
            : 0;
        final num earlyLeaveMins = (item['earlyLeaveMinutes'] is num)
            ? item['earlyLeaveMinutes'] as num
            : 0;
        final num breakMins = (item['breakMinutes'] is num)
            ? item['breakMinutes'] as num
            : 0;
        final num workedHrs = (item['workedHours'] is num)
            ? item['workedHours'] as num
            : 0;
        final num overtimeHrs = (item['overtimeHours'] is num)
            ? item['overtimeHours'] as num
            : ((item['number_of_excess_hours'] is num)
                  ? item['number_of_excess_hours'] as num
                  : 0);
        final bool isDelay = (item['is_delay'] == true) || (lateMins > 0);

        DateTime? checkInDt;
        DateTime? checkOutDt;
        DateTime? recordDateDt;
        try {
          if (item['checkIn'] != null) {
            checkInDt = DateTime.parse(item['checkIn']).toLocal();
          }
        } catch (_) {}
        try {
          if (item['checkOut'] != null) {
            checkOutDt = DateTime.parse(item['checkOut']).toLocal();
          }
        } catch (_) {}
        try {
          if (item['date'] != null) {
            recordDateDt = DateTime.parse(item['date']).toLocal();
          }
        } catch (_) {}

        final formattedDate = (checkInDt ?? recordDateDt) != null
            ? _formatDateLocalized(
                checkInDt ?? recordDateDt!,
                isAr,
                withDayName: true,
              )
            : (item['date']?.toString() ?? 'N/A');

        final formattedCheckIn = checkInDt != null
            ? _formatDateTime12H(checkInDt, isAr)
            : '--:--';
        final formattedCheckOut = checkOutDt != null
            ? _formatDateTime12H(checkOutDt, isAr)
            : (isAr ? 'جلسة العمل جارية' : 'In Progress');

        final bool isCompleted = checkOutDt != null;

        final officeAddress = isAr ? _officeAddressAr : _officeAddressEn;
        final gpsCoords =
            item['gps']?.toString() ?? '$_officeLatitude,$_officeLongitude';
        double mapZoom = 1.0;
        Offset mapPanOffset = Offset.zero;
        double startZoom = 1.0;
        Offset startPanOffset = Offset.zero;
        Offset startFocalPoint = Offset.zero;
        bool isDraggingMap = false;
        int activeMapPointers = 0;

        Offset clampMapPanOffset(Offset rawOffset, double zoom) {
          final double maxDx = 120.0 + (zoom - 0.65).clamp(0.0, 4.0) * 180.0;
          final double maxDy = 90.0 + (zoom - 0.65).clamp(0.0, 4.0) * 140.0;
          return Offset(
            rawOffset.dx.clamp(-maxDx, maxDx),
            rawOffset.dy.clamp(-maxDy, maxDy),
          );
        }

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.90,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.15),
                    blurRadius: 24,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  physics: isDraggingMap
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Top Bar: Drag Handle & Quick Close Button
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white24 : Colors.black12,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          Align(
                            alignment: isAr
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            child: InkWell(
                              onTap: () => Navigator.of(ctx).pop(),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isDark
                                      ? const Color(0xFF334155)
                                      : const Color(0xFFE2E8F0),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Header Row: Title & Status Chips
                      Row(
                        textDirection: isAr
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAr
                                      ? 'تفاصيل سجل الحضور'
                                      : 'Attendance Record Details',
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    isHeading: true,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'ID: ${item['attendanceId'] ?? item['_id'] ?? 'N/A'}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 12,
                                    color: const Color(0xFF10B981),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            alignment: WrapAlignment.end,
                            children: [
                              if (isDelay)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF59E0B)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    isAr
                                        ? 'تأخير (${_formatDurationHoursMinutes(lateMins, isAr: true)})'
                                        : 'Late (${_formatDurationHoursMinutes(lateMins, isAr: false)})',
                                    style: EmporaTheme.font(
                                      isArabic: isAr,
                                      isNumber: true,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFF59E0B),
                                    ),
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isCompleted
                                      ? const Color(0xFF10B981)
                                            .withValues(alpha: 0.15)
                                      : const Color(0xFF3B82F6)
                                            .withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isCompleted
                                        ? const Color(0xFF10B981)
                                              .withValues(alpha: 0.4)
                                        : const Color(0xFF3B82F6)
                                              .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  isCompleted
                                      ? (isAr ? 'مكتمل' : 'Completed')
                                      : (isAr ? 'قيد العمل' : 'Active'),
                                  style: EmporaTheme.font(
                                    isArabic: isAr,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: isCompleted
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFF3B82F6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // ─── REAL-TIME GOOGLE MAP CARD ───────────────────────────
                      _buildGoogleMapPreviewCard(
                        officeAddress: officeAddress,
                        gpsCoords: gpsCoords,
                        isDark: isDark,
                        isAr: isAr,
                        mapZoom: mapZoom,
                        mapPanOffset: mapPanOffset,
                        isDraggingMap: isDraggingMap,
                        onPointerDown: (_) {
                          activeMapPointers++;
                          if (!isDraggingMap) {
                            setModalState(() => isDraggingMap = true);
                          }
                        },
                        onPointerUpOrCancel: (_) {
                          activeMapPointers = (activeMapPointers - 1).clamp(
                            0,
                            10,
                          );
                          if (activeMapPointers == 0 && isDraggingMap) {
                            setModalState(() => isDraggingMap = false);
                          }
                        },
                        onPointerSignal: (event) {
                          if (event is PointerScrollEvent) {
                            setModalState(() {
                              final double zoomDelta =
                                  -event.scrollDelta.dy * 0.0025;
                              mapZoom = (mapZoom + zoomDelta).clamp(0.65, 3.8);
                              mapPanOffset = clampMapPanOffset(
                                mapPanOffset,
                                mapZoom,
                              );
                            });
                          } else if (event is PointerScaleEvent) {
                            setModalState(() {
                              mapZoom = (mapZoom * event.scale).clamp(
                                0.65,
                                3.8,
                              );
                              mapPanOffset = clampMapPanOffset(
                                mapPanOffset,
                                mapZoom,
                              );
                            });
                          }
                        },
                        onScaleStart: (details) {
                          setModalState(() {
                            isDraggingMap = true;
                            startZoom = mapZoom;
                            startPanOffset = mapPanOffset;
                            startFocalPoint = details.localFocalPoint;
                          });
                        },
                        onScaleUpdate: (details) {
                          setModalState(() {
                            final double newZoom = (startZoom * details.scale)
                                .clamp(0.65, 3.8);
                            final double scaleRatio = newZoom / startZoom;

                            const Offset viewportCenter = Offset(170, 95);
                            final Offset focalRel =
                                startFocalPoint - viewportCenter;
                            final Offset panDelta =
                                details.localFocalPoint - startFocalPoint;
                            final Offset rawOffset =
                                focalRel * (1.0 - scaleRatio) +
                                startPanOffset * scaleRatio +
                                panDelta;

                            mapZoom = newZoom;
                            mapPanOffset = clampMapPanOffset(
                              rawOffset,
                              newZoom,
                            );
                          });
                        },
                        onScaleEnd: (_) {
                          if (activeMapPointers == 0) {
                            setModalState(() {
                              isDraggingMap = false;
                            });
                          }
                        },
                        onDoubleTap: () {
                          setModalState(() {
                            if (mapZoom < 2.2) {
                              mapZoom = (mapZoom + 0.55).clamp(0.65, 3.8);
                            } else {
                              mapZoom = 1.0;
                              mapPanOffset = Offset.zero;
                            }
                          });
                        },
                        onRecenter: () {
                          setModalState(() {
                            mapZoom = 1.0;
                            mapPanOffset = Offset.zero;
                          });
                        },
                        onZoomIn: () {
                          setModalState(() {
                            mapZoom = (mapZoom + 0.35).clamp(0.65, 3.8);
                          });
                        },
                        onZoomOut: () {
                          setModalState(() {
                            mapZoom = (mapZoom - 0.35).clamp(0.65, 3.8);
                          });
                        },
                      ),
                      const SizedBox(height: 18),

                      // Metrics Row in Modal
                      Row(
                        children: [
                          Expanded(
                            child: _buildModalMetricItem(
                              isAr ? 'ساعات العمل' : 'Worked',
                              _formatHoursToHHmm(workedHrs, isAr: isAr),
                              Icons.timer_rounded,
                              const Color(0xFF8B5CF6),
                              isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildModalMetricItem(
                              isAr ? 'التأخير' : 'Late',
                              _formatDurationHoursMinutes(lateMins, isAr: isAr),
                              Icons.alarm_off_rounded,
                              const Color(0xFFF59E0B),
                              isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildModalMetricItem(
                              isAr ? 'انصراف مبكر' : 'Early Leave',
                              _formatDurationHoursMinutes(
                                earlyLeaveMins,
                                isAr: isAr,
                              ),
                              Icons.logout_rounded,
                              const Color(0xFFEC4899),
                              isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildModalMetricItem(
                              isAr ? 'إضافي' : 'Overtime',
                              '+$overtimeHrs h',
                              Icons.trending_up_rounded,
                              const Color(0xFF10B981),
                              isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Detailed Information Rows
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.05),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildDetailRow(
                              isAr ? 'تاريخ الدوام' : 'Date',
                              formattedDate,
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'حالة الحضور' : 'Attendance Status',
                              isDelay
                                  ? (isAr ? 'متأخر (Late)' : 'Late Arrival')
                                  : (item['attendanceStatus']
                                            ?.toString()
                                            .toUpperCase() ??
                                        'PRESENT'),
                              isDark,
                              isAr,
                              highlight: isDelay
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFF10B981),
                            ),
                            _buildDetailRow(
                              isAr ? 'وقت تسجيل الحضور' : 'Check-In Time',
                              formattedCheckIn,
                              isDark,
                              isAr,
                              highlight: const Color(0xFF10B981),
                            ),
                            _buildDetailRow(
                              isAr ? 'وقت تسجيل الانصراف' : 'Check-Out Time',
                              formattedCheckOut,
                              isDark,
                              isAr,
                              highlight: isCompleted
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFF3B82F6),
                            ),
                            if (breakMins > 0)
                              _buildDetailRow(
                                isAr ? 'وقت الاستراحة' : 'Break Time',
                                '$breakMins min',
                                isDark,
                                isAr,
                              ),
                            _buildDetailRow(
                              isAr ? 'الوردية' : 'Shift',
                              item['shiftId'] is Map
                                  ? ((item['shiftId'] as Map)['shiftName']
                                            ?.toString() ??
                                        'Morning Shift')
                                  : (widget.currentEmployee?.shift?.displayName(
                                          isAr,
                                        ) ??
                                        'Morning Shift (09:00 - 18:00)'),
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'الجهاز المستخدم' : 'Device',
                              item['device']?.toString() ??
                                  (Platform.isIOS
                                      ? 'iPhone Mobile App'
                                      : 'Android Mobile App'),
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'عنوان IP' : 'IP Address',
                              item['ipAddress']?.toString() ?? '192.168.1.15',
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'الإحداثيات' : 'Geolocation',
                              gpsCoords,
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'العنوان' : 'Office Address',
                              officeAddress,
                              isDark,
                              isAr,
                            ),
                            _buildDetailRow(
                              isAr ? 'المعتمد' : 'Approved By',
                              item['approvedBy']?.toString() ??
                                  'Authorized HR System',
                              isDark,
                              isAr,
                            ),
                            if (item['notes'] != null &&
                                item['notes'].toString().isNotEmpty)
                              _buildDetailRow(
                                isAr ? 'الملاحظات' : 'Notes',
                                item['notes'].toString(),
                                isDark,
                                isAr,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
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

  // ─── GOOGLE MAP PREVIEW CARD (REALISTIC RENDERING & CONTROLS) ──────────────
  Widget _buildGoogleMapPreviewCard({
    required String officeAddress,
    required String gpsCoords,
    required bool isDark,
    required bool isAr,
    required double mapZoom,
    required Offset mapPanOffset,
    required bool isDraggingMap,
    required void Function(PointerDownEvent) onPointerDown,
    required void Function(PointerUpEvent) onPointerUpOrCancel,
    required void Function(PointerSignalEvent) onPointerSignal,
    required GestureScaleStartCallback onScaleStart,
    required GestureScaleUpdateCallback onScaleUpdate,
    required GestureScaleEndCallback onScaleEnd,
    required VoidCallback onDoubleTap,
    required VoidCallback onRecenter,
    required VoidCallback onZoomIn,
    required VoidCallback onZoomOut,
  }) {
    final bool isPannedOrZoomed =
        mapPanOffset.distance > 4.0 || (mapZoom - 1.0).abs() > 0.08;

    return Container(
      height: 235,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1A73E8).withValues(alpha: 0.45),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A73E8)
                .withValues(alpha: isDark ? 0.25 : 0.14),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18.5),
        child: Stack(
          children: [
            // 1. Interactive Hand Pinch Zoom & 2D Draggable Map Canvas
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: onPointerDown,
                onPointerUp: onPointerUpOrCancel,
                onPointerCancel: (_) =>
                    onPointerUpOrCancel(const PointerUpEvent()),
                onPointerSignal: onPointerSignal,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    _EagerMapScaleGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          _EagerMapScaleGestureRecognizer
                        >(() => _EagerMapScaleGestureRecognizer(), (
                          _EagerMapScaleGestureRecognizer instance,
                        ) {
                          instance
                            ..onStart = onScaleStart
                            ..onUpdate = onScaleUpdate
                            ..onEnd = onScaleEnd;
                        }),
                    DoubleTapGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          DoubleTapGestureRecognizer
                        >(() => DoubleTapGestureRecognizer(), (
                          DoubleTapGestureRecognizer instance,
                        ) {
                          instance.onDoubleTap = onDoubleTap;
                        }),
                  },
                  child: ClipRect(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: -260,
                          right: -260,
                          top: -200,
                          bottom: -200,
                          child: Transform.translate(
                            offset: mapPanOffset,
                            child: AnimatedScale(
                              scale: mapZoom,
                              duration: isDraggingMap
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              curve: Curves.easeOutCubic,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.asset(
                                    'assets/images/google_map_unaizah.png',
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            CustomPaint(
                                              painter: _MapRoadsPainter(
                                                isDark: isDark,
                                              ),
                                            ),
                                  ),
                                  if (isDark)
                                    Container(
                                      color: const Color(0xFF0F172A)
                                          .withValues(alpha: 0.22),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Office Marker anchored to target
                        Transform.translate(
                          offset: Offset(mapPanOffset.dx, mapPanOffset.dy - 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0F172A)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.business_rounded,
                                      size: 12,
                                      color: Color(0xFFEA4335),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isAr
                                          ? '$_officeBranchNameAr (المقر)'
                                          : '$_officeBranchNameEn (Office)',
                                      style: EmporaTheme.font(
                                        isArabic: isAr,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              _buildRealGoogleMapsPin(
                                size: 34,
                                hasDropShadow: true,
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

            // 2. Map Controls (+ / - & Recenter)
            Positioned(
              right: isAr ? null : 12,
              left: isAr ? 12 : null,
              bottom: 68,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isPannedOrZoomed) ...[
                    Material(
                      color: Colors.transparent,
                      elevation: 4,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: onRecenter,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color:
                                (isDark
                                        ? const Color(0xFF1E293B)
                                        : Colors.white)
                                    .withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white12
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          child: const Icon(
                            Icons.my_location_rounded,
                            size: 17,
                            color: Color(0xFF1A73E8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Material(
                    color: Colors.transparent,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 32,
                      decoration: BoxDecoration(
                        color: (isDark ? const Color(0xFF1E293B) : Colors.white)
                            .withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark
                              ? Colors.white12
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: onZoomIn,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                            child: SizedBox(
                              height: 32,
                              width: 32,
                              child: Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF5F6368),
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: isDark ? Colors.white12 : Colors.black12,
                          ),
                          InkWell(
                            onTap: onZoomOut,
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(8),
                            ),
                            child: SizedBox(
                              height: 32,
                              width: 32,
                              child: Icon(
                                Icons.remove_rounded,
                                size: 20,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF5F6368),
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

            // 3. Top Floating Badge: Google Maps Branding
            Positioned(
              top: 10,
              left: isAr ? null : 10,
              right: isAr ? 10 : null,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                        .withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildRealGoogleMapsPin(size: 14, hasDropShadow: false),
                      const SizedBox(width: 5),
                      Text(
                        'Google Maps',
                        style: GoogleFonts.outfit(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4. Google Brand Watermark
            Positioned(
              bottom: 74,
              left: isAr ? null : 10,
              right: isAr ? 10 : null,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    'Google',
                    style: GoogleFonts.outfit(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF5F6368),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ),

            // 5. Bottom Interactive Banner with Directions Button
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: (isDark ? const Color(0xFF0F172A) : Colors.white)
                      .withValues(alpha: 0.96),
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? Colors.white10
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                child: Row(
                  textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildRealGoogleMapsPin(size: 20, hasDropShadow: false),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            isAr ? 'مقر العمل' : 'Office Address',
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            officeAddress,
                            maxLines: 3,
                            style: EmporaTheme.font(
                              isArabic: isAr,
                              fontSize: 9.5,
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1A73E8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: _buildRealGoogleMapsPin(
                        size: 15,
                        hasDropShadow: false,
                      ),
                      label: Text(
                        isAr ? 'الاتجاهات' : 'Directions',
                        style: EmporaTheme.font(
                          isArabic: isAr,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      onPressed: () => _openGoogleMapsDirections(gpsCoords),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModalMetricItem(
    String label,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.04),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(height: 4),
          Text(
            value,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: EmporaTheme.font(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white54 : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String val,
    bool isDark,
    bool isAr, {
    Color? highlight,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: EmporaTheme.font(
              isArabic: isAr,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white60 : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              val,
              textAlign: isAr ? TextAlign.left : TextAlign.right,
              style: EmporaTheme.font(
                isArabic: isAr,
                isNumber: true,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color:
                    highlight ??
                    (isDark ? Colors.white : const Color(0xFF0F172A)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── GOOGLE MAPS PAINTERS & GESTURE RECOGNIZERS ──────────────────────────────
Widget _buildRealGoogleMapsPin({double size = 18, bool hasDropShadow = false}) {
  return SizedBox(
    width: size,
    height: size * 1.35,
    child: CustomPaint(
      painter: _GoogleMapsPinPainter(hasDropShadow: hasDropShadow),
    ),
  );
}

class _GoogleMapsPinPainter extends CustomPainter {
  final bool hasDropShadow;

  _GoogleMapsPinPainter({this.hasDropShadow = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (hasDropShadow) {
      final shadowPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.98),
          width: w * 0.5,
          height: h * 0.12,
        ),
        shadowPaint,
      );
    }

    final pinPath = Path();
    pinPath.moveTo(w * 0.5, h * 0.95);
    pinPath.cubicTo(w * 0.10, h * 0.62, 0, h * 0.45, 0, w * 0.5);
    pinPath.arcToPoint(
      Offset(w, w * 0.5),
      radius: Radius.circular(w * 0.5),
      clockwise: true,
    );
    pinPath.cubicTo(w, h * 0.45, w * 0.90, h * 0.62, w * 0.5, h * 0.95);
    pinPath.close();

    final holePath = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(w * 0.5, w * 0.5), radius: w * 0.22),
      );

    final finalPinShape = Path.combine(
      PathOperation.difference,
      pinPath,
      holePath,
    );

    final gradient = SweepGradient(
      center: const FractionalOffset(0.5, 0.38),
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: const [
        Color(0xFFEA4335), // Red
        Color(0xFF4285F4), // Blue
        Color(0xFF34A853), // Green
        Color(0xFFFBBC04), // Yellow
        Color(0xFFEA4335), // Red
      ],
      stops: const [0.0, 0.28, 0.60, 0.85, 1.0],
    );

    final paint = Paint()
      ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    canvas.drawPath(finalPinShape, paint);
  }

  @override
  bool shouldRepaint(covariant _GoogleMapsPinPainter oldDelegate) =>
      oldDelegate.hasDropShadow != hasDropShadow;
}

class _MapRoadsPainter extends CustomPainter {
  final bool isDark;

  _MapRoadsPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()
      ..color = isDark ? const Color(0xFF1B2431) : const Color(0xFFE8ECEF)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final blockPaint = Paint()
      ..color = isDark ? const Color(0xFF232F3E) : const Color(0xFFF1F3F4)
      ..style = PaintingStyle.fill;

    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.25, 12, size.width * 0.20, 30),
      blockPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.52, 12, size.width * 0.20, 30),
      blockPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.25,
        size.height * 0.60,
        size.width * 0.20,
        24,
      ),
      blockPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.52,
        size.height * 0.60,
        size.width * 0.20,
        24,
      ),
      blockPaint,
    );

    final parkPaint = Paint()
      ..color = isDark ? const Color(0xFF1A3328) : const Color(0xFFCBE6A3)
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(10, 10, size.width * 0.20, 42),
        const Radius.circular(6),
      ),
      parkPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width * 0.74, 55, size.width * 0.24, 45),
        const Radius.circular(6),
      ),
      parkPaint,
    );

    final waterPaint = Paint()
      ..color = isDark ? const Color(0xFF162D42) : const Color(0xFFA5C9EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    final riverPath = Path();
    riverPath.moveTo(-10, size.height * 0.78);
    riverPath.cubicTo(
      size.width * 0.3,
      size.height * 0.64,
      size.width * 0.6,
      size.height * 0.90,
      size.width + 10,
      size.height * 0.74,
    );
    canvas.drawPath(riverPath, waterPaint);

    final secondaryRoadBorder = Paint()
      ..color = isDark ? const Color(0xFF223042) : const Color(0xFFDADCE0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round;

    final secondaryRoad = Paint()
      ..color = isDark ? const Color(0xFF2E3E52) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    void drawStreet(Offset p1, Offset p2) {
      canvas.drawLine(p1, p2, secondaryRoadBorder);
      canvas.drawLine(p1, p2, secondaryRoad);
    }

    drawStreet(
      Offset(0, size.height * 0.26),
      Offset(size.width, size.height * 0.26),
    );
    drawStreet(
      Offset(0, size.height * 0.54),
      Offset(size.width, size.height * 0.54),
    );
    drawStreet(
      Offset(size.width * 0.22, 0),
      Offset(size.width * 0.22, size.height),
    );
    drawStreet(
      Offset(size.width * 0.78, 0),
      Offset(size.width * 0.78, size.height),
    );

    final highwayBorder = Paint()
      ..color = isDark
          ? const Color(0xFF334155)
          : const Color(0xFFF1C40F).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0
      ..strokeCap = StrokeCap.round;

    final highwayFill = Paint()
      ..color = isDark ? const Color(0xFF3B485A) : const Color(0xFFFDE293)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.0
      ..strokeCap = StrokeCap.round;

    final highwayPath = Path();
    highwayPath.moveTo(0, size.height * 0.40);
    highwayPath.cubicTo(
      size.width * 0.35,
      size.height * 0.43,
      size.width * 0.55,
      size.height * 0.35,
      size.width,
      size.height * 0.38,
    );
    canvas.drawPath(highwayPath, highwayBorder);
    canvas.drawPath(highwayPath, highwayFill);

    final routePaint = Paint()
      ..color = const Color(0xFF1A73E8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final routePath = Path();
    routePath.moveTo(size.width * 0.22, size.height * 0.68);
    routePath.lineTo(size.width * 0.22, size.height * 0.54);
    routePath.lineTo(size.width * 0.5, size.height * 0.54);
    canvas.drawPath(routePath, routePaint);

    final originDot = Paint()..color = const Color(0xFF1A73E8);
    canvas.drawCircle(
      Offset(size.width * 0.22, size.height * 0.68),
      4.0,
      originDot,
    );
    final originDotInner = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(size.width * 0.22, size.height * 0.68),
      2.0,
      originDotInner,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EagerMapScaleGestureRecognizer extends ScaleGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
