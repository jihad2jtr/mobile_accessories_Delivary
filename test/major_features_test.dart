import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:masar/app/router.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/core/utils/formatters.dart';
import 'package:masar/data/models/catalog_models.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/models/user_models.dart';
import 'package:masar/data/services/offline_invoice_service.dart';
import 'package:masar/features/customer/state/customer_phone_cart_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SYP Price Rounding (Fmt.roundSyp)', () {
    tearDown(() => Fmt.sypRoundingMode = 'auto');

    test('rounds smartly in auto mode based on magnitude', () {
      expect(Fmt.roundSyp(159, mode: 'auto'), 160); // nearest 5
      expect(Fmt.roundSyp(79.5, mode: 'auto'), 80); // nearest 5
      expect(Fmt.roundSyp(584, mode: 'auto'), 580); // nearest 10
      expect(Fmt.roundSyp(3470, mode: 'auto'), 3450); // nearest 50
      expect(Fmt.roundSyp(15940, mode: 'auto'), 15900); // nearest 100
      expect(Fmt.roundSyp(159300, mode: 'auto'), 159500); // nearest 500
      expect(Fmt.roundSyp(312600, mode: 'auto'), 313000); // nearest 1000
    });

    test('supports custom admin rounding steps', () {
      expect(Fmt.roundSyp(159, mode: '10'), 160);
      expect(Fmt.roundSyp(159, mode: '50'), 150);
      expect(Fmt.roundSyp(159, mode: '1'), 159);
      expect(Fmt.roundSyp(14320, mode: '500'), 14500);
      expect(Fmt.roundSyp(14320, mode: '1000'), 14000);
      expect(Fmt.moneySyp(1, 159, roundingMode: '10'), '160 ل.س');
    });
  });

  group('AdminPost model', () {
    test('parses from JSON and builds payload cleanly', () {
      final post = AdminPost.fromJson({
        'id': 'post-1',
        'title': 'وصول شحنة جديدة',
        'body': 'تشكيلة شواحن أصلية',
        'category': 'new_arrival',
        'image_url': 'https://example.com/a.jpg',
        'target_role': 'customer',
        'is_pinned': true,
        'is_active': true,
        'products': {'name': 'شاحن 65W'},
      });

      expect(post.category, AdminPostCategory.newArrival);
      expect(post.isPinned, isTrue);
      expect(post.productName, 'شاحن 65W');
      expect(post.toPayload()['category'], 'new_arrival');
    });
  });

  group('Phone vs Accessories invoice separation & phone cart', () {
    test('parses invoice_type and phone_id cleanly', () {
      final phoneInv = Invoice.fromJson({
        'id': 'inv-p1',
        'distributor_id': 'd1',
        'shop_id': 's1',
        'status': 'approved',
        'invoice_type': 'phones',
        'subtotal': 300,
        'discount': 0,
        'total': 300,
        'payment_status': 'unpaid',
        'paid_amount': 0,
        'remaining_amount': 300,
      });
      expect(phoneInv.isPhonesInvoice, isTrue);
      expect(phoneInv.invoiceType, InvoiceType.phones);

      final reqItem = InvoiceRequestItem.fromJson({
        'id': 'ri-1',
        'request_id': 'req-1',
        'product_id': null,
        'phone_id': 'ph-1',
        'product_name': 'Samsung A55 (8/256)',
        'quantity': 2,
        'unit_price': 320,
      });
      expect(reqItem.isPhoneItem, isTrue);
      expect(reqItem.productId, isNull);
      expect(reqItem.lineTotal, 640);
    });

    test('CustomerPhoneCartNotifier tracks phone orders independently', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(customerPhoneCartProvider.notifier);
      final phones = [
        const PhoneItem(
          id: 'ph-1',
          brand: 'Samsung',
          modelName: 'A55',
          price: 300,
          ram: '8GB',
          storage: '256GB',
          isActive: true,
        ),
      ];

      notifier.increment('ph-1');
      notifier.increment('ph-1');
      expect(container.read(customerPhoneCartProvider).totalUnits, 2);
      expect(
        container.read(customerPhoneCartProvider).computeTotal(phones),
        600.0,
      );
      notifier.decrement('ph-1');
      expect(container.read(customerPhoneCartProvider).totalUnits, 1);
      notifier.clear();
      expect(container.read(customerPhoneCartProvider).isEmpty, isTrue);
    });
  });

  group('Distributor customizable permissions & /news routing', () {
    test('Profile.hasPermission respects distributor permissions map', () {
      final dist = Profile.fromJson({
        'id': 'dist-1',
        'full_name': 'مندوب 1',
        'role': 'distributor',
        'is_active': true,
        'permissions': {
          'can_view_central_stock': true,
          'can_merge_invoices': true,
        },
      });

      expect(dist.hasPermission(DistributorPermission.canViewCentralStock), isTrue);
      expect(dist.hasPermission(DistributorPermission.canMergeInvoices), isTrue);
      expect(dist.hasPermission(DistributorPermission.canViewOffers), isFalse);
      expect(dist.enabledPermissionsCount, 2);

      // Router allows /central-stock when granted and blocks /offers when not granted
      expect(
        resolveAuthRedirect(
          profile: dist,
          isLoading: false,
          location: '/central-stock',
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          profile: dist,
          isLoading: false,
          location: '/offers',
        ),
        '/home',
      );
    });

    test('Customer route guard allows both /news and /notifications', () {
      final customer = Profile.fromJson({
        'id': 'cust-1',
        'full_name': 'عميل 1',
        'role': 'customer',
        'is_active': true,
      });

      expect(
        resolveAuthRedirect(
          profile: customer,
          isLoading: false,
          location: '/news',
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          profile: customer,
          isLoading: false,
          location: '/notifications',
        ),
        isNull,
      );
    });
  });

  group('OfflineInvoiceService shop caching', () {
    test('serializes and restores Shop with ShopDiscountType and GPS', () async {
      SharedPreferences.setMockInitialValues({});
      const service = OfflineInvoiceService();
      final shops = [
        const Shop(
          id: 's1',
          name: 'الجملاني للاتصالات',
          previousDebt: 120.5,
          latitude: 36.15934,
          longitude: 37.70316,
          lineId: 'line-1',
          lineName: 'الخط الشمالي',
          discountType: ShopDiscountType.percent,
          discountValue: 5,
          discountNote: 'عميل مميز',
        ),
        const Shop(
          id: 's2',
          name: 'مال الشام',
          previousDebt: 0,
          latitude: 36.23328,
          longitude: 37.81325,
          discountType: ShopDiscountType.fixed,
          discountValue: 10,
        ),
      ];

      await service.cacheShops(shops);
      final restored = await service.loadCachedShops();

      expect(restored.length, 2);
      expect(restored[0].name, 'الجملاني للاتصالات');
      expect(restored[0].discountType, ShopDiscountType.percent);
      expect(restored[0].discountValue, 5);
      expect(restored[0].lineName, 'الخط الشمالي');
      expect(restored[0].latitude, closeTo(36.15934, 0.0001));
      expect(restored[0].longitude, closeTo(37.70316, 0.0001));
      expect(restored[1].discountType, ShopDiscountType.fixed);
    });
  });
}
