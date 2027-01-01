import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// خريطة الأيقونات المتاحة لصفحات العميل الديناميكية.
const Map<String, ({IconData icon, String label})> customerPageIcons = {
  'category': (icon: Icons.category_outlined, label: 'تصنيفات'),
  'inventory_2': (icon: Icons.inventory_2_outlined, label: 'منتجات'),
  'headphones': (icon: Icons.headphones_outlined, label: 'إكسسوارات'),
  'smartphone': (icon: Icons.smartphone_rounded, label: 'جوالات'),
  'devices_other': (icon: Icons.devices_other_outlined, label: 'أجهزة أخرى'),
  'local_offer': (icon: Icons.local_offer_outlined, label: 'عروض'),
  'cable': (icon: Icons.cable_rounded, label: 'كابلات'),
  'power': (icon: Icons.power_rounded, label: 'شواحن'),
  'layers': (icon: Icons.layers_outlined, label: 'سيريهات'),
  'router': (icon: Icons.router_outlined, label: 'شبكات'),
  'videocam': (icon: Icons.videocam_outlined, label: 'كاميرات'),
  'star': (icon: Icons.star_outline_rounded, label: 'مميز'),
  'bolt': (icon: Icons.bolt_rounded, label: 'جديد'),
  'storefront': (icon: Icons.storefront_outlined, label: 'متجر'),
};

IconData customerPageIconData(String name) =>
    customerPageIcons[name]?.icon ?? Icons.category_outlined;

/// صفحة الإدارة لإضافة وتخصيص صفحات متجر العميل:
/// • إضافة صفحات جديدة (اسم + أيقونة + نوع)
/// • تخصيص التصنيفات المعروضة داخل كل صفحة
/// • تخصيص منتجات محددة داخل كل صفحة
/// • ترتيب الصفحات وإظهارها أو إخفاؤها
class CustomerPagesSettingsPage extends ConsumerStatefulWidget {
  const CustomerPagesSettingsPage({super.key});

  @override
  ConsumerState<CustomerPagesSettingsPage> createState() =>
      _CustomerPagesSettingsPageState();
}

