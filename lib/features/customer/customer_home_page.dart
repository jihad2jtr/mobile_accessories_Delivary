import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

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

/// الصفحة الرئيسية للعميل (تصميم متجر إلكتروني عصري شبيه بأمازون):
/// عرض المنتجات (صورة، اسم، وصف، سعر) + تكبير الصورة ملء الشاشة + طلب إنشاء فاتورة.
class CustomerHomePage extends ConsumerStatefulWidget {
  const CustomerHomePage({super.key});

  @override
  ConsumerState<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends ConsumerState<CustomerHomePage> {
  static final Set<String> _shownOfferIds = {};
  String _query = '';
  String? _selectedCategory;
  bool _isGrid = true;
  final Map<String, int> _cart = {};
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkActiveOffer());
  }

  Future<void> _checkActiveOffer() async {
    try {
      final offer = await ref.read(activeOfferProvider.future);
      if (!mounted || offer == null || _shownOfferIds.contains(offer.id)) {
        return;
      }
      _shownOfferIds.add(offer.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: AppProductThumbnail(
                      imageUrl: offer.imageUrl,
                      size: 260,
                      borderRadius: 0,
                      fit: BoxFit.cover,
                    ),
                  ),
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.local_offer_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            offer.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(ctx),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (offer.productName != null) ...[
                      const SizedBox(height: 6),
                      StatusChip(
                        label: offer.productName!,
                        color: AppColors.primary,
                        compact: true,
                      ),
                    ],
                    if (offer.description != null &&
                        offer.description!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        offer.description!,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.ofTextSecondary(ctx),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('تصفح المنتجات'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } catch (_) {
      // تجاهل بصمت إذا لم يكن جدول العروض منشأً بعد
    }
  }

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
        AppFeedback.info(context, 'الكمية المتوفرة: ${row.quantity}');
      }
    });
  }

  Future<void> _submitOrder(CustomerLineContext ctx) async {
    if (_cart.isEmpty || _submitting) return;
    final toDistributor = ctx.isLineActive;
    final targetLabel = toDistributor ? 'الموزع' : 'الإدارة';

    final notes = await promptText(
      context,
      title: 'تأكيد طلب إنشاء فاتورة',
      hint: 'ملاحظات لـ$targetLabel (اختياري)',
      confirmLabel: 'إرسال الطلب لـ$targetLabel',
    );
    if (notes == null || !mounted) return;

    setState(() => _submitting = true);
    try {
      final items = _cart.entries
          .map((e) => {'product_id': e.key, 'quantity': e.value})
          .toList();
      await ref
          .read(salesRepositoryProvider)
          .requestInvoice(items: items, notes: notes);
      if (!mounted) return;
      setState(() => _cart.clear());
      ref.invalidate(invoiceRequestsProvider);
      AppFeedback.success(
        context,
        'تم إرسال طلب إنشاء الفاتورة إلى $targetLabel بنجاح',
      );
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
          ctx.shop?.name ?? ctx.profile?.displayName ?? 'المتجر',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ofTextPrimary(context),
          ),
        ),
        orElse: () => const Text('المتجر'),
      ),
      actions: [
        if (ctxAsync.valueOrNull != null)
          CustomerBalanceChip(ctx: ctxAsync.valueOrNull!),
        const SizedBox(width: 6),
        ExecutiveNotificationButton(
          unread: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      floatingActionButton: ctxAsync.maybeWhen(
        data: (ctx) {
          if (_cart.isEmpty || !ctx.hasShop) return null;
          double total = 0;
          int count = 0;
          for (final row in ctx.stock) {
            final q = _cart[row.productId] ?? 0;
            if (q > 0) {
              count += q;
              total += q * row.effectivePrice;
            }
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              elevation: 6,
              shadowColor: AppColors.primary.withValues(alpha: 0.35),
              child: InkWell(
                onTap: _submitting ? null : () => _submitOrder(ctx),
                borderRadius: BorderRadius.circular(16),
                child: Ink(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _submitting
                              ? 'جاري إرسال الطلب...'
                              : 'إرسال طلب الفاتورة',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      if (_submitting)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        Text(
                          Fmt.money(total),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
        orElse: () => null,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ctxAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل المنتجات'),
          error: (e, _) =>
              ErrorView(message: describeError(e), onRetry: _refresh),
          data: (ctx) {
            if (!ctx.hasShop) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message:
                        'حسابك غير مرتبط بمحل بعد — تواصل مع الإدارة لربط محلك',
                    icon: Icons.storefront_outlined,
                  ),
                ],
              );
            }

            final categories =
                ctx.stock
                    .map((e) => e.category?.trim() ?? '')
                    .where((c) => c.isNotEmpty)
                    .toSet()
                    .toList()
                  ..sort();

            final q = _query.trim().toLowerCase();
            final items = ctx.stock.where((row) {
              if (_selectedCategory != null &&
                  (row.category?.trim() ?? '') != _selectedCategory) {
                return false;
              }
              if (q.isEmpty) return true;
              final name = row.productName.toLowerCase();
              final desc = (row.description ?? '').toLowerCase();
              final sku = (row.sku ?? '').toLowerCase();
              return name.contains(q) || desc.contains(q) || sku.contains(q);
            }).toList();

            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 104),
              children: [
                // شريط البحث + تبديل العرض
                Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        hintText: 'ابحث في المتجر عن منتج أو رمز...',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: AppColors.ofSurface(context),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _isGrid = !_isGrid),
                        child: Container(
                          height: 46,
                          width: 46,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.ofBorder(context),
                            ),
                          ),
                          child: Icon(
                            _isGrid
                                ? Icons.view_agenda_outlined
                                : Icons.grid_view_rounded,
                            color: AppColors.primary,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _TripStatusBanner(hasTrip: ctx.isLineActive),
                // شريط التصنيفات
                if (categories.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final isAll = idx == 0;
                        final cat = isAll ? null : categories[idx - 1];
                        final selected = _selectedCategory == cat;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategory = cat),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? AppColors.primaryGradient
                                  : null,
                              color: selected
                                  ? null
                                  : AppColors.ofSurface(context),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected
                                    ? Colors.transparent
                                    : AppColors.ofBorder(context),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              isAll ? 'الكل' : cat!,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      _selectedCategory == null
                          ? 'جميع المنتجات'
                          : _selectedCategory!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '(${items.length})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofMuted(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (items.isEmpty)
                  const EmptyState(
                    message: 'لا توجد منتجات مطابقة',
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
                          childAspectRatio: 0.68,
                        ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final row = items[i];
                      return _StoreProductGridCard(
                        row: row,
                        selectedQty: _cart[row.productId] ?? 0,
                        onOpenFullScreen: () => _openFullScreen(row),
                        onAdd: () => _updateQty(row, 1),
                        onRemove: () => _updateQty(row, -1),
                      );
                    },
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final row = items[i];
                      return _StoreProductListCard(
                        row: row,
                        selectedQty: _cart[row.productId] ?? 0,
                        onOpenFullScreen: () => _openFullScreen(row),
                        onAdd: () => _updateQty(row, 1),
                        onRemove: () => _updateQty(row, -1),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class CustomerBalanceChip extends StatelessWidget {
  const CustomerBalanceChip({super.key, required this.ctx});

  final CustomerLineContext ctx;

  @override
  Widget build(BuildContext context) {
    final net = ctx.netBalance;
    final isDebt = net < 0;
    final isCredit = net > 0;

    final Color fg = isDebt
        ? AppColors.ofDanger(context)
        : (isCredit
              ? AppColors.ofSuccess(context)
              : AppColors.ofTextSecondary(context));
    final Color bg = isDebt
        ? AppColors.dangerSoft
        : (isCredit
              ? AppColors.successSoft
              : AppColors.ofSurfaceSubtle(context));
    final Color border = isDebt
        ? AppColors.dangerBorder
        : (isCredit
              ? AppColors.successBorder
              : AppColors.ofBorder(context));

    final String label = isDebt
        ? '-${Fmt.money(net.abs())}'
        : (isCredit ? 'لك في ذمتنا +${Fmt.money(net)}' : 'مسدد');

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          title: const Text('تفاصيل الرصيد'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _balanceRow(
                dCtx,
                'رصيد الحساب (الإدارة)',
                ctx.manualBalance > 0
                    ? '+${Fmt.money(ctx.manualBalance)}'
                    : (ctx.manualBalance < 0
                          ? '-${Fmt.money(ctx.manualBalance.abs())}'
                          : '0'),
              ),
              const SizedBox(height: 8),
              _balanceRow(
                dCtx,
                'متبقي الفواتير غير المسددة',
                ctx.invoicesDebt > 0 ? '-${Fmt.money(ctx.invoicesDebt)}' : '0',
              ),
              const Divider(height: 20),
              _balanceRow(
                dCtx,
                'الصافي',
                isDebt
                    ? '-${Fmt.money(net.abs())} (عليه دين)'
                    : (isCredit
                          ? '+${Fmt.money(net)} (لك في ذمتنا)'
                          : 'مسدد'),
                valueColor: fg,
                isBold: true,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 165),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDebt
                  ? Icons.trending_down_rounded
                  : (isCredit
                        ? Icons.trending_up_rounded
                        : Icons.check_circle_outline_rounded),
              size: 14,
              color: fg,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _balanceRow(
    BuildContext context,
    String title,
    String value, {
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
            color: AppColors.ofTextSecondary(context),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: valueColor ?? AppColors.ofTextPrimary(context),
          ),
        ),
      ],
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
        : AppColors.ofInfo(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(
            hasTrip ? Icons.local_shipping_rounded : Icons.inventory_2_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasTrip
                  ? 'توجد رحلة اليوم (مخزون السيارة)'
                  : 'لا توجد رحلة — يُعرض المخزون العام',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
          ),
          StatusChip(
            label: hasTrip ? 'للموزع' : 'للإدارة',
            color: color,
            compact: true,
          ),
        ],
      ),
    );
  }
}

/// بطاقة منتج شبكية (أسلوب أمازون): صورة شفافة + اسم + وصف + سعر + زر إضافة للسلة
class _StoreProductGridCard extends StatelessWidget {
  const _StoreProductGridCard({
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selectedQty > 0
              ? AppColors.primary
              : AppColors.ofBorder(context).withValues(alpha: 0.8),
          width: selectedQty > 0 ? 1.5 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.ofSurfaceSubtle(context)
                    .withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(3),
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: onOpenFullScreen,
                    child: Center(
                      child: AppProductThumbnail(
                        imageUrl: row.imageUrl,
                        size: 160,
                        borderRadius: 10,
                        fit: BoxFit.contain,
                        transparent: true,
                      ),
                    ),
                  ),
                  if (row.hasDiscount)
                    PositionedDirectional(
                      top: 2,
                      start: 2,
                      child: _DiscountCornerBadge(percent: row.discountPercent),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            row.productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: AppColors.ofTextPrimary(context),
            ),
          ),
          if (row.description != null && row.description!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              row.description!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Fmt.money(row.effectivePrice),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    ),
                  ),
                  if (row.hasDiscount)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          Fmt.money(row.defaultPrice),
                          style: TextStyle(
                            fontSize: 10.5,
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.ofMuted(context),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.coralSoft,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '-${row.discountPercent}%',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.coralDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Text(
                'متوفر: ${row.quantity}',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ofSuccess(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _AddToOrderControl(
            qty: selectedQty,
            onAdd: onAdd,
            onRemove: onRemove,
            compact: true,
          ),
        ],
      ),
    );
  }
}

/// بطاقة منتج أفقية (أسلوب أمازون): صورة على الجانب + اسم + وصف + سعر + زر إضافة
class _StoreProductListCard extends StatelessWidget {
  const _StoreProductListCard({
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
    final desc = row.description;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selectedQty > 0
              ? AppColors.primary
              : AppColors.ofBorder(context).withValues(alpha: 0.8),
          width: selectedQty > 0 ? 1.5 : 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: onOpenFullScreen,
                child: AppProductThumbnail(
                  imageUrl: row.imageUrl,
                  size: 88,
                  borderRadius: 10,
                  fit: BoxFit.contain,
                  transparent: true,
                ),
              ),
              if (row.hasDiscount)
                PositionedDirectional(
                  top: 0,
                  start: 0,
                  child: _DiscountCornerBadge(percent: row.discountPercent),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.productName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                if (desc != null && desc.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          Fmt.money(row.effectivePrice),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                        if (row.hasDiscount)
                          Text(
                            Fmt.money(row.defaultPrice),
                            style: TextStyle(
                              fontSize: 11,
                              decoration: TextDecoration.lineThrough,
                              color: AppColors.ofMuted(context),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'متوفر: ${row.quantity}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ofSuccess(context),
                      ),
                    ),
                    const Spacer(),
                    _AddToOrderControl(
                      qty: selectedQty,
                      onAdd: onAdd,
                      onRemove: onRemove,
                      compact: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountCornerBadge extends StatelessWidget {
  const _DiscountCornerBadge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'تخفيض -$percent%',
      child: SizedBox(
        width: 34,
        height: 34,
        child: CustomPaint(
          painter: _StarburstPainter(color: const Color(0xFFF25400)),
          child: const Center(
            child: Icon(Icons.percent_rounded, size: 16, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _StarburstPainter extends CustomPainter {
  const _StarburstPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2;
    final innerR = outerR * 0.76;
    const points = 14;
    final path = Path();

    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = (i * math.pi) / points - math.pi / 2;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawShadow(path, Colors.black38, 2.5, true);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _StarburstPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AddToOrderControl extends StatelessWidget {
  const _AddToOrderControl({
    required this.qty,
    required this.onAdd,
    required this.onRemove,
    required this.compact,
  });

  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (qty == 0) {
      return SizedBox(
        height: 34,
        child: FilledButton.icon(
          onPressed: onAdd,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          icon: const Icon(Icons.add_shopping_cart_rounded, size: 15),
          label: const Text(
            'أضف للطلب',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            constraints: const BoxConstraints(),
            onPressed: onRemove,
            icon: Icon(
              Icons.remove_rounded,
              color: AppColors.ofDanger(context),
              size: 18,
            ),
          ),
          Text(
            '$qty',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ofTextPrimary(context),
            ),
          ),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            constraints: const BoxConstraints(),
            onPressed: onAdd,
            icon: const Icon(
              Icons.add_rounded,
              color: AppColors.primary,
              size: 18,
            ),
          ),
        ],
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
  late bool _useReal3d = _hasModel3d;

  bool get _hasModel3d => (widget.row.model3dUrl?.trim().isNotEmpty ?? false);

  void _change(int delta) {
    final next = _qty + delta;
    if (next < 0 || next > widget.row.quantity) return;
    setState(() => _qty = next);
    widget.onQtyChanged(delta);
  }

  @override
  Widget build(BuildContext context) {
    final imageSize = MediaQuery.of(context).size.width - 48;
    final desc = widget.row.description;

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
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: AppColors.ofTextPrimary(context),
                          size: 28,
                        ),
                      ),
                      const Spacer(),
                      if (_hasModel3d)
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: true,
                              icon: Icon(Icons.view_in_ar_rounded, size: 16),
                              label: Text(
                                '3D مجسم',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                            ButtonSegment(
                              value: false,
                              icon: Icon(
                                Icons.photo_library_outlined,
                                size: 16,
                              ),
                              label: Text(
                                'صور 3D',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                          selected: {_useReal3d},
                          onSelectionChanged: (v) =>
                              setState(() => _useReal3d = v.first),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: _useReal3d && _hasModel3d
                    ? ModelViewer(
                        src: widget.row.model3dUrl!.trim(),
                        alt: widget.row.productName,
                        ar: true,
                        autoRotate: true,
                        cameraControls: true,
                        backgroundColor: Colors.transparent,
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: InteractiveViewer(
                              minScale: 1.0,
                              maxScale: 5.0,
                              boundaryMargin: const EdgeInsets.all(64),
                              child: Center(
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
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.ofSurface(
                                  context,
                                ).withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'قرّب بأصبعيك لتكبير الصورة',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ofTextSecondary(context),
                                ),
                              ),
                            ),
                          ),
                        ],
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
                            if (desc != null && desc.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                desc,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.ofTextSecondary(context),
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'السعر: ${Fmt.money(widget.row.effectivePrice)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                                if (widget.row.hasDiscount)
                                  Text(
                                    Fmt.money(widget.row.defaultPrice),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      decoration: TextDecoration.lineThrough,
                                      color: Colors.white60,
                                    ),
                                  ),
                                Text(
                                  '· المتوفر: ${widget.row.quantity}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _AddToOrderControl(
                        qty: _qty,
                        onAdd: () => _change(1),
                        onRemove: () => _change(-1),
                        compact: false,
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
