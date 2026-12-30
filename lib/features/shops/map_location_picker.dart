import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/services/location_service.dart';

/// فلتر ألوان لتحويل خريطة OpenStreetMap إلى الوضع الليلي بشكل مريح للعين.
const ColorFilter darkMapTileColorFilter = ColorFilter.matrix(<double>[
  -0.9, 0, 0, 0, 240,
  0, -0.9, 0, 0, 240,
  0, 0, -0.9, 0, 240,
  0, 0, 0, 1, 0,
]);

/// يفتح شاشة تفاعلية لتحديد أو تعديل الموقع الجغرافي للمحل يدوياً على الخريطة.
Future<LatLng?> pickLocationOnMap(
  BuildContext context, {
  double? initialLat,
  double? initialLng,
  String? title,
}) {
  return Navigator.of(context).push<LatLng>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _MapLocationPickerPage(
        initialLat: initialLat,
        initialLng: initialLng,
        title: title ?? 'تحديد موقع المحل على الخريطة',
      ),
    ),
  );
}

class _MapLocationPickerPage extends StatefulWidget {
  const _MapLocationPickerPage({
    this.initialLat,
    this.initialLng,
    required this.title,
  });

  final double? initialLat;
  final double? initialLng;
  final String title;

  @override
  State<_MapLocationPickerPage> createState() => _MapLocationPickerPageState();
}

class _MapLocationPickerPageState extends State<_MapLocationPickerPage> {
  static const LatLng _fallback = LatLng(33.5138, 36.2765);

  final MapController _mapController = MapController();
  late LatLng _selected;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _selected = LatLng(widget.initialLat!, widget.initialLng!);
    } else {
      _selected = _fallback;
      _tryInitialGps();
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _tryInitialGps() async {
    try {
      final pos = await const LocationService().currentPosition();
      if (pos != null && mounted) {
        final target = LatLng(pos.latitude, pos.longitude);
        setState(() => _selected = target);
        _mapController.move(target, 15);
      }
    } catch (_) {
      // تجاهل خطأ GPS التلقائي والبقاء على الموقع الافتراضي
    }
  }

  Future<void> _moveToCurrentGps() async {
    setState(() => _locating = true);
    try {
      final pos = await const LocationService().currentPosition();
      if (pos != null && mounted) {
        final target = LatLng(pos.latitude, pos.longitude);
        setState(() => _selected = target);
        _mapController.move(target, 16);
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e.toString());
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            IconButton(
              tooltip: 'موقعي الحالي (GPS)',
              onPressed: _locating ? null : _moveToCurrentGps,
              icon: _locating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ],
        ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                backgroundColor: AppColors.ofBg(context),
                initialCenter: _selected,
                initialZoom: widget.initialLat != null ? 16 : 13,
                onTap: (_, point) {
                  HapticFeedback.selectionClick();
                  setState(() => _selected = point);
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
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selected,
                      width: 56,
                      height: 56,
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x40000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.storefront_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // بطاقة التعليمات العلوية
            PositionedDirectional(
              top: 12,
              start: 12,
              end: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.ofSurface(context).withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.ofBorder(context)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.touch_app_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'اضغط على أي مكان في الخريطة لتحديد موقع المحل بدقة',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // بطاقة الحفظ السفلية
            PositionedDirectional(
              bottom: 16,
              start: 16,
              end: 16,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.ofSurface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.ofBorder(context)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x24000000),
                        blurRadius: 16,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.primary,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'الإحداثيات المختارة:',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ofTextSecondary(context),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)}',
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('إلغاء'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: () =>
                                  Navigator.of(context).pop(_selected),
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: const Text('اعتماد هذا الموقع'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
