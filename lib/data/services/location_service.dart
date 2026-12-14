import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// خطأ في خدمة الموقع برسالة عربية.
class LocationException implements Exception {
  LocationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// خدمة تتبّع الموقع أثناء الرحلة.
class LocationService {
  const LocationService();

  static const LocationSettings _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 25, // متر — لتقليل عدد النقاط المُرسلة
  );

  /// يتحقق من الصلاحيات ويرجع true إن كان الموقع متاحاً.
  Future<bool> ensureAvailable() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationException('خدمة الموقع (GPS) غير مُفعّلة على الجهاز');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw LocationException('تم رفض صلاحية الوصول إلى الموقع');
    }
    if (permission == LocationPermission.deniedForever) {
      throw LocationException(
          'صلاحية الموقع مرفوضة نهائياً — فعّلها من إعدادات التطبيق');
    }
    return true;
  }

  /// جلب آخر موقع معروف بسرعة فائقة من الذاكرة المؤقتة (بدون انتظار إشارة الأقمار الصناعية)
  Future<Position?> lastKnownPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  Future<Position?> currentPosition({Duration? timeLimit}) async {
    if (!await ensureAvailable()) return null;
    final future = Geolocator.getCurrentPosition(
      locationSettings: _settings,
    );
    if (timeLimit != null) {
      try {
        return await future.timeout(timeLimit);
      } catch (_) {
        return null;
      }
    }
    return future;
  }

  /// تدفّق المواقع أثناء فتح الرحلة أو التتبع المباشر على الخريطة.
  Stream<Position> positionStream({int? distanceFilter}) =>
      Geolocator.getPositionStream(
        locationSettings: distanceFilter == null
            ? _settings
            : LocationSettings(
                accuracy: LocationAccuracy.high,
                distanceFilter: distanceFilter,
              ),
      );

  static Future<void> openAppSettings() => Geolocator.openAppSettings();

  static Future<void> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
