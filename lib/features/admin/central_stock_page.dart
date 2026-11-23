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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم أو الباركود...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_query.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                    IconButton(
                      tooltip: 'مسح الباركود للبحث',
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppColors.primary,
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
                  ],
                ),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(centralStockProvider);
                await ref.read(centralStockProvider.future);
              },
              child: async.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () => ref.invalidate(centralStockProvider),
                ),
                data: (all) {
                  final term = _query.trim().toLowerCase();
                  final rows = term.isEmpty
                      ? all
                      : all
                          .where((r) =>
                              r.product.name.toLowerCase().contains(term) ||
                              (r.product.sku ?? '')
                                  .toLowerCase()
                                  .contains(term))
                          .toList();

                  if (rows.isEmpty) {
                    return const EmptyState(
                      message: 'لا توجد منتجات',
                      icon: Icons.warehouse_outlined,
                    );
                  }

                  final totalQty =
                      rows.fold<int>(0, (s, r) => s + r.quantity);
                  final lowCount = rows.where((r) => r.isLow).length;

                  return ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StatTile(
                              label: 'الأصناف',
                              value: '${rows.length}',
                              icon: Icons.category_outlined,
                              color: AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: StatTile(
                              label: 'إجمالي القطع',
                              value: Fmt.qty(totalQty),
                              icon: Icons.inventory_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: StatTile(
                              label: 'منخفضة',
                              value: '$lowCount',
                              icon: Icons.warning_amber_rounded,
                              color: lowCount > 0
                                  ? AppColors.danger
                                  : AppColors.success,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      UnifiedList(
                        children: [
                          for (final row in rows)
                            _StockRow(
                              row: row,
                              onReceive: () => _receive(row),
                              onAdjust: () => _adjust(row),
                              onLoadToVehicle: () => _loadToVehicle(row),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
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
      await ref.read(catalogRepositoryProvider).receiveCentralStock(
            productId: row.product.id,
            quantity: quantity,
          );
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
      await ref.read(catalogRepositoryProvider).adjustCentralStock(
            productId: row.product.id,
            newQuantity: quantity,
          );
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
      backgroundColor: AppColors.surface,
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
                color: AppColors.border,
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
      await ref.read(catalogRepositoryProvider).loadToVehicle(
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
  });

  final CentralStockRow row;
  final VoidCallback onReceive;
  final VoidCallback onAdjust;
  final VoidCallback onLoadToVehicle;

  @override
  Widget build(BuildContext context) {
    final color = row.isLow ? AppColors.warning : AppColors.success;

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
                  row.product.name,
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
                    if ((row.product.sku ?? '').isNotEmpty) row.product.sku!,
                    if ((row.product.category ?? '').isNotEmpty)
                      row.product.category!,
                    'حد أدنى: ${row.product.minStock}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: AppColors.muted),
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
            icon: const Icon(Icons.more_vert, size: 18, color: AppColors.muted),
            onSelected: (v) {
              if (v == 'receive') onReceive();
              if (v == 'load') onLoadToVehicle();
              if (v == 'adjust') onAdjust();
            },
            itemBuilder: (_) => const [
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
