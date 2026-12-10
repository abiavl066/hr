import '../services/my_asset_service.dart';

class MyAssignment {
  final String id;
  final String assetId;
  final String assetCode;
  final DateTime? assignedDate;
  final DateTime? expectedReturnDate;
  final DateTime? returnedDate;
  final String condition;
  final String handoverNotes;
  final String returnNotes;
  final String status;
  final String createdByNameEnglish;
  final String createdByNameArabic;
  final Map<String, dynamic>? embeddedAsset;

  MyAssignment({
    required this.id,
    required this.assetId,
    required this.assetCode,
    this.assignedDate,
    this.expectedReturnDate,
    this.returnedDate,
    this.condition = '',
    this.handoverNotes = '',
    this.returnNotes = '',
    this.status = '',
    this.createdByNameEnglish = '',
    this.createdByNameArabic = '',
    this.embeddedAsset,
  });

  factory MyAssignment.fromJson(Map<String, dynamic> j) {
    final rawAsset = j['assetId'] ?? j['asset'];
    final Map<String, dynamic>? embeddedAsset = rawAsset is Map
        ? Map<String, dynamic>.from(rawAsset)
        : null;
    final assetId = embeddedAsset != null
        ? idOf(embeddedAsset)
        : (rawAsset?.toString() ?? '');

    final assetCode =
        (j['assetCode'] ??
                embeddedAsset?['assetCode'] ??
                embeddedAsset?['code'] ??
                '')
            .toString();

    final rawCreatedBy =
        j['createdBy'] ??
        j['assignedBy'] ??
        embeddedAsset?['createdBy'] ??
        embeddedAsset?['assignedBy'];
    final createdByEn = personNameOf(rawCreatedBy, isArabic: false);
    final createdByAr = personNameOf(rawCreatedBy, isArabic: true);

    return MyAssignment(
      id: idOf(j),
      assetId: assetId,
      assetCode: assetCode,
      assignedDate: _date(j['assignedDate']),
      expectedReturnDate: _date(j['expectedReturnDate']),
      returnedDate: _date(j['returnedDate']),
      condition: j['assignmentCondition']?.toString() ?? '',
      handoverNotes: j['handoverNotes']?.toString() ?? '',
      returnNotes: j['returnNotes']?.toString() ?? '',
      status: j['status']?.toString() ?? '',
      createdByNameEnglish: createdByEn,
      createdByNameArabic: createdByAr,
      embeddedAsset: embeddedAsset,
    );
  }

  String localizedAssignedBy(bool isAr) {
    if (isAr) {
      if (createdByNameArabic.isNotEmpty) return createdByNameArabic;
      return createdByNameEnglish;
    }
    if (createdByNameEnglish.isNotEmpty) return createdByNameEnglish;
    return createdByNameArabic;
  }

  bool get isActive =>
      returnedDate == null && status.toLowerCase().trim() != 'returned';

  String localizedCondition(bool isAr) {
    final c = condition.trim();
    if (!isAr || c.isEmpty) return c;
    switch (c.toLowerCase()) {
      case 'new':
      case 'brand_new':
      case 'brand new':
        return 'جديد';
      case 'excellent':
        return 'ممتاز';
      case 'good':
        return 'جيد';
      case 'fair':
      case 'average':
        return 'متوسط';
      case 'used':
        return 'مستعمل';
      case 'poor':
      case 'damaged':
        return 'تالف / ضعيف';
      case 'under_repair':
      case 'under repair':
      case 'maintenance':
        return 'قيد الصيانة';
      default:
        return c;
    }
  }

  String localizedStatus(bool isAr) {
    final s = status.trim();
    if (!isAr || s.isEmpty) return s;
    switch (s.toLowerCase()) {
      case 'active':
      case 'assigned':
      case 'in_use':
      case 'in use':
        return 'مُسلّم / نشط';
      case 'returned':
        return 'تم الإرجاع';
      case 'pending':
        return 'قيد الانتظار';
      case 'overdue':
        return 'متأخر عن الإرجاع';
      case 'lost':
        return 'مفقود';
      case 'damaged':
        return 'تالف';
      default:
        return s;
    }
  }

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString());
}

