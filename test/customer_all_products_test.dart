import 'package:masar/core/constants/enums.dart';
import 'package:masar/data/models/catalog_models.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/models/user_models.dart';
import 'package:masar/features/admin/customer_pages_settings_page.dart';
import 'package:masar/features/customer/customer_home_page.dart';
import 'package:masar/features/customer/state/customer_cart_provider.dart';
import 'package:masar/state/auth_controller.dart';
import 'package:masar/state/data_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('CustomerPagesConfig defaults and json round-trip', () {
    const def = CustomerPagesConfig();
    expect(def.showAccessories, isTrue);
    expect(def.showPhones, isTrue);
    expect(def.showAllProducts, isTrue);
    expect(def.hasAnyVisible, isTrue);

    final parsed = CustomerPagesConfig.fromJson(const {
      'show_accessories': false,
      'show_phones': true,
      'show_all_products': false,
    });
    expect(parsed.showAccessories, isFalse);
    expect(parsed.showPhones, isTrue);
    expect(parsed.showAllProducts, isFalse);
    expect(parsed.toJson(), {
      'show_accessories': false,
      'show_phones': true,
      'show_all_products': false,
      'show_other_products': true,
    });
  });

  test('CustomerCartNotifier allows unlimited quantities for All Products', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    const limitedProduct = Product(
      id: 'p-1',
      name: 'شاحن سريع',
      defaultPrice: 10,
      minStock: 1,
      isActive: true,
    );
    const stockRow = VehicleStockRow(
      id: 'vs-1',
      vehicleId: 'v-1',
      productId: 'p-1',
      quantity: 2,
      productName: 'شاحن سريع',
      minStock: 1,
      defaultPrice: 10,
    );
    const outOfStockProduct = Product(
      id: 'p-2',
      name: 'سماعة بلوتوث',
      defaultPrice: 25,
      minStock: 1,
      isActive: true,
    );

    final notifier = container.read(customerCartProvider.notifier);

    // محدود في الإكسسوارات عند 2
    expect(notifier.setQuantity(stockRow, 5, unlimited: false), isFalse);
    expect(notifier.setQuantity(stockRow, 2, unlimited: false), isTrue);

    // غير محدود في اكسسوارات الهواتف حتى لو الكمية 500 أو المنتج غير متوفر بالمخزون
    final catalogRow2 = productToCatalogStockRow(outOfStockProduct);
    expect(notifier.setQuantity(catalogRow2, 500, unlimited: true), isTrue);

    final summary = CustomerCartSummary.fromStock(
      container.read(customerCartProvider),
      const [stockRow],
      allProducts: const [limitedProduct, outOfStockProduct],
    );
    expect(summary.distinctCount, 2);
    expect(summary.totalUnits, 502);
    expect(summary.total, 2 * 10 + 500 * 25);
  });

  testWidgets(
    'CustomerHomePage shows all 3 tabs and respects visibility config',
    (tester) async {
      const profile = Profile(
        id: 'u-1',
        fullName: 'عميل تجريبي',
        role: UserRole.customer,
        isActive: true,
        shopId: 's-1',
      );
      const ctx = CustomerLineContext(
        profile: profile,
        shop: Shop(id: 's-1', name: 'محل النور', previousDebt: 0),
        stock: [],
      );

      final router = GoRouter(
        initialLocation: '/customer-home',
        routes: [
          GoRoute(
            path: '/customer-home',
            builder: (_, _) => const CustomerHomePage(),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentProfileProvider.overrideWith((ref) => profile),
            customerLineContextProvider.overrideWith((ref) async => ctx),
            customerPagesConfigProvider.overrideWith(
              (ref) async => const CustomerPagesConfig(
                showAccessories: true,
                showPhones: false,
                showAllProducts: true,
              ),
            ),
            activeProductsProvider.overrideWith((ref) async => const []),
            activePhonesProvider.overrideWith((ref) async => const []),
            unreadNotificationsProvider.overrideWith((ref) async => 0),
            activeOfferProvider.overrideWith((ref) async => null),
            appUpdateConfigProvider.overrideWith(
              (ref) async => const AppUpdateConfig(),
            ),
            invoiceRequestsProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أكسسوارات'), findsOneWidget);
      expect(find.text('أسعار الجوالات'), findsNothing);
      expect(find.text('اكسسوارات '), findsWidgets);
    },
  );

  testWidgets('CustomerPagesSettingsPage renders dynamic store pages manager', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerStorePagesProvider.overrideWith(
            (ref) async => const [
              CustomerStorePage(
                id: 'p1',
                title: 'اكسسوارات الهواتف',
                categories: ['شواحن', 'كابلات'],
              ),
              CustomerStorePage(
                id: 'p2',
                title: 'أسعار الجوالات',
                pageType: CustomerPageType.phones,
                isSystem: true,
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: CustomerPagesSettingsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('إدارة صفحات متجر العميل'), findsOneWidget);
    expect(find.text('اكسسوارات الهواتف'), findsOneWidget);
    expect(find.text('أسعار الجوالات'), findsOneWidget);
    expect(find.text('إضافة صفحة'), findsOneWidget);
  });
}
