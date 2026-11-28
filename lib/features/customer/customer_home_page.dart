import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// الصفحة الرئيسية للعميل (صاحب المحل):
/// عرض حالة خط التوزيع + مخزون السيارة المسندة + طلب إنشاء فاتورة للموزع.
class CustomerHomePage extends ConsumerStatefulWidget {
  const CustomerHomePage({super.key});

  @override
  ConsumerState<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends ConsumerState<CustomerHomePage> {
  String _query = '';
  bool _isGrid = true;
  final Map<String, int> _cart = {};
  bool _submitting = false;

  Future<void> _refresh() async {
    ref.invalidate(customerLineContextProvider);
    ref.invalidate(unreadNotificationsProvider);
    await ref.read(customerLineContextProvider.future);
  }

  void _updateQty(VehicleStockRow row, int delta) {
    final pid = row.productId;
    final current = _cart[pid] ?? 0;
    final next = current + delta;
    setState(() {
      if (next <= 0) {
        _cart.remove(pid);
      } else if (next <= row.quantity) {
        _cart[pid] = next;
      } else {
        AppFeedback.info(context, 'الكمية المتوفرة في السيارة: ${row.quantity}');
      }
    });
  }

  Future<void> _submitOrder(CustomerLineContext ctx) async {
    if (_cart.isEmpty || _submitting) return;

    final notes = await promptText(
      context,
      title: 'تأكيد طلب إنشاء فاتورة',
      hint: 'ملاحظات للموزع (اختياري)',
      confirmLabel: 'إرسال الطلب للموزع',
    );
    if (notes == null || !mounted) return;

    setState(() => _submitting = true);
    try {
      final items = _cart.entries
          .map((e) => {'product_id': e.key, 'quantity': e.value})
          .toList();
      await ref.read(salesRepositoryProvider).requestInvoice(
            items: items,
            notes: notes,
          );
      if (!mounted) return;
      setState(() => _cart.clear());
      ref.invalidate(invoiceRequestsProvider);
      AppFeedback.success(context, 'تم إرسال طلب إنشاء الفاتورة إلى الموزع بنجاح');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _openFullScreen(VehicleStockRow row) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: true,
        pageBuilder: (_, _, _) => _FullScreenProductPage(
          row: row,
          initialQty: _cart[row.productId] ?? 0,
          onQtyChanged: (delta) => _updateQty(row, delta),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctxAsync = ref.watch(customerLineContextProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return AppShell(
      titleWidget: ctxAsync.maybeWhen(
        data: (ctx) => Text(
          ctx.shop?.name ?? ctx.profile?.displayName ?? 'المنتجات',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ofTextPrimary(context),
          ),
        ),
        orElse: () => const Text('المنتجات'),
      ),
      actions: [
        ExecutiveNotificationButton(
          unread: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      floatingActionButton: ctxAsync.maybeWhen(
        data: (ctx) {
          if (_cart.isEmpty || !ctx.isLineActive) return null;
          double total = 0;
          int count = 0;
          for (final row in ctx.stock) {
            final q = _cart[row.productId] ?? 0;
            if (q > 0) {
              count += q;
              total += q * row.defaultPrice;
            }
          }
          return FloatingActionButton.extended(
            onPressed: _submitting ? null : () => _submitOrder(ctx),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(
              'طلب فاتورة ($count) · ${Fmt.money(total)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          );
        },
        orElse: () => null,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ctxAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل بيانات خط التوزيع'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: _refresh,
          ),
          data: (ctx) {
            if (!ctx.hasShop) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message: 'حسابك غير مرتبط بمحل بعد — تواصل مع الإدارة لربط محلك',
                    icon: Icons.storefront_outlined,
                  ),
                ],
              );
            }

            if (!ctx.hasLine || !ctx.isLineActive) {
              return ListView(
                padding: const EdgeInsets.all(20),
                children: const [
                  _TripStatusBanner(hasTrip: false),
                ],
              );
            }

            final q = _query.trim().toLowerCase();
            final items = q.isEmpty
                ? ctx.stock
                : ctx.stock.where((row) {
                    final name = row.productName.toLowerCase();
                    final sku = (row.sku ?? '').toLowerCase();
                    return name.contains(q) || sku.contains(q);
                  }).toList();

            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                const _TripStatusBanner(hasTrip: true),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        hintText: 'ابحث في المنتجات...',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.ofSurface(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.ofBorder(context)),
                      ),
                      child: IconButton(
                        tooltip: _isGrid ? 'عرض كقائمة' : 'عرض كمربعات',
                        onPressed: () => setState(() => _isGrid = !_isGrid),
                        icon: Icon(
                          _isGrid
                              ? Icons.view_list_rounded
                              : Icons.grid_view_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const SectionTitle(
                  'المنتجات المتوفرة',
                  icon: Icons.inventory_2_outlined,
                ),
                if (items.isEmpty)
                  const EmptyState(
                    message: 'لا توجد منتجات متوفرة حالياً',
                    icon: Icons.inventory_2_outlined,
                  )
                else if (_isGrid)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final row = items[i];
                      return _ProductGridCard(
                        row: row,
                        selectedQty: _cart[row.productId] ?? 0,
                        onOpenFullScreen: () => _openFullScreen(row),
                        onAdd: () => _updateQty(row, 1),
                        onRemove: () => _updateQty(row, -1),
                      );
                    },
                  )
                else
                  UnifiedList(
                    children: [
                      for (final row in items)
                        _StockOrderTile(
                          row: row,
                          selectedQty: _cart[row.productId] ?? 0,
                          onOpenFullScreen: () => _openFullScreen(row),
                          onAdd: () => _updateQty(row, 1),
                          onRemove: () => _updateQty(row, -1),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TripStatusBanner extends StatelessWidget {
  const _TripStatusBanner({required this.hasTrip});

  final bool hasTrip;

  @override
  Widget build(BuildContext context) {
    final color = hasTrip
        ? AppColors.ofSuccess(context)
        : AppColors.ofMuted(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          AppIconTile(
            icon: hasTrip
                ? Icons.local_shipping_rounded
                : Icons.event_busy_rounded,
            color: color,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              hasTrip ? 'توجد رحلة اليوم' : 'لا توجد رحلة',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
          ),
          StatusChip(
            label: hasTrip ? 'متاح' : 'غير متاح',
            color: color,
            compact: true,
          ),
        ],
      ),
    );
  }
}

class _StockOrderTile extends StatelessWidget {
  const _StockOrderTile({
    required this.row,
    required this.selectedQty,
    required this.onOpenFullScreen,
    required this.onAdd,
    required this.onRemove,
  });

  final VehicleStockRow row;
  final int selectedQty;
  final VoidCallback onOpenFullScreen;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onOpenFullScreen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            AppProductThumbnail(
              imageUrl: row.imageUrl,
              size: 52,
              borderRadius: 10,
              transparent: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'السعر: ${Fmt.money(row.defaultPrice)} · المتوفر: ${row.quantity}',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (selectedQty == 0)
              FilledButton.tonalIcon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                label: const Text('إضافة'),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: onRemove,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: AppColors.ofDanger(context),
                  ),
                  Text(
                    '$selectedQty',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  IconButton(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductGridCard extends StatelessWidget {
  const _ProductGridCard({
    required this.row,
    required this.selectedQty,
    required this.onOpenFullScreen,
    required this.onAdd,
    required this.onRemove,
  });

  final VehicleStockRow row;
  final int selectedQty;
  final VoidCallback onOpenFullScreen;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ofSurface(context),
      borderRadius: AppRadius.borderMd,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenFullScreen,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.borderMd,
            border: Border.all(
              color: selectedQty > 0
                  ? AppColors.primary
                  : AppColors.ofBorder(context),
              width: selectedQty > 0 ? 1.5 : 1,
            ),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: AppProductThumbnail(
                        imageUrl: row.imageUrl,
                        size: 130,
                        borderRadius: 12,
                        fit: BoxFit.cover,
                        transparent: true,
                      ),
                    ),
                    PositionedDirectional(
                      top: 4,
                      end: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.fullscreen_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                row.productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    Fmt.money(row.defaultPrice),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  Text(
                    'متوفر: ${row.quantity}',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (selectedQty == 0)
                SizedBox(
                  height: 34,
                  child: FilledButton.tonalIcon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 16),
                    label: const Text('إضافة', style: TextStyle(fontSize: 12)),
                  ),
                )
              else
                SizedBox(
                  height: 34,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: onRemove,
                        icon: Icon(
                          Icons.remove_circle_outline_rounded,
                          color: AppColors.ofDanger(context),
                          size: 22,
                        ),
                      ),
                      Text(
                        '$selectedQty',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: onAdd,
                        icon: const Icon(
                          Icons.add_circle_outline_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullScreenProductPage extends StatefulWidget {
  const _FullScreenProductPage({
    required this.row,
    required this.initialQty,
    required this.onQtyChanged,
  });

  final VehicleStockRow row;
  final int initialQty;
  final void Function(int delta) onQtyChanged;

  @override
  State<_FullScreenProductPage> createState() => _FullScreenProductPageState();
}

class _FullScreenProductPageState extends State<_FullScreenProductPage> {
  late int _qty = widget.initialQty;

  void _change(int delta) {
    final next = _qty + delta;
    if (next < 0 || next > widget.row.quantity) return;
    setState(() => _qty = next);
    widget.onQtyChanged(delta);
  }

  @override
  Widget build(BuildContext context) {
    final imageSize = MediaQuery.of(context).size.width - 32;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: const ColoredBox(color: Colors.transparent),
              ),
            ),
          ),
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.ofTextPrimary(context),
                      size: 28,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: AppProductThumbnail(
                      imageUrl: widget.row.imageUrl,
                      size: imageSize,
                      borderRadius: 16,
                      fit: BoxFit.contain,
                      transparent: true,
                    ),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                decoration: BoxDecoration(
                  color: AppColors.ofSurface(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.row.productName,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'السعر: ${Fmt.money(widget.row.defaultPrice)} · المتوفر: ${widget.row.quantity}',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_qty == 0)
                        FilledButton.icon(
                          onPressed: () => _change(1),
                          icon: const Icon(Icons.add_shopping_cart_rounded),
                          label: const Text('إضافة للطلب'),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => _change(-1),
                              icon: Icon(
                                Icons.remove_circle_outline_rounded,
                                color: AppColors.ofDanger(context),
                              ),
                            ),
                            Text(
                              '$_qty',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                            IconButton(
                              onPressed: () => _change(1),
                              icon: const Icon(
                                Icons.add_circle_outline_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
