import '../../core/utils/formatters.dart';
import '../models/catalog_models.dart';
import '../models/sales_models.dart';

/// نتيجة تسعير صنف واحد بعد تطبيق عروض الكمية وحسم المحل المخصص للصنف.
class PricedLineResult {
  const PricedLineResult({
    required this.productId,
    required this.quantity,
    required this.originalUnitPrice,
    required this.baseUnitPrice,
    required this.effectiveUnitPrice,
    this.appliedQuantityOffer,
    this.appliedShopProductDiscount,
    this.nextQuantityOffer,
  });

  final String productId;
  final int quantity;
  final double originalUnitPrice;
  final double baseUnitPrice;
  final double effectiveUnitPrice;
  final ProductQuantityOffer? appliedQuantityOffer;
  final ShopProductDiscount? appliedShopProductDiscount;
  final ProductQuantityOffer? nextQuantityOffer;

  double get lineOriginalTotal =>
      double.parse((quantity * originalUnitPrice).toStringAsFixed(2));
  double get lineEffectiveTotal =>
      double.parse((quantity * effectiveUnitPrice).toStringAsFixed(2));
  double get lineSavings =>
      (lineOriginalTotal - lineEffectiveTotal).clamp(0, double.infinity);
  bool get hasSpecialPricing => effectiveUnitPrice < baseUnitPrice - 0.004;

  /// تلميح للعميل حول الشريحة الكمية التالية (إن وُجدت).
  String? get nextTierHint {
    final next = nextQuantityOffer;
    if (next == null) return null;
    final needed = next.minQuantity - quantity;
    if (needed <= 0) return null;
    final nextPrice = next.applyToPrice(baseUnitPrice);
    return 'أضف $needed قطعة ليصبح السعر ${Fmt.moneyWithCurrency(nextPrice)}';
  }

  /// وصف الحسم المطبق على هذا الصنف.
  String? get appliedBadgeLabel {
    if (appliedShopProductDiscount != null && appliedQuantityOffer != null) {
      return 'عرض كمية + سعر خاص للمحل';
    }
    if (appliedShopProductDiscount != null) {
      return 'سعر خاص للمحل';
    }
    if (appliedQuantityOffer != null) {
      return 'عرض كمية (${appliedQuantityOffer!.minQuantity}+)';
    }
    return null;
  }
}

/// ملخص التسعير الكامل للسلة أو الفاتورة شاملة كل الحسومات والعروض.
class OrderPricingSummary {
  const OrderPricingSummary({
    required this.originalSubtotal,
    required this.subtotalAfterItems,
    required this.itemDiscountsTotal,
    required this.invoiceOfferDiscount,
    required this.shopGeneralDiscount,
    required this.finalTotal,
    this.appliedInvoiceOffer,
    this.nextInvoiceOffer,
    this.shopDiscountLabel,
  });

  final double originalSubtotal;
  final double subtotalAfterItems;
  final double itemDiscountsTotal;
  final double invoiceOfferDiscount;
  final double shopGeneralDiscount;
  final double finalTotal;
  final InvoiceThresholdOffer? appliedInvoiceOffer;
  final InvoiceThresholdOffer? nextInvoiceOffer;
  final String? shopDiscountLabel;

  /// الحسم الكلي على مستوى الفاتورة (عرض الفاتورة + حسم المحل العام).
  double get orderLevelDiscount => double.parse(
        (invoiceOfferDiscount + shopGeneralDiscount).toStringAsFixed(2),
      );

  /// إجمالي التوفير الكلي (أصناف + فاتورة + محل).
  double get totalSavings => double.parse(
        (originalSubtotal - finalTotal).clamp(0, double.infinity).toStringAsFixed(2),
      );

  /// المبلغ المتبقي للوصول إلى عرض الفاتورة التالي.
  double? get amountToNextInvoiceOffer {
    final next = nextInvoiceOffer;
    if (next == null) return null;
    final diff = next.minInvoiceTotal - subtotalAfterItems;
    return diff > 0 ? double.parse(diff.toStringAsFixed(2)) : null;
  }

  /// نسبة التقدم نحو عرض الفاتورة التالي (0..1).
  double get nextInvoiceOfferProgress {
    final next = nextInvoiceOffer;
    if (next == null || next.minInvoiceTotal <= 0) return 1;
    return (subtotalAfterItems / next.minInvoiceTotal).clamp(0.0, 1.0);
  }

