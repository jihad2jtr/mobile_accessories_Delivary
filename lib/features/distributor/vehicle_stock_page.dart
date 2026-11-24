import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/catalog_models.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/app_barcode_scanner.dart';
import '../../widgets/app_product_image.dart';
import '../shell/app_shell.dart';

class VehicleStockPage extends ConsumerStatefulWidget {
  const VehicleStockPage({super.key});

  @override
  ConsumerState<VehicleStockPage> createState() => _VehicleStockPageState();
}

class _VehicleStockPageState extends ConsumerState<VehicleStockPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _isGrid = true;
  bool _filterSpecialOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctxAsync = ref.watch(myContextProvider);

    return AppShell(
      title: 'مخزون السيارة',
      actions: [
        IconButton(
          tooltip: _isGrid ? 'عرض كقائمة' : 'عرض ككروت دمعية',
          icon: Icon(
            _isGrid ? Icons.view_list_rounded : Icons.grid_view_rounded,
            color: AppColors.primary,
          ),
          onPressed: () => setState(() => _isGrid = !_isGrid),
        ),
      ],
      body: ctxAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(myContextProvider),
        ),
        data: (ctx) {
          if (!ctx.hasVehicle) {
            return const EmptyState(
              message: 'لم تُسند إليك سيارة بعد',
              icon: Icons.local_shipping_outlined,
            );
          }
          final vehicleId = ctx.vehicle!.id;
          final vehicleInfo =
              '${ctx.vehicle!.name} (${ctx.vehicle!.plateNumber})';

          return ref.watch(vehicleStockProvider(vehicleId)).when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () =>
                      ref.invalidate(vehicleStockProvider(vehicleId)),
                ),
                data: (rows) {
                  final term = _query.trim().toLowerCase();
                  var filtered = term.isEmpty
                      ? rows
                      : rows
                          .where((r) =>
                              r.productName.toLowerCase().contains(term) ||
                              (r.barcode ?? '').toLowerCase().contains(term) ||
                              (r.sku ?? '').toLowerCase().contains(term))
                          .toList();

                  final lowCount = rows.where((r) => r.isLow).length;

                  if (_filterSpecialOnly) {
                    filtered = filtered.where((r) => r.isLow).toList();
                  }

                  final totalQty =
                      filtered.fold<int>(0, (s, r) => s + r.quantity);

                  return Column(
                    children: [
                      // شريط البحث المصغر + بطاقات الإحصائيات المصغرة في أعلى الصفحة
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _SearchBar(
                              controller: _searchCtrl,
                              query: _query,
                              vehicleName: vehicleInfo,
                              onChanged: (v) => setState(() => _query = v),
                              onClear: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                              onScan: (scanned) {
                                _searchCtrl.text = scanned;
                                setState(() => _query = scanned);
                              },
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: CompactStatChip(
                                    label: 'عدد الأصناف',
                                    value: '${filtered.length}',
                                    icon: Icons.category_outlined,
                                    color: AppColors.info,
                                    isActive: !_filterSpecialOnly,
                                    onTap: () {
                                      if (_filterSpecialOnly) {
                                        setState(
                                            () => _filterSpecialOnly = false);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: CompactStatChip(
                                    label: 'إجمالي القطع',
                                    value: Fmt.qty(totalQty),
                                    icon: Icons.inventory_2_outlined,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: CompactStatChip(
                                    label: 'أصناف خاصة',
                                    value: '$lowCount',
                                    icon: Icons.star_rounded,
                                    color: lowCount > 0
                                        ? AppColors.warning
                                        : AppColors.success,
                                    isActive: _filterSpecialOnly,
                                    onTap: () {
                                      setState(() => _filterSpecialOnly =
                                          !_filterSpecialOnly);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // قائمة المنتجات مع التمرير المستقل
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: () async {
                            ref.invalidate(vehicleStockProvider(vehicleId));
                            await ref
                                .read(vehicleStockProvider(vehicleId).future);
                          },
                          child: filtered.isEmpty
                              ? Center(
                                  child: SingleChildScrollView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    child: EmptyState(
                                      message: _filterSpecialOnly
                                          ? 'لا توجد أصناف خاصة أو منخفضة في السيارة'
                                          : _query.isNotEmpty
                                              ? 'لا توجد أصناف مطابقة للبحث'
                                              : 'لا توجد أصناف في السيارة',
                                      icon: _filterSpecialOnly
                                          ? Icons.verified_rounded
                                          : Icons.inventory_2_outlined,
                                    ),
                                  ),
                                )
                              : _isGrid
                                  ? GridView.builder(
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 6, 16, 90),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        crossAxisSpacing: 10,
                                        mainAxisSpacing: 10,
                                        childAspectRatio: 0.70,
                                      ),
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final row = filtered[index];
                                        return TeardropProductCard(
                                          name: row.productName,
                                          price: row.defaultPrice,
                                          quantity: row.quantity,
                                          sku: row.sku,
                                          barcode: row.barcode,
                                          category: row.category,
                                          imageUrl: row.imageUrl,
                                          isAlt: index % 2 == 1,
                                          salt: index,
                                          showAddButton: false,
                                        );
                                      },
                                    )
                                  : ListView.builder(
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .onDrag,
                                      padding: const EdgeInsets.fromLTRB(
                                          16, 6, 16, 90),
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final row = filtered[index];
                                        return _StockRow(row: row);
                                      },
                                    ),
                        ),
                      ),
                    ],
                  );
                },
              );
        },
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.vehicleName,
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
    required this.onScan,
  });

  final String vehicleName;
  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String> onScan;

  @override
  Widget build(BuildContext context) {
    return AppSearchField(
      controller: controller,
      hintText: 'ابحث في $vehicleName...',
      onChanged: onChanged,
      isCompact: true,
      suffixWidget: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear_rounded, size: 16),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              onPressed: onClear,
            ),
          IconButton(
            tooltip: 'مسح الباركود للبحث',
            icon: const Icon(
              Icons.qr_code_scanner_rounded,
              color: AppColors.primary,
              size: 18,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: () async {
              final scanned = await showBarcodeScanner(
                context,
                title: 'مسح باركود صنف بالسيارة',
              );
              if (scanned != null && scanned.isNotEmpty) {
                onScan(scanned);
              }
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.row});

  final VehicleStockRow row;

  @override
  Widget build(BuildContext context) {
    final color = row.isOut
        ? AppColors.danger
        : row.isLow
            ? AppColors.warning
            : AppColors.success;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
      child: Row(
        children: [
          if (row.imageUrl != null && row.imageUrl!.isNotEmpty)
            AppProductThumbnail(
              imageUrl: row.imageUrl,
              size: 28,
              borderRadius: 6,
              transparent: true,
              fit: BoxFit.contain,
            )
          else
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: color.withValues(alpha: 0.3)),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                color: color,
                size: 15,
              ),
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  row.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  [
                    if (row.barcode != null && row.barcode!.isNotEmpty)
                      'بار: ${row.barcode}',
                    if (row.sku != null && row.sku!.isNotEmpty)
                      'رمز: ${row.sku}',
                    if (row.category != null && row.category!.isNotEmpty)
                      row.category!,
                    Fmt.moneyWithCurrency(row.defaultPrice),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    Fmt.qty(row.quantity),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 2.5),
                  Text(
                    'قطعة',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: color.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
              if (row.isLow)
                Text(
                  row.isOut ? 'نفد' : 'منخفض',
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
