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
  }) =>
      TrackingStatus(
        active: active ?? this.active,
        lastSent: lastSent ?? this.lastSent,
        sentCount: sentCount ?? this.sentCount,
        error: error ?? this.error,
      );
}

/// يدفع نقاط الموقع للرحلة المفتوحة دورياً.
class TrackingController extends Notifier<TrackingStatus> {
  StreamSubscription<Position>? _sub;

  @override
  TrackingStatus build() {
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    return const TrackingStatus();
  }

  Future<void> start(String routeId) async {
    final location = ref.read(locationServiceProvider);
    final fleet = ref.read(fleetRepositoryProvider);

    try {
      await location.ensureAvailable();
    } catch (e) {
      state = state.copyWith(active: false, error: describeError(e));
      return;
    }

    await _sub?.cancel();
    state = state.copyWith(active: true, error: null);

    _sub = location.positionStream().listen(
      (position) async {
        try {
          await fleet.pushLocationPoint(
            routeId: routeId,
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
            speed: position.speed,
            heading: position.heading,
          );
          await fleet.checkNearbyShops(
            routeId: routeId,
            latitude: position.latitude,
            longitude: position.longitude,
          );
          state = state.copyWith(
            active: true,
            lastSent: DateTime.now(),
            sentCount: state.sentCount + 1,
          );
        } catch (e) {
          state = state.copyWith(active: true, error: describeError(e));
        }
      },
      onError: (Object e) {
        state = state.copyWith(active: false, error: describeError(e));
      },
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    state = const TrackingStatus();
  }
}

final trackingControllerProvider =
    NotifierProvider<TrackingController, TrackingStatus>(
  TrackingController.new,
);
