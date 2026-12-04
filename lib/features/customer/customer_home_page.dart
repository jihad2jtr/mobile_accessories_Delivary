import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../shell/app_shell.dart';
import 'design/customer_design_system.dart';
import 'state/customer_cart_provider.dart';
import 'widgets/customer_product_card.dart';
import 'widgets/customer_product_detail_sheet.dart';

/// الصفحة الرئيسية للعميل (المتجر):
/// تجربة تسوق احترافية بمستوى المتاجر العالمية — بحث سريع، تصنيفات أفقية،
/// شبكة منتجات بعمودين بصور كبيرة على خلفية بيضاء، وعرض العروض والمنتجات الأكثر طلباً.
class CustomerHomePage extends ConsumerStatefulWidget {
  const CustomerHomePage({super.key});

  @override
  ConsumerState<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends ConsumerState<CustomerHomePage> {
  static final Set<String> _shownOfferIds = {};
  static const List<String> _preferredCategoryOrder = [
    'MB3',
    'بور',
    'حامل جوال',
    'ستاند',
  ];

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String? _selectedCategory;
  bool _isGrid = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkActiveOffer());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
        builder: (ctx) => _OfferPopupDialog(offer: offer),
      );
    } catch (_) {
      // تجاهل بصمت إذا لم يكن جدول العروض منشأً بعد
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(customerLineContextProvider);
    ref.invalidate(unreadNotificationsProvider);
    ref.invalidate(activeOfferProvider);
    await ref.read(customerLineContextProvider.future);
  }

  void _addProduct(VehicleStockRow row) {
    final added = ref.read(customerCartProvider.notifier).increment(row);
    if (!added && mounted) {
      AppFeedback.info(context, 'الكمية المتوفرة: ${row.quantity}');
    }
  }

  void _removeProduct(VehicleStockRow row) {
    ref.read(customerCartProvider.notifier).decrement(row.productId);
  }

  List<String> _extractCategories(List<VehicleStockRow> stock) {
    final rawSet = stock
        .map((e) => e.category?.trim() ?? '')
        .where((c) => c.isNotEmpty)
        .toSet();

    final ordered = <String>[];
    for (final preferred in _preferredCategoryOrder) {
      final match = rawSet.cast<String?>().firstWhere(
            (c) => c!.toLowerCase() == preferred.toLowerCase(),
            orElse: () => null,
          );
      if (match != null) {
        ordered.add(match);
        rawSet.remove(match);
      }
    }
    final remaining = rawSet.toList()..sort();
    ordered.addAll(remaining);
    return ordered;
  }

  List<VehicleStockRow> _computeMostOrdered(
    List<VehicleStockRow> stock,
    List<InvoiceRequest> requests,
  ) {
    if (stock.isEmpty || requests.isEmpty) return const [];
    final counts = <String, int>{};
    for (final req in requests) {
      for (final item in req.items) {
        counts[item.productId] = (counts[item.productId] ?? 0) + item.quantity;
      }
    }
    if (counts.isEmpty) return const [];

    final stockByProduct = {for (final row in stock) row.productId: row};
    final sortedIds = counts.keys.where(stockByProduct.containsKey).toList()
      ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));

    return sortedIds.take(8).map((id) => stockByProduct[id]!).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ctxAsync = ref.watch(customerLineContextProvider);
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final offer = ref.watch(activeOfferProvider).valueOrNull;
    final requests = ref.watch(invoiceRequestsProvider).valueOrNull ?? const [];
    final cart = ref.watch(customerCartProvider);

    final ctxVal = ctxAsync.valueOrNull;
    final cartSummary = ctxVal == null
        ? null
        : CustomerCartSummary.fromStock(cart, ctxVal.stock);

    return AppShell(
      titleWidget: CustomerStoreTitle(
        pageTitle: 'الجملاني للاتصالات',
        shopName: ctxVal?.shop?.name ?? ctxVal?.profile?.displayName,
      ),
      actions: [
        if (ctxVal != null) ...[
          CustomerHeaderBalanceBadge(ctx: ctxVal),
          const SizedBox(width: 8),
        ],
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: CustomerNotificationButton(
            unread: unread,
            onTap: () => context.push('/notifications'),
          ),
        ),
      ],
      body: ColoredBox(
        color: CustomerColors.canvas(context),
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: CustomerColors.brandOrange,
                onRefresh: _refresh,
                child: ctxAsync.when(
                  loading: () => CustomerStateView.loading(
                    message: 'جاري تحميل منتجات المتجر...',
                  ),
                  error: (e, _) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.65,
                        child: CustomerStateView.error(
                          message: describeError(e),
                          onRetry: _refresh,
                        ),
                      ),
                    ],
                  ),
                  data: (ctx) {
                    if (!ctx.hasShop) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.sizeOf(context).height * 0.65,
                            child: CustomerStateView.empty(
                              icon: Icons.storefront_outlined,
                              title: 'الحساب غير مرتبط بمحل بعد',
                              subtitle:
                                  'يرجى التواصل مع الإدارة لربط حسابك بالمحل لتتمكن من تصفح المنتجات والطلب.',
                              actionLabel: 'تحديث',
                              actionIcon: Icons.refresh_rounded,
                              onAction: _refresh,
                            ),
                          ),
                        ],
                      );
                    }

                    final categories = _extractCategories(ctx.stock);
                    final q = _query.trim().toLowerCase();
                    final filtered = ctx.stock.where((row) {
                      if (_selectedCategory != null &&
                          (row.category?.trim() ?? '') != _selectedCategory) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      final name = row.productName.toLowerCase();
                      final desc = (row.description ?? '').toLowerCase();
                      final sku = (row.sku ?? '').toLowerCase();
                      final barcode = (row.barcode ?? '').toLowerCase();
                      return name.contains(q) ||
                          desc.contains(q) ||
                          sku.contains(q) ||
                          barcode.contains(q);
                    }).toList();

                    final showDiscovery =
                        q.isEmpty && _selectedCategory == null;
                    final discounted = showDiscovery
                        ? ctx.stock.where((r) => r.hasDiscount).toList()
                        : const <VehicleStockRow>[];
                    final mostOrdered = showDiscovery
                        ? _computeMostOrdered(ctx.stock, requests)
                        : const <VehicleStockRow>[];

                    final textScale = MediaQuery.textScalerOf(context)
                        .scale(1.0)
                        .clamp(1.0, 1.45);
                    final cardExtent = 300.0 + (textScale - 1.0) * 68.0;

                    return CustomScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        // شريط البحث وتبديل طريقة العرض
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                            child: Row(
                              children: [
                                Expanded(
                                  child: CustomerSearchBar(
                                    controller: _searchCtrl,
                                    hintText: 'ابحث باسم المنتج أو الرمز...',
                                    onChanged: (v) =>
                                        setState(() => _query = v),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Material(
                                  color: CustomerColors.card(context),
                                  borderRadius: CustomerRadius.borderMd,
                                  child: InkWell(
                                    borderRadius: CustomerRadius.borderMd,
                                    onTap: () =>
                                        setState(() => _isGrid = !_isGrid),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        borderRadius: CustomerRadius.borderMd,
                                        border: Border.all(
                                          color: CustomerColors.border(context),
                                        ),
                                      ),
                                      child: Tooltip(
                                        message: _isGrid
                                            ? 'عرض كقائمة'
                                            : 'عرض كشبكة',
                                        child: Icon(
                                          _isGrid
                                              ? Icons.view_list_rounded
                                              : Icons.grid_view_rounded,
                                          color: CustomerColors.navyMid,
                                          size: 21,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // شريط التصنيفات الأفقي
                        if (categories.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: SizedBox(
                                height: 38,
                                child: ListView.separated(
                                  key: const Key('customer-category-list'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  itemCount: categories.length + 1,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, idx) {
                                    final isAll = idx == 0;
                                    final cat =
                                        isAll ? null : categories[idx - 1];
                                    final selected = _selectedCategory == cat;
                                    return _CategoryChip(
                                      label: isAll ? 'الكل' : cat!,
                                      selected: selected,
                                      onTap: () => setState(
                                        () => _selectedCategory = cat,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),

                        // بانر العرض الفعال (إن وجد في النظام)
                        if (showDiscovery && offer != null)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                              child: _StoreOfferBanner(
                                offer: offer,
                                onTap: () {
                                  if (offer.productId != null) {
                                    final match = ctx.stock
                                        .cast<VehicleStockRow?>()
                                        .firstWhere(
                                          (r) =>
                                              r!.productId == offer.productId,
                                          orElse: () => null,
                                        );
                                    if (match != null) {
                                      CustomerProductDetailPage.open(
                                        context,
                                        match,
                                      );
                                      return;
                                    }
                                  }
                                  showDialog<void>(
                                    context: context,
                                    builder: (_) =>
                                        _OfferPopupDialog(offer: offer),
                                  );
                                },
                              ),
                            ),
                          ),

                        // قسم الأكثر طلباً (بناءً على طلبات العميل السابقة المتوفرة)
                        if (mostOrdered.isNotEmpty) ...[
                          const SliverToBoxAdapter(
                            child: _SectionHeader(
                              title: 'الأكثر طلباً',
                              subtitle: 'منتجات طلبتها سابقاً ومتوفرة الآن',
                              icon: Icons.trending_up_rounded,
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 222,
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: mostOrdered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (_, i) {
                                  final row = mostOrdered[i];
                                  return CustomerFeaturedProductCard(
                                    row: row,
                                    selectedQty: cart[row.productId] ?? 0,
                                    tagLabel: 'مطلوب',
                                    onOpenDetails: () =>
                                        CustomerProductDetailPage.open(
                                      context,
                                      row,
                                    ),
                                    onAdd: () => _addProduct(row),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],

                        // قسم العروض والتخفيضات (فقط إن وُجدت منتجات مخفضة)
                        if (discounted.isNotEmpty) ...[
                          const SliverToBoxAdapter(
                            child: _SectionHeader(
                              title: 'عروض وتخفيضات',
                              subtitle: 'أسعار مخفضة لفترة محدودة',
                              icon: Icons.local_offer_outlined,
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 222,
                              child: ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                scrollDirection: Axis.horizontal,
                                itemCount: discounted.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (_, i) {
                                  final row = discounted[i];
                                  return CustomerFeaturedProductCard(
                                    row: row,
                                    selectedQty: cart[row.productId] ?? 0,
                                    tagLabel: '-${row.discountPercent}%',
                                    onOpenDetails: () =>
                                        CustomerProductDetailPage.open(
                                      context,
                                      row,
                                    ),
                                    onAdd: () => _addProduct(row),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],

                        // ترويسة شبكة المنتجات الرئيسية
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _selectedCategory ?? 'جميع المنتجات',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: CustomerText.h2(context),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '(${filtered.length})',
                                        style: CustomerText.caption(context)
                                            .copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                CustomerStatusBadge(
                                  label: ctx.isLineActive
                                      ? 'مخزون السيارة'
                                      : 'المخزن الرئيسي',
                                  icon: ctx.isLineActive
                                      ? Icons.local_shipping_outlined
                                      : Icons.warehouse_outlined,
                                  color: ctx.isLineActive
                                      ? CustomerColors.successColor(context)
                                      : CustomerColors.infoColor(context),
                                  backgroundColor: ctx.isLineActive
                                      ? CustomerColors.successBg(context)
                                      : CustomerColors.infoBg(context),
                                  compact: true,
                                ),
                              ],
                            ),
                          ),
                        ),

                        // المنتجات أو حالة الفراغ
                        if (filtered.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: CustomerStateView.empty(
                                icon: Icons.search_off_rounded,
                                title: 'لا توجد منتجات مطابقة',
                                subtitle: _query.isNotEmpty ||
                                        _selectedCategory != null
                                    ? 'جرّب تغيير كلمة البحث أو اختيار تصنيف آخر.'
                                    : 'لا تتوفر منتجات في المخزون حالياً.',
                                actionLabel:
                                    _query.isNotEmpty ||
                                            _selectedCategory != null
                                        ? 'عرض جميع المنتجات'
                                        : null,
                                onAction: () => setState(() {
                                  _query = '';
                                  _searchCtrl.clear();
                                  _selectedCategory = null;
                                }),
                              ),
                            ),
                          )
                        else if (_isGrid)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                mainAxisExtent: cardExtent,
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, i) {
                                  final row = filtered[i];
                                  return CustomerProductGridCard(
                                    row: row,
                                    selectedQty: cart[row.productId] ?? 0,
                                    onOpenDetails: () =>
                                        CustomerProductDetailPage.open(
                                      context,
                                      row,
                                    ),
                                    onAdd: () => _addProduct(row),
                                    onRemove: () => _removeProduct(row),
                                  );
                                },
                                childCount: filtered.length,
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                            sliver: SliverList.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                final row = filtered[i];
                                return CustomerProductListCard(
                                  row: row,
                                  selectedQty: cart[row.productId] ?? 0,
                                  onOpenDetails: () =>
                                      CustomerProductDetailPage.open(
                                    context,
                                    row,
                                  ),
                                  onAdd: () => _addProduct(row),
                                  onRemove: () => _removeProduct(row),
                                );
                              },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),

            // شريط مختصر للانتقال السريع للسلة عند إضافة منتجات
            if (cartSummary != null && !cartSummary.isEmpty)
              _QuickCartStrip(
                totalUnits: cartSummary.totalUnits,
                totalAmount: cartSummary.total,
                onOpenCart: () => context.go('/customer-cart'),
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? CustomerColors.brandOrange
          : CustomerColors.card(context),
      borderRadius: CustomerRadius.borderPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: CustomerRadius.borderPill,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: CustomerRadius.borderPill,
            border: Border.all(
              color: selected
                  ? CustomerColors.brandOrange
                  : CustomerColors.border(context),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: CustomerText.fontFamily,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? Colors.white
                  : CustomerColors.textSecondary(context),
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 10),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 18,
            decoration: BoxDecoration(
              color: CustomerColors.brandOrange,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Icon(icon, size: 17, color: CustomerColors.brandOrange),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: CustomerText.h2(context)),
                Text(subtitle, style: CustomerText.caption(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreOfferBanner extends StatelessWidget {
  const _StoreOfferBanner({required this.offer, required this.onTap});

  final AppOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CustomerCard(
      padding: const EdgeInsets.all(12),
      color: CustomerColors.navyMid,
      borderColor: CustomerColors.navyMid,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: CustomerColors.brandOrange,
                    borderRadius: CustomerRadius.borderSm,
                  ),
                  child: const Text(
                    'عرض خاص',
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  offer.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
                if (offer.description != null &&
                    offer.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    offer.description!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 11.5,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: CustomerRadius.borderMd,
            ),
            padding: const EdgeInsets.all(4),
            child: AppProductThumbnail(
              imageUrl: offer.imageUrl,
              size: 74,
              borderRadius: 8,
              fit: BoxFit.contain,
              transparent: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCartStrip extends StatelessWidget {
  const _QuickCartStrip({
    required this.totalUnits,
    required this.totalAmount,
    required this.onOpenCart,
  });

  final int totalUnits;
  final double totalAmount;
  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: CustomerColors.navy,
        border: Border(
          top: BorderSide(
            color: CustomerColors.border(context).withValues(alpha: 0.25),
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: CustomerColors.brandOrange,
              borderRadius: CustomerRadius.borderSm,
            ),
            child: Text(
              '$totalUnits',
              style: const TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'الإجمالي: ${Fmt.moneyWithCurrency(totalAmount)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onOpenCart,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: CustomerRadius.borderSm,
              ),
            ),
            icon: const Icon(Icons.shopping_cart_outlined, size: 16),
            label: const Text(
              'عرض السلة',
              style: TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfferPopupDialog extends StatelessWidget {
  const _OfferPopupDialog({required this.offer});

  final AppOffer offer;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: CustomerRadius.borderLg,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Container(
                color: Colors.white,
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: AppProductThumbnail(
                      imageUrl: offer.imageUrl,
                      size: 240,
                      borderRadius: 0,
                      fit: BoxFit.contain,
                      transparent: true,
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: 8,
                end: 8,
                child: Material(
                  color: CustomerColors.navy.withValues(alpha: 0.7),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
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
                      color: CustomerColors.brandOrange,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        offer.title,
                        style: CustomerText.h2(context),
                      ),
                    ),
                  ],
                ),
                if (offer.productName != null) ...[
                  const SizedBox(height: 8),
                  CustomerStatusBadge(
                    label: offer.productName!,
                    color: CustomerColors.primaryText(context),
                    backgroundColor: CustomerColors.primarySoft(context),
                    compact: true,
                  ),
                ],
                if (offer.description != null &&
                    offer.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    offer.description!,
                    style: CustomerText.body(context),
                  ),
                ],
                const SizedBox(height: 16),
                CustomerButton(
                  label: 'تصفح المنتجات',
                  isFullWidth: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
