import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة العروض والتخفيضات الشاملة (للإدارة فقط):
/// 1) بانرات العروض بالصور
/// 2) عروض الكميات (مثال: وصلة 1$ ← عند طلب 100 تصبح 0.90$)
/// 3) عروض إجمالي الفاتورة (مثال: فاتورة فوق 500$ ← حسم 25$)
class OffersPage extends ConsumerStatefulWidget {
  const OffersPage({super.key});

  @override
  ConsumerState<OffersPage> createState() => _OffersPageState();
}

class _OffersPageState extends ConsumerState<OffersPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  );

  @override
  void initState() {
    super.initState();
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(offersProvider);
    ref.invalidate(activeOfferProvider);
    ref.invalidate(productQuantityOffersProvider);
    ref.invalidate(activeProductQuantityOffersProvider);
    ref.invalidate(invoiceThresholdOffersProvider);
    ref.invalidate(activeInvoiceThresholdOffersProvider);
  }

  @override
  Widget build(BuildContext context) {
    final tabIdx = _tabController.index;

    return Scaffold(
      appBar: AppBar(
        title: const Text('العروض والتخفيضات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.ofTextSecondary(context),
          indicatorColor: AppColors.primary,
          labelStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
          tabs: const [
            Tab(text: 'عروض الصور', icon: Icon(Icons.photo_library_outlined, size: 18)),
            Tab(text: 'عروض الكمية', icon: Icon(Icons.layers_outlined, size: 18)),
            Tab(text: 'عروض الفاتورة', icon: Icon(Icons.receipt_long_outlined, size: 18)),
          ],
        ),
      ),
      floatingActionButton:
          (ref.watch(currentProfileProvider)?.isAdmin ?? false)
              ? AppPrimaryFab(
                  label: switch (tabIdx) {
                    0 => 'إضافة عرض صورة',
                    1 => 'إضافة عرض كمية',
                    _ => 'إضافة عرض فاتورة',
                  },
                  icon: Icons.add_rounded,
                  onPressed: () {
                    if (tabIdx == 0) {
                      _addBannerOffer();
                    } else if (tabIdx == 1) {
                      _addQuantityOffer();
                    } else {
                      _addInvoiceOffer();
                    }
                  },
                )
              : null,
      body: TabBarView(
        controller: _tabController,
        children: [
          _BannerOffersTab(onRefresh: _refreshAll),
          _QuantityOffersTab(
            onEdit: (offer) => _addQuantityOffer(existing: offer),
          ),
          _InvoiceOffersTab(
            onEdit: (offer) => _addInvoiceOffer(existing: offer),
          ),
        ],
      ),
    );
  }

  Future<void> _addBannerOffer() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _CreateOfferDialog(),
    );
    if (created == true) {
      ref.invalidate(offersProvider);
      ref.invalidate(activeOfferProvider);
    }
  }

  Future<void> _addQuantityOffer({ProductQuantityOffer? existing}) async {
    final products = await ref.read(activeProductsProvider.future);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuantityOfferDialog(
        products: products,
        existing: existing,
      ),
    );
    if (saved == true) {
      ref.invalidate(productQuantityOffersProvider);
      ref.invalidate(activeProductQuantityOffersProvider);
      if (mounted) AppFeedback.success(context, 'تم حفظ عرض الكمية بنجاح');
    }
  }

  Future<void> _addInvoiceOffer({InvoiceThresholdOffer? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _InvoiceThresholdOfferDialog(existing: existing),
    );
    if (saved == true) {
      ref.invalidate(invoiceThresholdOffersProvider);
      ref.invalidate(activeInvoiceThresholdOffersProvider);
      if (mounted) AppFeedback.success(context, 'تم حفظ عرض الفاتورة بنجاح');
    }
  }
}