  String? buildDiscountSummaryText() {
    final parts = <String>[];
    if (appliedInvoiceOffer != null && invoiceOfferDiscount > 0) {
      parts.add(
        '${appliedInvoiceOffer!.title}: -${Fmt.moneyWithCurrency(invoiceOfferDiscount)}',
      );
    }
    if (shopGeneralDiscount > 0) {
      parts.add(
        '${shopDiscountLabel ?? 'حسم مخصص للمحل'}: -${Fmt.moneyWithCurrency(shopGeneralDiscount)}',
      );
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static const OrderPricingSummary empty = OrderPricingSummary(
    originalSubtotal: 0,
    subtotalAfterItems: 0,
    itemDiscountsTotal: 0,
    invoiceOfferDiscount: 0,
    shopGeneralDiscount: 0,
    finalTotal: 0,
  );
}

/// محرك التسعير الموحّد — يُطابق منطق دوال Postgres بالملف 41 حرفياً.
abstract final class PricingEngine {
  /// تسعير صنف واحد حسب الكمية وعروض الكمية وأسعار المحل المخصصة.
  static PricedLineResult priceLine({
    required String productId,
    required int quantity,
    required double defaultPrice,
    double? discountPrice,
    List<ProductQuantityOffer> quantityOffers = const [],
    List<ShopProductDiscount> shopProductDiscounts = const [],
  }) {
    final baseUnit =
        (discountPrice != null && discountPrice > 0 && discountPrice < defaultPrice)
            ? discountPrice
            : defaultPrice;

    var bestUnit = baseUnit;
    ProductQuantityOffer? appliedQtyOffer;
    ProductQuantityOffer? nextQtyOffer;

    final activeQtyOffers = quantityOffers
        .where((o) => o.isActive && o.productId == productId)
        .toList()
      ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));

    for (final offer in activeQtyOffers) {
      if (quantity >= offer.minQuantity) {
        final candidate = offer.applyToPrice(baseUnit);
        if (candidate <= bestUnit) {
          bestUnit = candidate;
          appliedQtyOffer = offer;
        }
      } else {
        nextQtyOffer ??= offer;
      }
    }

    ShopProductDiscount? appliedShopDisc;
    for (final sd in shopProductDiscounts) {
      if (sd.isActive && sd.productId == productId) {
        final candidate = sd.applyToPrice(bestUnit);
        if (candidate < bestUnit) {
          bestUnit = candidate;
          appliedShopDisc = sd;
        }
        break;
      }
    }

    return PricedLineResult(
      productId: productId,
      quantity: quantity,
      originalUnitPrice: defaultPrice,
      baseUnitPrice: baseUnit,
      effectiveUnitPrice: double.parse(bestUnit.toStringAsFixed(2)),
      appliedQuantityOffer: appliedQtyOffer,
      appliedShopProductDiscount: appliedShopDisc,
      nextQuantityOffer: nextQtyOffer,
    );
  }

  /// حساب ملخص الفاتورة (عروض إجمالي الفاتورة + الحسم العام للمحل).
  static OrderPricingSummary priceOrder({
    required double originalSubtotal,
    required double subtotalAfterItems,
    required List<InvoiceThresholdOffer> invoiceOffers,
    Shop? shop,
  }) {
    final sub = subtotalAfterItems < 0 ? 0.0 : subtotalAfterItems;
    final activeInvOffers = invoiceOffers.where((o) => o.isActive).toList()
      ..sort((a, b) => a.minInvoiceTotal.compareTo(b.minInvoiceTotal));

    InvoiceThresholdOffer? appliedInvOffer;
    InvoiceThresholdOffer? nextInvOffer;

    for (final offer in activeInvOffers) {
      if (sub >= offer.minInvoiceTotal) {
        appliedInvOffer = offer;
      } else {
        nextInvOffer ??= offer;
      }
    }

    final invDiscount = appliedInvOffer?.computeDiscount(sub) ?? 0.0;
    final afterInvOffer = (sub - invDiscount).clamp(0.0, double.infinity);

    final shopDiscount =
        shop != null ? shop.computeGeneralDiscount(afterInvOffer) : 0.0;

    final finalTotal = double.parse(
      (sub - invDiscount - shopDiscount).clamp(0.0, double.infinity).toStringAsFixed(2),
    );
    final itemDiscounts = double.parse(
      (originalSubtotal - sub).clamp(0.0, double.infinity).toStringAsFixed(2),
    );

    return OrderPricingSummary(
      originalSubtotal: double.parse(originalSubtotal.toStringAsFixed(2)),
      subtotalAfterItems: double.parse(sub.toStringAsFixed(2)),
      itemDiscountsTotal: itemDiscounts,
      invoiceOfferDiscount: invDiscount,
      shopGeneralDiscount: shopDiscount,
      finalTotal: finalTotal,
      appliedInvoiceOffer: appliedInvOffer,
      nextInvoiceOffer: nextInvOffer,
      shopDiscountLabel:
          (shop != null && shop.hasCustomDiscount) ? shop.discountLabel : null,
    );
  }
}
