import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/fleet_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/app_barcode_scanner.dart';
import '../shell/app_shell.dart';

/// المخزن العام — الإدارة فقط.
class CentralStockPage extends ConsumerStatefulWidget {
  const CentralStockPage({super.key});

  @override
  ConsumerState<CentralStockPage> createState() => _CentralStockPageState();
}

class _CentralStockPageState extends ConsumerState<CentralStockPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _filterSpecialOnly = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(centralStockProvider);

    return AppShell(
      title: 'المخزن العام',
      actions: [
        IconButton(
          tooltip: 'حركات المخزون',
          onPressed: () => context.push('/stock-movements'),
          icon: const Icon(Icons.history),
        ),
        IconButton(
          tooltip: 'تحديث',
          onPressed: () => ref.invalidate(centralStockProvider),
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(centralStockProvider),
        ),
        data: (all) {
          final term = _query.trim().toLowerCase();
          var rows = term.isEmpty
              ? all
              : all
                    .where(
                      (r) =>
                          r.product.name.toLowerCase().contains(term) ||
                          (r.product.sku ?? '').toLowerCase().contains(term) ||
                          (r.product.barcode ?? '').toLowerCase().contains(
                            term,
                          ),
                    )
                    .toList();

          final lowCount = all.where((r) => r.isLow).length;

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
                      hintText: 'ابحث بالاسم أو الباركود أو الرمز...',
                      onChanged: (v) => setState(() => _query = v),
                      isCompact: true,
                      suffixWidget: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_query.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            ),
                          IconButton(
                            tooltip: 'مسح الباركود للبحث',
                            icon: Icon(
                              Icons.qr_code_scanner_rounded,
                              color: AppColors.ofPrimaryText(context),
                              size: 20,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            onPressed: () async {
                              final scanned = await showBarcodeScanner(
                                context,
                                title: 'مسح باركود منتج في المستودع',
                              );
                              if (scanned != null && scanned.isNotEmpty) {
                                _searchCtrl.text = scanned;
                                setState(() => _query = scanned);
                              }
                            },
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: CompactStatChip(
                            label: 'الأصناف',
                            value: '${rows.length}',
                            icon: Icons.category_outlined,
                            color: AppColors.ofTextPrimary(context),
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
                            color: AppColors.amber,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: CompactStatChip(
                            label: 'منخفضة',
                            value: '$lowCount',
                            icon: Icons.star_rounded,
                            color: lowCount > 0
                                ? AppColors.ofWarning(context)
                                : AppColors.ofSuccess(context),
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
                    ref.invalidate(centralStockProvider);
                    await ref.read(centralStockProvider.future);
                  },
                  child: rows.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: EmptyState(
                              message: _filterSpecialOnly
                                  ? 'لا توجد أصناف خاصة أو منخفضة في المستودع'
                                  : _query.isNotEmpty
                                  ? 'لا توجد أصناف مطابقة للبحث'
                                  : 'لا توجد منتجات',
                              icon: _filterSpecialOnly
                                  ? Icons.verified_rounded
                                  : Icons.warehouse_outlined,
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
                                  _StockRow(
                                    row: row,
                                    onReceive: () => _receive(row),
                                    onAdjust: () => _adjust(row),
                                    onLoadToVehicle: () => _loadToVehicle(row),
                                    onReturnFromVehicle: () =>
                                        _returnFromVehicle(row),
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

  Future<void> _receive(CentralStockRow row) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    final quantity = await _askQuantity(
      title: 'استلام للمخزن',
      productName: row.product.name,
      hint: 'الكمية المستلمة',
    );
    if (quantity == null || quantity <= 0) return;
    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .receiveCentralStock(productId: row.product.id, quantity: quantity);
      ref.invalidate(centralStockProvider);
      ref.invalidate(stockMovementsProvider);
      if (mounted) AppFeedback.success(context, 'تم تحديث المخزن');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _adjust(CentralStockRow row) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    final quantity = await _askQuantity(
      title: 'تسوية المخزن',
      productName: row.product.name,
      hint: 'الكمية الصحيحة',
      initial: row.quantity,
    );
    if (quantity == null) return;
    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .adjustCentralStock(productId: row.product.id, newQuantity: quantity);
      ref.invalidate(centralStockProvider);
      ref.invalidate(stockMovementsProvider);
      if (mounted) AppFeedback.success(context, 'تمت التسوية');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _loadToVehicle(CentralStockRow row) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    if (row.quantity <= 0) {
      AppFeedback.info(context, 'الكمية غير متوفرة في المخزن لنقلها');
      return;
    }

    final vehicles = await ref.read(activeVehiclesProvider.future);
    if (!mounted) return;
    if (vehicles.isEmpty) {
      AppFeedback.info(context, 'لا توجد سيارات نشطة لإسناد البضاعة إليها');
      return;
    }

    final selectedVehicle = await showModalBottomSheet<Vehicle>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.ofBorder(context),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Text(
              'اختر سيارة لتحميل "${row.product.name}"',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: vehicles.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final v = vehicles[i];
                  return ListTile(
                    leading: const Icon(
                      Icons.local_shipping_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(v.name),
                    subtitle: Text(v.plateNumber),
                    onTap: () => Navigator.of(ctx).pop(v),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selectedVehicle == null || !mounted) return;

    final quantity = await _askQuantity(
      title: 'تحميل إلى ${selectedVehicle.name}',
      productName: row.product.name,
      hint: 'الكمية المطلوبة (المتوفر بالمخزن: ${row.quantity})',
    );
    if (quantity == null || quantity <= 0) return;
    if (quantity > row.quantity) {
      if (mounted) {
        AppFeedback.info(
          context,
          'الكمية المطلوبة أكبر من المتوفر في المخزن (${row.quantity})',
        );
      }
      return;
    }

    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .loadToVehicle(
            vehicleId: selectedVehicle.id,
            productId: row.product.id,
            quantity: quantity,
          );
      ref.invalidate(centralStockProvider);
      ref.invalidate(vehicleStockProvider(selectedVehicle.id));
      ref.invalidate(stockMovementsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم تحميل $quantity قطعة إلى ${selectedVehicle.name}',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _returnFromVehicle(CentralStockRow row) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;

    final vehicles = await ref.read(activeVehiclesProvider.future);
    if (!mounted) return;
    if (vehicles.isEmpty) {
      AppFeedback.info(context, 'لا توجد سيارات نشطة');
      return;
    }

    final selectedVehicle = await showModalBottomSheet<Vehicle>(
      context: context,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.ofBorder(context),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Text(
              'اختر سيارة لإرجاع "${row.product.name}" منها',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: vehicles.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final v = vehicles[i];
                  return ListTile(
                    leading: Icon(
                      Icons.local_shipping_outlined,
                      color: AppColors.ofWarning(context),
                    ),
                    title: Text(v.name),
                    subtitle: Text(v.plateNumber),
                    onTap: () => Navigator.of(ctx).pop(v),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selectedVehicle == null || !mounted) return;

    // فحص رصيد الصنف في السيارة
    final vehicleStock = await ref.read(
      vehicleStockProvider(selectedVehicle.id).future,
    );
    final vehicleItem = vehicleStock
        .where((v) => v.productId == row.product.id)
        .firstOrNull;
    final availableInVehicle = vehicleItem?.quantity ?? 0;

    if (!mounted) return;
    if (availableInVehicle <= 0) {
      AppFeedback.info(
        context,
        'لا توجد كمية من هذا الصنف في ${selectedVehicle.name} لإرجاعها',
      );
      return;
    }

    final quantity = await _askQuantity(
      title: 'إرجاع من ${selectedVehicle.name}',
      productName: row.product.name,
      hint: 'الكمية المراد إرجاعها (المتوفر بالسيارة: $availableInVehicle)',
    );
    if (quantity == null || quantity <= 0) return;
    if (quantity > availableInVehicle) {
      if (mounted) {
        AppFeedback.info(
          context,
          'الكمية المراد إرجاعها أكبر من المتوفر في السيارة ($availableInVehicle)',
        );
      }
      return;
    }

    if (!mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .returnFromVehicle(
            vehicleId: selectedVehicle.id,
            productId: row.product.id,
            quantity: quantity,
          );
      ref.invalidate(centralStockProvider);
      ref.invalidate(vehicleStockProvider(selectedVehicle.id));
      ref.invalidate(stockMovementsProvider);
      if (mounted) {
        AppFeedback.success(
          context,
          'تم إرجاع $quantity قطعة من ${selectedVehicle.name} إلى المخزن العام بنجاح',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<int?> _askQuantity({
    required String title,
    required String productName,
    required String hint,
    int? initial,
  }) async {
    if (!mounted) return null;
    final result = await promptText(
      context,
      title: title,
      hint: hint,
      initialValue: initial?.toString(),
      confirmLabel: 'تأكيد',
      keyboardType: TextInputType.number,
    );
    if (result == null || result.trim().isEmpty) return null;
    final value = int.tryParse(result.trim());
    if (value == null || value <= 0) {
      if (mounted) AppFeedback.info(context, 'أدخل رقماً صحيحاً أكبر من صفر');
      return null;
    }
    return value;
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({
    required this.row,
    required this.onReceive,
    required this.onAdjust,
    required this.onLoadToVehicle,
    required this.onReturnFromVehicle,
  });

  final CentralStockRow row;
  final VoidCallback onReceive;
  final VoidCallback onAdjust;
  final VoidCallback onLoadToVehicle;
  final VoidCallback onReturnFromVehicle;

  @override
  Widget build(BuildContext context) {
    final color = row.isLow
        ? AppColors.ofWarning(context)
        : AppColors.ofSuccess(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Icon(Icons.inventory_2_outlined, color: color, size: 15),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  row.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  [
                    if ((row.product.sku ?? '').isNotEmpty) row.product.sku!,
                    if ((row.product.category ?? '').isNotEmpty)
                      row.product.category!,
                    'حد أدنى: ${row.product.minStock}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          Text(
            Fmt.qty(row.quantity),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              size: 18,
              color: AppColors.ofMuted(context),
            ),
            onSelected: (v) {
              if (v == 'receive') onReceive();
              if (v == 'load') onLoadToVehicle();
              if (v == 'return') onReturnFromVehicle();
              if (v == 'adjust') onAdjust();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'receive',
                child: Row(
                  children: [
                    Icon(Icons.add_box_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('استلام كمية للمخزن'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'load',
                child: Row(
                  children: [
                    Icon(Icons.local_shipping_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('تحميل إلى سيارة'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'return',
                child: Row(
                  children: [
                    Icon(
                      Icons.assignment_return_outlined,
                      size: 18,
                      color: AppColors.ofWarning(context),
                    ),
                    SizedBox(width: 8),
                    Text('إرجاع كمية من سيارة'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'adjust',
                child: Row(
                  children: [
                    Icon(Icons.tune, size: 18),
                    SizedBox(width: 8),
                    Text('تسوية إلى قيمة'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
