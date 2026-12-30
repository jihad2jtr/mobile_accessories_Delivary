import 'package:flutter_test/flutter_test.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/data/models/catalog_models.dart';
import 'package:masar/data/models/chat_models.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/services/pricing_engine.dart';

void main() {
  group('PricingEngine — quantity offers, invoice offers, and shop discounts', () {
    const productId = 'prod-cable-1';

    final qtyOffers = [
      const ProductQuantityOffer(
        id: 'q1',
        productId: productId,
        minQuantity: 50,
        discountType: OfferDiscountType.percent,
        discountValue: 5,
      ),
      const ProductQuantityOffer(
        id: 'q2',
        productId: productId,
        minQuantity: 100,
        discountType: OfferDiscountType.fixedPrice,
        discountValue: 0.90,
      ),
    ];

    test(r'applies quantity tier fixed_price ($1 -> $0.90 at 100 pcs)', () {
      final below = PricingEngine.priceLine(
        productId: productId,
        quantity: 20,
        defaultPrice: 1.0,
        quantityOffers: qtyOffers,
      );
      expect(below.effectiveUnitPrice, 1.0);
      expect(below.appliedQuantityOffer, isNull);
      expect(below.nextQuantityOffer?.minQuantity, 50);

      final at100 = PricingEngine.priceLine(
        productId: productId,
        quantity: 100,
        defaultPrice: 1.0,
        quantityOffers: qtyOffers,
      );
      expect(at100.effectiveUnitPrice, 0.90);
      expect(at100.lineEffectiveTotal, 90.0);
      expect(at100.appliedQuantityOffer?.id, 'q2');
    });

    test('combines shop custom product discount with quantity tier', () {
      const shopDisc = ShopProductDiscount(
        id: 'sd1',
        shopId: 'shop-1',
        productId: productId,
        discountType: OfferDiscountType.fixedAmount,
        discountValue: 0.05,
      );

      final res = PricingEngine.priceLine(
        productId: productId,
        quantity: 100,
        defaultPrice: 1.0,
        quantityOffers: qtyOffers,
        shopProductDiscounts: const [shopDisc],
      );
      expect(res.effectiveUnitPrice, 0.85);
      expect(res.appliedShopProductDiscount?.id, 'sd1');
    });

    test('applies invoice total threshold offer + shop general discount', () {
      const invOffers = [
        InvoiceThresholdOffer(
          id: 'inv1',
          title: 'عرض الـ 500\$',
          minInvoiceTotal: 500,
          discountType: InvoiceOfferDiscountType.fixedAmount,
          discountValue: 25,
        ),
        InvoiceThresholdOffer(
          id: 'inv2',
          title: 'عرض الـ 1000\$',
          minInvoiceTotal: 1000,
          discountType: InvoiceOfferDiscountType.percent,
          discountValue: 10,
        ),
      ];

      const vipShop = Shop(
        id: 'shop-vip',
        name: 'محل النخبة',
        previousDebt: 0,
        discountType: ShopDiscountType.percent,
        discountValue: 5,
      );

      // فاتورة 600$ → خصم فاتورة 25$ (المتبقي 575$) → خصم المحل 5% = 28.75$
      final summary = PricingEngine.priceOrder(
        originalSubtotal: 600,
        subtotalAfterItems: 600,
        invoiceOffers: invOffers,
        shop: vipShop,
      );

      expect(summary.invoiceOfferDiscount, 25.0);
      expect(summary.shopGeneralDiscount, 28.75);
      expect(summary.orderLevelDiscount, 53.75);
      expect(summary.finalTotal, 546.25);
      expect(summary.nextInvoiceOffer?.id, 'inv2');
      expect(summary.amountToNextInvoiceOffer, 400.0);
    });
  });

  group('Series product custom step quantity', () {
    test('defaults to 10 and parses custom step value from JSON', () {
      final defaultProd = Product.fromJson({
        'id': 'p1',
        'name': 'جراب سيريه',
        'default_price': 2.5,
        'min_stock': 5,
        'is_active': true,
        'is_series': true,
      });
      expect(defaultProd.seriesStepQty, 10);

      final customProd = Product.fromJson({
        'id': 'p2',
        'name': 'لزقة سيريه',
        'default_price': 1.2,
        'min_stock': 5,
        'is_active': true,
        'is_series': true,
        'series_step_qty': 25,
      });
      expect(customProd.seriesStepQty, 25);
      expect(customProd.toInsert()['series_step_qty'], 25);
    });
  });

  group('CustomerStorePage dynamic category & product matching', () {
    test('matches explicit categories, series, and explicit product IDs', () {
      const page = CustomerStorePage(
        id: 'pg1',
        title: 'صفحة مخصصة',
        categories: ['شواحن', 'سيريهات'],
        productIds: ['special-prod-9'],
      );

      expect(
        page.matchesItem(productId: 'p1', category: 'شواحن', isSeries: false),
        isTrue,
      );
      expect(
        page.matchesItem(productId: 'p2', category: 'أخرى', isSeries: true),
        isTrue,
      );
      expect(
        page.matchesItem(
          productId: 'special-prod-9',
          category: 'كاميرات',
          isSeries: false,
        ),
        isTrue,
      );
      expect(
        page.matchesItem(productId: 'p3', category: 'كاميرات', isSeries: false),
        isFalse,
      );
    });
  });

  group('OrderTrackingStage, Notifications with image, and Chat models', () {
    test('tracking stage steps progress sequentially', () {
      expect(OrderTrackingStage.received.nextStep, OrderTrackingStage.confirmed);
      expect(
        OrderTrackingStage.confirmed.nextStep,
        OrderTrackingStage.preparing,
      );
      expect(
        OrderTrackingStage.preparing.nextStep,
        OrderTrackingStage.outForDelivery,
      );
      expect(
        OrderTrackingStage.outForDelivery.nextStep,
        OrderTrackingStage.delivered,
      );
      expect(OrderTrackingStage.delivered.nextStep, isNull);
    });

    test('AppNotification reads image_url from column or data payload', () {
      final n1 = AppNotification.fromJson({
        'id': 1,
        'target_role': 'all',
        'type': 'broadcast',
        'title': 'عرض',
        'image_url': 'https://example.com/banner.jpg',
        'is_read': false,
      });
      expect(n1.hasImage, isTrue);
      expect(n1.imageUrl, 'https://example.com/banner.jpg');

      final n2 = AppNotification.fromJson({
        'id': 2,
        'target_role': 'customer',
        'type': 'broadcast',
        'title': 'عرض 2',
        'data': {'image_url': 'https://example.com/img2.png'},
        'is_read': false,
      });
      expect(n2.hasImage, isTrue);
      expect(n2.imageUrl, 'https://example.com/img2.png');
    });

    test('ChatMessage parses interactive invoice snapshot & forwarded flag', () {
      final msg = ChatMessage.fromJson({
        'id': 'm1',
        'conversation_id': 'c1',
        'sender_id': 'u1',
        'sender_role': 'admin',
        'sender_name': 'الإدارة',
        'message_type': 'invoice',
        'body': 'هذه فاتورتك',
        'invoice_id': 'inv-1',
        'forwarded_from_id': 'm0',
        'invoice_snapshot': {
          'kind': 'invoice',
          'invoice_id': 'inv-1',
          'invoice_number': 1042,
          'shop_name': 'محل الشام',
          'total': 320.5,
          'items_count': 4,
          'tracking_stage': 'out_for_delivery',
        },
      });
      expect(msg.isForwarded, isTrue);
      expect(msg.hasInvoiceCard, isTrue);
      expect(msg.invoiceSnapshot?.referenceLabel, 'فاتورة #1042');
      expect(
        msg.invoiceSnapshot?.trackingStage,
        OrderTrackingStage.outForDelivery,
      );
    });
  });
}
