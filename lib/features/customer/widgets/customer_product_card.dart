import 'package:flutter/material.dart';

import '../../../core/constants/enums.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/catalog_models.dart';
import '../design/customer_design_system.dart';

/// بطاقة منتج شبكية (عمودان) بأسلوب أمازون العصري:
/// بطاقة بيضاء نظيفة، مساحة صورة كبيرة بخلفية بيضاء دون قص، الاسم، التوفر/الرمز، السعر، وزر السلة.
class CustomerProductGridCard extends StatelessWidget {
  const CustomerProductGridCard({
    super.key,
    required this.row,
    required this.selectedQty,
    required this.onOpenDetails,
    required this.onAdd,
    required this.onRemove,
    this.onQuantityTap,
    this.unlimited = false,
    this.featuredTag,
    this.currency = AppCurrency.syp,
    this.usdSypRate,
  });

  final VehicleStockRow row;
  final int selectedQty;
  final VoidCallback onOpenDetails;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback? onQuantityTap;
  final bool unlimited;
  final String? featuredTag;
  final AppCurrency currency;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedQty > 0;
    final sku = row.sku?.trim();
    final hasSku = sku != null && sku.isNotEmpty;

    return CustomerCard(
      padding: const EdgeInsets.all(10),
      borderRadius: CustomerRadius.borderMd,
      selected: isSelected,
      onTap: onOpenDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // مساحة الصورة الرئيسية بخلفية بيضاء نقية بدون قص
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomerProductImageBox(
                    imageUrl: row.imageUrl,
                    size: 165,
                    borderRadius: CustomerRadius.sm,
                    padding: const EdgeInsets.all(8),
                    backgroundColor: const Color(0xFFFFFFFF),
                  ),
                ),
                if (featuredTag != null || row.isSeries)
                  PositionedDirectional(
                    top: 4,
                    start: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: row.isSeries
                            ? CustomerColors.navyMid
                            : CustomerColors.navy,
                        borderRadius: CustomerRadius.borderSm,
                      ),
                      child: Text(
                        featuredTag ?? 'سيريه (${row.seriesModels.length})',
                        style: const TextStyle(
                          fontFamily: CustomerText.fontFamily,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                if (row.hasDiscount)
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CustomerColors.danger,
                        borderRadius: CustomerRadius.borderSm,
                      ),
                      child: Text(
                        '-${row.discountPercent}%',
                        style: const TextStyle(
                          fontFamily: CustomerText.fontFamily,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                if (isSelected)
                  PositionedDirectional(
                    bottom: 4,
                    end: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CustomerColors.brandOrange,
                        borderRadius: CustomerRadius.borderPill,
                      ),
                      child: Text(
                        '$selectedQty في السلة',
                        style: const TextStyle(
                          fontFamily: CustomerText.fontFamily,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // اسم المنتج
          Text(
            row.productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CustomerText.cardTitle(context).copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 3),

          // رمز المنتج (بدون إظهار كمية المخزون للعميل)
          if (hasSku) ...[
            const SizedBox(height: 3),
            Text(
              sku,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
              style: CustomerText.caption(context).copyWith(
                fontSize: 10,
              ),
            ),
          ],
          const SizedBox(height: 5),

          // السعر البارز
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  Fmt.moneyInCurrency(
                    row.effectivePrice,
                    currency: currency,
                    usdSypRate: usdSypRate,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CustomerText.price(context, size: 15).copyWith(
                    color: CustomerColors.primaryText(context),
                  ),
                ),
              ),
              if (row.hasDiscount) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    Fmt.moneyInCurrency(
                      row.defaultPrice,
                      currency: currency,
                      usdSypRate: usdSypRate,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CustomerText.oldPrice(context),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // زر إضافة للسلة أو التحكم بالكمية
          if (selectedQty == 0)
            CustomerButton(
              label: 'أضف للسلة',
              icon: Icons.add_shopping_cart_rounded,
              height: 36,
              fontSize: 12.5,
              isFullWidth: true,
              onPressed: onAdd,
            )
          else
            CustomerQtyStepper(
              quantity: selectedQty,
              maxQuantity: unlimited ? null : row.quantity,
              onIncrement: onAdd,
              onDecrement: onRemove,
              onQuantityTap: onQuantityTap,
              height: 36,
              expanded: true,
            ),
        ],
      ),
    );
  }
}

/// بطاقة منتج أفقية منظمة لوضع القائمة (List View).
class CustomerProductListCard extends StatelessWidget {
  const CustomerProductListCard({
    super.key,
    required this.row,
    required this.selectedQty,
    required this.onOpenDetails,
    required this.onAdd,
    required this.onRemove,
    this.onQuantityTap,
    this.unlimited = false,
    this.currency = AppCurrency.syp,
    this.usdSypRate,
  });