class MyAssetData {
  final MyAssignment assignment;
  final Map<String, dynamic>? asset;

  MyAssetData({required this.assignment, this.asset});

  String get assetName => (asset?['assetName'] ?? 'Asset').toString();

  String localizedAssetName(bool isAr) {
    if (isAr) {
      final ar =
          asset?['assetNameArabic'] ??
          asset?['assetNameAr'] ??
          asset?['nameArabic'] ??
          asset?['nameAr'];
      if (ar != null && ar.toString().trim().isNotEmpty) {
        return ar.toString().trim();
      }
    }
    final name = asset?['assetName']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
    return isAr ? 'أصل' : 'Asset';
  }

  String get brandModel =>
      '${asset?['brand'] ?? ''} ${asset?['model'] ?? ''}'.trim();

  String localizedBrandModel(bool isAr) {
    if (isAr) {
      final arBrand =
          (asset?['brandArabic'] ?? asset?['brandAr'] ?? asset?['brand'] ?? '')
              .toString()
              .trim();
      final arModel =
          (asset?['modelArabic'] ?? asset?['modelAr'] ?? asset?['model'] ?? '')
              .toString()
              .trim();
      final combined = '$arBrand $arModel'.trim();
      if (combined.isNotEmpty) return combined;
    }
    return brandModel;
  }

  String localizedAssetType(bool isAr) {
    if (isAr) {
      final ar = asset?['assetTypeArabic'] ?? asset?['assetTypeAr'];
      if (ar != null && ar.toString().trim().isNotEmpty) {
        return ar.toString().trim();
      }
    }
    final raw = asset?['assetType']?.toString().trim() ?? '';
    if (!isAr || raw.isEmpty) return raw;
    switch (raw.toLowerCase()) {
      case 'laptop':
        return 'حاسب محمول (لابتوب)';
      case 'desktop':
      case 'pc':
      case 'computer':
        return 'حاسب مكتبي';
      case 'mobile':
      case 'phone':
      case 'smartphone':
        return 'هاتف محمول';
      case 'tablet':
      case 'ipad':
        return 'جهاز لوحي (تابلت)';
      case 'monitor':
      case 'screen':
      case 'display':
        return 'شاشة عرض';
      case 'printer':
      case 'scanner':
        return 'طابعة / ماسح ضوئي';
      case 'vehicle':
      case 'car':
        return 'مركبة';
      case 'furniture':
      case 'desk':
      case 'chair':
        return 'أثاث مكتبي';
      case 'sim':
      case 'sim_card':
      case 'sim card':
        return 'شريحة اتصال';
      case 'access_card':
      case 'access card':
      case 'id_card':
      case 'badge':
        return 'بطاقة دخول';
      case 'accessory':
      case 'accessories':
        return 'ملحقات';
      case 'it':
      case 'it_equipment':
      case 'it equipment':
      case 'hardware':
        return 'معدات تقنية';
      case 'electronics':
        return 'إلكترونيات';
      case 'other':
        return 'أخرى';
      default:
        return raw;
    }
  }

  String localizedLocation(bool isAr) {
    if (isAr) {
      final ar = asset?['locationArabic'] ?? asset?['locationAr'];
      if (ar != null && ar.toString().trim().isNotEmpty) {
        return ar.toString().trim();
      }
    }
    return '${asset?['buildingFloor'] ?? ''} ${asset?['roomOrDesk'] ?? ''}'
        .trim();
  }

  String localizedAssignedBy(bool isAr) {
    final fromAssignment = assignment.localizedAssignedBy(isAr);
    if (fromAssignment.isNotEmpty) return fromAssignment;
    final fromAsset = personNameOf(
      asset?['createdBy'] ?? asset?['assignedBy'],
      isArabic: isAr,
    );
    return fromAsset;
  }
}