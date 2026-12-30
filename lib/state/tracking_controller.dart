import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/errors/app_error.dart';
import 'core_providers.dart';

/// حالة تتبّع الموقع أثناء الرحلة.
class TrackingStatus {
  const TrackingStatus({
    this.active = false,
    this.lastSent,
    this.sentCount = 0,
    this.error,
  });

  final bool active;
  final DateTime? lastSent;
  final int sentCount;
  final String? error;

  TrackingStatus copyWith({
    bool? active,
    DateTime? lastSent,
    int? sentCount,
    String? error,
    bool clearError = false,
  }) =>
      TrackingStatus(
        active: active ?? this.active,
        lastSent: lastSent ?? this.lastSent,
        sentCount: sentCount ?? this.sentCount,
        error: clearError ? null : (error ?? this.error),
      );
}

/// يدفع نقاط الموقع للرحلة المفتوحة دورياً مع منع تداخل الإرسال أو إعادة التفعيل بعد الإيقاف.
class TrackingController extends Notifier<TrackingStatus> {
  StreamSubscription<Position>? _sub;
  int _sessionToken = 0;
  bool _sending = false;
  String? _activeRouteId;

  @override
  TrackingStatus build() {
    ref.onDispose(() {
      _sessionToken++;
      _sub?.cancel();
      _sub = null;
      _activeRouteId = null;
    });
    return const TrackingStatus();
  }

  Future<void> start(String routeId) async {
    if (state.active && _activeRouteId == routeId && _sub != null) {
      return;
    }

    final token = ++_sessionToken;
    final location = ref.read(locationServiceProvider);
    final fleet = ref.read(fleetRepositoryProvider);

    try {
      await location.ensureAvailable();
    } catch (e) {
      if (token != _sessionToken) return;
      state = state.copyWith(active: false, error: describeError(e));
      return;
    }

    if (token != _sessionToken) return;
    await _sub?.cancel();
    if (token != _sessionToken) return;

    _activeRouteId = routeId;
    state = state.copyWith(active: true, clearError: true);

    _sub = location.positionStream().listen(
      (position) async {
        if (token != _sessionToken || _sending) return;
        _sending = true;
        try {
          await fleet.pushLocationPoint(
            routeId: routeId,
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
            speed: position.speed,
            heading: position.heading,
          );
          if (token != _sessionToken) return;
          await fleet.checkNearbyShops(
            routeId: routeId,
            latitude: position.latitude,
            longitude: position.longitude,
          );
          if (token != _sessionToken) return;
          state = state.copyWith(
            active: true,
            lastSent: DateTime.now(),
            sentCount: state.sentCount + 1,
            clearError: true,
          );
        } catch (e) {
          if (token != _sessionToken) return;
          state = state.copyWith(active: true, error: describeError(e));
        } finally {
          _sending = false;
        }
      },
      onError: (Object e) {
        if (token != _sessionToken) return;
        state = state.copyWith(active: false, error: describeError(e));
      },
    );
  }

  void stop() {
    _sessionToken++;
    _sub?.cancel();
    _sub = null;
    _activeRouteId = null;
    _sending = false;
    state = const TrackingStatus();
  }
}

final trackingControllerProvider =
    NotifierProvider<TrackingController, TrackingStatus>(
  TrackingController.new,
);
