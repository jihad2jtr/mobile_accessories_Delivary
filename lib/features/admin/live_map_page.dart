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

  Timer? _timer;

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locAsync = ref.watch(liveLocationsProvider);
    final shopsAsync = ref.watch(shopsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الخريطة والمحلات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(liveLocationsProvider);
              ref.invalidate(shopsProvider);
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
              },
            )
          : _buildMap(
              context,
              locAsync.valueOrNull ?? const [],
              shopsAsync.valueOrNull ?? const [],
            ),
    );
  }

  Widget _buildMap(
    BuildContext context,
    List<VehicleLiveLocation> locations,
    List<Shop> shops,
  ) {
    final locatedShops = shops.where((s) => s.hasLocation).toList();

    final LatLng center;
    if (locations.isNotEmpty) {
      center = LatLng(locations.first.latitude, locations.first.longitude);
    } else if (locatedShops.isNotEmpty) {
      center = LatLng(
        locatedShops.first.latitude!,
        locatedShops.first.longitude!,
      );
    } else {
      center = _fallback;
    }

    final isDark = AppColors.isDark(context);

    return Stack(
      children: [
        FlutterMap(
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
            MarkerLayer(
              markers: [
                // محلات التوزيع المحددة على الخريطة
                for (final shop in locatedShops)
                  Marker(
                    point: LatLng(shop.latitude!, shop.longitude!),
                    width: 76,
                    height: 64,
                    child: GestureDetector(
                      onTap: () => _showShop(context, shop),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.obsidian,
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
                              Icons.storefront,
                              color: AppColors.obsidian,
                              size: 18,
                            ),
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
          child: _SummaryCard(
            locations: locations,
            shopsCount: locatedShops.length,
          ),
        ),
      ],
    );
  }

  void _showShop(BuildContext context, Shop shop) {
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
