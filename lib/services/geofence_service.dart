import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../models/auth_models.dart';

/// Service for calculating distance and validating company GPS geofencing.
/// Default company premises: "26.0633868,43.9771931" (Unaizah Branch) with 50m allowable radius as per API.
class GeofenceService {
  static const double defaultCompanyLat = 26.0633868;
  static const double defaultCompanyLon = 43.9771931;
  static const double defaultMaxRadiusMeters = 50.0;
  static const String defaultCompanyGps = '26.0633868,43.9771931';

  /// Earth radius in meters
  static const double _earthRadiusMeters = 6371000.0;

  /// Fetches public IP address from api.ipify.org
  static Future<String> getPublicIp() async {
    try {
      final r = await http.get(Uri.parse('https://api.ipify.org')).timeout(const Duration(seconds: 3));
      if (r.statusCode == 200) return r.body.trim();
    } catch (_) {}
    return '192.168.1.15';
  }

  /// Smart coordinate extractor that accurately resolves [latitude] and [longitude]
  /// regardless of whether they are provided via GeoJSON `locationRange.coordinates` [lng, lat],
  /// `gps` string "lng, lat" / "lat, lng", or direct numeric fields.
  static Map<String, double>? extractBranchCoordinates(dynamic branch) {
    if (branch == null) return null;
    if (branch is BranchDetails) {
      if (branch.latitude != null && branch.longitude != null) {
        return {'lat': branch.latitude!, 'lng': branch.longitude!};
      }
      return extractBranchCoordinates(branch.raw);
    }
    Map<String, dynamic> b;
    if (branch is Map<String, dynamic>) {
      b = branch;
    } else if (branch is Map) {
      b = branch.cast<String, dynamic>();
    } else {
      return null;
    }

    // 1. Check GeoJSON locationRange.coordinates: [lng, lat]
    if (b['locationRange'] is Map && b['locationRange']['coordinates'] is List) {
      final coords = b['locationRange']['coordinates'] as List;
      if (coords.length >= 2) {
        final val0 = double.tryParse(coords[0].toString());
        final val1 = double.tryParse(coords[1].toString());
        if (val0 != null && val1 != null) {
          // In Saudi Arabia, Longitude is ~35-60°E, Latitude is ~15-35°N
          if (val0 > 35 && val0 < 60 && val1 > 15 && val1 < 35) {
            return {'lat': val1, 'lng': val0};
          } else if (val1 > 35 && val1 < 60 && val0 > 15 && val0 < 35) {
            return {'lat': val0, 'lng': val1};
          }
          return {'lat': val1, 'lng': val0}; // Default GeoJSON [lng, lat]
        }
      }
    }

    // 2. Check gps string (e.g. "43.9771931, 26.0633868" or "21.4858,39.1925")
    final gpsStr = b['gps']?.toString();
    if (gpsStr != null && gpsStr.contains(',')) {
      final parts = gpsStr.split(',');
      if (parts.length >= 2) {
        final val0 = double.tryParse(parts[0].trim());
        final val1 = double.tryParse(parts[1].trim());
        if (val0 != null && val1 != null) {
          if (val0 > 35 && val0 < 60 && val1 > 15 && val1 < 35) {
            return {'lat': val1, 'lng': val0};
          } else if (val1 > 35 && val1 < 60 && val0 > 15 && val0 < 35) {
            return {'lat': val0, 'lng': val1};
          }
          return {'lat': val0, 'lng': val1};
        }
      }
    }

    // 3. Check direct lat / lng or latitude / longitude keys
    final lat = double.tryParse(b['latitude']?.toString() ?? b['lat']?.toString() ?? '');
    final lng = double.tryParse(b['longitude']?.toString() ?? b['lng']?.toString() ?? '');
    if (lat != null && lng != null) {
      if (lat > 35 && lat < 60 && lng > 15 && lng < 35) {
        return {'lat': lng, 'lng': lat};
      }
      return {'lat': lat, 'lng': lng};
    }

    return null;
  }

  /// Extracts the allowable geofence radius in meters from the branch data.
  /// Strictly honors the API GeoJSON `locationRange.radiusInMeters`, `locationRange.radius`,
  /// or direct branch `radiusInMeters` / `radius` / `geofenceRadius`.
  /// If provided and > 0, returns the exact radius from the API.
  /// Falls back to [defaultMaxRadiusMeters] only if no radius is specified by the API.
  static double extractBranchRadius(dynamic branch, {double fallbackRadius = defaultMaxRadiusMeters}) {
    if (branch == null) return fallbackRadius;
    if (branch is BranchDetails) {
      if (branch.radiusInMeters != null && branch.radiusInMeters! > 0) {
        return branch.radiusInMeters!.toDouble();
      }
      return extractBranchRadius(branch.raw, fallbackRadius: fallbackRadius);
    }
    Map<String, dynamic> b;
    if (branch is Map<String, dynamic>) {
      b = branch;
    } else if (branch is Map) {
      b = branch.cast<String, dynamic>();
    } else {
      return fallbackRadius;
    }

    // 1. Check GeoJSON locationRange.radiusInMeters or radius
    final locRange = b['locationRange'];
    if (locRange is Map) {
      final r = locRange['radiusInMeters'] ?? locRange['radius'];
      if (r != null) {
        final val = double.tryParse(r.toString());
        if (val != null && val > 0) {
          return val;
        }
      }
    }

    // 2. Check direct radius fields on the branch root
    final direct = b['radiusInMeters'] ?? b['radius'] ?? b['geofenceRadius'];
    if (direct != null) {
      final val = double.tryParse(direct.toString());
      if (val != null && val > 0) {
        return val;
      }
    }

    return fallbackRadius;
  }

