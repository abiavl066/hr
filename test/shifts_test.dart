import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:empora/models/auth_models.dart';

void main() {
  group('Shifts API Model & Parsing Tests', () {
    test('Parses backend shifts JSON response with populated company and shift metadata', () {
      final jsonStr = '''
{
    "success": true,
    "total": 5,
    "page": 1,
    "limit": 10,
    "totalPages": 1,
    "count": 5,
    "data": [
        {
            "_id": "6adca672aa75e1cafb73a429",
            "companyId": {
                "_id": "6accf276c8c53f184c04879f",
                "companyNameArabic": "شركة خرائط التتبع لتقنية المعلومات",
                "companyNameEnglish": "Tracking Maps Information Technology Company"
            },
            "shiftName": "يوم السبت من 1 م الى 6 م",
            "startTime": "13:00",
            "endTime": "18:00",
            "breakMinutes": 0,
            "gracePeriod": 5,
            "workingHours": 8,
            "weekend": [
                "Saturday"
            ],
            "isNightShift": false,
            "isRemotly": false,
            "status": "active",
            "createdBy": {
                "_id": "6ad89b8b7c99767d4dc6b4f0",
                "username": "info@trackingmaps.sa"
            },
            "deletedAt": null,
            "createdAt": "2026-10-24T12:37:06.740Z",
            "updatedAt": "2026-10-24T12:37:06.740Z",
            "__v": 0
        },
        {
            "_id": "6adca61aaa75e1cafb73a428",
            "companyId": {
                "_id": "6accf276c8c53f184c04879f",
                "companyNameArabic": "شركة خرائط التتبع لتقنية المعلومات",
                "companyNameEnglish": "Tracking Maps Information Technology Company"
            },
            "shiftName": "شفت مسائي من 3:00 م  الى 11 م",
            "startTime": "15:00",
            "endTime": "23:00",
            "breakMinutes": 0,
            "gracePeriod": 5,
            "workingHours": 8,
            "weekend": [
                "Saturday",
                "Thursday",
                "Sunday",
                "Monday",
                "Tuesday",
                "Wednesday"
            ],
            "isNightShift": true,
            "isRemotly": true,
            "status": "active",
            "createdBy": {
                "_id": "6ad89b8b7c99767d4dc6b4f0",
                "username": "info@trackingmaps.sa"
            },
            "deletedAt": null,
            "createdAt": "2026-10-24T12:35:38.168Z",
            "updatedAt": "2026-10-24T12:35:38.168Z",
            "__v": 0
        },
        {
            "_id": "6adca5c2aa75e1cafb73a427",
            "companyId": {
                "_id": "6accf276c8c53f184c04879f",
                "companyNameArabic": "شركة خرائط التتبع لتقنية المعلومات",
                "companyNameEnglish": "Tracking Maps Information Technology Company"
            },
            "shiftName": "شفت مسائي من 5:30 م الى 12م",
            "startTime": "17:30",
            "endTime": "00:00",
            "breakMinutes": 0,
            "gracePeriod": 5,
            "workingHours": 8,
            "weekend": [
                "Saturday",
                "Thursday",
                "Sunday",
                "Monday",
                "Tuesday",
                "Wednesday"
            ],
            "isNightShift": true,
            "isRemotly": true,
            "status": "active",
            "createdBy": {
                "_id": "6ad89b8b7c99767d4dc6b4f0",
                "username": "info@trackingmaps.sa"
            },
            "deletedAt": null,
            "createdAt": "2026-10-24T12:34:10.678Z",
            "updatedAt": "2026-10-24T12:34:10.678Z",
            "__v": 0
        },
        {
            "_id": "6adca309aa75e1cafb73a426",
            "companyId": {
                "_id": "6accf276c8c53f184c04879f",
                "companyNameArabic": "شركة خرائط التتبع لتقنية المعلومات",
                "companyNameEnglish": "Tracking Maps Information Technology Company"
            },
            "shiftName": "دوام من 9 ص الى 6 م خارجي",
            "startTime": "09:00",
            "endTime": "18:00",
            "breakMinutes": 60,
            "gracePeriod": 5,
            "workingHours": 8,
            "weekend": [
                "Saturday",
                "Thursday"
            ],
            "isNightShift": false,
            "isRemotly": true,
            "status": "active",
            "createdBy": {
                "_id": "6ad89b8b7c99767d4dc6b4f0",
                "username": "info@trackingmaps.sa"
            },
            "deletedAt": null,
            "createdAt": "2026-10-24T12:22:33.454Z",
            "updatedAt": "2026-10-24T12:22:33.454Z",
            "__v": 0
        },
        {
            "_id": "6adca23eaa75e1cafb73a425",
            "companyId": {
                "_id": "6accf276c8c53f184c04879f",
                "companyNameArabic": "شركة خرائط التتبع لتقنية المعلومات",
                "companyNameEnglish": "Tracking Maps Information Technology Company"
            },
            "shiftName": "دوام من 9 ص الى 6 م",
            "startTime": "09:00",
            "endTime": "18:00",
            "breakMinutes": 60,
            "gracePeriod": 5,
            "workingHours": 8,
            "weekend": [
                "Saturday",
                "Thursday"
            ],
            "isNightShift": false,
            "isRemotly": false,
            "status": "active",
            "createdBy": {
                "_id": "6ad89b8b7c99767d4dc6b4f0",
                "username": "info@trackingmaps.sa"
            },
            "deletedAt": null,
            "createdAt": "2026-10-24T12:19:10.027Z",
            "updatedAt": "2026-10-24T12:19:10.027Z",
            "__v": 0
        }
    ]
}
''';

      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final response = ShiftsListResponse.fromJson(map);

      expect(response.success, isTrue);
      expect(response.total, equals(5));
      expect(response.count, equals(5));
      expect(response.data.length, equals(5));

      final firstShift = response.data[0];
      expect(firstShift.shiftName, equals('يوم السبت من 1 م الى 6 م'));
      expect(firstShift.startTime, equals('13:00'));
      expect(firstShift.endTime, equals('18:00'));
      expect(firstShift.isNightShift, isFalse);
      expect(firstShift.isRemotely, isFalse);
      expect(firstShift.weekend, contains('Saturday'));

      final nightShift = response.data[1];
      expect(nightShift.isNightShift, isTrue);
      expect(nightShift.isRemotely, isTrue);
      expect(nightShift.weekend.length, equals(6));

      final externalShift = response.data[3];
      expect(externalShift.shiftName, contains('خارجي'));
      expect(externalShift.isRemotely, isTrue);
      expect(externalShift.breakMinutes, equals(60));
    });
  });
}

