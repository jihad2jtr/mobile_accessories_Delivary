import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:masar/app/router.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/core/theme/app_theme.dart';
import 'package:masar/data/models/catalog_models.dart';
import 'package:masar/data/models/fleet_models.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/models/user_models.dart';
import 'package:masar/data/repositories/catalog_repository.dart';
import 'package:masar/data/repositories/sales_repository.dart';
import 'package:masar/data/services/invoice_pdf_service.dart';
import 'package:masar/features/customer/customer_cart_page.dart';
import 'package:masar/features/customer/customer_home_page.dart';
import 'package:masar/features/customer/customer_requests_page.dart';
import 'package:masar/features/customer/state/customer_cart_provider.dart';
import 'package:masar/features/customer/warranty_check_page.dart';
import 'package:masar/features/customer/widgets/customer_product_detail_sheet.dart';
import 'package:masar/state/auth_controller.dart';
import 'package:masar/state/core_providers.dart';
import 'package:masar/state/data_providers.dart';

class _FakeSalesRepository extends Fake implements SalesRepository {
  List<Map<String, dynamic>>? lastSubmittedItems;
  String? lastSubmittedNotes;
  String? lastCancelledRequestId;

  @override
  Future<String> requestInvoice({
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    lastSubmittedItems = items;
    lastSubmittedNotes = notes;
    return 'req-new-1';
  }

  @override
  Future<void> cancelInvoiceRequest(String requestId) async {
    lastCancelledRequestId = requestId;
  }
}

class _FakeCatalogRepository extends Fake implements CatalogRepository {
  WarrantyCheckResult nextWarrantyResult = const WarrantyCheckResult(
    found: false,
  );