// ============================================================
//  التبويب 1: بانرات العروض المصورة
// ============================================================
class _BannerOffersTab extends ConsumerWidget {
  const _BannerOffersTab({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(offersProvider);

    return RefreshIndicator(
      onRefresh: () async {
        onRefresh();
        await ref.read(offersProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(message: 'جاري تحميل العروض'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(offersProvider),
        ),
        data: (offers) {
          if (offers.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                EmptyState(
                  message:
                      'لا توجد عروض مصوّرة حالياً\nاضغط «إضافة عرض صورة» لإنشاء عرض جديد للعملاء',
                  icon: Icons.local_offer_outlined,
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: offers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _OfferCard(offer: offers[i]),
          );
        },
      ),
    );
  }
}

// ============================================================
//  التبويب 2: عروض الكمية (حسم على عدد القطع)
// ============================================================
class _QuantityOffersTab extends ConsumerWidget {
  const _QuantityOffersTab({required this.onEdit});

  final ValueChanged<ProductQuantityOffer> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(productQuantityOffersProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(productQuantityOffersProvider);
        await ref.read(productQuantityOffersProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(message: 'جاري تحميل عروض الكمية...'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(productQuantityOffersProvider),
        ),
        data: (offers) {
          if (offers.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                EmptyState(
                  message:
                      'لا توجد عروض كمية بعد\nمثال: وصلة سعرها 1\$ ← عند طلب 100 قطعة يصبح السعر 0.90\$',
                  icon: Icons.layers_outlined,
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: offers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = offers[i];
              final basePrice = o.productDefaultPrice ?? 0;
              final newPrice = basePrice > 0 ? o.applyToPrice(basePrice) : null;

              return AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () => onEdit(o),
                child: Row(
                  children: [
                    AppProductThumbnail(
                      imageUrl: o.productImageUrl,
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
                            o.productName ?? 'منتج',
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
                            children: [
                              StatusChip(
                                label: 'عند طلب ${o.minQuantity}+ قطعة',
                                color: AppColors.info,
                                compact: true,
                              ),
                              StatusChip(
                                label: switch (o.discountType) {
                                  OfferDiscountType.fixedPrice =>
                                    'سعر القطعة ${Fmt.moneyWithCurrency(o.discountValue)}',
                                  OfferDiscountType.percent =>
                                    'حسم ${Fmt.formatClean(o.discountValue)}%',
                                  OfferDiscountType.fixedAmount =>
                                    'حسم ${Fmt.moneyWithCurrency(o.discountValue)}/قطعة',
                                },
                                color: AppColors.success,
                                compact: true,
                              ),
                            ],
                          ),
                          if (newPrice != null && basePrice > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              'السعر: ${Fmt.moneyWithCurrency(basePrice)} ← ${Fmt.moneyWithCurrency(newPrice)} للقطعة',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofPrimaryText(context),
                                fontFeatures: AppTypography.tabularFigures,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: o.isActive,
                          onChanged: (v) async {
                            try {
                              await ref
                                  .read(catalogRepositoryProvider)
                                  .setProductQuantityOfferActive(o.id, v);
                              ref.invalidate(productQuantityOffersProvider);
                              ref.invalidate(activeProductQuantityOffersProvider);
                            } catch (e) {
                              if (context.mounted) AppFeedback.fromError(context, e);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'حذف',
                          onPressed: () async {
                            final ok = await AppFeedback.confirm(
                              context,
                              title: 'حذف عرض الكمية',
                              message: 'هل تريد حذف هذا العرض نهائياً؟',
                              confirmLabel: 'حذف',
                              destructive: true,
                            );
                            if (!ok || !context.mounted) return;
                            try {
                              await ref
                                  .read(catalogRepositoryProvider)
                                  .deleteProductQuantityOffer(o.id);
                              ref.invalidate(productQuantityOffersProvider);
                              ref.invalidate(activeProductQuantityOffersProvider);
                            } catch (e) {
                              if (context.mounted) AppFeedback.fromError(context, e);
                            }
                          },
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
    );
  }
}

// ============================================================
//  التبويب 3: عروض إجمالي الفاتورة
// ============================================================
class _InvoiceOffersTab extends ConsumerWidget {
  const _InvoiceOffersTab({required this.onEdit});

  final ValueChanged<InvoiceThresholdOffer> onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(invoiceThresholdOffersProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(invoiceThresholdOffersProvider);
        await ref.read(invoiceThresholdOffersProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(message: 'جاري تحميل عروض الفاتورة...'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(invoiceThresholdOffersProvider),
        ),
        data: (offers) {
          if (offers.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(24),
              children: const [
                EmptyState(
                  message:
                      'لا توجد عروض على إجمالي الفاتورة بعد\nمثال: إذا وصلت الفاتورة إلى 500\$ ← حسم 25\$',
                  icon: Icons.receipt_long_outlined,
                ),
              ],
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: offers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final o = offers[i];
              return AppCard(
                padding: const EdgeInsets.all(14),
                onTap: () => onEdit(o),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: AppRadius.borderSm,
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusChip(
                                label:
                                    'عند وصول ${Fmt.moneyWithCurrency(o.minInvoiceTotal)}',
                                color: AppColors.info,
                                compact: true,
                              ),
                              StatusChip(
                                label: o.discountBadge,
                                color: AppColors.success,
                                compact: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: o.isActive,
                      onChanged: (v) async {
                        try {
                          await ref
                              .read(catalogRepositoryProvider)
                              .setInvoiceThresholdOfferActive(o.id, v);
                          ref.invalidate(invoiceThresholdOffersProvider);
                          ref.invalidate(activeInvoiceThresholdOffersProvider);
                        } catch (e) {
                          if (context.mounted) AppFeedback.fromError(context, e);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: 'حذف',
                      onPressed: () async {
                        final ok = await AppFeedback.confirm(
                          context,
                          title: 'حذف عرض الفاتورة',
                          message: 'هل تريد حذف عرض «${o.title}»؟',
                          confirmLabel: 'حذف',
                          destructive: true,
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await ref
                              .read(catalogRepositoryProvider)
                              .deleteInvoiceThresholdOffer(o.id);
                          ref.invalidate(invoiceThresholdOffersProvider);
                          ref.invalidate(activeInvoiceThresholdOffersProvider);
                        } catch (e) {
                          if (context.mounted) AppFeedback.fromError(context, e);
                        }
                      },
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: AppColors.ofDanger(context),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ============================================================
//  حوارات إضافة/تعديل عروض الكمية وعروض الفاتورة وعروض الصور
// ============================================================
class _QuantityOfferDialog extends ConsumerStatefulWidget {
  const _QuantityOfferDialog({required this.products, this.existing});

  final List<Product> products;
  final ProductQuantityOffer? existing;

  @override
  ConsumerState<_QuantityOfferDialog> createState() =>
      _QuantityOfferDialogState();
}

class _QuantityOfferDialogState extends ConsumerState<_QuantityOfferDialog> {
  late String? _productId = widget.existing?.productId;
  late final _minQtyCtrl = TextEditingController(
    text: widget.existing != null ? '${widget.existing!.minQuantity}' : '100',
  );
  late OfferDiscountType _type =
      widget.existing?.discountType ?? OfferDiscountType.fixedPrice;
  late final _valueCtrl = TextEditingController(
    text: widget.existing != null
        ? Fmt.formatClean(widget.existing!.discountValue)
        : '',
  );
  late final _titleCtrl = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _minQtyCtrl.dispose();
    _valueCtrl.dispose();
    _titleCtrl.dispose();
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
    final minQty = int.tryParse(_minQtyCtrl.text.trim()) ?? 0;
    if (minQty < 1) {
      AppFeedback.info(context, 'أدخل عدد القطع (1 على الأقل)');
      return;
    }
    final val = Fmt.toDouble(_valueCtrl.text.trim()) ?? -1;
    if (val < 0 || (_type != OfferDiscountType.fixedPrice && val <= 0)) {
      AppFeedback.info(context, 'أدخل قيمة الحسم بشكل صحيح');
      return;
    }
    if (_type == OfferDiscountType.percent && val > 100) {
      AppFeedback.info(context, 'النسبة لا يمكن أن تتجاوز 100%');
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).upsertProductQuantityOffer(
            id: widget.existing?.id,
            productId: _productId!,
            minQuantity: minQty,
            discountType: _type,
            discountValue: val,
            title: _titleCtrl.text.trim(),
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
    final prod = _selectedProduct;
    final qty = int.tryParse(_minQtyCtrl.text.trim()) ?? 0;
    final val = Fmt.toDouble(_valueCtrl.text.trim());
    double? newUnitPrice;
    if (prod != null && val != null && val >= 0) {
      final base = prod.effectivePrice;
      newUnitPrice = switch (_type) {
        OfferDiscountType.fixedPrice => val,
        OfferDiscountType.percent => base * (1 - val.clamp(0, 100) / 100),
        OfferDiscountType.fixedAmount => (base - val).clamp(0, base),
      };
    }

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'إضافة عرض حسم على الكمية' : 'تعديل عرض الكمية',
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
                    DropdownMenuItem(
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
              const SizedBox(height: 10),
              TextField(
                controller: _minQtyCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'العدد المطلوب لتفعيل العرض *',
                  hintText: 'مثال: 100',
                  prefixIcon: Icon(Icons.format_list_numbered_rounded),
                ),
              ),
              const SizedBox(height: 10),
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
                    OfferDiscountType.fixedPrice => 'السعر الجديد للقطعة (\$) *',
                    OfferDiscountType.percent => 'نسبة الحسم (%) *',
                    OfferDiscountType.fixedAmount => 'مبلغ الحسم للقطعة (\$) *',
                  },
                  hintText: switch (_type) {
                    OfferDiscountType.fixedPrice => 'مثال: 0.90',
                    OfferDiscountType.percent => 'مثال: 10',
                    OfferDiscountType.fixedAmount => 'مثال: 0.10',
                  },
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'وصف مختصر (اختياري)',
                  hintText: 'مثال: عرض الكرتونة',
                ),
              ),
              if (prod != null && qty > 0 && newUnitPrice != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(color: AppColors.successBorder),
                  ),
                  child: Text(
                    'عند طلب $qty قطعة من «${prod.name}»:\n'
                    'سعر القطعة يصبح ${Fmt.moneyWithCurrency(newUnitPrice)} بدلاً من ${Fmt.moneyWithCurrency(prod.effectivePrice)} '
                    '(إجمالي: ${Fmt.moneyWithCurrency(qty * newUnitPrice)})',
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
              : const Text('حفظ العرض'),
        ),
      ],
    );
  }
}

class _InvoiceThresholdOfferDialog extends ConsumerStatefulWidget {
  const _InvoiceThresholdOfferDialog({this.existing});

  final InvoiceThresholdOffer? existing;

  @override
  ConsumerState<_InvoiceThresholdOfferDialog> createState() =>
      _InvoiceThresholdOfferDialogState();
}

class _InvoiceThresholdOfferDialogState
    extends ConsumerState<_InvoiceThresholdOfferDialog> {
  late final _titleCtrl = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final _thresholdCtrl = TextEditingController(
    text: widget.existing != null
        ? Fmt.formatClean(widget.existing!.minInvoiceTotal)
        : '',
  );
  late InvoiceOfferDiscountType _type =
      widget.existing?.discountType ?? InvoiceOfferDiscountType.fixedAmount;
  late final _valueCtrl = TextEditingController(
    text: widget.existing != null
        ? Fmt.formatClean(widget.existing!.discountValue)
        : '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _thresholdCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final threshold = Fmt.toDouble(_thresholdCtrl.text.trim()) ?? 0;
    final val = Fmt.toDouble(_valueCtrl.text.trim()) ?? 0;
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل اسم العرض');
      return;
    }
    if (threshold <= 0) {
      AppFeedback.info(context, 'أدخل الحد الأدنى لقيمة الفاتورة');
      return;
    }
    if (val <= 0) {
      AppFeedback.info(context, 'أدخل قيمة الحسم');
      return;
    }
    if (_type == InvoiceOfferDiscountType.percent && val > 100) {
      AppFeedback.info(context, 'النسبة لا يمكن أن تتجاوز 100%');
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).saveInvoiceThresholdOffer(
            id: widget.existing?.id,
            title: title,
            minInvoiceTotal: threshold,
            discountType: _type,
            discountValue: val,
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
    final threshold = Fmt.toDouble(_thresholdCtrl.text.trim()) ?? 0;
    final val = Fmt.toDouble(_valueCtrl.text.trim()) ?? 0;
    final discPreview = _type == InvoiceOfferDiscountType.percent
        ? threshold * (val.clamp(0, 100) / 100)
        : val.clamp(0, threshold);

    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'إضافة عرض على إجمالي الفاتورة'
            : 'تعديل عرض الفاتورة',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم العرض *',
                  hintText: 'مثال: حسم فاتورة الـ 500\$',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _thresholdCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'الحد الأدنى لقيمة الفاتورة (\$) *',
                  hintText: 'مثال: 500',
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<InvoiceOfferDiscountType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'نوع الحسم *'),
                items: [
                  for (final t in InvoiceOfferDiscountType.values)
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
                  labelText: _type == InvoiceOfferDiscountType.percent
                      ? 'نسبة الحسم (%) *'
                      : 'مبلغ الحسم (\$) *',
                  hintText: _type == InvoiceOfferDiscountType.percent
                      ? 'مثال: 5'
                      : 'مثال: 25',
                ),
              ),
              if (threshold > 0 && val > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.successSoft,
                    borderRadius: AppRadius.borderSm,
                    border: Border.all(color: AppColors.successBorder),
                  ),
                  child: Text(
                    'إذا وصلت الفاتورة إلى ${Fmt.moneyWithCurrency(threshold)} ← يحصل العميل على حسم ${Fmt.moneyWithCurrency(discPreview)} تلقائياً.',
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
              : const Text('حفظ العرض'),
        ),
      ],
    );
  }
}

class _OfferCard extends ConsumerWidget {
  const _OfferCard({required this.offer});

  final AppOffer offer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: AppProductThumbnail(
                imageUrl: offer.imageUrl,
                size: 200,
                borderRadius: 12,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    if (offer.productName != null) ...[
                      const SizedBox(height: 4),
                      StatusChip(
                        label: 'المنتج: ${offer.productName}',
                        color: AppColors.primary,
                        icon: Icons.inventory_2_outlined,
                        compact: true,
                      ),
                    ],
                    if (offer.description != null &&
                        offer.description!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        offer.description!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Switch(
                value: offer.isActive,
                onChanged: (v) async {
                  try {
                    await ref
                        .read(catalogRepositoryProvider)
                        .setOfferActive(offer.id, v);
                    ref.invalidate(offersProvider);
                    ref.invalidate(activeOfferProvider);
                  } catch (e) {
                    if (context.mounted) AppFeedback.fromError(context, e);
                  }
                },
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _notifyCustomers(context, ref),
                  icon: const Icon(Icons.notifications_active_outlined, size: 18),
                  label: const Text('إرسال إشعار للعملاء'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'حذف العرض',
                onPressed: () => _delete(context, ref),
                icon: Icon(
                  Icons.delete_outline,
                  color: AppColors.ofDanger(context),
                ),
              ),
            ],
          ),
          if (offer.createdAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'أضيف: ${Fmt.dateTime(offer.createdAt)}',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.ofMuted(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _notifyCustomers(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'إرسال إشعار للعملاء',
      message: 'هل تريد إرسال إشعار مع صورة العرض لجميع العملاء؟',
      confirmLabel: 'إرسال الإشعار',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(salesRepositoryProvider).adminSendBroadcastNotification(
            title: 'عرض جديد: ${offer.title}',
            body: offer.description?.isNotEmpty == true
                ? offer.description!
                : (offer.productName != null
                    ? 'تخفيض خاص على ${offer.productName}'
                    : 'عرض تخفيض جديد متاح الآن للعملاء'),
            targetRole: 'customer',
            imageUrl: offer.imageUrl,
            extraData: {'offer_id': offer.id},
          );
      if (context.mounted) {
        AppFeedback.success(context, 'تم إرسال الإشعار بالصورة للعملاء بنجاح');
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف العرض',
      message: 'هل أنت متأكد من حذف «${offer.title}»؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteOffer(offer.id);
      ref.invalidate(offersProvider);
      ref.invalidate(activeOfferProvider);
      if (context.mounted) AppFeedback.success(context, 'تم حذف العرض');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _CreateOfferDialog extends ConsumerStatefulWidget {
  const _CreateOfferDialog();

  @override
  ConsumerState<_CreateOfferDialog> createState() => _CreateOfferDialogState();
}

class _CreateOfferDialogState extends ConsumerState<_CreateOfferDialog> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  String? _imageUrl;
  String? _selectedProductId;
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final url = await ref
          .read(productImageServiceProvider)
          .processAndUploadImage(bytes);
      if (mounted) {
        setState(() {
          _imageUrl = url;
          _uploading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل عنوان العرض');
      return;
    }
    if (_imageUrl == null || _imageUrl!.isEmpty) {
      AppFeedback.info(context, 'اختر صورة العرض أولاً');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).createOffer(
            title: title,
            description: _desc.text.trim(),
            imageUrl: _imageUrl!,
            productId: _selectedProductId,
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
    final products = ref.watch(activeProductsProvider).valueOrNull ?? const [];

    return AlertDialog(
      title: const Text('إضافة عرض تخفيض جديد'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _uploading ? null : _pickImage,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.ofSurfaceSubtle(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.ofBorder(context)),
                  ),
                  child: _uploading
                      ? const Center(child: CircularProgressIndicator())
                      : (_imageUrl != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AppProductThumbnail(
                                imageUrl: _imageUrl,
                                size: 150,
                                borderRadius: 12,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 36,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'اضغط لاختيار صورة العرض',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ofTextSecondary(context),
                                  ),
                                ),
                              ],
                            )),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'عنوان العرض *',
                  hintText: 'مثال: خصم 20% على الشواحن السريعة',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _desc,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'تفاصيل العرض (اختياري)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedProductId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'المنتج المشمول بالعرض (اختياري)',
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('بدون منتج محدد (عرض عام)'),
                  ),
                  ...products.map(
                    (p) => DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedProductId = v),
              ),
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
          onPressed: (_saving || _uploading) ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ العرض'),
        ),
      ],
    );
  }
}
