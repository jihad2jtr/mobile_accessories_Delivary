import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/data_providers.dart';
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
  String? _selectedLineId;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) ref.invalidate(liveLocationsProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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
    List<DistributionLine> lines,
  ) {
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

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            backgroundColor: AppColors.ofBg(context),
            initialCenter: center,
            initialZoom: locations.isNotEmpty || locatedShops.isNotEmpty
                ? 13
                : 10,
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
                    width: 68,
                    height: 64,
                    child: GestureDetector(
                      onTap: () => _showVehicle(context, loc),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.white,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.shadow.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.local_shipping,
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
                              loc.vehicleName ?? 'سيارة',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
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
            ],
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

  void _showVehicle(BuildContext context, VehicleLiveLocation loc) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${loc.vehicleName ?? 'سيارة'} · ${loc.vehiclePlate ?? ''}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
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
          ],
        ),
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
