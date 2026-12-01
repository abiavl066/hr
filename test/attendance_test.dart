import 'package:flutter_test/flutter_test.dart';
import 'package:empora/services/geofence_service.dart';

void main() {
  group('Attendance Geofencing & API Validation', () {
    test('extractBranchCoordinates correctly extracts GeoJSON coordinates and detects Saudi Arabia bounding box', () {
      final geoJsonBranch = {
        'locationRange': {
          'type': 'Point',
          'coordinates': [43.9771931, 26.0633868],
          'radiusInMeters': 500,
        },
      };

      final coords = GeofenceService.extractBranchCoordinates(geoJsonBranch);
      expect(coords, isNotNull);
      expect(coords!['lat'], closeTo(26.0633868, 0.0001));
      expect(coords['lng'], closeTo(43.9771931, 0.0001));
    });

    test('extractBranchCoordinates correctly parses comma separated GPS string', () {
      final gpsBranch = {
        'gps': '26.0633868, 43.9771931',
      };

      final coords = GeofenceService.extractBranchCoordinates(gpsBranch);
      expect(coords, isNotNull);
      expect(coords!['lat'], closeTo(26.0633868, 0.0001));
      expect(coords['lng'], closeTo(43.9771931, 0.0001));
    });

    test('Geofence check within 500m allowable perimeter', () {
      // Point 50 meters away from Unaizah office
      const officeLat = 26.0633868;
      const officeLng = 43.9771931;
      const nearbyLat = 26.0635000;
      const nearbyLng = 43.9772000;

      final distance = GeofenceService.calculateDistanceInMeters(
        lat1: officeLat,
        lon1: officeLng,
        lat2: nearbyLat,
        lon2: nearbyLng,
      );

      expect(distance, lessThan(500.0));

      final validation = GeofenceService.checkWithinPerimeter(
        employeeGps: '$nearbyLat,$nearbyLng',
        companyGps: '$officeLat,$officeLng',
        maxRadiusMeters: 500.0,
      );

      expect(validation.isWithin, isTrue);
    });

    test('Geofence check outside 500m allowable perimeter', () {
      // Point in Riyadh (~350 km away)
      const officeLat = 26.0633868;
      const officeLng = 43.9771931;
      const riyadhLat = 24.7136;
      const riyadhLng = 46.6753;

      final validation = GeofenceService.checkWithinPerimeter(
        employeeGps: '$riyadhLat,$riyadhLng',
        companyGps: '$officeLat,$officeLng',
        maxRadiusMeters: 500.0,
      );

      expect(validation.isWithin, isFalse);
      expect(validation.distanceMeters, greaterThan(100000.0));
    });

    test('formatDistance formats meters and kilometers properly in English and Arabic', () {
      expect(GeofenceService.formatDistance(120, false), '120 m');
      expect(GeofenceService.formatDistance(120, true), '120 متر');
      expect(GeofenceService.formatDistance(2450, false), '2.5 km');
      expect(GeofenceService.formatDistance(2450, true), '2.5 كم');
    });

    test('extractBranchRadius correctly extracts API locationRange.radiusInMeters', () {
      final branchWith200m = {
        'locationRange': {
          'type': 'Point',
          'coordinates': [43.9771931, 26.0633868],
          'radiusInMeters': 200,
        },
      };
      expect(GeofenceService.extractBranchRadius(branchWith200m), 200.0);

      final branchWithDirectRadius = {
        'radiusInMeters': 150,
      };
      expect(GeofenceService.extractBranchRadius(branchWithDirectRadius), 150.0);

      final branchWithDefault = {
        'locationRange': {
          'type': 'Point',
          'coordinates': [43.9771931, 26.0633868],
        },
      };
      expect(GeofenceService.extractBranchRadius(branchWithDefault), 500.0);
    });

    test('Geofence check enforces dynamic API branch locationRange radius', () {
      const officeLat = 26.0633868;
      const officeLng = 43.9771931;
      // Point 250m away from office
      const point250mLat = 26.0656;
      const point250mLng = 43.9772;

      // When API branch radius is 200m, point at 250m must be outside
      final validation200m = GeofenceService.checkWithinPerimeter(
        employeeGps: '$point250mLat,$point250mLng',
        companyGps: '$officeLat,$officeLng',
        maxRadiusMeters: 200.0,
      );
      expect(validation200m.isWithin, isFalse);

      // When API branch radius is 300m, point at 250m must be inside
      final validation300m = GeofenceService.checkWithinPerimeter(
        employeeGps: '$point250mLat,$point250mLng',
        companyGps: '$officeLat,$officeLng',
        maxRadiusMeters: 300.0,
      );
      expect(validation300m.isWithin, isTrue);
    });
  });
}