  final VehicleStockRow row;
  final int selectedQty;
  final VoidCallback onOpenDetails;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback? onQuantityTap;
  final bool unlimited;
  final AppCurrency currency;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context) {
    final desc = row.description?.trim();
    final sku = row.sku?.trim();

    return CustomerCard(
      padding: const EdgeInsets.all(10),
      borderRadius: CustomerRadius.borderMd,
      selected: selectedQty > 0,
      onTap: onOpenDetails,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: CustomerProductImageBox(
                  imageUrl: row.imageUrl,
                  size: 92,
                  borderRadius: CustomerRadius.sm,
                  padding: const EdgeInsets.all(6),
                  backgroundColor: const Color(0xFFFFFFFF),
                ),
              ),
              if (row.isSeries)
                PositionedDirectional(
                  top: 4,
                  start: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: CustomerColors.navyMid,
                      borderRadius: CustomerRadius.borderSm,
                    ),
                    child: Text(
                      'سيريه (${row.seriesModels.length})',
                      style: const TextStyle(
                        fontFamily: CustomerText.fontFamily,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              if (row.hasDiscount)
                PositionedDirectional(
                  top: 4,
                  end: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: CustomerColors.danger,
                      borderRadius: CustomerRadius.borderSm,
                    ),
                    child: Text(
                      '-${row.discountPercent}%',
                      style: const TextStyle(
                        fontFamily: CustomerText.fontFamily,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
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
                  style: CustomerText.cardTitle(context).copyWith(fontSize: 14),
                ),
                if (desc != null && desc.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    desc,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CustomerText.caption(context),
                  ),
                ],
                if (sku != null && sku.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'رمز: $sku',
                    style: CustomerText.caption(context),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            Fmt.moneyInCurrency(
                              row.effectivePrice,
                              currency: currency,
                              usdSypRate: usdSypRate,
                            ),
                            style: CustomerText.price(context, size: 15.5)
                                .copyWith(
                              color: CustomerColors.primaryText(context),
                            ),
                          ),
                          if (row.hasDiscount)
                            Text(
                              Fmt.moneyInCurrency(
                                row.defaultPrice,
                                currency: currency,
                                usdSypRate: usdSypRate,
                              ),
                              style: CustomerText.oldPrice(context),
                            ),
                        ],
                      ),
                    ),
                    if (selectedQty == 0)
                      CustomerButton(
                        label: 'أضف للسلة',
                        icon: Icons.add_shopping_cart_rounded,
                        height: 36,
                        fontSize: 12,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        onPressed: onAdd,
                      )
                    else
                      CustomerQtyStepper(
                        quantity: selectedQty,
                        maxQuantity: unlimited ? null : row.quantity,
                        onIncrement: onAdd,
                        onDecrement: onRemove,
                        onQuantityTap: onQuantityTap,
                        height: 36,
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

/// بطاقة منتج مدمجة للقسم الأفقي (العروض أو الأكثر طلباً).
class CustomerFeaturedProductCard extends StatelessWidget {
  const CustomerFeaturedProductCard({
    super.key,
    required this.row,
    required this.selectedQty,
    required this.onOpenDetails,
    required this.onAdd,
    this.tagLabel,
    this.currency = AppCurrency.syp,
    this.usdSypRate,
  });

  final VehicleStockRow row;
  final int selectedQty;
  final VoidCallback onOpenDetails;
  final VoidCallback onAdd;
  final String? tagLabel;
  final AppCurrency currency;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: CustomerCard(
        padding: const EdgeInsets.all(9),
        borderRadius: CustomerRadius.borderMd,
        selected: selectedQty > 0,
        onTap: onOpenDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 104,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomerProductImageBox(
                      imageUrl: row.imageUrl,
                      size: 96,
                      borderRadius: CustomerRadius.sm,
                      padding: const EdgeInsets.all(6),
                      backgroundColor: const Color(0xFFFFFFFF),
                    ),
                  ),
                  if (tagLabel != null)
                    PositionedDirectional(
                      top: 4,
                      start: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: row.hasDiscount
                              ? CustomerColors.danger
                              : CustomerColors.navy,
                          borderRadius: CustomerRadius.borderSm,
                        ),
                        child: Text(
                          tagLabel!,
                          style: const TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              row.productName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CustomerText.cardTitle(context).copyWith(fontSize: 12.5),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Fmt.moneyInCurrency(
                          row.effectivePrice,
                          currency: currency,
                          usdSypRate: usdSypRate,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CustomerText.price(context, size: 13.5).copyWith(
                          color: CustomerColors.primaryText(context),
                        ),
                      ),
                      if (row.hasDiscount)
                        Text(
                          Fmt.moneyInCurrency(
                            row.defaultPrice,
                            currency: currency,
                            usdSypRate: usdSypRate,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: CustomerText.oldPrice(context).copyWith(
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Material(
                  color: selectedQty > 0
                      ? CustomerColors.navy
                      : CustomerColors.brandOrange,
                  borderRadius: CustomerRadius.borderSm,
                  child: InkWell(
                    onTap: onAdd,
                    borderRadius: CustomerRadius.borderSm,
                    child: SizedBox(
                      width: 30,
                      height: 30,
                      child: Icon(
                        selectedQty > 0
                            ? Icons.add_rounded
                            : Icons.add_shopping_cart_rounded,
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
