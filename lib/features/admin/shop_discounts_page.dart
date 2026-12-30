import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../data/models/sales_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة الحسم المخصص لمحل معين:
/// 1) حسم عام على فواتير المحل (نسبة % أو مبلغ ثابت $)
/// 2) أسعار وحسومات مخصصة لمنتجات معينة لهذا المحل فقط
class ShopDiscountsPage extends ConsumerStatefulWidget {
  const ShopDiscountsPage({super.key, required this.shopId});

  final String shopId;

  @override
  ConsumerState<ShopDiscountsPage> createState() => _ShopDiscountsPageState();
}

class _ShopDiscountsPageState extends ConsumerState<ShopDiscountsPage> {
  ShopDiscountType _discountType = ShopDiscountType.none;
  final _valueCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _initialized = false;
  bool _savingGeneral = false;

  @override
  void dispose() {
    _valueCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Shop? _findShop(AsyncValue<List<Shop>> async) {
    final list = async.valueOrNull;
    if (list == null) return null;
    for (final s in list) {
      if (s.id == widget.shopId) return s;
    }
    return null;
  }

  void _initFromShop(Shop shop) {
    if (_initialized) return;
    _initialized = true;
    _discountType = shop.discountType;
    _valueCtrl.text =
        shop.discountValue > 0 ? Fmt.formatClean(shop.discountValue) : '';
    _noteCtrl.text = shop.discountNote ?? '';
  }

  Future<void> _saveGeneralDiscount() async {
    if (_savingGeneral) return;
    final val = _discountType == ShopDiscountType.none
        ? 0.0
        : (Fmt.toDouble(_valueCtrl.text.trim()) ?? -1);
    if (_discountType != ShopDiscountType.none && val <= 0) {
      AppFeedback.info(context, 'أدخل قيمة حسم صالحة أكبر من صفر');
      return;
    }
    if (_discountType == ShopDiscountType.percent && val > 100) {
      AppFeedback.info(context, 'نسبة الحسم لا يمكن أن تتجاوز 100%');
      return;
    }

    setState(() => _savingGeneral = true);
    try {
      await ref.read(salesRepositoryProvider).updateShopDiscount(
            shopId: widget.shopId,
            discountType: _discountType,
            discountValue: val,
            discountNote: _noteCtrl.text.trim(),
          );
      ref.invalidate(shopsProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ الحسم العام للمحل بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _savingGeneral = false);
    }
  }

  Future<void> _openAddProductDiscount({ShopProductDiscount? existing}) async {
    final products = await ref.read(activeProductsProvider.future);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ShopProductDiscountDialog(
        shopId: widget.shopId,
        products: products,
        existing: existing,
      ),
    );
    if (saved == true) {
      ref.invalidate(shopProductDiscountsProvider(widget.shopId));
      ref.invalidate(activeShopProductDiscountsProvider(widget.shopId));
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ الحسم المخصص للمنتج');
      }
    }
  }

  Future<void> _deleteProductDiscount(ShopProductDiscount item) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف الحسم المخصص',
      message: 'هل تريد إزالة السعر/الحسم الخاص لمنتج «${item.productName ?? ''}»؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(catalogRepositoryProvider)
          .deleteShopProductDiscount(item.id);
      ref.invalidate(shopProductDiscountsProvider(widget.shopId));
      ref.invalidate(activeShopProductDiscountsProvider(widget.shopId));
      if (mounted) AppFeedback.success(context, 'تم حذف الحسم المخصص');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(shopsProvider);
    final shop = _findShop(shopsAsync);
    if (shop != null) _initFromShop(shop);

    final productDiscountsAsync =
        ref.watch(shopProductDiscountsProvider(widget.shopId));

    final sampleVal = Fmt.toDouble(_valueCtrl.text.trim()) ?? 0;
    final sampleAfter = switch (_discountType) {
      ShopDiscountType.percent =>
        (500 * (1 - sampleVal.clamp(0, 100) / 100)).clamp(0, 500),
      ShopDiscountType.fixed => (500 - sampleVal).clamp(0, 500),
      ShopDiscountType.none => 500.0,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          shop == null ? 'حسم مخصص للمحل' : 'حسم ${shop.name}',
        ),
      ),
      floatingActionButton: AppPrimaryFab(
        label: 'تخصيص منتج',
        icon: Icons.add_rounded,
        onPressed: () => _openAddProductDiscount(),
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // القسم 1: الحسم العام للمحل
          const SectionTitle(
            'الحسم العام على فواتير المحل',
            icon: Icons.percent_rounded,
          ),
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'يُطبَّق تلقائياً عند طلب العميل من التطبيق وعند إنشاء فاتورة لهذا المحل.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final t in ShopDiscountType.values)
                      AppFilterChip(
                        label: t.label,
                        selected: _discountType == t,
                        onSelected: (_) => setState(() => _discountType = t),
                      ),
                  ],
                ),
                if (_discountType != ShopDiscountType.none) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _valueCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _discountType == ShopDiscountType.percent
                          ? 'نسبة الحسم (%)'
                          : 'قيمة الحسم الثابت (\$)',
                      hintText: _discountType == ShopDiscountType.percent
                          ? 'مثال: 5'
                          : 'مثال: 15',
                      prefixIcon: Icon(
                        _discountType == ShopDiscountType.percent
                            ? Icons.percent_rounded
                            : Icons.attach_money_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة الحسم (اختياري)',
                      hintText: 'مثال: عميل جملة مميز',
                      prefixIcon: Icon(Icons.note_outlined),
                    ),
                  ),
                  if (sampleVal > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.ofSuccess(context).withValues(alpha: 0.12),
                        borderRadius: AppRadius.borderSm,
                        border: Border.all(color: AppColors.successBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calculate_outlined,
                            size: 18,
                            color: AppColors.ofSuccess(context),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'مثال: فاتورة بقيمة ${Fmt.moneyWithCurrency(500)} تصبح ${Fmt.moneyWithCurrency(sampleAfter)} (توفير ${Fmt.moneyWithCurrency(500 - sampleAfter)})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                                fontFeatures: AppTypography.tabularFigures,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                AppButton(
                  label: 'حفظ الحسم العام',
                  icon: Icons.save_outlined,
                  isLoading: _savingGeneral,
                  onPressed: _saveGeneralDiscount,
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          // القسم 2: حسومات وأسعار منتجات مخصصة لهذا المحل
          const SectionTitle(
            'أسعار وحسومات منتجات مخصصة للمحل',
            icon: Icons.local_offer_outlined,
          ),
          productDiscountsAsync.when(
            loading: () => const SizedBox(
              height: 120,
              child: LoadingView(message: 'جاري تحميل المنتجات المخصصة...'),
            ),
            error: (e, _) => ErrorView(
              message: describeError(e),
              onRetry: () =>
                  ref.invalidate(shopProductDiscountsProvider(widget.shopId)),
            ),
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.price_change_outlined,
                  message:
                      'لا توجد أسعار مخصصة لمنتجات معينة لهذا المحل.\nاضغط «تخصيص منتج» لتحديد سعر أو حسم خاص.',
                );
              }
              return Column(
                children: [
                  for (final item in items) ...[
                    _ShopProductDiscountCard(
                      item: item,
                      onEdit: () => _openAddProductDiscount(existing: item),
                      onDelete: () => _deleteProductDiscount(item),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ShopProductDiscountCard extends StatelessWidget {
  const _ShopProductDiscountCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final ShopProductDiscount item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final base = item.productDefaultPrice ?? 0;
    final effective = base > 0 ? item.applyToPrice(base) : null;

    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onEdit,
      child: Row(
        children: [
          AppProductThumbnail(
            imageUrl: item.productImageUrl,
            size: 46,
            borderRadius: 10,
            fit: BoxFit.contain,
            transparent: true,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName ?? 'منتج',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(
                      label: item.summaryLabel,
                      color: AppColors.primary,
                      compact: true,
                    ),
                    if (effective != null && base > 0)
                      Text(
                        '${Fmt.moneyWithCurrency(base)} ← ${Fmt.moneyWithCurrency(effective)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofSuccess(context),
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                  ],
                ),
                if (item.note != null && item.note!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.note!,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ofMuted(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.ofDanger(context),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopProductDiscountDialog extends ConsumerStatefulWidget {
  const _ShopProductDiscountDialog({
    required this.shopId,
    required this.products,
    this.existing,
  });

  final String shopId;
  final List<Product> products;
  final ShopProductDiscount? existing;

  @override
  ConsumerState<_ShopProductDiscountDialog> createState() =>
      _ShopProductDiscountDialogState();
}

class _ShopProductDiscountDialogState
    extends ConsumerState<_ShopProductDiscountDialog> {
  late String? _productId = widget.existing?.productId;
  late OfferDiscountType _type =
      widget.existing?.discountType ?? OfferDiscountType.fixedPrice;
  late final _valueCtrl = TextEditingController(
    text: widget.existing != null
        ? Fmt.formatClean(widget.existing!.discountValue)
        : '',
  );
  late final _noteCtrl = TextEditingController(text: widget.existing?.note ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _valueCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Product? get _selectedProduct {
    for (final p in widget.products) {
      if (p.id == _productId) return p;
    }
    return null;
  }

  Future<void> _save() async {
    if (_productId == null) {
      AppFeedback.info(context, 'اختر المنتج أولاً');
      return;
    }
    final val = Fmt.toDouble(_valueCtrl.text.trim()) ?? -1;
    if (val < 0 || (_type != OfferDiscountType.fixedPrice && val <= 0)) {
      AppFeedback.info(context, 'أدخل قيمة صالحة');
      return;
    }
    if (_type == OfferDiscountType.percent && val > 100) {
      AppFeedback.info(context, 'النسبة لا يمكن أن تتجاوز 100%');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).upsertShopProductDiscount(
            shopId: widget.shopId,
            productId: _productId!,
            discountType: _type,
            discountValue: val,
            note: _noteCtrl.text.trim(),
          );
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
    final selectedProd = _selectedProduct;
    final val = Fmt.toDouble(_valueCtrl.text.trim());
    double? previewPrice;
    if (selectedProd != null && val != null && val >= 0) {
      final base = selectedProd.effectivePrice;
      previewPrice = switch (_type) {
        OfferDiscountType.fixedPrice => val,
        OfferDiscountType.percent => base * (1 - val.clamp(0, 100) / 100),
        OfferDiscountType.fixedAmount => (base - val).clamp(0, base),
      };
    }

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'سعر/حسم مخصص لمنتج' : 'تعديل السعر المخصص',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _productId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'المنتج *'),
                items: [
                  for (final p in widget.products)
                    DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        '${p.name} (${Fmt.moneyWithCurrency(p.effectivePrice)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: widget.existing != null
                    ? null
                    : (v) => setState(() => _productId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<OfferDiscountType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'نوع الحسم *'),
                items: [
                  for (final t in OfferDiscountType.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _type = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _valueCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: switch (_type) {
                    OfferDiscountType.fixedPrice => 'السعر الجديد للقطعة (\$)',
                    OfferDiscountType.percent => 'نسبة الحسم (%)',
                    OfferDiscountType.fixedAmount => 'مبلغ الحسم للقطعة (\$)',
                  },
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                ),
              ),
              if (selectedProd != null && previewPrice != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: AppRadius.borderSm,
                  ),
                  child: Text(
                    'السعر الأصلي: ${Fmt.moneyWithCurrency(selectedProd.effectivePrice)}  ←  سعر هذا المحل: ${Fmt.moneyWithCurrency(previewPrice)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
