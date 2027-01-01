import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_env.dart';
import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/currency_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/phone_brand_badge.dart';
import '../admin/customer_pages_settings_page.dart' show customerPageIconData;
import '../shell/app_shell.dart';
import 'design/customer_design_system.dart';
import 'state/customer_cart_provider.dart';
import 'state/customer_phone_cart_provider.dart';
import 'widgets/customer_product_card.dart';
import 'widgets/customer_product_detail_sheet.dart';

/// تبويبات المتجر الافتراضية (توافقية مع الإعدادات السابقة).
enum CustomerStoreTab { accessories, phones, allProducts, otherProducts }

/// الصفحة الرئيسية للعميل (المتجر):
/// تصميم مستوحى من أمازون العصري — تدرج برتقالي علوي يتلاشى بسلاسة،
/// شريط بحث أبيض دائري، شرائح تصنيفات أفقية، بطاقات عرض بارزة متعددة الصور، وشبكة منتجات بعمودين.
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

  static const String _seriesFilterLabel = 'سيريهات';

  static const Set<String> _otherProductCategories = {
    'كاميرا',
    'راوتر',
    'باور نت',
    'لاقظ نت',
    'لاقط نت',
    'كبل نت',
    'معدات نت',
    'معدات اخرى',
  };

  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';
  String? _selectedCategory;
  String? _selectedBrand;
  String? _activePageId;
  bool _isGrid = true;

  void _onSearchChanged(String v) {
    _searchDebounce?.cancel();
    if (v.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted && _query != v) {
        setState(() => _query = v);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkActiveOffer();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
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

  List<CustomerStorePage> _fallbackPages(CustomerPagesConfig cfg) => [
        if (cfg.showAllProducts)
          CustomerStorePage(
            id: 'legacy-all',
            slug: 'all_products',
            title: 'اكسسوارات',
            iconName: 'inventory_2',
            pageType: CustomerPageType.custom,
            excludedCategories: _otherProductCategories.toList(),
            allowUnlimitedOrder: true,
            sortOrder: 10,
          ),
        if (cfg.showOtherProducts)
          CustomerStorePage(
            id: 'legacy-other',
            slug: 'other_products',
            title: 'منتجات أخرى',
            iconName: 'devices_other',
            pageType: CustomerPageType.custom,
            categories: _otherProductCategories.toList(),
            allowUnlimitedOrder: true,
            sortOrder: 20,
          ),
        if (cfg.showAccessories)
          const CustomerStorePage(
            id: 'legacy-stock',
            slug: 'accessories',
            title: 'أكسسوارات',
            iconName: 'headphones',
            pageType: CustomerPageType.stock,
            allowUnlimitedOrder: false,
            sortOrder: 30,
          ),
        if (cfg.showPhones)
          const CustomerStorePage(
            id: 'legacy-phones',
            slug: 'phones',
            title: 'أسعار الجوالات',
            iconName: 'smartphone',
            pageType: CustomerPageType.phones,
            allowUnlimitedOrder: false,
            sortOrder: 40,
            isSystem: true,
          ),
      ];

  Future<void> _refresh() async {
    ref.invalidate(visibleCustomerStorePagesProvider);
    ref.invalidate(customerPagesConfigProvider);
    ref.invalidate(customerLineContextProvider);
    ref.invalidate(activePhonesProvider);
    ref.invalidate(activeProductsProvider);
    ref.invalidate(activeProductQuantityOffersProvider);
    ref.invalidate(activeInvoiceThresholdOffersProvider);
    ref.invalidate(usdSypRateProvider);
    ref.invalidate(defaultCurrencyProvider);
    ref.invalidate(sypRoundingStepProvider);
    ref.invalidate(orderControlsProvider);
    ref.invalidate(unreadNotificationsProvider);
    ref.invalidate(activeOfferProvider);
    await ref.read(customerLineContextProvider.future);
  }

  void _addProduct(VehicleStockRow row, {bool unlimited = false}) {
    final added = ref
        .read(customerCartProvider.notifier)
        .increment(row, unlimited: unlimited);
    if (!added && mounted) {
      AppFeedback.info(context, 'وصلت إلى الحد الأقصى المتاح للطلب حالياً');
    }
  }

  void _removeProduct(VehicleStockRow row) {
    ref.read(customerCartProvider.notifier).decrement(row.productId);
  }

  Future<void> _promptQuantity(
    VehicleStockRow row, {
    bool unlimited = false,
  }) async {
    final cart = ref.read(customerCartProvider);
    final isUnlimited = unlimited || cart.isUnlimited(row.productId);
    final entered = await showCustomerQuantityInputDialog(
      context,
      productName: row.productName,
      currentQuantity: cart.qtyOf(row.productId),
      maxQuantity: isUnlimited ? null : row.quantity,
    );
    if (entered == null || !mounted) return;
    final ok = ref
        .read(customerCartProvider.notifier)
        .setQuantity(row, entered, unlimited: isUnlimited);
    if (!ok && mounted) {
      AppFeedback.info(
        context,
        'الكمية المطلوبة تتجاوز المتاح حالياً (${row.quantity})',
      );
    }
  }

  List<String> _extractCategories(List<VehicleStockRow> stock) {
    final rawSet = stock
        .map((e) => e.category?.trim() ?? '')
        .where((c) => c.isNotEmpty)
        .toSet();

    final ordered = <String>[];
    if (stock.any((e) => e.isSeries)) {
      ordered.add(_seriesFilterLabel);
    }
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

  @override
  Widget build(BuildContext context) {
    final ctxAsync = ref.watch(customerLineContextProvider);
    final dynamicPagesAsync = ref.watch(visibleCustomerStorePagesProvider);
    final pagesCfgAsync = ref.watch(customerPagesConfigProvider);
    final pagesCfg = pagesCfgAsync.valueOrNull ?? const CustomerPagesConfig();
    final dynamicPages = dynamicPagesAsync.valueOrNull;
    final isInitialConfigLoading =
        dynamicPages == null &&
        dynamicPagesAsync.isLoading &&
        pagesCfgAsync.valueOrNull == null &&
        pagesCfgAsync.isLoading;

    final visiblePages = isInitialConfigLoading
        ? const <CustomerStorePage>[]
        : (dynamicPages != null && dynamicPages.isNotEmpty
            ? dynamicPages
            : _fallbackPages(pagesCfg));

    final CustomerStorePage? effectivePage = visiblePages.isEmpty
        ? null
        : visiblePages.firstWhere(
            (p) => p.id == _activePageId,
            orElse: () => visiblePages.first,
          );

    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final displayCurrency = ref.watch(customerCurrencyProvider);
    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;
    final activeOfferProductId =
        ref.watch(activeOfferProvider).valueOrNull?.productId;

    final needAllProducts = effectivePage?.isCustomCatalogPage ?? false;
    final allProductsAsync = needAllProducts
        ? ref.watch(activeProductsProvider)
        : const AsyncValue<List<Product>>.data([]);

    final ctxVal = ctxAsync.valueOrNull;

    return AppShell(
      showAppBar: false,
      body: ColoredBox(
        color: CustomerColors.canvas(context),
        child: Column(
          children: [
            Expanded(
              child: ctxAsync.when(
                loading: () => Column(
                  children: [
                    _AmazonHeroTopShell(
                      ctx: ctxVal,
                      unread: unread,
                      searchCtrl: _searchCtrl,
                      isGrid: _isGrid,
                      visiblePages: visiblePages,
                      activePage: effectivePage,
                      categories: const [],
                      selectedCategory: _selectedCategory,
                      onSearchChanged: (v) => setState(() => _query = v),
                      onToggleView: () => setState(() => _isGrid = !_isGrid),
                      onCategorySelected: (_) {},
                    ),
                    Expanded(
                      child: CustomerStateView.loading(
                        message: 'جاري تحميل منتجات المتجر...',
                      ),
                    ),
                  ],
                ),
                error: (e, _) => Column(
                  children: [
                    _AmazonHeroTopShell(
                      ctx: ctxVal,
                      unread: unread,
                      searchCtrl: _searchCtrl,
                      isGrid: _isGrid,
                      visiblePages: visiblePages,
                      activePage: effectivePage,
                      categories: const [],
                      selectedCategory: _selectedCategory,
                      onSearchChanged: (v) => setState(() => _query = v),
                      onToggleView: () => setState(() => _isGrid = !_isGrid),
                      onCategorySelected: (_) {},
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        color: CustomerColors.brandOrange,
                        onRefresh: _refresh,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            SizedBox(
                              height: MediaQuery.sizeOf(context).height * 0.55,
                              child: CustomerStateView.error(
                                message: describeError(e),
                                onRetry: _refresh,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                data: (ctx) {
                  if (isInitialConfigLoading) {
                    return Column(
                      children: [
                        _AmazonHeroTopShell(
                          ctx: ctx,
                          unread: unread,
                          searchCtrl: _searchCtrl,
                          isGrid: _isGrid,
                          visiblePages: const [],
                          activePage: null,
                          categories: const [],
                          selectedCategory: null,
                          onSearchChanged: (_) {},
                          onToggleView: () {},
                          onCategorySelected: (_) {},
                        ),
                        Expanded(
                          child: CustomerStateView.loading(
                            message: 'جاري تحميل منتجات المتجر...',
                          ),
                        ),
                      ],
                    );
                  }
                  if (effectivePage == null) {
                    return Column(
                      children: [
                        _AmazonHeroTopShell(
                          ctx: ctx,
                          unread: unread,
                          searchCtrl: _searchCtrl,
                          isGrid: _isGrid,
                          visiblePages: const [],
                          activePage: null,
                          categories: const [],
                          selectedCategory: null,
                          onSearchChanged: (_) {},
                          onToggleView: () {},
                          onCategorySelected: (_) {},
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: CustomerColors.brandOrange,
                            onRefresh: _refresh,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height:
                                      MediaQuery.sizeOf(context).height * 0.55,
                                  child: CustomerStateView.empty(
                                    icon: Icons.visibility_off_outlined,
                                    title: 'لا توجد صفحات متاحة حالياً',
                                    subtitle:
                                        'تم إخفاء جميع صفحات المتجر من قبل الإدارة مؤقتاً.',
                                    actionLabel: 'تحديث',
                                    actionIcon: Icons.refresh_rounded,
                                    onAction: _refresh,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final phonesAsync = effectivePage.isPhonesPage
                      ? ref.watch(activePhonesProvider)
                      : const AsyncValue<List<PhoneItem>>.data([]);
                  final phonesList =
                      phonesAsync.valueOrNull ?? const <PhoneItem>[];
                  final brands =
                      phonesList
                          .map((p) => p.brand.trim())
                          .where((b) => b.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();

                  if (effectivePage.isStockPage && !ctx.hasShop) {
                    return Column(
                      children: [
                        _AmazonHeroTopShell(
                          ctx: ctx,
                          unread: unread,
                          searchCtrl: _searchCtrl,
                          isGrid: _isGrid,
                          visiblePages: visiblePages,
                          activePage: effectivePage,
                          categories: const [],
                          selectedCategory: _selectedCategory,
                          onPageChanged: (page) => setState(() {
                            _activePageId = page.id;
                            _query = '';
                            _selectedCategory = null;
                            _searchCtrl.clear();
                          }),
                          onSearchChanged: _onSearchChanged,
                          onToggleView: () =>
                              setState(() => _isGrid = !_isGrid),
                          onCategorySelected: (_) {},
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: CustomerColors.brandOrange,
                            onRefresh: _refresh,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height:
                                      MediaQuery.sizeOf(context).height * 0.55,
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
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  final q = _query.trim().toLowerCase();

                  if (effectivePage.isPhonesPage) {
                    final filteredPhones = phonesList.where((p) {
                      if (_selectedBrand != null &&
                          p.brand.trim() != _selectedBrand) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return p.brand.toLowerCase().contains(q) ||
                          p.modelName.toLowerCase().contains(q) ||
                          p.ram.toLowerCase().contains(q) ||
                          p.storage.toLowerCase().contains(q);
                    }).toList();

                    return Column(
                      children: [
                        _AmazonHeroZone(
                          ctx: ctx,
                          unread: unread,
                          searchCtrl: _searchCtrl,
                          isGrid: _isGrid,
                          visiblePages: visiblePages,
                          activePage: effectivePage,
                          categories: brands,
                          selectedCategory: _selectedBrand,
                          onPageChanged: (page) => setState(() {
                            _activePageId = page.id;
                            _query = '';
                            _selectedCategory = null;
                            _searchCtrl.clear();
                          }),
                          onSearchChanged: _onSearchChanged,
                          onToggleView: () =>
                              setState(() => _isGrid = !_isGrid),
                          onCategorySelected: (b) =>
                              setState(() => _selectedBrand = b),
                        ),
                        Expanded(
                          child: _PhonesExcelTabBody(
                            phonesAsync: phonesAsync,
                            filteredPhones: filteredPhones,
                            selectedBrand: _selectedBrand,
                            query: _query,
                            onRefresh: _refresh,
                            onClearFilters: () => setState(() {
                              _query = '';
                              _searchCtrl.clear();
                              _selectedBrand = null;
                            }),
                          ),
                        ),
                      ],
                    );
                  }

                  final isCatalogPage = effectivePage.isCustomCatalogPage;
                  final isUnlimited =
                      isCatalogPage && effectivePage.allowUnlimitedOrder;
                  final sourceRows = isCatalogPage
                      ? (allProductsAsync.valueOrNull ?? const <Product>[])
                            .where(
                              (p) => effectivePage.matchesItem(
                                productId: p.id,
                                category: p.category,
                                isSeries: p.isSeries,
                              ),
                            )
                            .map(productToCatalogStockRow)
                            .toList()
                      : ctx.stock
                            .where(
                              (r) => effectivePage.matchesItem(
                                productId: r.productId,
                                category: r.category,
                                isSeries: r.isSeries,
                              ),
                            )
                            .toList();
                  final categories = _extractCategories(sourceRows);
                  final filtered = sourceRows.where((row) {
                    if (_selectedCategory == _seriesFilterLabel) {
                      if (!row.isSeries) return false;
                    } else if (_selectedCategory != null &&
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
                  }).toList()
                    ..sort((a, b) {
                      final aHasOffer = a.hasDiscount ||
                          (activeOfferProductId != null &&
                              a.productId == activeOfferProductId);
                      final bHasOffer = b.hasDiscount ||
                          (activeOfferProductId != null &&
                              b.productId == activeOfferProductId);
                      if (aHasOffer != bHasOffer) {
                        return aHasOffer ? -1 : 1;
                      }
                      final aDate = a.productCreatedAt ?? a.updatedAt;
                      final bDate = b.productCreatedAt ?? b.updatedAt;
                      if (aDate != null && bDate != null) {
                        final cmp = bDate.compareTo(aDate);
                        if (cmp != 0) return cmp;
                      } else if (aDate != null || bDate != null) {
                        return aDate != null ? -1 : 1;
                      }
                      return a.productName.compareTo(b.productName);
                    });

                  final textScale = MediaQuery.textScalerOf(
                    context,
                  ).scale(1.0).clamp(1.0, 1.45);
                  final cardExtent = 312.0 + (textScale - 1.0) * 68.0;

                  return Column(
                    children: [
                      // 1. القسم العلوي الثابت: الهيدر البرتقالي + البحث + التصنيفات
                      _AmazonHeroZone(
                        ctx: ctx,
                        unread: unread,
                        searchCtrl: _searchCtrl,
                        isGrid: _isGrid,
                        visiblePages: visiblePages,
                        activePage: effectivePage,
                        categories: categories,
                        selectedCategory: _selectedCategory,
                        onPageChanged: (page) => setState(() {
                          _activePageId = page.id;
                          _query = '';
                          _selectedCategory = null;
                          _searchCtrl.clear();
                        }),
                        onSearchChanged: _onSearchChanged,
                        onToggleView: () => setState(() => _isGrid = !_isGrid),
                        onCategorySelected: (cat) =>
                            setState(() => _selectedCategory = cat),
                      ),
                      Expanded(
                        child: isCatalogPage && allProductsAsync.isLoading
                            ? CustomerStateView.loading(
                                message: 'جاري تحميل ${effectivePage.title}...',
                              )
                            : isCatalogPage && allProductsAsync.hasError
                            ? CustomerStateView.error(
                                message: describeError(allProductsAsync.error!),
                                onRetry: _refresh,
                              )
                            : RefreshIndicator(
                                color: CustomerColors.brandOrange,
                                onRefresh: _refresh,
                                child: CustomScrollView(
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  slivers: [
                                    // 2. ترويسة شبكة المنتجات الرئيسية
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          16,
                                          14,
                                          10,
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      _selectedCategory ??
                                                          effectivePage.title,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: CustomerText.h2(
                                                        context,
                                                      ).copyWith(fontSize: 17),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '(${filtered.length})',
                                                    style:
                                                        CustomerText.caption(
                                                          context,
                                                        ).copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isUnlimited)
                                              CustomerStatusBadge(
                                                label: 'طلب بدون حدود',
                                                icon:
                                                    Icons.all_inclusive_rounded,
                                                color:
                                                    CustomerColors.brandOrange,
                                                backgroundColor: CustomerColors
                                                    .brandOrange
                                                    .withValues(alpha: 0.12),
                                                compact: true,
                                              )
                                            else
                                              CustomerStatusBadge(
                                                label: ctx.isLineActive
                                                    ? 'مخزون السيارة'
                                                    : 'المخزن الرئيسي',
                                                icon: ctx.isLineActive
                                                    ? Icons
                                                          .local_shipping_outlined
                                                    : Icons.warehouse_outlined,
                                                color: ctx.isLineActive
                                                    ? CustomerColors.successColor(
                                                        context,
                                                      )
                                                    : CustomerColors.infoColor(
                                                        context,
                                                      ),
                                                backgroundColor:
                                                    ctx.isLineActive
                                                    ? CustomerColors.successBg(
                                                        context,
                                                      )
                                                    : CustomerColors.infoBg(
                                                        context,
                                                      ),
                                                compact: true,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),

                                    // 4. شبكة المنتجات (عمودان) أو القائمة
                                    if (filtered.isEmpty)
                                      SliverToBoxAdapter(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 28,
                                          ),
                                          child: CustomerStateView.empty(
                                            icon: Icons.search_off_rounded,
                                            title: 'لا توجد منتجات مطابقة',
                                            subtitle:
                                                _query.isNotEmpty ||
                                                    _selectedCategory != null
                                                ? 'جرّب تغيير كلمة البحث أو اختيار تصنيف آخر.'
                                                : 'لا تتوفر منتجات في هذه الصفحة حالياً.',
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
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          0,
                                          14,
                                          24,
                                        ),
                                        sliver: SliverGrid(
                                          gridDelegate:
                                              SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: 2,
                                                crossAxisSpacing: 10,
                                                mainAxisSpacing: 12,
                                                mainAxisExtent: cardExtent,
                                              ),
                                          delegate: SliverChildBuilderDelegate((
                                            context,
                                            i,
                                          ) {
                                            final row = filtered[i];
                                            return RepaintBoundary(
                                              child: Consumer(
                                                builder: (context, cardRef, _) {
                                                  final selectedQty = cardRef.watch(
                                                    customerCartProvider.select(
                                                      (c) => c.qtyOf(row.productId),
                                                    ),
                                                  );
                                                  return CustomerProductGridCard(
                                                    row: row,
                                                    selectedQty: selectedQty,
                                                    unlimited: isUnlimited,
                                                    currency: displayCurrency,
                                                    usdSypRate: usdSypRate,
                                                    onOpenDetails: () =>
                                                        CustomerProductDetailPage.open(
                                                          context,
                                                          row,
                                                          unlimited: isUnlimited,
                                                        ),
                                                    onAdd: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _addProduct(
                                                            row,
                                                            unlimited: isUnlimited,
                                                          ),
                                                    onRemove: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _removeProduct(row),
                                                    onQuantityTap: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _promptQuantity(
                                                            row,
                                                            unlimited: isUnlimited,
                                                          ),
                                                  );
                                                },
                                              ),
                                            );
                                          }, childCount: filtered.length),
                                        ),
                                      )
                                    else
                                      SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          0,
                                          14,
                                          24,
                                        ),
                                        sliver: SliverList.separated(
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(height: 10),
                                          itemBuilder: (context, i) {
                                            final row = filtered[i];
                                            return RepaintBoundary(
                                              child: Consumer(
                                                builder: (context, cardRef, _) {
                                                  final selectedQty = cardRef.watch(
                                                    customerCartProvider.select(
                                                      (c) => c.qtyOf(row.productId),
                                                    ),
                                                  );
                                                  return CustomerProductListCard(
                                                    row: row,
                                                    selectedQty: selectedQty,
                                                    unlimited: isUnlimited,
                                                    currency: displayCurrency,
                                                    usdSypRate: usdSypRate,
                                                    onOpenDetails: () =>
                                                        CustomerProductDetailPage.open(
                                                          context,
                                                          row,
                                                          unlimited: isUnlimited,
                                                        ),
                                                    onAdd: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _addProduct(
                                                            row,
                                                            unlimited: isUnlimited,
                                                          ),
                                                    onRemove: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _removeProduct(row),
                                                    onQuantityTap: () => row.isSeries
                                                        ? CustomerProductDetailPage.open(
                                                            context,
                                                            row,
                                                            unlimited: isUnlimited,
                                                          )
                                                        : _promptQuantity(
                                                            row,
                                                            unlimited: isUnlimited,
                                                          ),
                                                  );
                                                },
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // شريط مختصر للانتقال السريع للسلة عند إضافة منتجات (يستمع فقط لملخص السلة)
            _QuickCartStrip(onOpenCart: () => context.go('/customer-cart')),
          ],
        ),
      ),
    );
  }
}

/// المنطقة العلوية البرتقالية المتدرجة (هوية أمازون) مع الشعار والبحث والتصنيفات.
class _AmazonHeroZone extends StatelessWidget {
  const _AmazonHeroZone({
    required this.ctx,
    required this.unread,
    required this.searchCtrl,
    required this.isGrid,
    required this.categories,
    required this.selectedCategory,
    required this.onSearchChanged,
    required this.onToggleView,
    required this.onCategorySelected,
    this.visiblePages = const [],
    this.activePage,
    this.onPageChanged,
  });

  final CustomerLineContext ctx;
  final int unread;
  final TextEditingController searchCtrl;
  final bool isGrid;
  final List<String> categories;
  final String? selectedCategory;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onToggleView;
  final ValueChanged<String?> onCategorySelected;
  final List<CustomerStorePage> visiblePages;
  final CustomerStorePage? activePage;
  final ValueChanged<CustomerStorePage>? onPageChanged;

  @override
  Widget build(BuildContext context) {
    final canvasCol = CustomerColors.canvas(context);
    final isDark = CustomerColors.isDark(context);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF9A3412), const Color(0xFF431407), canvasCol]
              : [const Color(0xFFF97316), const Color(0xFFFB923C), canvasCol],
          stops: const [0.0, 0.72, 1.0],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AmazonHeroTopShell(
            ctx: ctx,
            unread: unread,
            searchCtrl: searchCtrl,
            isGrid: isGrid,
            visiblePages: visiblePages,
            activePage: activePage,
            onPageChanged: onPageChanged,
            categories: categories,
            selectedCategory: selectedCategory,
            onSearchChanged: onSearchChanged,
            onToggleView: onToggleView,
            onCategorySelected: onCategorySelected,
            transparentBackground: true,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _AmazonHeroTopShell extends ConsumerWidget {
  const _AmazonHeroTopShell({
    required this.ctx,
    required this.unread,
    required this.searchCtrl,
    required this.isGrid,
    required this.categories,
    required this.selectedCategory,
    required this.onSearchChanged,
    required this.onToggleView,
    required this.onCategorySelected,
    this.visiblePages = const [],
    this.activePage,
    this.onPageChanged,
    this.transparentBackground = false,
  });

  final CustomerLineContext? ctx;
  final int unread;
  final TextEditingController searchCtrl;
  final bool isGrid;
  final List<String> categories;
  final String? selectedCategory;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onToggleView;
  final ValueChanged<String?> onCategorySelected;
  final List<CustomerStorePage> visiblePages;
  final CustomerStorePage? activePage;
  final ValueChanged<CustomerStorePage>? onPageChanged;
  final bool transparentBackground;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayCurrency = ref.watch(customerCurrencyProvider);
    final isPhones = activePage?.isPhonesPage ?? false;
    final isDark = CustomerColors.isDark(context);
    return Container(
      decoration: transparentBackground
          ? null
          : BoxDecoration(
              color: isDark ? CustomerColors.navyMid : CustomerColors.brandOrange,
            ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // صف الشعار واسم المتجر والرصيد والإشعارات
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: CustomerRadius.borderSm,
                    onTap: () => openAppDropdownMenu(context, '/customer-home'),
                    child: Tooltip(
                      message: 'فتح القائمة الجانبية',
                      child: Container(
                        width: 34,
                        height: 34,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: CustomerRadius.borderSm,
                        ),
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'الجملاني للاتصالات',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                        if (ctx?.shop?.name != null &&
                            ctx!.shop!.name.trim().isNotEmpty)
                          Text(
                            ctx!.shop!.name.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: CustomerText.fontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.90),
                              height: 1.2,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (ctx != null) ...[
                    _HeaderWhiteBalancePill(ctx: ctx!),
                    const SizedBox(width: 6),
                  ],
                  _HeaderCurrencyTogglePill(
                    currency: displayCurrency,
                    onTap: () =>
                        ref.read(customerCurrencyProvider.notifier).toggle(),
                  ),
                  const SizedBox(width: 6),
                  _HeaderWhiteNotificationBtn(
                    unread: unread,
                    onTap: () => context.push('/notifications'),
                  ),
                ],
              ),
            ),

            // شريط البحث + قائمة صغيرة لاختيار نوع الإكسسوار / الماركة
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: CustomerSearchBar(
                      controller: searchCtrl,
                      hintText: isPhones
                          ? 'ابحث عن جوال...'
                          : 'ابحث في ${activePage?.title ?? 'المتجر'}...',
                      onChanged: onSearchChanged,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!isPhones) ...[
                            IconButton(
                              tooltip: 'فحص الضمان بالباركود',
                              onPressed: () => context.go('/warranty-check'),
                              icon: Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 20,
                                color: CustomerColors.textSecondary(context),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                            IconButton(
                              tooltip: isGrid ? 'عرض كقائمة' : 'عرض كشبكة',
                              onPressed: onToggleView,
                              icon: Icon(
                                isGrid
                                    ? Icons.view_list_rounded
                                    : Icons.grid_view_rounded,
                                size: 20,
                                color: CustomerColors.textSecondary(context),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                              padding: EdgeInsets.zero,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (categories.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    _CategoryFilterDropdown(
                      categories: categories,
                      selectedCategory: selectedCategory,
                      onCategorySelected: onCategorySelected,
                    ),
                  ],
                ],
              ),
            ),

            // أزرار التبديل بين الصفحات الظاهرة للعميل
            if (onPageChanged != null && visiblePages.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                child: _CustomerSectionTabs(
                  visiblePages: visiblePages,
                  activePage: activePage ?? visiblePages.first,
                  onPageChanged: onPageChanged!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderWhiteBalancePill extends StatelessWidget {
  const _HeaderWhiteBalancePill({required this.ctx});

  final CustomerLineContext ctx;

  @override
  Widget build(BuildContext context) {
    final net = ctx.netBalance;
    final isDebt = net < 0;
    final isCredit = net > 0;
    final String label = isDebt
        ? '-${Fmt.money(net.abs())}'
        : (isCredit ? '+${Fmt.money(net)}' : 'مسدد');
    final Color fg = isDebt
        ? CustomerColors.danger
        : (isCredit ? CustomerColors.success : CustomerColors.navy);

    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: CustomerRadius.borderPill,
      child: InkWell(
        borderRadius: CustomerRadius.borderPill,
        onTap: () {
          showDialog<void>(
            context: context,
            builder: (dCtx) => AlertDialog(
              title: const Text('تفاصيل الرصيد'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CustomerColors.surfaceSubtle(dCtx),
                      borderRadius: CustomerRadius.borderMd,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'الرصيد الحالي',
                          style: CustomerText.body(
                            dCtx,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          isDebt
                              ? '-${Fmt.money(net.abs())} (عليه دين)'
                              : (isCredit
                                    ? '+${Fmt.money(net)} (لك في ذمتنا)'
                                    : 'مسدد'),
                          style: TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isDebt
                                ? CustomerColors.dangerColor(dCtx)
                                : (isCredit
                                    ? CustomerColors.successColor(dCtx)
                                    : CustomerColors.textPrimary(dCtx)),
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'يُضاف المتبقي من أي فاتورة غير مسددة تلقائياً إلى الرصيد، ويمكن للإدارة تعديله أو تصفيره.',
                    style: CustomerText.caption(dCtx).copyWith(height: 1.55),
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
          );
        },
        child: Container(
          constraints: const BoxConstraints(maxWidth: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined, size: 14, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderWhiteNotificationBtn extends StatelessWidget {
  const _HeaderWhiteNotificationBtn({
    required this.unread,
    required this.onTap,
  });

  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white.withValues(alpha: 0.22),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 36,
              height: 36,
              child: Icon(
                Icons.notifications_outlined,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
        if (unread > 0)
          PositionedDirectional(
            top: -3,
            end: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: CustomerColors.navy,
                borderRadius: CustomerRadius.borderPill,
                border: Border.all(color: Colors.white, width: 1.4),
              ),
              alignment: Alignment.center,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _QuickCartStrip extends ConsumerWidget {
  const _QuickCartStrip({required this.onOpenCart});

  final VoidCallback onOpenCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(customerCartSummaryProvider);
    if (summary == null || summary.isEmpty) return const SizedBox.shrink();
    final totalUnits = summary.totalUnits;
    final totalAmount = summary.total;
    final displayCurrency = ref.watch(customerCurrencyProvider);
    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'الإجمالي: ${Fmt.moneyInCurrency(totalAmount, currency: displayCurrency, usdSypRate: usdSypRate)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontFeatures: AppTypography.tabularFigures,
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
      shape: RoundedRectangleBorder(borderRadius: CustomerRadius.borderLg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Container(
                color: CustomerColors.imageWell(context),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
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
                  color: CustomerColors.navy.withValues(alpha: 0.72),
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 18,
                    ),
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
                      child: Text(offer.title, style: CustomerText.h2(context)),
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
                  Text(offer.description!, style: CustomerText.body(context)),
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

/// قائمة صغيرة بجانب شريط البحث لاختيار نوع الإكسسوار أو الماركة.
class _CategoryFilterDropdown extends StatelessWidget {
  const _CategoryFilterDropdown({
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
  });

  final List<String> categories;
  final String? selectedCategory;
  final ValueChanged<String?> onCategorySelected;

  static const String _allSentinel = '__ALL__';

  @override
  Widget build(BuildContext context) {
    final currentLabel = selectedCategory ?? 'الكل';

    return PopupMenuButton<String>(
      key: const Key('customer-category-menu'),
      tooltip: 'تصفية حسب النوع',
      initialValue: selectedCategory ?? _allSentinel,
      onSelected: (value) {
        onCategorySelected(value == _allSentinel ? null : value);
      },
      offset: const Offset(0, 46),
      shape: RoundedRectangleBorder(borderRadius: CustomerRadius.borderMd),
      color: CustomerColors.card(context),
      itemBuilder: (ctx) => [
        _buildItem(
          ctx,
          value: _allSentinel,
          label: 'الكل',
          selected: selectedCategory == null,
        ),
        for (final cat in categories)
          _buildItem(
            ctx,
            value: cat,
            label: cat,
            selected: selectedCategory == cat,
          ),
      ],
      child: Container(
        height: 44,
        constraints: const BoxConstraints(maxWidth: 122),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: CustomerColors.card(context),
          borderRadius: CustomerRadius.borderPill,
          border: Border.all(color: CustomerColors.border(context), width: 0.9),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.tune_rounded,
              size: 15,
              color: CustomerColors.brandOrange,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                currentLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CustomerColors.textPrimary(context),
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: CustomerColors.textSecondary(context),
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildItem(
    BuildContext context, {
    required String value,
    required String label,
    required bool selected,
  }) {
    return PopupMenuItem<String>(
      value: value,
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? CustomerColors.brandOrange
                    : CustomerColors.textPrimary(context),
              ),
            ),
          ),
          if (selected)
            const Icon(
              Icons.check_rounded,
              size: 16,
              color: CustomerColors.brandOrange,
            ),
        ],
      ),
    );
  }
}

/// شريط التبديل الديناميكي بين صفحات متجر العميل.
class _CustomerSectionTabs extends StatelessWidget {
  const _CustomerSectionTabs({
    required this.visiblePages,
    required this.activePage,
    required this.onPageChanged,
  });

  final List<CustomerStorePage> visiblePages;
  final CustomerStorePage activePage;
  final ValueChanged<CustomerStorePage> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final useScrollable = visiblePages.length > 4;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.16),
        borderRadius: CustomerRadius.borderPill,
      ),
      child: useScrollable
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < visiblePages.length; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    _SectionTabButton(
                      icon: customerPageIconData(visiblePages[i].iconName),
                      label: visiblePages[i].title,
                      selected: activePage.id == visiblePages[i].id,
                      scrollable: true,
                      onTap: () => onPageChanged(visiblePages[i]),
                    ),
                  ],
                ],
              ),
            )
          : Row(
              children: [
                for (var i = 0; i < visiblePages.length; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: _SectionTabButton(
                      icon: customerPageIconData(visiblePages[i].iconName),
                      label: visiblePages[i].title,
                      selected: activePage.id == visiblePages[i].id,
                      onTap: () => onPageChanged(visiblePages[i]),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _SectionTabButton extends StatelessWidget {
  const _SectionTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.scrollable = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final labelWidget = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: CustomerText.fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: selected ? CustomerColors.navy : Colors.white,
      ),
    );

    return Material(
      color: selected ? Colors.white : Colors.transparent,
      borderRadius: CustomerRadius.borderPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: CustomerRadius.borderPill,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 7),
          child: Row(
            mainAxisSize: scrollable ? MainAxisSize.min : MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? CustomerColors.navy : Colors.white,
              ),
              const SizedBox(width: 4),
              if (scrollable) labelWidget else Flexible(child: labelWidget),
            ],
          ),
        ),
      ),
    );
  }
}

/// تبويب الجوالات للعميل: يعرض قائمة مصغرة شبيهة بجدول الإكسيل
/// (الماركة - اسم الجوال - الرام - الذاكرة - السعر).
class _PhonesExcelTabBody extends ConsumerWidget {
  const _PhonesExcelTabBody({
    required this.phonesAsync,
    required this.filteredPhones,
    required this.selectedBrand,
    required this.query,
    required this.onRefresh,
    required this.onClearFilters,
  });

  final AsyncValue<List<PhoneItem>> phonesAsync;
  final List<PhoneItem> filteredPhones;
  final String? selectedBrand;
  final String query;
  final Future<void> Function() onRefresh;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blockPhones = ref.watch(currentProfileProvider)?.blockPhones ?? false;
    final blockOrders = ref.watch(currentProfileProvider)?.blockOrders ?? false;
    final orderControls = ref.watch(orderControlsProvider).valueOrNull ??
        (allowPhoneOrders: true, allowAccessoryOrders: true);
    final canOrderPhones =
        orderControls.allowPhoneOrders && !blockOrders && !blockPhones;
    final phoneCart = ref.watch(customerPhoneCartProvider);
    final displayCurrency = ref.watch(customerCurrencyProvider);
    if (blockPhones) {
      return RefreshIndicator(
        color: CustomerColors.brandOrange,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: CustomerStateView.empty(
                icon: Icons.smartphone_outlined,
                title: 'غير متوفر حالياً',
                subtitle: 'لا تتوفر جوالات للعرض حالياً.',
              ),
            ),
          ],
        ),
      );
    }

    final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;
    return phonesAsync.when(
      loading: () =>
          CustomerStateView.loading(message: 'جاري تحميل قائمة الجوالات...'),
      error: (e, _) => RefreshIndicator(
        color: CustomerColors.brandOrange,
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.55,
              child: CustomerStateView.error(
                message: describeError(e),
                onRetry: onRefresh,
              ),
            ),
          ],
        ),
      ),
      data: (allPhones) {
        if (filteredPhones.isEmpty) {
          return RefreshIndicator(
            color: CustomerColors.brandOrange,
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: CustomerStateView.empty(
                    icon: Icons.smartphone_outlined,
                    title: allPhones.isEmpty
                        ? 'غير متوفر حالياً'
                        : 'لا توجد جوالات مطابقة',
                    subtitle: query.isNotEmpty || selectedBrand != null
                        ? 'جرّب تغيير كلمة البحث أو اختيار ماركة أخرى.'
                        : 'لا تتوفر جوالات للعرض حالياً.',
                    actionLabel: (query.isNotEmpty || selectedBrand != null)
                        ? 'عرض جميع الجوالات'
                        : null,
                    onAction: onClearFilters,
                  ),
                ),
              ],
            ),
          );
        }

        final borderColor = CustomerColors.border(context);
        final cardColor = CustomerColors.card(context);
        final subtleColor = CustomerColors.surfaceSubtle(context);
        final headerBg = CustomerColors.navy;

        // حساب أحدث تاريخ تحديث للنشرة
        DateTime? latestUpdate;
        for (final p in allPhones) {
          final dt = p.updatedAt ?? p.createdAt;
          if (dt != null &&
              (latestUpdate == null || dt.isAfter(latestUpdate))) {
            latestUpdate = dt;
          }
        }

        // تجميع الجوالات حسب الماركة في مجموعات مرتبة تحت بعضها
        final grouped = <String, List<PhoneItem>>{};
        for (final p in filteredPhones) {
          final brandKey = p.brand.trim().isEmpty ? 'أخرى' : p.brand.trim();
          grouped.putIfAbsent(brandKey, () => []).add(p);
        }
        final brandNames = grouped.keys.toList()..sort();
        final phoneCartTotal = phoneCart.computeTotal(allPhones);

        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                color: CustomerColors.brandOrange,
                onRefresh: onRefresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  children: [
                    if (!orderControls.allowPhoneOrders)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: CustomerColors.warningBg(context),
                          borderRadius: CustomerRadius.borderMd,
                          border: Border.all(
                            color: CustomerColors.warningColor(context)
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.pause_circle_outline_rounded,
                              size: 20,
                              color: CustomerColors.warningColor(context),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'طلب الجوالات متوقف مؤقتاً من الإدارة — يمكنك تصفح النشرة والأسعار فقط حالياً.',
                                style: TextStyle(
                                  fontFamily: CustomerText.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: CustomerColors.textPrimary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selectedBrand ?? 'قائمة الجوالات',
                                style: CustomerText.h2(
                                  context,
                                ).copyWith(fontSize: 16),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '(${filteredPhones.length})',
                                style: CustomerText.caption(
                                  context,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          if (latestUpdate != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: CustomerColors.primarySoft(context),
                                borderRadius: CustomerRadius.borderPill,
                                border: Border.all(
                                  color: CustomerColors.brandOrange.withValues(
                                    alpha: 0.28,
                                  ),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                'آخر تحديث للنشرة بتاريخ ${Fmt.date(latestUpdate)}',
                                style: TextStyle(
                                  fontFamily: CustomerText.fontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: CustomerColors.primaryText(context),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    for (var g = 0; g < brandNames.length; g++) ...[
                      if (g > 0) const SizedBox(height: 14),
                      _BrandGroupHeader(
                        brand: brandNames[g],
                        count: grouped[brandNames[g]]!.length,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: CustomerRadius.borderMd,
                          border: Border.all(color: borderColor, width: 0.9),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Table(
                          defaultVerticalAlignment:
                              TableCellVerticalAlignment.middle,
                          border: TableBorder.symmetric(
                            inside: BorderSide(color: borderColor, width: 0.7),
                          ),
                          columnWidths: canOrderPhones
                              ? const {
                                  0: FlexColumnWidth(2.1),
                                  1: FlexColumnWidth(0.9),
                                  2: FlexColumnWidth(0.95),
                                  3: FlexColumnWidth(1.25),
                                  4: FlexColumnWidth(1.15),
                                }
                              : const {
                                  0: FlexColumnWidth(2.4),
                                  1: FlexColumnWidth(1.0),
                                  2: FlexColumnWidth(1.1),
                                  3: FlexColumnWidth(1.4),
                                },
                          children: [
                            TableRow(
                              decoration: BoxDecoration(color: headerBg),
                              children: [
                                const _ExcelHeaderCell('اسم الجوال'),
                                const _ExcelHeaderCell('الرام'),
                                const _ExcelHeaderCell('الذاكرة'),
                                const _ExcelHeaderCell('السعر'),
                                if (canOrderPhones)
                                  const _ExcelHeaderCell('طلب'),
                              ],
                            ),
                            for (var i = 0;
                                i < grouped[brandNames[g]]!.length;
                                i++)
                              TableRow(
                                decoration: BoxDecoration(
                                  color: i.isEven ? cardColor : subtleColor,
                                ),
                                children: [
                                  _ExcelBodyCell(
                                    grouped[brandNames[g]]![i].modelName,
                                    bold: true,
                                  ),
                                  _ExcelBodyCell(
                                    grouped[brandNames[g]]![i].ram,
                                    center: true,
                                  ),
                                  _ExcelBodyCell(
                                    grouped[brandNames[g]]![i].storage,
                                    center: true,
                                  ),
                                  _ExcelPriceCell(
                                    usdPrice: grouped[brandNames[g]]![i].price,
                                    usdSypRate: usdSypRate,
                                  ),
                                  if (canOrderPhones)
                                    _ExcelPhoneOrderCell(
                                      phone: grouped[brandNames[g]]![i],
                                      quantity: phoneCart.qtyOf(
                                        grouped[brandNames[g]]![i].id,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (canOrderPhones && !phoneCart.isEmpty)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  color: CustomerColors.card(context),
                  border: Border(
                    top: BorderSide(color: CustomerColors.border(context)),
                  ),
                  boxShadow: CustomerShadows.card(context),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: CustomerColors.primarySoft(context),
                        borderRadius: CustomerRadius.borderSm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.smartphone_rounded,
                            size: 16,
                            color: CustomerColors.brandOrange,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${phoneCart.totalUnits} جهاز',
                            style: TextStyle(
                              fontFamily: CustomerText.fontFamily,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: CustomerColors.primaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'فاتورة جوالات منفصلة',
                            style: CustomerText.caption(context),
                          ),
                          Text(
                            Fmt.moneyInCurrency(
                              phoneCartTotal,
                              currency: displayCurrency,
                              usdSypRate: usdSypRate,
                            ),
                            style: CustomerText.price(context, size: 15),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        backgroundColor: CustomerColors.card(context),
                        shape: const RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(22)),
                        ),
                        builder: (_) => _PhoneOrderCheckoutSheet(
                          allPhones: allPhones,
                        ),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: const Text('مراجعة وإرسال'),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BrandGroupHeader extends StatelessWidget {
  const _BrandGroupHeader({required this.brand, required this.count});

  final String brand;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Center(child: PhoneBrandWideLogo(brand: brand)),
    );
  }
}

class _ExcelHeaderCell extends StatelessWidget {
  const _ExcelHeaderCell(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: CustomerText.fontFamily,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _ExcelBodyCell extends StatelessWidget {
  const _ExcelBodyCell(this.text, {this.bold = false, this.center = false});

  final String text;
  final bool bold;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
      child: Text(
        text,
        textAlign: center ? TextAlign.center : TextAlign.start,
        style: TextStyle(
          fontFamily: CustomerText.fontFamily,
          fontSize: 11.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: CustomerColors.textPrimary(context),
        ),
      ),
    );
  }
}

class _ExcelPriceCell extends ConsumerWidget {
  const _ExcelPriceCell({required this.usdPrice, required this.usdSypRate});

  final double usdPrice;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(customerCurrencyProvider);
    final sypText = (usdSypRate != null && usdSypRate! > 0)
        ? Fmt.moneySyp(usdPrice, usdSypRate)
        : '';
    final usdText = '${Fmt.formatClean(usdPrice)} ${AppEnv.currency}';
    final primaryText =
        (currency.isSyp && sypText.isNotEmpty) ? sypText : usdText;
    final secondaryText =
        (currency.isSyp && sypText.isNotEmpty) ? usdText : sypText;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            primaryText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: CustomerText.fontFamily,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: CustomerColors.successColor(context),
            ),
          ),
          if (secondaryText.isNotEmpty) ...[
            const SizedBox(height: 1),
            Text(
              secondaryText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: CustomerColors.textSecondary(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// خلية طلب جوال منفصلة داخل جدول أسعار الجوالات.
class _ExcelPhoneOrderCell extends ConsumerWidget {
  const _ExcelPhoneOrderCell({
    required this.phone,
    required this.quantity,
  });

  final PhoneItem phone;
  final int quantity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(customerPhoneCartProvider.notifier);
    if (quantity <= 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: InkWell(
              onTap: () => notifier.increment(phone.id),
              borderRadius: CustomerRadius.borderSm,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  color: CustomerColors.brandOrange,
                  borderRadius: CustomerRadius.borderSm,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 13, color: Colors.white),
                    SizedBox(width: 2),
                    Text(
                      'طلب',
                      style: TextStyle(
                        fontFamily: CustomerText.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => notifier.decrement(phone.id),
                borderRadius: CustomerRadius.borderSm,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: CustomerColors.surfaceSubtle(context),
                    borderRadius: CustomerRadius.borderSm,
                    border: Border.all(color: CustomerColors.border(context)),
                  ),
                  child: Icon(
                    quantity == 1
                        ? Icons.delete_outline_rounded
                        : Icons.remove_rounded,
                    size: 13,
                    color: quantity == 1
                        ? CustomerColors.dangerColor(context)
                        : CustomerColors.textPrimary(context),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  '$quantity',
                  style: TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: CustomerColors.textPrimary(context),
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
              InkWell(
                onTap: () => notifier.increment(phone.id),
                borderRadius: CustomerRadius.borderSm,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: CustomerColors.brandOrange,
                    borderRadius: CustomerRadius.borderSm,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// نافذة مراجعة وإرسال طلب فاتورة جوالات منفصلة تماماً عن الإكسسوارات.
class _PhoneOrderCheckoutSheet extends ConsumerStatefulWidget {
  const _PhoneOrderCheckoutSheet({required this.allPhones});

  final List<PhoneItem> allPhones;

  @override
  ConsumerState<_PhoneOrderCheckoutSheet> createState() =>
      _PhoneOrderCheckoutSheetState();
}

class _PhoneOrderCheckoutSheetState
    extends ConsumerState<_PhoneOrderCheckoutSheet> {
  final _notesCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final phoneCart = ref.read(customerPhoneCartProvider);
    final lines = phoneCart.resolveLines(widget.allPhones);
    if (lines.isEmpty) return;

    setState(() => _submitting = true);
    try {
      final items = lines
          .map((e) => {'phone_id': e.phone.id, 'quantity': e.quantity})
          .toList();
      await ref.read(salesRepositoryProvider).requestPhoneInvoice(
            items: items,
            notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          );
      ref.read(customerPhoneCartProvider.notifier).clear();
      ref.invalidate(invoiceRequestsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      AppFeedback.success(
        context,
        'تم إرسال طلب فاتورة الجوالات المنفصلة إلى الإدارة بنجاح',
      );
      context.go('/customer-requests');
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final phoneCart = ref.watch(customerPhoneCartProvider);
    final lines = phoneCart.resolveLines(widget.allPhones);
    final total = phoneCart.computeTotal(widget.allPhones);
    final currency = ref.watch(customerCurrencyProvider);
    final rate = ref.watch(usdSypRateProvider).valueOrNull;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: CustomerColors.border(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.smartphone_rounded,
                  color: CustomerColors.brandOrange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'طلب فاتورة جوالات منفصلة',
                        style: CustomerText.h2(context),
                      ),
                      Text(
                        'تُرسل كفاتورة جوالات مستقلة تماماً عن الإكسسوارات',
                        style: CustomerText.caption(context),
                      ),
                    ],
                  ),
                ),
                if (lines.isNotEmpty)
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () {
                            ref
                                .read(customerPhoneCartProvider.notifier)
                                .clear();
                            Navigator.of(context).pop();
                          },
                    child: const Text('تفريغ'),
                  ),
              ],
            ),
            const Divider(height: 18),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.36,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: lines.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final l = lines[i];
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: CustomerColors.surfaceSubtle(context),
                      borderRadius: CustomerRadius.borderSm,
                      border: Border.all(color: CustomerColors.border(context)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${l.phone.brand} ${l.phone.modelName}',
                                style: CustomerText.cardTitle(context),
                              ),
                              Text(
                                '${l.phone.ram} / ${l.phone.storage} · ${Fmt.moneyInCurrency(l.phone.price, currency: currency, usdSypRate: rate)}',
                                style: CustomerText.caption(context),
                              ),
                            ],
                          ),
                        ),
                        CustomerQtyStepper(
                          quantity: l.quantity,
                          onIncrement: () => ref
                              .read(customerPhoneCartProvider.notifier)
                              .increment(l.phone.id),
                          onDecrement: () => ref
                              .read(customerPhoneCartProvider.notifier)
                              .decrement(l.phone.id),
                          height: 32,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'ملاحظات (الألوان المطلوبة أو أي تفاصيل)',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الإجمالي التقديري (${phoneCart.totalUnits} جهاز)',
                        style: CustomerText.caption(context),
                      ),
                      Text(
                        Fmt.moneyInCurrency(
                          total,
                          currency: currency,
                          usdSypRate: rate,
                        ),
                        style: CustomerText.price(context, size: 17),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: (_submitting || lines.isEmpty) ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 17),
                  label: const Text('إرسال فاتورة الجوالات'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// زر تبديل عملة عرض المنتجات (دولار / ليرة سورية) في الترويسة.
class _HeaderCurrencyTogglePill extends StatelessWidget {
  const _HeaderCurrencyTogglePill({
    required this.currency,
    required this.onTap,
  });

  final AppCurrency currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: currency.isUsd
          ? 'التبديل إلى الليرة السورية'
          : 'التبديل إلى الدولار',
      child: Material(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: CustomerRadius.borderPill,
        child: InkWell(
          onTap: onTap,
          borderRadius: CustomerRadius.borderPill,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: CustomerRadius.borderPill,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.currency_exchange_rounded,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  currency.isSyp ? 'ل.س' : r'$',
                  style: const TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