  /// Calculates geodesic distance between two points in meters using the Haversine formula.
  static double calculateDistanceInMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final rLat1 = _toRadians(lat1);
    final rLat2 = _toRadians(lat2);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) * math.cos(rLat2) * math.sin(dLon / 2) * math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return _earthRadiusMeters * c;
  }

  static double _toRadians(double degree) => degree * (math.pi / 180.0);

  /// Parses comma-separated "lat,lng" string.
  static ({double lat, double lon})? parseGps(String? gps) {
    if (gps == null || gps.trim().isEmpty) return null;
    final clean = gps.trim().replaceAll(' ', '');
    final parts = clean.split(',');
    if (parts.length >= 2) {
      final lat = double.tryParse(parts[0]);
      final lon = double.tryParse(parts[1]);
      if (lat != null && lon != null) {
        return (lat: lat, lon: lon);
      }
    }
    return null;
  }

  /// Formats meters into human-readable string (e.g. "45 m" or "1.2 km").
  static String formatDistance(double meters, bool isArabic) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} ${isArabic ? "متر" : "m"}';
    } else {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(1)} ${isArabic ? "كم" : "km"}';
    }
  }

  /// Verifies whether the employee coordinate is within the allowable company perimeter.
  static GeofenceValidation checkWithinPerimeter({
    required String employeeGps,
    String companyGps = defaultCompanyGps,
    double maxRadiusMeters = defaultMaxRadiusMeters,
  }) {
    final compParsed = parseGps(companyGps) ??
        (lat: defaultCompanyLat, lon: defaultCompanyLon);
    final empParsed = parseGps(employeeGps) ?? compParsed;

    final distance = calculateDistanceInMeters(
      lat1: compParsed.lat,
      lon1: compParsed.lon,
      lat2: empParsed.lat,
      lon2: empParsed.lon,
    );

    final isWithin = distance <= maxRadiusMeters;

    return GeofenceValidation(
      isWithin: isWithin,
      distanceMeters: distance,
      maxRadiusMeters: maxRadiusMeters,
      employeeGps: '${empParsed.lat},${empParsed.lon}',
      companyGps: '${compParsed.lat},${compParsed.lon}',
      employeeLat: empParsed.lat,
      employeeLon: empParsed.lon,
      companyLat: compParsed.lat,
      companyLon: compParsed.lon,
    );
  }
}

/// Result of geofencing check.
class GeofenceValidation {
  final bool isWithin;
  final double distanceMeters;
  final double maxRadiusMeters;
  final String employeeGps;
  final String companyGps;
  final double employeeLat;
  final double employeeLon;
  final double companyLat;
  final double companyLon;

  const GeofenceValidation({
    required this.isWithin,
    required this.distanceMeters,
    required this.maxRadiusMeters,
    required this.employeeGps,
    required this.companyGps,
    required this.employeeLat,
    required this.employeeLon,
    required this.companyLat,
    required this.companyLon,
  });

  String statusText(bool isArabic) {
    if (isWithin) {
      return isArabic
          ? 'داخل نطاق العمل المسموح (${GeofenceService.formatDistance(distanceMeters, isArabic)})'
          : 'Within Allowed Zone (${GeofenceService.formatDistance(distanceMeters, isArabic)})';
    } else {
      return isArabic
          ? 'خارج نطاق العمل المسموح (${GeofenceService.formatDistance(distanceMeters, isArabic)})'
          : 'Outside Allowed Zone (${GeofenceService.formatDistance(distanceMeters, isArabic)})';
    }
  }

  String errorMessage(bool isArabic) {
    final distStr = GeofenceService.formatDistance(distanceMeters, isArabic);
    final maxStr = GeofenceService.formatDistance(maxRadiusMeters, isArabic);
    if (isArabic) {
      return 'أنت على بعد $distStr من مقر العمل. يُسمح بتسجيل الحضور فقط ضمن نطاق $maxStr من موقع المنشأة المحدد ($companyGps). يرجى التواجد في مقر العمل لتسجيل الحضور.';
    } else {
      return 'You are $distStr away from company premises. Check-in is only permitted within $maxStr of the designated office location ($companyGps). Please be at the workplace to punch in.';
    }
  }
}
