import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/ui_helpers.dart';
import '../../../data/models/catalog_models.dart';
import '../../../widgets/app_product_image.dart';
import '../design/customer_design_system.dart';
import '../state/customer_cart_provider.dart';

/// صفحة تفاصيل وتكبير صورة المنتج (بصيغة متجر إلكتروني احترافية) مع دعم 3D عند توفره.
class CustomerProductDetailPage extends ConsumerStatefulWidget {
  const CustomerProductDetailPage({super.key, required this.row});

  final VehicleStockRow row;

  static Future<void> open(BuildContext context, VehicleStockRow row) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProductDetailPage(row: row),
      ),
    );
  }

  @override
  ConsumerState<CustomerProductDetailPage> createState() =>
      _CustomerProductDetailPageState();
}

class _CustomerProductDetailPageState
    extends ConsumerState<CustomerProductDetailPage> {
  late bool _useReal3d = _hasModel3d;

  bool get _hasModel3d => (widget.row.model3dUrl?.trim().isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final cart = ref.watch(customerCartProvider);
    final qty = cart[row.productId] ?? 0;
    final desc = row.description?.trim();
    final sku = row.sku?.trim();
    final barcode = row.barcode?.trim();
    final category = row.category?.trim();

    return Scaffold(
      backgroundColor: CustomerColors.canvas(context),
      appBar: AppBar(
        backgroundColor: CustomerColors.card(context),
        elevation: 0,
        title: Text(
          'تفاصيل المنتج',
          style: CustomerText.h2(context),
        ),
        actions: [
          if (_hasModel3d)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_in_ar_rounded, size: 15),
                    label: Text('3D', style: TextStyle(fontSize: 11)),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.photo_outlined, size: 15),
                    label: Text('صورة', style: TextStyle(fontSize: 11)),
                  ),
                ],
                selected: {_useReal3d},
                onSelectionChanged: (v) => setState(() => _useReal3d = v.first),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // مساحة عرض الصورة / المجسم على خلفية بيضاء واضحة
                Container(
                  height: 310,
                  decoration: BoxDecoration(
                    color: CustomerColors.imageWell(context),
                    borderRadius: CustomerRadius.borderLg,
                    border: Border.all(color: CustomerColors.border(context)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (_useReal3d && _hasModel3d)
                        ModelViewer(
                          src: row.model3dUrl!.trim(),
                          alt: row.productName,
                          ar: true,
                          autoRotate: true,
                          cameraControls: true,
                          backgroundColor: Colors.white,
                        )
                      else
                        InteractiveViewer(
                          minScale: 1.0,
                          maxScale: 4.5,
                          boundaryMargin: const EdgeInsets.all(48),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: AppProductThumbnail(
                                imageUrl: row.imageUrl,
                                size: 260,
                                borderRadius: 12,
                                fit: BoxFit.contain,
                                transparent: true,
                              ),
                            ),
                          ),
                        ),
                      if (row.hasDiscount)
                        PositionedDirectional(
                          top: 12,
                          start: 12,
                          child: CustomerStatusBadge(
                            label: 'وفر ${row.discountPercent}%',
                            color: Colors.white,
                            backgroundColor: CustomerColors.brandOrange,
                          ),
                        ),
                      if (!_useReal3d || !_hasModel3d)
                        PositionedDirectional(
                          bottom: 10,
                          end: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: CustomerColors.navy.withValues(alpha: 0.72),
                              borderRadius: CustomerRadius.borderPill,
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.zoom_in_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'قرّب للتكبير',
                                  style: TextStyle(
                                    fontFamily: CustomerText.fontFamily,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // بطاقة المعلومات
                CustomerCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (category != null && category.isNotEmpty)
                            CustomerStatusBadge(
                              label: category,
                              color: CustomerColors.navyMid,
                              backgroundColor:
                                  CustomerColors.surfaceSubtle(context),
                            ),
                          CustomerStatusBadge(
                            label: 'متوفر: ${Fmt.qty(row.quantity)} قطعة',
                            icon: Icons.check_circle_outline_rounded,
                            color: row.isLow
                                ? CustomerColors.warningColor(context)
                                : CustomerColors.successColor(context),
                            backgroundColor: row.isLow
                                ? CustomerColors.warningBg(context)
                                : CustomerColors.successBg(context),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        row.productName,
                        style: CustomerText.h1(context).copyWith(fontSize: 18.5),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            Fmt.moneyWithCurrency(row.effectivePrice),
                            style: CustomerText.price(context, size: 21),
                          ),
                          if (row.hasDiscount) ...[
                            const SizedBox(width: 10),
                            Text(
                              Fmt.moneyWithCurrency(row.defaultPrice),
                              style: CustomerText.oldPrice(context).copyWith(
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (desc != null && desc.isNotEmpty) ...[
                        const Divider(height: 24),
                        Text(
                          'الوصف',
                          style: CustomerText.cardTitle(context),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          desc,
                          style: CustomerText.body(context),
                        ),
                      ],
                      if ((sku != null && sku.isNotEmpty) ||
                          (barcode != null && barcode.isNotEmpty)) ...[
                        const Divider(height: 24),
                        if (sku != null && sku.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'رمز المنتج (SKU)',
                                  style: CustomerText.caption(context),
                                ),
                                Text(
                                  sku,
                                  textDirection: TextDirection.ltr,
                                  style: CustomerText.cardTitle(context),
                                ),
                              ],
                            ),
                          ),
                        if (barcode != null && barcode.isNotEmpty)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'الباركود',
                                style: CustomerText.caption(context),
                              ),
                              Text(
                                barcode,
                                textDirection: TextDirection.ltr,
                                style: CustomerText.cardTitle(context),
                              ),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // شريط الإجراء السفلي الثابت
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: CustomerColors.card(context),
              border: Border(
                top: BorderSide(color: CustomerColors.border(context)),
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
                          qty > 0 ? 'الإجمالي لهذا الصنف' : 'سعر الوحدة',
                          style: CustomerText.caption(context),
                        ),
                        Text(
                          Fmt.moneyWithCurrency(
                            qty > 0
                                ? qty * row.effectivePrice
                                : row.effectivePrice,
                          ),
                          style: CustomerText.price(context, size: 17),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (qty == 0)
                    Expanded(
                      flex: 2,
                      child: CustomerButton(
                        label: 'أضف إلى السلة',
                        icon: Icons.add_shopping_cart_rounded,
                        height: 44,
                        isFullWidth: true,
                        onPressed: () {
                          final ok = ref
                              .read(customerCartProvider.notifier)
                              .increment(row);
                          if (!ok && context.mounted) {
                            AppFeedback.info(
                              context,
                              'الكمية المتوفرة: ${row.quantity}',
                            );
                          }
                        },
                      ),
                    )
                  else
                    Expanded(
                      flex: 2,
                      child: CustomerQtyStepper(
                        quantity: qty,
                        maxQuantity: row.quantity,
                        height: 44,
                        expanded: true,
                        onIncrement: () {
                          final ok = ref
                              .read(customerCartProvider.notifier)
                              .increment(row);
                          if (!ok && context.mounted) {
                            AppFeedback.info(
                              context,
                              'الكمية المتوفرة: ${row.quantity}',
                            );
                          }
                        },
                        onDecrement: () => ref
                            .read(customerCartProvider.notifier)
                            .decrement(row.productId),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
