import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/tracking_controller.dart';
import '../../widgets/app_widgets.dart';
import '../shops/map_location_picker.dart';

/// الخريطة الحية — مواقع سيارات التوزيع والمحلات المحددة جغرافياً.
class LiveMapPage extends ConsumerStatefulWidget {
  const LiveMapPage({super.key});

  @override
  ConsumerState<LiveMapPage> createState() => _LiveMapPageState();
}

class _LiveMapPageState extends ConsumerState<LiveMapPage> {
  static const LatLng _fallback = LatLng(33.5138, 36.2765);
  static const List<Color> _linePalette = [
    Color(0xFFF97316), // برتقالي
    Color(0xFF2563EB), // أزرق
    Color(0xFF16A34A), // أخضر
    Color(0xFF7C3AED), // بنفسجي
    Color(0xFF0D9488), // فيروزي
    Color(0xFFE11D48), // وردي داكن
  ];

  final MapController _mapController = MapController();
  Timer? _timer;
  RealtimeChannel? _realtimeChannel;
  StreamSubscription<Position>? _selfPosSub;

  String? _selectedLineId;
  // تتبّع موقع المندوب الحالي على الخريطة
  LatLng? _myPosition;
  double? _myAccuracy;
  bool _locatingMe = false;
  bool _isTrackingMe = false;
  bool _mapReady = false;
  bool _hasCenteredOnShops = false;
  // تتبّع الأدمن اللحظي لمندوب/سيارة نشطة
  String? _trackedVehicleId;
  LatLng? _lastTrackedPoint;

