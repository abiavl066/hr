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
  });

  factory MyAssignment.fromJson(Map<String, dynamic> j) {
    final rawAsset = j['assetId'];
    final assetId = rawAsset is Map
        ? idOf(Map<String, dynamic>.from(rawAsset))
        : (rawAsset?.toString() ?? '');

    return MyAssignment(
      id: idOf(j),
      assetId: assetId,
      assetCode: j['assetCode']?.toString() ?? '',
      assignedDate: _date(j['assignedDate']),
      expectedReturnDate: _date(j['expectedReturnDate']),
      returnedDate: _date(j['returnedDate']),
      condition: j['assignmentCondition']?.toString() ?? '',
      handoverNotes: j['handoverNotes']?.toString() ?? '',
      returnNotes: j['returnNotes']?.toString() ?? '',
    );
  }

  bool get isActive => returnedDate == null;

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString());
}

class MyAssetData {
  final MyAssignment assignment;
  final Map<String, dynamic>? asset;

  MyAssetData({required this.assignment, this.asset});

  String get assetName => (asset?['assetName'] ?? 'Asset').toString();

  String get brandModel =>
      '${asset?['brand'] ?? ''} ${asset?['model'] ?? ''}'.trim();
}