import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/fleet_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة عرض وإدارة مخزون سيارة معينة للإدارة.
class AdminVehicleStockPage extends ConsumerStatefulWidget {
  const AdminVehicleStockPage({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  ConsumerState<AdminVehicleStockPage> createState() =>
      _AdminVehicleStockPageState();
}

class _AdminVehicleStockPageState extends ConsumerState<AdminVehicleStockPage> {
  String _query = '';
  bool _filterSpecialOnly = false;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _deleteVehicle(BuildContext context) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'حذف السيارة',
      message:
          'هل أنت متأكد من حذف سيارة "${widget.vehicle.name} (${widget.vehicle.plateNumber})"؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'تأكيد الحذف',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(fleetRepositoryProvider).deleteVehicle(widget.vehicle.id);
      ref.invalidate(vehiclesProvider);
      ref.invalidate(activeVehiclesProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم حذف سيارة "${widget.vehicle.name}" بنجاح',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicleId = widget.vehicle.id;
    final stockAsync = ref.watch(vehicleStockProvider(vehicleId));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('مخزون ${widget.vehicle.name}'),
            Text(
              widget.vehicle.plateNumber,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(vehicleStockProvider(vehicleId)),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'حذف السيارة',
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: AppColors.danger,
            ),
            onPressed: () => _deleteVehicle(context),
          ),
        ],
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'return_from_vehicle_fab',
            onPressed: _returnFromVehicleGeneral,
            icon: const Icon(Icons.assignment_return_outlined),
            label: const Text('إرجاع للمخزن'),
            backgroundColor: AppColors.surface,
            foregroundColor: AppColors.navy,
          ),
          const SizedBox(width: 10),
          AppPrimaryFab(
            label: 'تحميل من المخزن',
            icon: Icons.add,
            onPressed: _loadFromCentralStock,
          ),
        ],
      ),
      body: stockAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(vehicleStockProvider(vehicleId)),
        ),
        data: (allRows) {
          final term = _query.trim().toLowerCase();
          var rows = term.isEmpty
              ? allRows
              : allRows
                    .where(
                      (r) =>
                          r.productName.toLowerCase().contains(term) ||
                          (r.barcode ?? '').toLowerCase().contains(term) ||
                          (r.sku ?? '').toLowerCase().contains(term),
                    )
                    .toList();

          final lowCount = allRows.where((r) => r.isLow).length;

          if (_filterSpecialOnly) {
            rows = rows.where((r) => r.isLow).toList();
          }

          final totalQty = rows.fold<int>(0, (s, r) => s + r.quantity);

          return Column(
            children: [
              // شريط البحث المصغر + الإحصائيات المصغرة في أعلى الصفحة
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppSearchField(
                      controller: _searchCtrl,
                      hintText: 'ابحث عن منتج في السيارة...',
                      onChanged: (v) => setState(() => _query = v),
                      isCompact: true,
                      onClear: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: CompactStatChip(
                            label: 'عدد الأصناف',
                            value: '${rows.length}',
                            icon: Icons.category_outlined,
                            color: AppColors.info,
                            isActive: !_filterSpecialOnly,
                            onTap: () {
                              if (_filterSpecialOnly) {
                                setState(() => _filterSpecialOnly = false);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: CompactStatChip(
                            label: 'إجمالي القطع',
                            value: Fmt.qty(totalQty),
                            icon: Icons.inventory_outlined,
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
                              setState(
                                () => _filterSpecialOnly = !_filterSpecialOnly,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(vehicleStockProvider(vehicleId));
                    await ref.read(vehicleStockProvider(vehicleId).future);
                  },
                  child: rows.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: EmptyState(
                              message: _filterSpecialOnly
                                  ? 'لا توجد أصناف خاصة أو منخفضة في السيارة'
                                  : _query.isNotEmpty
                                  ? 'لا توجد أصناف مطابقة للبحث'
                                  : 'لا توجد بضاعة في هذه السيارة حالياً',
                              icon: _filterSpecialOnly
                                  ? Icons.verified_rounded
                                  : Icons.inventory_2_outlined,
                            ),
                          ),
                        )
                      : ListView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                          children: [
                            UnifiedList(
                              children: [
                                for (final row in rows)
                                  _VehicleStockRowItem(
                                    row: row,
                                    onLoadMore: () => _loadSpecificProduct(row),
                                    onReturn: () => _returnSpecificProduct(row),
                                  ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _loadFromCentralStock() async {
    final centralStock = await ref.read(centralStockProvider.future);
    final available = centralStock.where((r) => r.quantity > 0).toList();

    if (!mounted) return;
    if (available.isEmpty) {
      AppFeedback.info(context, 'لا توجد بضاعة متوفرة في المخزن العام لنقلها');
      return;
    }

    final selected = await showModalBottomSheet<CentralStockRow>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SelectCentralProductSheet(available: available),
    );

    if (selected == null || !mounted) return;
    await _promptAndTransfer(
      selected.product.id,
      selected.product.name,
      selected.quantity,
    );
  }

  Future<void> _loadSpecificProduct(VehicleStockRow row) async {
    final centralStock = await ref.read(centralStockProvider.future);
    final centralItem = centralStock
        .where((c) => c.product.id == row.productId)
        .firstOrNull;
    final availableQty = centralItem?.quantity ?? 0;

    if (!mounted) return;
    if (availableQty <= 0) {
      AppFeedback.info(context, 'الكمية غير متوفرة في المخزن العام حالياً');
      return;
    }

    await _promptAndTransfer(row.productId, row.productName, availableQty);
  }

  Future<void> _promptAndTransfer(
    String productId,
    String productName,
    int maxAvailable,
  ) async {
    final input = await promptText(
      context,
      title: 'تحميل إلى السيارة',
      hint: 'الكمية المطلوبة (المتوفر بالمخزن: $maxAvailable)',
      confirmLabel: 'تحميل',
      keyboardType: TextInputType.number,
    );

    if (input == null || input.trim().isEmpty) return;
    final qty = int.tryParse(input.trim());
    if (qty == null || qty <= 0) {
      if (mounted) AppFeedback.info(context, 'أدخل رقماً صحيحاً أكبر من صفر');
      return;
    }
    if (qty > maxAvailable) {
      if (mounted) {
        AppFeedback.info(
          context,
          'الكمية المطلوبة أكبر من المتوفر في المخزن العام ($maxAvailable)',
        );
      }
      return;
    }

    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .loadToVehicle(
            vehicleId: widget.vehicle.id,
            productId: productId,
            quantity: qty,
          );
      ref.invalidate(vehicleStockProvider(widget.vehicle.id));
      ref.invalidate(centralStockProvider);
      ref.invalidate(stockMovementsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم تحميل $qty قطعة من "$productName" إلى السيارة',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _returnSpecificProduct(VehicleStockRow row) async {
    if (row.quantity <= 0) {
      AppFeedback.info(context, 'لا توجد كمية في السيارة لإرجاعها');
      return;
    }
    await _promptAndReturn(row.productId, row.productName, row.quantity);
  }

  Future<void> _promptAndReturn(
    String productId,
    String productName,
    int maxAvailableInVehicle,
  ) async {
    final input = await promptText(
      context,
      title: 'إرجاع إلى المخزن العام',
      hint: 'الكمية المراد إرجاعها (المتوفر بالسيارة: $maxAvailableInVehicle)',
      confirmLabel: 'إرجاع للمخزن',
      keyboardType: TextInputType.number,
    );

    if (input == null || input.trim().isEmpty) return;
    final qty = int.tryParse(input.trim());
    if (qty == null || qty <= 0) {
      if (mounted) AppFeedback.info(context, 'أدخل رقماً صحيحاً أكبر من صفر');
      return;
    }
    if (qty > maxAvailableInVehicle) {
      if (mounted) {
        AppFeedback.info(
          context,
          'الكمية المراد إرجاعها أكبر من المتوفر في السيارة ($maxAvailableInVehicle)',
        );
      }
      return;
    }

    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .returnFromVehicle(
            vehicleId: widget.vehicle.id,
            productId: productId,
            quantity: qty,
          );
      ref.invalidate(vehicleStockProvider(widget.vehicle.id));
      ref.invalidate(centralStockProvider);
      ref.invalidate(stockMovementsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم إرجاع $qty قطعة من "$productName" إلى المخزن العام بنجاح',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _returnFromVehicleGeneral() async {
    final stock = await ref.read(
      vehicleStockProvider(widget.vehicle.id).future,
    );
    final available = stock.where((r) => r.quantity > 0).toList();

    if (!mounted) return;
    if (available.isEmpty) {
      AppFeedback.info(context, 'لا توجد بضاعة في مخزون السيارة لإرجاعها');
      return;
    }

    final selected = await showModalBottomSheet<VehicleStockRow>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SelectVehicleProductSheet(available: available),
    );

    if (selected == null || !mounted) return;
    await _promptAndReturn(
      selected.productId,
      selected.productName,
      selected.quantity,
    );
  }
}

class _VehicleStockRowItem extends StatelessWidget {
  const _VehicleStockRowItem({
    required this.row,
    required this.onLoadMore,
    required this.onReturn,
  });

  final VehicleStockRow row;
  final VoidCallback onLoadMore;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final color = row.isOut
        ? AppColors.danger
        : row.isLow
        ? AppColors.warning
        : AppColors.success;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          AppIconTile(icon: Icons.inventory_2_outlined, color: color, size: 38),
          const SizedBox(width: 12),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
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
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                Fmt.qty(row.quantity),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Text(
                'قطعة',
                style: TextStyle(fontSize: 10.5, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'إرجاع للمخزن العام',
            icon: const Icon(
              Icons.assignment_return_outlined,
              size: 20,
              color: AppColors.warning,
            ),
            onPressed: onReturn,
          ),
          IconButton(
            tooltip: 'إضافة المزيد من المخزن العام',
            icon: const Icon(
              Icons.add_shopping_cart,
              size: 20,
              color: AppColors.primary,
            ),
            onPressed: onLoadMore,
          ),
        ],
      ),
    );
  }
}

class _SelectVehicleProductSheet extends StatefulWidget {
  const _SelectVehicleProductSheet({required this.available});

  final List<VehicleStockRow> available;

  @override
  State<_SelectVehicleProductSheet> createState() =>
      _SelectVehicleProductSheetState();
}

class _SelectVehicleProductSheetState
    extends State<_SelectVehicleProductSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final term = _q.trim().toLowerCase();
    final items = term.isEmpty
        ? widget.available
        : widget.available
              .where(
                (i) =>
                    i.productName.toLowerCase().contains(term) ||
                    (i.sku ?? '').toLowerCase().contains(term) ||
                    (i.barcode ?? '').toLowerCase().contains(term),
              )
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      builder: (_, controller) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const Text(
              'اختر صنفاً من السيارة لإرجاعه للمخزن',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'بحث بالاسم أو الباركود...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                controller: controller,
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final row = items[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.productName),
                    subtitle: Text('متوفر بالسيارة: ${row.quantity} قطعة'),
                    trailing: const Icon(
                      Icons.assignment_return_outlined,
                      color: AppColors.warning,
                    ),
                    onTap: () => Navigator.of(context).pop(row),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectCentralProductSheet extends StatefulWidget {
  const _SelectCentralProductSheet({required this.available});

  final List<CentralStockRow> available;

  @override
  State<_SelectCentralProductSheet> createState() =>
      _SelectCentralProductSheetState();
}

class _SelectCentralProductSheetState
    extends State<_SelectCentralProductSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final term = _q.trim().toLowerCase();
    final items = term.isEmpty
        ? widget.available
        : widget.available
              .where(
                (i) =>
                    i.product.name.toLowerCase().contains(term) ||
                    (i.product.sku ?? '').toLowerCase().contains(term),
              )
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.9,
      builder: (_, controller) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const Text(
              'اختر منتجاً من المخزن العام',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'بحث...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                controller: controller,
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final row = items[i];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(row.product.name),
                    subtitle: Text('متوفر بالمخزن: ${row.quantity} قطعة'),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => Navigator.of(context).pop(row),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