class _CustomerPagesSettingsPageState
    extends ConsumerState<CustomerPagesSettingsPage> {
  bool _busy = false;

  void _refresh() {
    ref.invalidate(customerStorePagesProvider);
    ref.invalidate(visibleCustomerStorePagesProvider);
    ref.invalidate(customerPagesConfigProvider);
  }

  Future<void> _openEditor({
    CustomerStorePage? page,
    required int nextSortOrder,
  }) async {
    final products = await ref.read(productsProvider.future);
    if (!mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _CustomerPageEditorSheet(
        existing: page,
        allProducts: products,
        defaultSortOrder: nextSortOrder,
      ),
    );
    if (saved == true) {
      _refresh();
      if (mounted) {
        AppFeedback.success(
          context,
          page == null ? 'تم إضافة الصفحة بنجاح' : 'تم تحديث الصفحة بنجاح',
        );
      }
    }
  }

  Future<void> _toggleVisible(CustomerStorePage page, bool visible) async {
    try {
      await ref
          .read(catalogRepositoryProvider)
          .updateCustomerStorePage(page.copyWith(isVisible: visible));
      _refresh();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _swapOrder(
    List<CustomerStorePage> pages,
    int index,
    int delta,
  ) async {
    final target = index + delta;
    if (target < 0 || target >= pages.length || _busy) return;
    setState(() => _busy = true);
    try {
      final a = pages[index];
      final b = pages[target];
      final orderA = a.sortOrder == b.sortOrder ? index * 10 : a.sortOrder;
      final orderB = a.sortOrder == b.sortOrder ? target * 10 : b.sortOrder;
      final repo = ref.read(catalogRepositoryProvider);
      await repo.updateCustomerStorePage(a.copyWith(sortOrder: orderB));
      await repo.updateCustomerStorePage(b.copyWith(sortOrder: orderA));
      _refresh();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deletePage(CustomerStorePage page) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف الصفحة',
      message: 'هل أنت متأكد من حذف صفحة «${page.title}» من متجر العميل؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteCustomerStorePage(page.id);
      _refresh();
      if (mounted) AppFeedback.success(context, 'تم حذف الصفحة');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pagesAsync = ref.watch(customerStorePagesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة صفحات متجر العميل'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: AppPrimaryFab(
        label: 'إضافة صفحة',
        icon: Icons.add_rounded,
        onPressed: () {
          final current = pagesAsync.valueOrNull ?? const [];
          final nextOrder = current.isEmpty
              ? 10
              : (current.map((e) => e.sortOrder).reduce((a, b) => a > b ? a : b) +
                  10);
          _openEditor(nextSortOrder: nextOrder);
        },
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await ref.read(customerStorePagesProvider.future);
        },
        child: pagesAsync.when(
          loading: () => const LoadingView(message: 'جاري تحميل الصفحات...'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: _refresh,
          ),
          data: (pages) {
            if (pages.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    icon: Icons.view_carousel_outlined,
                    message:
                        'لا توجد صفحات مضافة بعد.\nتأكد من تنفيذ ملف SQL رقم 43 في Supabase أو اضغط «إضافة صفحة» للبدء.',
                  ),
                ],
              );
            }

            final controls = ref.watch(orderControlsProvider).valueOrNull ??
                (allowPhoneOrders: true, allowAccessoryOrders: true);

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: pages.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                if (idx == 0) {
                  return AppCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.toggle_on_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'التحكم باستقبال الطلبات (فصل الجوالات عن الإكسسوارات)',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ofTextPrimary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('السماح بطلب الجوالات'),
                          subtitle: const Text(
                            'إيقاف أو تفعيل طلب الجوالات بفاتورة منفصلة',
                          ),
                          value: controls.allowPhoneOrders,
                          onChanged: (v) async {
                            try {
                              await ref
                                  .read(authRepositoryProvider)
                                  .adminSetAllowPhoneOrders(v);
                              ref.invalidate(orderControlsProvider);
                              if (context.mounted) {
                                AppFeedback.success(
                                  context,
                                  v
                                      ? 'تم تفعيل طلب الجوالات'
                                      : 'تم إيقاف طلب الجوالات مؤقتاً',
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                AppFeedback.fromError(context, e);
                              }
                            }
                          },
                        ),
                        const Divider(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: const Text('السماح بطلب الإكسسوارات'),
                          subtitle: const Text(
                            'إيقاف أو تفعيل إرسال طلبات سلة الإكسسوارات',
                          ),
                          value: controls.allowAccessoryOrders,
                          onChanged: (v) async {
                            try {
                              await ref
                                  .read(authRepositoryProvider)
                                  .adminSetAllowAccessoryOrders(v);
                              ref.invalidate(orderControlsProvider);
                              if (context.mounted) {
                                AppFeedback.success(
                                  context,
                                  v
                                      ? 'تم تفعيل طلب الإكسسوارات'
                                      : 'تم إيقاف طلب الإكسسوارات مؤقتاً',
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                AppFeedback.fromError(context, e);
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  );
                }
                final i = idx - 1;
                final p = pages[i];
                return AppCard(
                  padding: const EdgeInsets.all(12),
                  onTap: () => _openEditor(page: p, nextSortOrder: p.sortOrder),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: p.isVisible
                                  ? AppColors.primarySoft
                                  : AppColors.ofSurfaceSubtle(context),
                              borderRadius: AppRadius.borderSm,
                            ),
                            child: Icon(
                              customerPageIconData(p.iconName),
                              color: p.isVisible
                                  ? AppColors.primary
                                  : AppColors.ofMuted(context),
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ofTextPrimary(context),
                                  ),
                                ),
                                if (p.subtitle != null &&
                                    p.subtitle!.trim().isNotEmpty)
                                  Text(
                                    p.subtitle!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.ofTextSecondary(context),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Switch(
                            value: p.isVisible,
                            onChanged: (v) => _toggleVisible(p, v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          StatusChip(
                            label: p.pageType.label,
                            color: AppColors.info,
                            compact: true,
                          ),
                          if (p.categories.isNotEmpty)
                            StatusChip(
                              label: '${p.categories.length} تصنيف مخصص',
                              color: AppColors.primary,
                              icon: Icons.category_outlined,
                              compact: true,
                            ),
                          if (p.productIds.isNotEmpty)
                            StatusChip(
                              label: '${p.productIds.length} منتج محدد',
                              color: AppColors.success,
                              icon: Icons.inventory_2_outlined,
                              compact: true,
                            ),
                          if (p.categories.isEmpty &&
                              p.productIds.isEmpty &&
                              !p.isPhonesPage)
                            const StatusChip(
                              label: 'تعرض كل المنتجات',
                              color: AppColors.muted,
                              compact: true,
                            ),
                          if (p.allowUnlimitedOrder && !p.isPhonesPage)
                            const StatusChip(
                              label: 'طلب بدون حدود',
                              color: AppColors.teal,
                              compact: true,
                            ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'تحريك للأعلى',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                i == 0 ? null : () => _swapOrder(pages, i, -1),
                            icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                          ),
                          IconButton(
                            tooltip: 'تحريك للأسفل',
                            visualDensity: VisualDensity.compact,
                            onPressed: i == pages.length - 1
                                ? null
                                : () => _swapOrder(pages, i, 1),
                            icon: const Icon(
                              Icons.arrow_downward_rounded,
                              size: 18,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () =>
                                _openEditor(page: p, nextSortOrder: p.sortOrder),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('تخصيص'),
                          ),
                          if (!p.isSystem)
                            IconButton(
                              tooltip: 'حذف الصفحة',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _deletePage(p),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                                color: AppColors.ofDanger(context),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _CustomerPageEditorSheet extends ConsumerStatefulWidget {
  const _CustomerPageEditorSheet({
    required this.allProducts,
    required this.defaultSortOrder,
    this.existing,
  });

  final CustomerStorePage? existing;
  final List<Product> allProducts;
  final int defaultSortOrder;

  @override
  ConsumerState<_CustomerPageEditorSheet> createState() =>
      _CustomerPageEditorSheetState();
}

class _CustomerPageEditorSheetState
    extends ConsumerState<_CustomerPageEditorSheet> {
  late final _titleCtrl =
      TextEditingController(text: widget.existing?.title ?? '');
  late final _subtitleCtrl =
      TextEditingController(text: widget.existing?.subtitle ?? '');
  late String _iconName = widget.existing?.iconName ?? 'category';
  late CustomerPageType _pageType =
      widget.existing?.pageType ?? CustomerPageType.custom;
  late bool _allowUnlimited = widget.existing?.allowUnlimitedOrder ?? true;
  late bool _isVisible = widget.existing?.isVisible ?? true;
  late final Set<String> _selectedCategories =
      Set<String>.from(widget.existing?.categories ?? const <String>[]);
  late final Set<String> _selectedProductIds =
      Set<String>.from(widget.existing?.productIds ?? const <String>[]);

  String _productQuery = '';
  bool _saving = false;

  late final List<String> _availableCategories = () {
    final set = <String>{};
    if (widget.allProducts.any((p) => p.isSeries)) {
      set.add('سيريهات');
    }
    for (final p in widget.allProducts) {
      final c = p.category?.trim();
      if (c != null && c.isNotEmpty) set.add(c);
    }
    set.addAll(_selectedCategories);
    final list = set.toList()..sort();
    return list;
  }();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    super.dispose();
  }

  int _previewMatchCount() {
    if (_pageType == CustomerPageType.phones) return 0;
    final tmp = CustomerStorePage(
      id: widget.existing?.id ?? '',
      title: _titleCtrl.text.trim(),
      pageType: _pageType,
      categories: _selectedCategories.toList(),
      excludedCategories: widget.existing?.excludedCategories ?? const [],
      productIds: _selectedProductIds.toList(),
    );
    return widget.allProducts
        .where(
          (p) =>
              p.isActive &&
              tmp.matchesItem(
                productId: p.id,
                category: p.category,
                isSeries: p.isSeries,
              ),
        )
        .length;
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل اسم الصفحة أولاً');
      return;
    }

    setState(() => _saving = true);
    try {
      final page = CustomerStorePage(
        id: widget.existing?.id ?? '',
        slug: widget.existing?.slug,
        title: title,
        subtitle: _subtitleCtrl.text.trim(),
        iconName: _iconName,
        pageType: _pageType,
        categories: _pageType == CustomerPageType.phones
            ? const []
            : _selectedCategories.toList(),
        excludedCategories: _selectedCategories.isNotEmpty ||
                _selectedProductIds.isNotEmpty
            ? const []
            : (widget.existing?.excludedCategories ?? const []),
        productIds: _pageType == CustomerPageType.phones
            ? const []
            : _selectedProductIds.toList(),
        allowUnlimitedOrder:
            _pageType == CustomerPageType.custom ? _allowUnlimited : false,
        sortOrder: widget.existing?.sortOrder ?? widget.defaultSortOrder,
        isVisible: _isVisible,
        isSystem: widget.existing?.isSystem ?? false,
      );

      final repo = ref.read(catalogRepositoryProvider);
      if (widget.existing == null) {
        await repo.createCustomerStorePage(page);
      } else {
        await repo.updateCustomerStorePage(page);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _productQuery.trim().toLowerCase();
    final activeProducts = widget.allProducts.where((p) => p.isActive).toList();
    final filteredProducts = q.isEmpty
        ? activeProducts
        : activeProducts
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  (p.category ?? '').toLowerCase().contains(q) ||
                  (p.sku ?? '').toLowerCase().contains(q),
            )
            .toList();

    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.90,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.ofBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'إضافة صفحة جديدة للعميل'
                            : 'تخصيص صفحة «${widget.existing!.title}»',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 20),
              children: [
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الصفحة الظاهر للعميل *',
                    hintText: 'مثال: عروض الصيف / شواحن أصلية / كاميرات',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _subtitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'وصف مختصر (اختياري)',
                    prefixIcon: Icon(Icons.notes_outlined),
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  'أيقونة الصفحة',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in customerPageIcons.entries)
                      AppFilterChip(
                        label: entry.value.label,
                        icon: entry.value.icon,
                        selected: _iconName == entry.key,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _iconName = entry.key);
                        },
                      ),
                  ],
                ),

                if (widget.existing?.isSystem != true) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<CustomerPageType>(
                    initialValue: _pageType,
                    decoration: const InputDecoration(labelText: 'نوع الصفحة'),
                    items: const [
                      DropdownMenuItem(
                        value: CustomerPageType.custom,
                        child: Text('صفحة منتجات مخصصة (من الكتالوج)'),
                      ),
                      DropdownMenuItem(
                        value: CustomerPageType.stock,
                        child: Text('صفحة مخزون متوفر (السيارة/المخزن)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _pageType = v);
                    },
                  ),
                ],

                if (_pageType == CustomerPageType.custom) ...[
                  const SizedBox(height: 6),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('السماح بالطلب بأي كمية (بدون حدود مخزون)'),
                    value: _allowUnlimited,
                    onChanged: (v) => setState(() => _allowUnlimited = v),
                  ),
                ],

                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إظهار الصفحة للعملاء'),
                  value: _isVisible,
                  onChanged: (v) => setState(() => _isVisible = v),
                ),

                if (_pageType != CustomerPageType.phones) ...[
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'تخصيص التصنيفات المعروضة (${_selectedCategories.length})',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ofTextPrimary(context),
                          ),
                        ),
                      ),
                      if (_selectedCategories.isNotEmpty)
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedCategories.clear()),
                          child: const Text('مسح الكل'),
                        ),
                    ],
                  ),
                  Text(
                    'اترك التصنيفات والمنتجات فارغة لعرض كل المنتجات، أو اختر تصنيفات و/أو منتجات محددة.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_availableCategories.isEmpty)
                    Text(
                      'لا توجد تصنيفات مسجلة في المنتجات بعد.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofMuted(context),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final cat in _availableCategories)
                          AppFilterChip(
                            label: cat,
                            selected: _selectedCategories.contains(cat),
                            onSelected: (sel) {
                              setState(() {
                                if (sel) {
                                  _selectedCategories.add(cat);
                                } else {
                                  _selectedCategories.remove(cat);
                                }
                              });
                            },
                          ),
                      ],
                    ),

                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'منتجات محددة داخل الصفحة (${_selectedProductIds.length})',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ofTextPrimary(context),
                          ),
                        ),
                      ),
                      if (_selectedProductIds.isNotEmpty)
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedProductIds.clear()),
                          child: const Text('مسح التحديد'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppSearchField(
                    hintText: 'ابحث عن منتج لإضافته للصفحة...',
                    isCompact: true,
                    onChanged: (v) => setState(() => _productQuery = v),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 250,
                    decoration: BoxDecoration(
                      color: AppColors.ofBg(context),
                      borderRadius: AppRadius.borderMd,
                      border: Border.all(color: AppColors.ofBorder(context)),
                    ),
                    child: filteredProducts.isEmpty
                        ? const EmptyState(
                            message: 'لا توجد منتجات مطابقة',
                            icon: Icons.search_off_rounded,
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(6),
                            itemCount: filteredProducts.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, i) {
                              final p = filteredProducts[i];
                              final checked =
                                  _selectedProductIds.contains(p.id);
                              return CheckboxListTile(
                                dense: true,
                                value: checked,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                secondary: AppProductThumbnail(
                                  imageUrl: p.imageUrl,
                                  size: 36,
                                  borderRadius: 8,
                                  fit: BoxFit.contain,
                                  transparent: true,
                                ),
                                title: Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    if (p.category != null &&
                                        p.category!.isNotEmpty)
                                      p.category!,
                                    Fmt.moneyWithCurrency(p.effectivePrice),
                                  ].join(' · '),
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onChanged: (v) {
                                  setState(() {
                                    if (v == true) {
                                      _selectedProductIds.add(p.id);
                                    } else {
                                      _selectedProductIds.remove(p.id);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.infoSoft,
                      borderRadius: AppRadius.borderSm,
                      border: Border.all(color: AppColors.infoBorder),
                    ),
                    child: Text(
                      'معاينة: ستعرض هذه الصفحة ${_previewMatchCount()} منتجاً نشطاً.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          BottomActionBar(
            children: [
              AppButton(
                label: 'حفظ الصفحة',
                icon: Icons.save_outlined,
                isLoading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