  @override
  Future<WarrantyCheckResult> checkWarrantyByCode(String code) async {
    return nextWarrantyResult;
  }
}

const _customerProfile = Profile(
  id: 'cust-1',
  fullName: 'محل النور للاتصالات',
  role: UserRole.customer,
  isActive: true,
);

const _testShop = Shop(id: 'shop-1', name: 'متجر النور', previousDebt: 0);

const _testLine = DistributionLine(
  id: 'line-1',
  name: 'خط الوسط',
  vehicleId: 'veh-1',
  isActive: true,
);

const _testVehicle = Vehicle(
  id: 'veh-1',
  name: 'سيارة 1',
  plateNumber: '1234',
  isActive: true,
);

const _sampleStock = <VehicleStockRow>[
  VehicleStockRow(
    id: 'vs-1',
    vehicleId: 'veh-1',
    productId: 'prod-1',
    quantity: 5,
    productName: 'مشغل MB3 بلوتوث',
    sku: 'MB3-100',
    barcode: '111000111',
    category: 'MB3',
    description: 'مشغل صوت سيارة عالي الجودة',
    minStock: 2,
    defaultPrice: 20.0,
    discountPrice: 15.0,
  ),
  VehicleStockRow(
    id: 'vs-2',
    vehicleId: 'veh-1',
    productId: 'prod-2',
    quantity: 12,
    productName: 'باور بنك 20000mAh',
    sku: 'PWR-200',
    barcode: '222000222',
    category: 'بور',
    description: 'شحن سريع PD',
    minStock: 3,
    defaultPrice: 30.0,
  ),
  VehicleStockRow(
    id: 'vs-3',
    vehicleId: 'veh-1',
    productId: 'prod-3',
    quantity: 8,
    productName: 'حامل جوال مغناطيسي',
    sku: 'HLD-300',
    category: 'حامل جوال',
    minStock: 2,
    defaultPrice: 10.0,
  ),
  VehicleStockRow(
    id: 'vs-4',
    vehicleId: 'veh-1',
    productId: 'prod-4',
    quantity: 6,
    productName: 'ستاند مكتب ألمنيوم',
    sku: 'STD-400',
    category: 'ستاند',
    minStock: 2,
    defaultPrice: 14.0,
  ),
];

final _sampleRequests = <InvoiceRequest>[
  InvoiceRequest(
    id: 'abcdef12-3456-7890-abcd-ef1234567890',
    shopId: 'shop-1',
    customerId: 'cust-1',
    status: InvoiceRequestStatus.pending,
    notes: 'التوصيل صباحاً',
    createdAt: DateTime(2026, 12, 1, 10, 30),
    items: const [
      InvoiceRequestItem(
        id: 'ri-1',
        requestId: 'abcdef12-3456-7890-abcd-ef1234567890',
        productId: 'prod-2',
        productName: 'باور بنك 20000mAh',
        quantity: 2,
        unitPrice: 30.0,
      ),
    ],
  ),
];

Future<ProviderContainer> _pumpCustomerRouterApp(
  WidgetTester tester, {
  String initialLocation = '/customer-home',
  List<InvoiceRequest> requests = const [],
  _FakeSalesRepository? salesRepo,
  _FakeCatalogRepository? catalogRepo,
  Size surfaceSize = const Size(390, 844),
  Map<String, int> initialCart = const {},
}) async {
  final fakeSales = salesRepo ?? _FakeSalesRepository();
  final fakeCatalog = catalogRepo ?? _FakeCatalogRepository();

  const ctx = CustomerLineContext(
    profile: _customerProfile,
    shop: _testShop,
    line: _testLine,
    vehicle: _testVehicle,
    stock: _sampleStock,
    netBalance: 125.0,
  );

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/customer-home',
        builder: (_, _) => const CustomerHomePage(),
      ),
      GoRoute(
        path: '/customer-requests',
        builder: (_, _) => const CustomerRequestsPage(),
      ),
      GoRoute(
        path: '/customer-cart',
        builder: (_, _) => const CustomerCartPage(),
      ),
      GoRoute(
        path: '/warranty-check',
        builder: (_, _) => const WarrantyCheckPage(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const Scaffold(body: Text('صفحة الإشعارات')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        currentProfileProvider.overrideWithValue(_customerProfile),
        customerLineContextProvider.overrideWith((ref) async => ctx),
        invoiceRequestsProvider.overrideWith((ref) async => requests),
        activeOfferProvider.overrideWith((ref) async => null),
        appUpdateConfigProvider.overrideWith((ref) async => const AppUpdateConfig()),
        usdSypRateProvider.overrideWith((ref) async => 15000.0),
        activePhonesProvider.overrideWith(
          (ref) async => [
            PhoneItem(
              id: 'ph-1',
              brand: 'Samsung',
              modelName: 'Galaxy A55',
              price: 350,
              ram: '8GB',
              storage: '256GB',
              updatedAt: DateTime(2026, 12, 4),
            ),
            PhoneItem(
              id: 'ph-2',
              brand: 'Apple',
              modelName: 'iPhone 15',
              price: 820,
              ram: '6GB',
              storage: '128GB',
              updatedAt: DateTime(2026, 12, 4),
            ),
          ],
        ),
        unreadNotificationsProvider.overrideWith((ref) async => 3),
        salesRepositoryProvider.overrideWithValue(fakeSales),
        catalogRepositoryProvider.overrideWithValue(fakeCatalog),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final element = tester.element(find.byType(Navigator).first);
  final container = ProviderScope.containerOf(element);
  if (initialCart.isNotEmpty) {
    for (final entry in initialCart.entries) {
      final row = _sampleStock.firstWhere((r) => r.productId == entry.key);
      container
          .read(customerCartProvider.notifier)
          .setQuantity(row, entry.value);
    }
    await tester.pumpAndSettle();
  }
  return container;
}

void main() {
  test('customer route guard allows all four customer tabs', () {
    for (final route in [
      '/customer-home',
      '/customer-requests',
      '/customer-cart',
      '/warranty-check',
      '/notifications',
    ]) {
      expect(
        resolveAuthRedirect(
          profile: _customerProfile,
          isLoading: false,
          location: route,
        ),
        isNull,
      );
    }

    expect(
      resolveAuthRedirect(
        profile: _customerProfile,
        isLoading: false,
        location: '/dashboard',
      ),
      '/customer-home',
    );
  });

  testWidgets(
    'store page shows header, search, categories, 2-col cards and adds to cart',
    (tester) async {
      await _pumpCustomerRouterApp(tester, requests: _sampleRequests);
      await tester.tap(find.text('أكسسوارات'));
      await tester.pumpAndSettle();

      // الهيدر وعدم وجود قسم الأكثر طلباً
      expect(find.text('الجملاني للاتصالات'), findsOneWidget);
      expect(find.text('متجر النور'), findsOneWidget);
      expect(find.text('+125.00'), findsOneWidget);
      expect(find.text('3'), findsOneWidget); // عداد الإشعارات
      expect(find.text('الأكثر طلباً'), findsNothing);

      // قائمة التصنيفات بجانب شريط البحث
      expect(find.byKey(const Key('customer-category-menu')), findsOneWidget);
      await tester.tap(find.byKey(const Key('customer-category-menu')));
      await tester.pumpAndSettle();

      for (final cat in ['الكل', 'MB3', 'بور', 'حامل جوال', 'ستاند']) {
        expect(find.text(cat), findsWidgets);
      }

      // تصفية بالتصنيف
      await tester.tap(find.text('بور').last);
      await tester.pumpAndSettle();
      expect(find.text('باور بنك 20000mAh'), findsOneWidget);
      expect(find.text('ستاند مكتب ألمنيوم'), findsNothing);

      // العودة للكل ثم البحث برمز المنتج
      await tester.tap(find.byKey(const Key('customer-category-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الكل').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'STD-400');
      await tester.pumpAndSettle();
      expect(find.text('ستاند مكتب ألمنيوم'), findsOneWidget);
      expect(find.text('باور بنك 20000mAh'), findsNothing);

      // مسح البحث وإضافة منتج للسلة
      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أضف للسلة').first);
      await tester.pumpAndSettle();

      // شريط السلة المختصر وعداد الشريط السفلي
      expect(find.text('عرض السلة'), findsOneWidget);
      expect(find.text('1 في السلة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('top header, search and categories remain pinned while scrolling', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(tester, requests: _sampleRequests);
    await tester.tap(find.text('أكسسوارات'));
    await tester.pumpAndSettle();

    final initialTitleTop = tester.getTopLeft(find.text('الجملاني للاتصالات')).dy;
    final initialCatTop = tester.getTopLeft(find.text('الكل')).dy;

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
    await tester.pumpAndSettle();

    expect(find.text('الجملاني للاتصالات'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(tester.getTopLeft(find.text('الجملاني للاتصالات')).dy, initialTitleTop);
    expect(tester.getTopLeft(find.text('الكل')).dy, initialCatTop);
    expect(tester.takeException(), isNull);
  });

  testWidgets('store page fits narrow phone (320px) without overflow', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(tester, surfaceSize: const Size(320, 720));

    expect(find.text('الجملاني للاتصالات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phones tab displays compact excel-like table', (tester) async {
    await _pumpCustomerRouterApp(tester);

    expect(find.text('أكسسوارات'), findsOneWidget);
    expect(find.text('أسعار الجوالات'), findsOneWidget);

    await tester.tap(find.text('أسعار الجوالات'));
    await tester.pumpAndSettle();

    expect(find.text('آخر تحديث للنشرة بتاريخ 2026/12/04'), findsOneWidget);
    expect(find.text('اسم الجوال'), findsWidgets);
    expect(find.text('الرام'), findsWidgets);
    expect(find.text('الذاكرة'), findsWidgets);
    expect(find.text('السعر'), findsWidgets);

    expect(find.text('SAMSUNG'), findsOneWidget);
    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('Galaxy A55'), findsOneWidget);
    expect(find.text('8GB'), findsOneWidget);
    expect(find.text('256GB'), findsOneWidget);
    expect(find.text('5,250,000 ل.س'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping product card opens transparent preview and syncs cart', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(tester);
    await tester.tap(find.text('أكسسوارات'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('باور بنك 20000mAh').first);
    await tester.pumpAndSettle();

    expect(find.byType(CustomerProductDetailPage), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('تفاصيل المنتج'), findsOneWidget);
    expect(find.text('شحن سريع PD'), findsOneWidget);
    expect(find.text('عرض ثلاثي الأبعاد'), findsNothing);

    await tester.tap(find.byIcon(Icons.zoom_in_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.zoom_out_rounded), findsOneWidget);

    await tester.tap(find.text('أضف إلى السلة'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsWidgets);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProductDetailPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('product preview shows 3D button when model3dUrl exists', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(tester);
    final ctx = tester.element(find.byType(CustomerHomePage));

    const rowWith3d = VehicleStockRow(
      id: 'vs-3d',
      vehicleId: 'veh-1',
      productId: 'prod-3d',
      quantity: 4,
      productName: 'حامل ثلاثي الأبعاد',
      sku: 'SKU-3D',
      minStock: 1,
      model3dUrl: 'https://example.com/stand.glb',
      defaultPrice: 25.0,
    );

    CustomerProductDetailPage.open(ctx, rowWith3d);
    await tester.pumpAndSettle();

    expect(find.byType(CustomerProductDetailPage), findsOneWidget);
    expect(find.text('عرض ثلاثي الأبعاد'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart empty state navigates back to store', (tester) async {
    await _pumpCustomerRouterApp(tester, initialLocation: '/customer-cart');

    expect(find.text('سلة التسوق فارغة'), findsOneWidget);
    await tester.tap(find.text('العودة للمتجر'));
    await tester.pumpAndSettle();

    expect(find.byType(CustomerHomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cart updates quantities, deletes items, and submits order cleanly',
    (tester) async {
      final salesRepo = _FakeSalesRepository();
      await _pumpCustomerRouterApp(
        tester,
        initialLocation: '/customer-cart',
        salesRepo: salesRepo,
        initialCart: {'prod-1': 2, 'prod-2': 1},
      );

      expect(find.text('مشغل MB3 بلوتوث'), findsOneWidget);
      expect(find.text('باور بنك 20000mAh'), findsOneWidget);
      // 2*15 + 1*30 = 60$ * 15,000 = 900,000 ل.س (العملة الأساسية الليرة السورية)
      expect(find.text('900,000 ل.س'), findsWidgets);

      // زيادة كمية باور بنك -> يصبح 2*15 + 2*30 = 90$ * 15,000 = 1,350,000 ل.س
      await tester.tap(find.byTooltip('زيادة الكمية').last);
      await tester.pumpAndSettle();
      expect(find.text('1,350,000 ل.س'), findsWidgets);

      // حذف مشغل MB3 -> يتبقى 60$ * 15,000 = 900,000 ل.س
      await tester.tap(find.byTooltip('حذف من السلة').first);
      await tester.pumpAndSettle();
      expect(find.text('مشغل MB3 بلوتوث'), findsNothing);
      expect(find.text('900,000 ل.س'), findsWidgets);

      // إتمام الطلب
      await tester.tap(find.text('إتمام الطلب'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد وإرسال'));
      await tester.pumpAndSettle();

      expect(salesRepo.lastSubmittedItems, [
        {'product_id': 'prod-2', 'quantity': 2},
      ]);
      expect(find.byType(CustomerRequestsPage), findsOneWidget);
      expect(find.textContaining('تم استلام طلب الفاتورة'), findsOneWidget);
      expect(find.text('طباعة الفاتورة'), findsOneWidget);
      expect(find.text('مشاركة PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('my orders empty state and populated order details work', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(
      tester,
      initialLocation: '/customer-requests',
      requests: const [],
    );
    expect(find.text('لا توجد طلبات حتى الآن'), findsOneWidget);
    await tester.tap(find.text('العودة للتسوق'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerHomePage), findsOneWidget);

    await _pumpCustomerRouterApp(
      tester,
      initialLocation: '/customer-requests',
      requests: _sampleRequests,
    );

    expect(find.text('طلب #ABCDEF'), findsOneWidget);
    expect(find.text('قيد الانتظار'), findsWidgets);
    expect(find.text('1 أصناف · 2 قطعة'), findsOneWidget);
    expect(find.text('طباعة PDF'), findsOneWidget);

    await tester.tap(find.text('طلب #ABCDEF'));
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل الطلب #ABCDEF'), findsOneWidget);
    expect(find.text('التوصيل صباحاً'), findsOneWidget);
    expect(find.text('تعديل الطلب'), findsOneWidget);
    expect(find.text('إلغاء الطلب'), findsOneWidget);
    expect(find.text('مشاركة PDF'), findsOneWidget);
    expect(find.text('طباعة الفاتورة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('InvoicePdfService generates valid PDF bytes for customer invoice request', () async {
    const req = InvoiceRequest(
      id: 'req-pdf-01',
      shopId: 'shop-1',
      customerId: 'cust-1',
      status: InvoiceRequestStatus.pending,
      shopName: 'محل النور للاتصالات',
      items: [
        InvoiceRequestItem(
          id: 'ri-pdf',
          requestId: 'req-pdf-01',
          productId: 'prod-2',
          productName: 'باور بنك 20000mAh',
          quantity: 2,
          unitPrice: 30.0,
        ),
      ],
    );

    final inv = Invoice(
      id: req.id,
      distributorId: '',
      shopId: req.shopId,
      status: InvoiceStatus.draft,
      subtotal: req.estimatedTotal,
      discount: 0,
      total: req.estimatedTotal,
      paymentStatus: PaymentStatus.unpaid,
      paidAmount: 0,
      remainingAmount: req.estimatedTotal,
      shopName: req.shopName,
      createdAt: DateTime(2026, 12, 4, 17, 50),
      items: req.items
          .map(
            (e) => InvoiceItem(
              id: e.id,
              invoiceId: req.id,
              productId: e.productId,
              productName: e.productName,
              quantity: e.quantity,
              unitPrice: e.unitPrice,
              lineTotal: e.lineTotal,
            ),
          )
          .toList(),
    );

    final bytes = await InvoicePdfService.buildInvoicePdf(
      invoice: inv,
      usdSypRate: 15000,
    );
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  testWidgets(
    'warranty check handles all four result states and invalid input',
    (tester) async {
      final catalogRepo = _FakeCatalogRepository();
      await _pumpCustomerRouterApp(
        tester,
        initialLocation: '/warranty-check',
        catalogRepo: catalogRepo,
      );

      expect(find.text('التحقق من ضمان المنتج'), findsOneWidget);
      expect(find.text('تشغيل الكاميرا'), findsOneWidget);

      // 1. بيانات غير صحيحة (حقل فارغ)
      await tester.tap(find.text('فحص'));
      await tester.pumpAndSettle();
      expect(find.text('بيانات غير صحيحة'), findsOneWidget);

      // 2. المنتج مشمول بالضمان
      catalogRepo.nextWarrantyResult = WarrantyCheckResult(
        found: true,
        hasWarranty: true,
        isValid: true,
        productName: 'مشغل MB3 بلوتوث',
        barcode: '111000111',
        warrantyExpiresAt: DateTime.now().add(const Duration(days: 30)),
        note: 'ضمان استبدال فوري',
      );
      await tester.enterText(find.byType(TextField), '111000111');
      await tester.tap(find.text('فحص'));
      await tester.pumpAndSettle();
      expect(find.text('المنتج مشمول بالضمان'), findsOneWidget);
      expect(find.text('الضمان ساري المفعول'), findsOneWidget);
      expect(find.text('ضمان استبدال فوري'), findsOneWidget);

      // 3. المنتج غير مشمول بالضمان (منتهي)
      catalogRepo.nextWarrantyResult = WarrantyCheckResult(
        found: true,
        hasWarranty: true,
        isValid: false,
        productName: 'مشغل MB3 بلوتوث',
        barcode: '111000111',
        warrantyExpiresAt: DateTime(2024, 1, 1),
      );
      await tester.tap(find.text('فحص'));
      await tester.pumpAndSettle();
      expect(find.text('المنتج غير مشمول بالضمان'), findsOneWidget);
      expect(find.text('انتهت مدة الضمان المسجلة لهذا المنتج'), findsOneWidget);

      // 4. المنتج غير موجود
      catalogRepo.nextWarrantyResult = const WarrantyCheckResult(found: false);
      await tester.enterText(find.byType(TextField), 'UNKNOWN-999');
      await tester.tap(find.text('فحص'));
      await tester.pumpAndSettle();
      expect(find.text('المنتج غير موجود'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('bottom navigation bar switches cleanly across all 3 tabs', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(tester, initialLocation: '/customer-home');

    expect(find.text('الضمان'), findsNothing);

    await tester.tap(find.text('طلباتي').last);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerRequestsPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.shopping_cart_outlined).last);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerCartPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('المتجر').last);
    await tester.pumpAndSettle();
    expect(find.byType(CustomerHomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer dropdown menu uses matching orange-and-white style', (
    tester,
  ) async {
    await _pumpCustomerRouterApp(
      tester,
      initialLocation: '/customer-home',
      requests: _sampleRequests,
      initialCart: {'prod-1': 2},
    );

    await tester.tap(find.byTooltip('فتح القائمة الجانبية'));
    await tester.pumpAndSettle();

    expect(find.text('محل النور للاتصالات'), findsOneWidget);
    expect(find.text('سلة التسوق'), findsOneWidget);
    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('فحص حالة الضمان'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