  bool get _isDistributor =>
      ref.read(currentProfileProvider)?.role == UserRole.distributor;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) ref.invalidate(liveLocationsProvider);
    });
    _subscribeRealtimeLocations();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isDistributor) {
        _locateMeInitial();
      }
    });
  }

  void _subscribeRealtimeLocations() {
    try {
      final client = ref.read(supabaseClientProvider);
      _realtimeChannel = client
          .channel(
            'live_map_vehicle_locations_${DateTime.now().millisecondsSinceEpoch}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vehicle_live_locations',
            callback: (_) {
              if (!mounted) return;
              ref.invalidate(liveLocationsProvider);
            },
          )
          .subscribe();
    } catch (_) {
      // يعتمد على التحديث الدوري الاحتياطي إذا تعذر الاتصال بالبث اللحظي
    }
  }

  void _moveMapSafe(LatLng point, double zoom) {
    if (!_mapReady) return;
    try {
      _mapController.move(point, zoom);
    } catch (_) {}
  }

  Future<void> _locateMeInitial() async {
    final location = ref.read(locationServiceProvider);
    try {
      final last = await location.lastKnownPosition();
      if (last != null && mounted) {
        final pt = LatLng(last.latitude, last.longitude);
        setState(() {
          _myPosition = pt;
          _myAccuracy = last.accuracy;
        });
        _moveMapSafe(pt, 15);
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() => _locatingMe = true);
    try {
      final current = await location.currentPosition(
        timeLimit: const Duration(seconds: 10),
      );
      if (current != null && mounted) {
        final pt = LatLng(current.latitude, current.longitude);
        setState(() {
          _myPosition = pt;
          _myAccuracy = current.accuracy;
        });
        _moveMapSafe(pt, 15.5);
      }
    } catch (_) {
      // تجاهل خطأ التحديد التلقائي بصمت؛ يمكن للمندوب الضغط على زر التتبع لإظهار الرسالة
    } finally {
      if (mounted) setState(() => _locatingMe = false);
    }
  }

  Future<void> _toggleSelfTracking() async {
    if (_isTrackingMe) {
      await _selfPosSub?.cancel();
      _selfPosSub = null;
      if (mounted) setState(() => _isTrackingMe = false);
      return;
    }

    final location = ref.read(locationServiceProvider);
    setState(() => _locatingMe = true);
    try {
      await location.ensureAvailable();
      final current = await location.currentPosition(
        timeLimit: const Duration(seconds: 10),
      );
      if (current != null && mounted) {
        final pt = LatLng(current.latitude, current.longitude);
        setState(() {
          _myPosition = pt;
          _myAccuracy = current.accuracy;
        });
        _moveMapSafe(pt, 16);
      }

      if (!mounted) return;

      // إن كان لدى المندوب رحلة مفتوحة ولم يبدأ تتبع الخادم بعد، نفعّله تلقائياً
      if (_isDistributor) {
        final myCtx = ref.read(myContextProvider).valueOrNull;
        final routeId = myCtx?.hasOpenRoute == true ? myCtx?.route?.id : null;
        final tracking = ref.read(trackingControllerProvider);
        if (routeId != null && !tracking.active) {
          unawaited(ref.read(trackingControllerProvider.notifier).start(routeId));
        }
      }

      await _selfPosSub?.cancel();
      if (!mounted) return;
      _selfPosSub = location.positionStream(distanceFilter: 5).listen(
        (pos) {
          if (!mounted) return;
          final pt = LatLng(pos.latitude, pos.longitude);
          setState(() {
            _myPosition = pt;
            _myAccuracy = pos.accuracy;
          });
          if (_isTrackingMe) {
            _moveMapSafe(pt, _mapController.camera.zoom.clamp(15.0, 18.0));
          }
        },
        onError: (Object e) {
          if (!mounted) return;
          setState(() => _isTrackingMe = false);
          AppFeedback.error(context, describeError(e));
        },
      );

      if (mounted) {
        setState(() => _isTrackingMe = true);
        AppFeedback.success(context, 'تم تفعيل التتبع المباشر لموقعك');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, describeError(e));
    } finally {
      if (mounted) setState(() => _locatingMe = false);
    }
  }

  void _toggleAdminTrackVehicle(VehicleLiveLocation loc) {
    if (_trackedVehicleId == loc.vehicleId) {
      setState(() {
        _trackedVehicleId = null;
        _lastTrackedPoint = null;
      });
      return;
    }
    final pt = LatLng(loc.latitude, loc.longitude);
    setState(() {
      _trackedVehicleId = loc.vehicleId;
      _lastTrackedPoint = pt;
    });
    _moveMapSafe(pt, 16);
    AppFeedback.info(
      context,
      'بدأ التتبع اللحظي لـ ${loc.distributorName ?? loc.vehicleName ?? 'المندوب'}',
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _selfPosSub?.cancel();
    final ch = _realtimeChannel;
    if (ch != null) {
      try {
        ref.read(supabaseClientProvider).removeChannel(ch);
      } catch (_) {}
    }
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locAsync = ref.watch(liveLocationsProvider);
    final shopsAsync = ref.watch(shopsProvider);
    final linesAsync = ref.watch(distributionLinesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الخريطة والمحلات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(liveLocationsProvider);
              ref.invalidate(shopsProvider);
              ref.invalidate(distributionLinesProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: locAsync.isLoading && shopsAsync.isLoading
          ? const LoadingView()
          : locAsync.hasError &&
                !locAsync.hasValue &&
                shopsAsync.hasError &&
                !shopsAsync.hasValue
          ? ErrorView(
              message: describeError(
                locAsync.error ?? shopsAsync.error ?? 'خطأ غير معروف',
              ),
              onRetry: () {
                ref.invalidate(liveLocationsProvider);
                ref.invalidate(shopsProvider);
                ref.invalidate(distributionLinesProvider);
              },
            )
          : _buildMap(
              context,
              locAsync.valueOrNull ?? const [],
              shopsAsync.valueOrNull ?? const [],
              linesAsync.valueOrNull ?? const [],
              shopsError: shopsAsync.hasError && !shopsAsync.hasValue
                  ? describeError(shopsAsync.error!)
                  : null,
            ),
    );
  }

  Color _colorForLine(int index) =>
      _linePalette[index % _linePalette.length];

  /// ترتيب محلات الخط بأسلوب أقرب نقطة تالية لرسم مسار منطقي من محل لآخر.
  List<Shop> _orderShopsRoute(
    List<Shop> lineShops,
    VehicleLiveLocation? vehicleLoc,
  ) {
    if (lineShops.length <= 1) return lineShops;
    const distance = Distance();
    final remaining = List<Shop>.from(lineShops);
    final ordered = <Shop>[];

    LatLng currentPoint;
    if (vehicleLoc != null) {
      currentPoint = LatLng(vehicleLoc.latitude, vehicleLoc.longitude);
    } else {
      // نبدأ من المحل الأبعد شمالاً ثم ننتقل لأقرب محل تالٍ
      remaining.sort((a, b) => b.latitude!.compareTo(a.latitude!));
      final first = remaining.removeAt(0);
      ordered.add(first);
      currentPoint = LatLng(first.latitude!, first.longitude!);
    }

    while (remaining.isNotEmpty) {
      var bestIdx = 0;
      var bestDist = double.infinity;
      for (var i = 0; i < remaining.length; i++) {
        final s = remaining[i];
        final d = distance.as(
          LengthUnit.Meter,
          currentPoint,
          LatLng(s.latitude!, s.longitude!),
        );
        if (d < bestDist) {
          bestDist = d;
          bestIdx = i;
        }
      }
      final next = remaining.removeAt(bestIdx);
      ordered.add(next);
      currentPoint = LatLng(next.latitude!, next.longitude!);
    }
    return ordered;
  }

  Widget _buildMap(
    BuildContext context,
    List<VehicleLiveLocation> locations,
    List<Shop> shops,
    List<DistributionLine> lines, {
    String? shopsError,
  }) {
    final locatedShops = shops.where((s) => s.hasLocation).toList();
    final lineColorMap = <String, Color>{
      for (var i = 0; i < lines.length; i++) lines[i].id: _colorForLine(i),
    };
    final lineNameMap = <String, String>{
      for (final l in lines) l.id: l.name,
    };

    // تجهيز مسارات الخطوط (كل خط على حدة)
    final visibleLines = _selectedLineId == null
        ? lines
        : lines.where((l) => l.id == _selectedLineId).toList();

    final polylines = <Polyline>[];
    final shopOrderInLine = <String, int>{};

    for (final line in visibleLines) {
      final lineShops = locatedShops
          .where((s) => s.lineId == line.id)
          .toList();
      if (lineShops.isEmpty) continue;

      final vehicleLoc = line.vehicleId == null
          ? null
          : locations
                .where((loc) => loc.vehicleId == line.vehicleId)
                .firstOrNull;
      final ordered = _orderShopsRoute(lineShops, vehicleLoc);
      for (var i = 0; i < ordered.length; i++) {
        shopOrderInLine[ordered[i].id] = i + 1;
      }

      if (ordered.length >= 2) {
        final color = lineColorMap[line.id] ?? AppColors.primary;
        polylines.add(
          Polyline(
            points: ordered
                .map((s) => LatLng(s.latitude!, s.longitude!))
                .toList(),
            color: color,
            strokeWidth: 4.0,
            borderColor: Colors.white.withValues(alpha: 0.75),
            borderStrokeWidth: 1.5,
          ),
        );
      }
    }

    final visibleShops = _selectedLineId == null
        ? locatedShops
        : locatedShops.where((s) => s.lineId == _selectedLineId).toList();

    final LatLng center;
    if (visibleShops.isNotEmpty) {
      center = LatLng(
        visibleShops.first.latitude!,
        visibleShops.first.longitude!,
      );
    } else if (locations.isNotEmpty) {
      center = LatLng(locations.first.latitude, locations.first.longitude);
    } else {
      center = _fallback;
    }

    final isDark = AppColors.isDark(context);
    final isAdmin = ref.watch(currentProfileProvider)?.role == UserRole.admin;
    final isDistributor =
        ref.watch(currentProfileProvider)?.role == UserRole.distributor;
    final activeLocations = locations.where((l) => l.isActive).toList();
    final trackedLoc = _trackedVehicleId == null
        ? null
        : locations.where((l) => l.vehicleId == _trackedVehicleId).firstOrNull;

    // إذا تغيّر موقع المندوب المتتبَّع لحظياً، نحرك الكاميرا نحوه تلقائياً
    if (trackedLoc != null) {
      final nextPt = LatLng(trackedLoc.latitude, trackedLoc.longitude);
      final moved = _lastTrackedPoint == null ||
          (_lastTrackedPoint!.latitude - nextPt.latitude).abs() > 0.00001 ||
          (_lastTrackedPoint!.longitude - nextPt.longitude).abs() > 0.00001;
      if (moved) {
        _lastTrackedPoint = nextPt;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _trackedVehicleId == trackedLoc.vehicleId) {
            _moveMapSafe(nextPt, _mapController.camera.zoom.clamp(15.0, 18.0));
          }
        });
      }
    }

    if (!_hasCenteredOnShops &&
        _myPosition == null &&
        _trackedVehicleId == null &&
        visibleShops.isNotEmpty) {
      _hasCenteredOnShops = true;
      final target = LatLng(
        visibleShops.first.latitude!,
        visibleShops.first.longitude!,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _mapReady) {
          _moveMapSafe(target, 12.5);
        }
      });
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            backgroundColor: AppColors.ofBg(context),
            initialCenter: _myPosition ?? center,
            initialZoom: _myPosition != null
                ? 15
                : (locations.isNotEmpty || locatedShops.isNotEmpty ? 13 : 10),
            onMapReady: () {
              _mapReady = true;
              if (_myPosition != null) {
                _moveMapSafe(_myPosition!, 15.5);
              } else if (visibleShops.isNotEmpty) {
                _hasCenteredOnShops = true;
                _moveMapSafe(
                  LatLng(
                    visibleShops.first.latitude!,
                    visibleShops.first.longitude!,
                  ),
                  12.5,
                );
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.masar.app',
              tileBuilder: isDark
                  ? (context, tileWidget, tile) => ColorFiltered(
                        colorFilter: darkMapTileColorFilter,
                        child: tileWidget,
                      )
                  : null,
            ),
            if (_myPosition != null && (_myAccuracy ?? 0) > 0)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: _myPosition!,
                    radius: _myAccuracy!.clamp(10, 180),
                    useRadiusInMeter: true,
                    color: const Color(0xFF2563EB).withValues(alpha: 0.14),
                    borderColor: const Color(0xFF2563EB).withValues(alpha: 0.45),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
            if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
            MarkerLayer(
              markers: [
                // محلات التوزيع المحددة على الخريطة
                for (final shop in visibleShops)
                  Marker(
                    point: LatLng(shop.latitude!, shop.longitude!),
                    width: 82,
                    height: 68,
                    child: GestureDetector(
                      onTap: () => _showShop(
                        context,
                        shop,
                        lineName: shop.lineId != null
                            ? lineNameMap[shop.lineId]
                            : null,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: shop.lineId != null
                                      ? (lineColorMap[shop.lineId] ??
                                          AppColors.gold)
                                      : AppColors.gold,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.shadow.withValues(
                                        alpha: 0.25,
                                      ),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.storefront,
                                  color: Colors.white,
                                  size: 17,
                                ),
                              ),
                              if (shopOrderInLine[shop.id] != null)
                                PositionedDirectional(
                                  top: -4,
                                  end: -5,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.navy,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      '${shopOrderInLine[shop.id]}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        height: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.ofSurface(context),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: AppColors.ofBorder(context),
                                width: 0.8,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x1A000000),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                            child: Text(
                              shop.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // سيارات التوزيع
                for (final loc in locations)
                  Marker(
                    point: LatLng(loc.latitude, loc.longitude),
                    width: _trackedVehicleId == loc.vehicleId ? 88 : 68,
                    height: _trackedVehicleId == loc.vehicleId ? 76 : 64,
                    child: GestureDetector(
                      onTap: () => _showVehicle(context, loc, isAdmin: isAdmin),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: _trackedVehicleId == loc.vehicleId
                                  ? AppColors.success
                                  : (loc.isActive
                                      ? AppColors.primary
                                      : AppColors.ofMuted(context)),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white,
                                width:
                                    _trackedVehicleId == loc.vehicleId ? 3 : 2,
                              ),
                              boxShadow: [
                                if (_trackedVehicleId == loc.vehicleId)
                                  BoxShadow(
                                    color: AppColors.success.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 12,
                                    spreadRadius: 3,
                                  ),
                                BoxShadow(
                                  color: AppColors.shadow.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              _trackedVehicleId == loc.vehicleId
                                  ? Icons.navigation_rounded
                                  : Icons.local_shipping,
                              color: AppColors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: _trackedVehicleId == loc.vehicleId
                                  ? AppColors.success
                                  : AppColors.ofSurface(context),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _trackedVehicleId == loc.vehicleId
                                    ? AppColors.white
                                    : AppColors.ofBorder(context),
                                width: 0.8,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x1A000000),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                            child: Text(
                              _trackedVehicleId == loc.vehicleId
                                  ? 'مباشر: ${loc.distributorName ?? loc.vehicleName ?? 'سيارة'}'
                                  : (loc.vehicleName ?? 'سيارة'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: _trackedVehicleId == loc.vehicleId
                                    ? Colors.white
                                    : AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // موقع المندوب الحالي (GPS)
                if (_myPosition != null)
                  Marker(
                    point: _myPosition!,
                    width: 68,
                    height: 60,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 2.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2563EB).withValues(
                                  alpha: _isTrackingMe ? 0.5 : 0.25,
                                ),
                                blurRadius: _isTrackingMe ? 12 : 6,
                                spreadRadius: _isTrackingMe ? 3 : 0,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.person_pin_circle_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white, width: 0.8),
                          ),
                          child: Text(
                            _isTrackingMe ? 'موقعي • نشط' : 'موقعي',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
        PositionedDirectional(
          top: 12,
          start: 12,
          end: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryCard(
                locations: locations,
                shopsCount: visibleShops.length,
              ),
              if (shopsError != null) ...[
                const SizedBox(height: 8),
                Material(
                  color: AppColors.danger.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تعذر تحميل المحلات: $shopsError',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(shopsProvider),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: Size.zero,
                          ),
                          child: const Text('إعادة'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (lines.isNotEmpty) ...[
                const SizedBox(height: 8),
                _LineFilterBar(
                  lines: lines,
                  locatedShops: locatedShops,
                  selectedLineId: _selectedLineId,
                  colorForIndex: _colorForLine,
                  onSelected: (lineId) {
                    setState(() => _selectedLineId = lineId);
                    final targetShops = lineId == null
                        ? locatedShops
                        : locatedShops.where((s) => s.lineId == lineId).toList();
                    if (targetShops.isNotEmpty) {
                      _mapController.move(
                        LatLng(
                          targetShops.first.latitude!,
                          targetShops.first.longitude!,
                        ),
                        13,
                      );
                    }
                  },
                ),
              ],
              if (isAdmin && activeLocations.isNotEmpty) ...[
                const SizedBox(height: 8),
                _ActiveDistributorsBar(
                  activeLocations: activeLocations,
                  trackedVehicleId: _trackedVehicleId,
                  onTrackTap: _toggleAdminTrackVehicle,
                ),
              ],
            ],
          ),
        ),

        // زر التتبع الفعلي للمندوب (إظهار موقعه وتتبع حركته)
        if (isDistributor)
          PositionedDirectional(
            bottom: 18,
            end: 16,
            child: SafeArea(
              top: false,
              child: FloatingActionButton.extended(
                heroTag: 'distributor_live_track_btn',
                onPressed: _locatingMe ? null : _toggleSelfTracking,
                backgroundColor: _isTrackingMe
                    ? const Color(0xFF2563EB)
                    : AppColors.ofSurface(context),
                foregroundColor: _isTrackingMe
                    ? Colors.white
                    : AppColors.ofTextPrimary(context),
                elevation: 4,
                icon: _locatingMe
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _isTrackingMe
                            ? Icons.gps_fixed_rounded
                            : Icons.my_location_rounded,
                      ),
                label: Text(
                  _isTrackingMe ? 'جاري تتبع موقعي' : 'تتبع موقعي',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),

        // شريط حالة التتبع اللحظي للأدمن عند تتبع مندوب نشط
        if (isAdmin && trackedLoc != null)
          PositionedDirectional(
            bottom: 16,
            start: 14,
            end: 14,
            child: SafeArea(
              top: false,
              child: _AdminLiveTrackingBanner(
                location: trackedLoc,
                onRecenter: () => _moveMapSafe(
                  LatLng(trackedLoc.latitude, trackedLoc.longitude),
                  16,
                ),
                onStop: () => setState(() {
                  _trackedVehicleId = null;
                  _lastTrackedPoint = null;
                }),
              ),
            ),
          ),
      ],
    );
  }

  void _showShop(BuildContext context, Shop shop, {String? lineName}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppIconTile(
                    icon: Icons.storefront,
                    color: AppColors.accent,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ofTextPrimary(context),
                          ),
                        ),
                        if (lineName != null && lineName.isNotEmpty)
                          Text(
                            'الخط: $lineName',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        if (shop.area != null && shop.area!.isNotEmpty)
                          Text(
                            shop.area!,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ofMuted(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (shop.phone != null && shop.phone!.isNotEmpty)
                InfoRow(label: 'الهاتف', value: shop.phone!, dense: true),
              if (shop.previousDebt > 0)
                InfoRow(
                  label: 'الرصيد السابق (دين)',
                  value: Fmt.money(shop.previousDebt),
                  dense: true,
                  valueColor: AppColors.danger,
                ),
              InfoRow(
                label: 'الإحداثيات',
                value:
                    '${shop.latitude!.toStringAsFixed(5)}, ${shop.longitude!.toStringAsFixed(5)}',
                dense: true,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/invoice/new', extra: shop);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                      ),
                      icon: const Icon(Icons.add_shopping_cart, size: 18),
                      label: const Text('إنشاء فاتورة للمحل'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/shop/${shop.id}');
                      },
                      icon: const Icon(Icons.receipt_long, size: 18),
                      label: const Text('كشف الحساب'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showVehicle(
    BuildContext context,
    VehicleLiveLocation loc, {
    bool isAdmin = false,
  }) {
    final isTrackingThis = _trackedVehicleId == loc.vehicleId;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${loc.vehicleName ?? 'سيارة'} · ${loc.vehiclePlate ?? ''}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                ),
                if (loc.isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'نشط الآن',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            InfoRow(
              label: 'المندوب',
              value: loc.distributorName ?? '—',
              dense: true,
            ),
            InfoRow(
              label: 'آخر تحديث',
              value: Fmt.since(loc.updatedAt),
              dense: true,
            ),
            InfoRow(
              label: 'السرعة',
              value: loc.speed == null
                  ? '—'
                  : '${loc.speed!.toStringAsFixed(1)} م/ث',
              dense: true,
            ),
            InfoRow(
              label: 'الإحداثيات',
              value:
                  '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}',
              dense: true,
            ),
            if (isAdmin) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    _toggleAdminTrackVehicle(loc);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isTrackingThis ? AppColors.danger : AppColors.success,
                    foregroundColor: Colors.white,
                  ),
                  icon: Icon(
                    isTrackingThis
                        ? Icons.stop_circle_outlined
                        : Icons.gps_fixed_rounded,
                  ),
                  label: Text(
                    isTrackingThis
                        ? 'إيقاف التتبع اللحظي'
                        : 'تتبع لحظي لموقع المندوب',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActiveDistributorsBar extends StatelessWidget {
  const _ActiveDistributorsBar({
    required this.activeLocations,
    required this.trackedVehicleId,
    required this.onTrackTap,
  });

  final List<VehicleLiveLocation> activeLocations;
  final String? trackedVehicleId;
  final ValueChanged<VehicleLiveLocation> onTrackTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: activeLocations.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, idx) {
          final loc = activeLocations[idx];
          final isTracking = trackedVehicleId == loc.vehicleId;
          final label = loc.distributorName?.trim().isNotEmpty == true
              ? loc.distributorName!.trim()
              : (loc.vehicleName?.trim().isNotEmpty == true
                  ? loc.vehicleName!.trim()
                  : 'مندوب نشط');

          return Material(
            color: isTracking ? AppColors.success : AppColors.ofSurface(context),
            borderRadius: BorderRadius.circular(999),
            elevation: 2,
            child: InkWell(
              onTap: () => onTrackTap(loc),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.success,
                    width: isTracking ? 1.4 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isTracking
                          ? Icons.gps_fixed_rounded
                          : Icons.radio_button_checked_rounded,
                      size: 13,
                      color: isTracking ? Colors.white : AppColors.success,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isTracking ? 'يتتبّع: $label' : 'تتبع مباشر: $label',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isTracking
                            ? Colors.white
                            : AppColors.ofTextPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AdminLiveTrackingBanner extends StatelessWidget {
  const _AdminLiveTrackingBanner({
    required this.location,
    required this.onRecenter,
    required this.onStop,
  });

  final VehicleLiveLocation location;
  final VoidCallback onRecenter;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final name = location.distributorName?.trim().isNotEmpty == true
        ? location.distributorName!.trim()
        : (location.vehicleName ?? 'المندوب');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.gps_fixed_rounded,
              color: AppColors.success,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'تتبع لحظي: $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'آخر تحديث: ${Fmt.since(location.updatedAt)}'
                  '${location.speed != null ? ' • ${(location.speed! * 3.6).toStringAsFixed(0)} كم/س' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'توسيط على المندوب',
            onPressed: onRecenter,
            icon: const Icon(Icons.my_location_rounded, color: Colors.white),
          ),
          TextButton(
            onPressed: onStop,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppColors.danger.withValues(alpha: 0.85),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(0, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'إيقاف',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.locations, required this.shopsCount});

  final List<VehicleLiveLocation> locations;
  final int shopsCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ofBorder(context)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const AppIconTile(icon: Icons.map_outlined, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${locations.length} سيارات · $shopsCount محل على الخريطة',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  locations.isEmpty
                      ? 'اضغط على أي محل لإنشاء فاتورة أو كشف حساب'
                      : 'آخر تحديث للسيارات: ${Fmt.since(locations.first.updatedAt)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.ofMuted(context),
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

class _LineFilterBar extends StatelessWidget {
  const _LineFilterBar({
    required this.lines,
    required this.locatedShops,
    required this.selectedLineId,
    required this.colorForIndex,
    required this.onSelected,
  });

  final List<DistributionLine> lines;
  final List<Shop> locatedShops;
  final String? selectedLineId;
  final Color Function(int index) colorForIndex;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: lines.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, idx) {
          final isAll = idx == 0;
          final line = isAll ? null : lines[idx - 1];
          final selected = selectedLineId == line?.id;
          final color = isAll ? AppColors.navy : colorForIndex(idx - 1);
          final count = isAll
              ? locatedShops.length
              : locatedShops.where((s) => s.lineId == line!.id).length;

          return Material(
            color: selected ? color : AppColors.ofSurface(context),
            borderRadius: BorderRadius.circular(999),
            elevation: 2,
            child: InkWell(
              onTap: () => onSelected(line?.id),
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected ? color : AppColors.ofBorder(context),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isAll) ...[
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      isAll
                          ? 'كل الخطوط ($count)'
                          : '${line!.name} ($count)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : AppColors.ofTextPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
