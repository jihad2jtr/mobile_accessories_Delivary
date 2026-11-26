import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:masar/app/router.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/core/theme/app_colors.dart';
import 'package:masar/core/theme/app_theme.dart';
import 'package:masar/core/utils/ui_helpers.dart';
import 'package:masar/data/models/catalog_models.dart';
import 'package:masar/data/models/fleet_models.dart';
import 'package:masar/data/models/sales_models.dart';
import 'package:masar/data/models/user_models.dart';
import 'package:masar/data/services/printer_service.dart';
import 'package:masar/data/services/receipt_builder.dart';
import 'package:masar/features/admin/admin_dashboard_page.dart';
import 'package:masar/features/admin/users_page.dart';
import 'package:masar/features/distributor/distributor_home_page.dart';
import 'package:masar/features/distributor/vehicle_stock_page.dart';
import 'package:masar/features/auth/login_page.dart';
import 'package:masar/features/invoices/invoice_detail_page.dart';
import 'package:masar/features/invoices/invoice_preview_dialog.dart';
import 'package:masar/features/shops/shop_detail_page.dart';
import 'package:masar/features/shops/shops_page.dart';
import 'package:masar/features/shell/app_shell.dart';
import 'package:masar/state/auth_controller.dart';
import 'package:masar/state/data_providers.dart';
import 'package:masar/state/printer_controller.dart';
import 'package:masar/state/tracking_controller.dart';
import 'package:masar/widgets/app_widgets.dart';

Future<void> _pumpDistributorHome(
  WidgetTester tester, {
  required MyContext ctx,
  Size surfaceSize = const Size(390, 844),
}) async {
  const distributor = Profile(
    id: 'distributor-1',
    fullName: 'أحمد المندوب',
    role: UserRole.distributor,
    isActive: true,
  );
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const DistributorHomePage()),
    ],
  );
  addTearDown(router.dispose);
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentProfileProvider.overrideWithValue(distributor),
        myContextProvider.overrideWith((ref) async => ctx),
        myInvoicesProvider.overrideWith((ref, id) async => <Invoice>[]),
        unreadNotificationsProvider.overrideWith((ref) async => 0),
        trackingControllerProvider.overrideWith(_FakeTrackingController.new),
      ],
      child: MaterialApp.router(
        theme: AppTheme.dark,
        routerConfig: router,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpAdminDashboard(
  WidgetTester tester, {
  Size surfaceSize = const Size(390, 844),
}) async {
  const admin = Profile(
    id: 'admin-1',
    fullName: 'مدير النظام',
    role: UserRole.admin,
    isActive: true,
  );
  const stats = DashboardStats(<String, dynamic>{
    'today_sales_total': 12500.0,
    'new_invoices': 7,
    'open_routes': 2,
    'shops': 12,
    'distributors': 5,
    'low_stock_products': 3,
  });
  final router = GoRouter(
    initialLocation: '/dashboard',
    routes: [
      GoRoute(
        path: '/dashboard',
        builder: (_, _) => const AdminDashboardPage(),
      ),
      GoRoute(
        path: '/shops',
        builder: (_, _) => const Scaffold(body: Text('shops route')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentProfileProvider.overrideWithValue(admin),
        dashboardStatsProvider.overrideWith((ref) async => stats),
        myContextProvider.overrideWith((ref) async => const MyContext()),
        unreadNotificationsProvider.overrideWith((ref) async => 0),
      ],
      child: MaterialApp.router(
        theme: AppTheme.dark,
        routerConfig: router,
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeTrackingController extends TrackingController {
  @override
  TrackingStatus build() => const TrackingStatus();

  @override
  Future<void> start(String routeId) async {}

  @override
  void stop() {}
}

class _FakePrinterController extends PrinterController {
  @override
  Future<PrinterSettings> build() async => const PrinterSettings();
}

const _testInvoice = Invoice(
  id: 'invoice-1',
  invoiceNumber: 1001,
  distributorId: 'distributor-1',
  shopId: 'shop-1',
  status: InvoiceStatus.approved,
  subtotal: 25000,
  discount: 0,
  total: 25000,
  paymentStatus: PaymentStatus.paid,
  paidAmount: 25000,
  remainingAmount: 0,
  shopName: 'محل الجملاني',
  items: [
    InvoiceItem(
      id: 'item-1',
      invoiceId: 'invoice-1',
      productName: 'زيت محرك',
      quantity: 1,
      unitPrice: 25000,
      lineTotal: 25000,
    ),
  ],
);

const _testShop = Shop(
  id: 'shop-1',
  name: 'محل الجملاني',
  contactName: 'أبو أحمد',
  phone: '0912345678',
  address: 'شارع الرئيسي',
  area: 'المزة',
  latitude: 33.5138,
  longitude: 36.2765,
  previousDebt: 15000,
  debtNote: 'دين الشهر الماضي',
);

const _testShopAccount = ShopAccount({
  'shop_id': 'shop-1',
  'shop_name': 'محل الجملاني',
  'previous_debt': 15000.0,
  'invoices_total': 25000.0,
  'paid_total': 10000.0,
  'unpaid_total': 15000.0,
  'current_debt': 15000.0,
  'invoices_count': 1,
  'debt_note': 'دين الشهر الماضي',
});

void main() {
  testWidgets('admin dashboard merges counters into a compact sales card', (
    tester,
  ) async {
    await _pumpAdminDashboard(tester);

    expect(find.text('أهلاً، مدير النظام'), findsNothing);
    expect(find.text('نظرة عامة على مؤشرات وعمليات التوزيع'), findsNothing);
    expect(find.byTooltip('البحث السريع'), findsOneWidget);

    final card = find.byKey(const Key('admin-sales-summary-card'));
    expect(card, findsOneWidget);
    expect(tester.getSize(card).height, lessThan(130));

    for (final label in ['المحلات', 'المندوبون', 'أصناف منخفضة']) {
      expect(
        find.descendant(of: card, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.descendant(of: card, matching: find.text('المحلات')));
    await tester.pumpAndSettle();
    expect(find.text('shops route'), findsOneWidget);
  });

  testWidgets('compact admin sales card fits a narrow phone', (tester) async {
    await _pumpAdminDashboard(tester, surfaceSize: const Size(320, 720));

    final card = find.byKey(const Key('admin-sales-summary-card'));
    expect(card, findsOneWidget);
    expect(tester.getSize(card).height, lessThan(130));
    expect(tester.takeException(), isNull);
  });

  test('distributor-only routes are blocked for admins', () {
    const admin = Profile(
      id: 'admin-1',
      fullName: 'مدير النظام',
      role: UserRole.admin,
      isActive: true,
    );

    for (final location in ['/invoices', '/stock']) {
      expect(
        resolveAuthRedirect(
          profile: admin,
          isLoading: false,
          location: location,
        ),
        '/dashboard',
      );
    }

    expect(
      resolveAuthRedirect(
        profile: admin,
        isLoading: false,
        location: '/orders',
      ),
      isNull,
    );
  });

  test('distributors retain access to their invoices and stock', () {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );

    for (final location in ['/invoices', '/stock']) {
      expect(
        resolveAuthRedirect(
          profile: distributor,
          isLoading: false,
          location: location,
        ),
        isNull,
      );
    }
  });

  testWidgets('يبني الثيم الأساسي ويعرض المحتوى العربي', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: Text('مسار'))),
      ),
    );

    expect(find.text('مسار'), findsOneWidget);
  });

  test('light theme uses the unified surfaces and navigation palette', () {
    final theme = AppTheme.light;

    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.cardTheme.color, AppColors.surface);
    expect(
      theme.cardTheme.shape,
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
        side: BorderSide(color: AppColors.border, width: 1),
      ),
    );

    final appBarShape = theme.appBarTheme.shape as RoundedRectangleBorder;
    expect(theme.appBarTheme.backgroundColor, AppColors.surface);
    expect(
      appBarShape.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(AppRadius.md)),
    );
    expect(appBarShape.side.color, AppColors.border);

    expect(theme.drawerTheme.backgroundColor, AppColors.charcoal);
    expect(theme.navigationBarTheme.backgroundColor, AppColors.charcoal);
    expect(
      theme.navigationBarTheme.iconTheme?.resolve({
        WidgetState.selected,
      })?.color,
      AppColors.white,
    );
    expect(
      theme.navigationBarTheme.labelTextStyle?.resolve({
        WidgetState.selected,
      })?.color,
      AppColors.white,
    );
  });

  test('primary actions use the coral-orange gradient', () {
    expect(AppColors.primaryGradient.colors, [
      AppColors.primary,
      AppColors.coral,
    ]);
    expect(
      AppTheme.light.filledButtonTheme.style?.backgroundBuilder,
      isNotNull,
    );
    expect(
      AppTheme.light.filledButtonTheme.style?.textStyle
          ?.resolve({})
          ?.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets('section cards share a clean icon treatment', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 120,
              height: 140,
              child: SectionGridCard(
                icon: Icons.inventory_2_outlined,
                label: 'المخزون',
                color: AppColors.teal,
                onTap: null,
              ),
            ),
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.inventory_2_outlined));
    expect(icon.size, 34);
    expect(icon.color, AppColors.teal);

    final card = tester.widget<Container>(find.byType(Container));
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, isNull);
    expect(decoration.border, Border.all(color: AppColors.border, width: 1));
  });

  testWidgets('primary floating action uses the gradient CTA', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppPrimaryFab(
            label: 'إضافة',
            icon: Icons.add,
            onPressed: () {},
          ),
        ),
      ),
    );

    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.gradient, AppColors.primaryGradient);
    expect(decoration.borderRadius, AppRadius.borderMd);
  });

  testWidgets('floating dock keeps safe spacing and rounded slate surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: AppFloatingDock(child: SizedBox.expand()),
          ),
        ),
      ),
    );

    final dock = tester.widget<Container>(
      find.descendant(
        of: find.byType(AppFloatingDock),
        matching: find.byType(Container),
      ),
    );
    final decoration = dock.decoration! as BoxDecoration;
    expect(dock.constraints?.maxHeight, 72);
    expect(decoration.color, AppColors.charcoal);
    expect(decoration.borderRadius, AppRadius.borderXl);
    expect(decoration.boxShadow, AppShadows.floatingBar);

    final dockFinder = find.descendant(
      of: find.byType(AppFloatingDock),
      matching: find.byType(Container),
    );
    final dockRect = tester.getRect(dockFinder);
    final scaffoldRect = tester.getRect(find.byType(Scaffold));
    expect(dockRect.left, scaffoldRect.left + 12);
    expect(dockRect.right, scaffoldRect.right - 12);
    expect(dockRect.bottom, scaffoldRect.bottom - 10);
  });

  testWidgets('adaptive color helpers follow the active brightness', (
    tester,
  ) async {
    final lightKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(key: lightKey, builder: (_) => const SizedBox.shrink()),
      ),
    );

    final lightContext = lightKey.currentContext!;
    expect(AppColors.ofSurface(lightContext), AppColors.surface);
    expect(AppColors.ofTextPrimary(lightContext), AppColors.textPrimary);
    expect(AppColors.ofSuccess(lightContext), AppColors.success);
    expect(AppColors.ofPrimarySoft(lightContext), AppColors.primarySoft);

    final darkKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.dark,
        home: Builder(key: darkKey, builder: (_) => const SizedBox.shrink()),
      ),
    );
    await tester.pumpAndSettle();

    final darkContext = darkKey.currentContext!;
    expect(AppColors.ofSurface(darkContext), AppColors.darkSurface);
    expect(AppColors.ofBorder(darkContext), AppColors.darkBorder);
    expect(AppColors.ofTextPrimary(darkContext), AppColors.darkTextPrimary);
    expect(AppColors.ofTextSecondary(darkContext), AppColors.darkTextSecondary);
    expect(AppColors.ofSuccess(darkContext), AppColors.darkSuccess);
    expect(AppColors.ofWarning(darkContext), AppColors.darkWarning);
    expect(AppColors.ofDanger(darkContext), AppColors.darkDanger);
    expect(AppColors.ofInfo(darkContext), AppColors.darkInfo);
    expect(AppColors.ofPrimarySoft(darkContext), AppColors.primarySoftDark);
    expect(AppColors.ofPrimaryText(darkContext), AppColors.primaryLight);
  });

  testWidgets('shared card and gauge adapt to the dark theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: AppCard(
            child: StatGauge(
              value: 0.75,
              displayValue: '75%',
              label: 'الإنجاز',
            ),
          ),
        ),
      ),
    );

    final cardContainer = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    final decoration = cardContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.darkSurface);
    expect(decoration.border, Border.all(color: AppColors.darkBorder));

    final valueText = tester.widget<Text>(find.text('75%'));
    expect(valueText.style?.color, AppColors.darkTextPrimary);
    final labelText = tester.widget<Text>(find.text('الإنجاز'));
    expect(labelText.style?.color, AppColors.darkTextSecondary);

    final gaugePaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(StatGauge),
        matching: find.byType(CustomPaint),
      ),
    );
    final painter = gaugePaint.painter as dynamic;
    expect(painter.trackColor, AppColors.darkBorder);
  });

  testWidgets('confirmation dialog uses dark adaptive colors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppFeedback.confirm(
                  context,
                  title: 'تسجيل الخروج',
                  message: 'هل تريد تسجيل الخروج الآن؟',
                  confirmLabel: 'تأكيد',
                ),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, AppColors.darkSurface);
    final shape = dialog.shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppColors.darkBorder);

    final title = tester.widget<Text>(find.text('تسجيل الخروج'));
    expect(title.style?.color, AppColors.darkTextPrimary);
    final message = tester.widget<Text>(
      find.text('هل تريد تسجيل الخروج الآن؟'),
    );
    expect(message.style?.color, AppColors.darkTextSecondary);
  });

  testWidgets('open route card has a large rounded end button beside details', (
    tester,
  ) async {
    const vehicle = Vehicle(
      id: 'vehicle-1',
      name: 'مرسيدس',
      plateNumber: 'أ ب ج 123',
      isActive: true,
    );
    const route = DistributionRoute(
      id: 'route-1',
      vehicleId: 'vehicle-1',
      distributorId: 'distributor-1',
      status: RouteStatus.open,
      name: 'رحلة الصباح',
    );

    await _pumpDistributorHome(
      tester,
      ctx: const MyContext(vehicle: vehicle, route: route),
    );

    expect(find.text('رحلة مفتوحة'), findsOneWidget);
    expect(find.text('رحلة الصباح'), findsOneWidget);

    final card = find.byKey(const Key('distributor-route-control-card'));
    final button = find.byKey(const Key('distributor-route-action-button'));
    final endAction = find.text('إنهاء الرحلة');
    expect(card, findsOneWidget);
    expect(button, findsOneWidget);
    expect(endAction, findsOneWidget);

    final buttonSize = tester.getSize(button);
    expect(buttonSize.width, greaterThanOrEqualTo(120));
    expect(buttonSize.height, greaterThanOrEqualTo(52));
    final decoration =
        tester.widget<Container>(button).decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(18));

    final cardRect = tester.getRect(card);
    final buttonRect = tester.getRect(button);
    final titleRect = tester.getRect(find.text('رحلة الصباح'));
    expect(buttonRect.center.dy, closeTo(cardRect.center.dy, 24));
    expect(buttonRect.right, lessThanOrEqualTo(titleRect.left));
    expect(
      find.ancestor(of: endAction, matching: find.byType(AppBar)),
      findsNothing,
    );
    expect(
      find.ancestor(of: endAction, matching: find.byType(ListView)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'هل أنت متأكد من إنهاء رحلة التوزيع الحالية؟ تأكد من اعتماد أو إلغاء كل الفواتير المسودة أولاً.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('closed route card has a large start button beside details', (
    tester,
  ) async {
    const vehicle = Vehicle(
      id: 'vehicle-1',
      name: 'مرسيدس',
      plateNumber: 'أ ب ج 123',
      isActive: true,
    );

    await _pumpDistributorHome(tester, ctx: const MyContext(vehicle: vehicle));

    expect(find.text('رحلة التوزيع'), findsOneWidget);
    expect(find.text('جاهز للانطلاق'), findsOneWidget);

    final button = find.byKey(const Key('distributor-route-action-button'));
    final startAction = find.text('بدء الرحلة');
    expect(button, findsOneWidget);
    expect(startAction, findsOneWidget);
    expect(tester.getSize(button).height, greaterThanOrEqualTo(52));
    expect(
      find.ancestor(of: startAction, matching: find.byType(AppBar)),
      findsNothing,
    );
    expect(
      find.ancestor(of: startAction, matching: find.byType(ListView)),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('بدء رحلة التوزيع'), findsOneWidget);
  });

  testWidgets('route card and action button fit a narrow phone', (
    tester,
  ) async {
    const vehicle = Vehicle(
      id: 'vehicle-1',
      name: 'مرسيدس',
      plateNumber: 'أ ب ج 123',
      isActive: true,
    );

    await _pumpDistributorHome(
      tester,
      ctx: const MyContext(vehicle: vehicle),
      surfaceSize: const Size(320, 720),
    );

    final button = find.byKey(const Key('distributor-route-action-button'));
    expect(button, findsOneWidget);
    expect(tester.getSize(button).width, greaterThanOrEqualTo(120));
    expect(tester.getSize(button).height, greaterThanOrEqualTo(52));
    expect(tester.takeException(), isNull);
  });

  testWidgets('app logo replaces menu button and opens sidebar', (
    tester,
  ) async {
    const admin = Profile(
      id: 'admin-1',
      fullName: 'مدير النظام',
      role: UserRole.admin,
      isActive: true,
    );
    final router = GoRouter(
      initialLocation: '/dashboard',
      routes: [
        GoRoute(
          path: '/dashboard',
          builder: (_, _) =>
              const AppShell(title: 'اللوحة', body: SizedBox.shrink()),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(admin),
          myContextProvider.overrideWith((ref) async => const MyContext()),
          unreadNotificationsProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.byTooltip('فتح القائمة الجانبية'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/images/logo.png',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('فتح القائمة الجانبية'));
    await tester.pumpAndSettle();

    expect(find.byType(AppDropdownMenuCard), findsOneWidget);
  });

  testWidgets('sidebar shows a flat list without section headers', (
    tester,
  ) async {
    const admin = Profile(
      id: 'admin-1',
      fullName: 'مدير النظام',
      role: UserRole.admin,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(admin),
          myContextProvider.overrideWith((ref) async => const MyContext()),
          unreadNotificationsProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: AppDropdownMenuCard(currentLocation: '/dashboard'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('العمليات والمبيعات'), findsNothing);
    expect(find.text('الأدوات والإعدادات'), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('إعدادات الطابعة'), findsOneWidget);
    expect(find.text('الملف الشخصي'), findsOneWidget);
  });

  testWidgets('distributor sidebar includes printer and notifications', (
    tester,
  ) async {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(distributor),
          myContextProvider.overrideWith((ref) async => const MyContext()),
          unreadNotificationsProvider.overrideWith((ref) async => 2),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: AppDropdownMenuCard(currentLocation: '/home'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('إعدادات الطابعة'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('sidebar shows assigned vehicle name and model', (tester) async {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );
    const vehicle = Vehicle(
      id: 'vehicle-1',
      name: 'مرسيدس',
      plateNumber: 'أ ب ج 123',
      model: 'سبرنتر',
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(distributor),
          myContextProvider.overrideWith(
            (ref) async => const MyContext(vehicle: vehicle),
          ),
          unreadNotificationsProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: AppDropdownMenuCard(currentLocation: '/home'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحمد المندوب'), findsOneWidget);
    expect(find.text('مرسيدس · سبرنتر'), findsOneWidget);
    expect(find.text('سيارة مبيعات'), findsNothing);
    expect(find.text('مرسيدس · أ ب ج 123'), findsNothing);
  });

  testWidgets('users page text adapts to the dark theme', (tester) async {
    const profile = Profile(
      id: 'user-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
      phone: '0912345678',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersProvider.overrideWith((ref) async => [profile]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: UsersPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final name = tester.widget<Text>(find.text('أحمد المندوب'));
    expect(name.style?.color, AppColors.darkTextPrimary);

    final details = tester.widget<Text>(
      find.text('مندوب · 0912345678 · منذ -'),
    );
    expect(details.style?.color, AppColors.darkMuted);
  });

  testWidgets('shops page text adapts to dark mode', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shopsProvider.overrideWith((ref) async => [_testShop]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: ShopsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final name = tester.widget<Text>(find.text(_testShop.name));
    expect(name.style?.color, AppColors.darkTextPrimary);

    final details = tester.widget<Text>(
      find.text('المزة · 0912345678 · أبو أحمد'),
    );
    expect(details.style?.color, AppColors.darkTextSecondary);

    final moreIcon = tester.widget<Icon>(find.byIcon(Icons.more_vert));
    expect(moreIcon.color, AppColors.darkMuted);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shop detail header adapts to dark mode', (tester) async {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(distributor),
          shopsProvider.overrideWith((ref) async => [_testShop]),
          shopAccountProvider.overrideWith((ref, id) async => _testShopAccount),
          shopInvoicesProvider.overrideWith((ref, id) async => <Invoice>[]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: ShopDetailPage(shopId: 'shop-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final headerFinder = find.byKey(const Key('shop-detail-header'));
    final header = tester.widget<Container>(headerFinder);
    final decoration = header.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.darkSurface);
    expect((decoration.border! as Border).top.color, AppColors.darkBorder);

    final name = tester.widget<Text>(
      find.descendant(of: headerFinder, matching: find.text(_testShop.name)),
    );
    expect(name.style?.color, AppColors.darkTextPrimary);

    final details = tester.widget<Text>(
      find.descendant(
        of: headerFinder,
        matching: find.text(
          'المزة · شارع الرئيسي · 0912345678 · المسؤول: أبو أحمد',
        ),
      ),
    );
    expect(details.style?.color, AppColors.darkTextSecondary);

    final divider = tester.widget<Divider>(
      find.descendant(of: headerFinder, matching: find.byType(Divider)),
    );
    expect(divider.color, AppColors.darkBorder);

    final location = tester.widget<Text>(
      find.descendant(
        of: headerFinder,
        matching: find.text(
          'محدد على الخريطة: ${_testShop.latitude!.toStringAsFixed(4)}, '
          '${_testShop.longitude!.toStringAsFixed(4)}',
        ),
      ),
    );
    expect(location.style?.color, AppColors.darkTextPrimary);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vehicle stock return selector adapts to dark mode', (
    tester,
  ) async {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );
    const vehicle = Vehicle(
      id: 'vehicle-1',
      name: 'مرسيدس',
      plateNumber: 'أ ب ج 123',
      isActive: true,
    );
    const rows = [
      VehicleStockRow(
        id: 'stock-1',
        vehicleId: 'vehicle-1',
        productId: 'product-1',
        quantity: 8,
        productName: 'زيت محرك',
        minStock: 3,
        defaultPrice: 25000,
      ),
    ];
    final router = GoRouter(
      initialLocation: '/stock',
      routes: [
        GoRoute(path: '/stock', builder: (_, _) => const VehicleStockPage()),
      ],
    );
    addTearDown(router.dispose);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(distributor),
          myContextProvider.overrideWith(
            (ref) async => const MyContext(vehicle: vehicle),
          ),
          vehicleStockProvider.overrideWith((ref, vehicleId) async => rows),
          unreadNotificationsProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: router,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('إرجاع بضاعة للمخزن العام'));
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    expect(
      tester.widget<BottomSheet>(sheet).backgroundColor,
      AppColors.darkSurface,
    );

    final handle = tester.widget<Container>(
      find.byKey(const Key('return-item-sheet-handle')),
    );
    expect((handle.decoration! as BoxDecoration).color, AppColors.darkBorder);

    final title = tester.widget<Text>(
      find.text('اختر صنفاً لإرجاعه إلى المخزن العام'),
    );
    expect(title.style?.color, AppColors.darkTextPrimary);

    final sheetItem = find.descendant(
      of: sheet,
      matching: find.text('زيت محرك'),
    );
    final item = tester.widget<Text>(sheetItem);
    expect(item.style?.color, AppColors.darkTextPrimary);
    final subtitle = tester.widget<Text>(
      find.descendant(of: sheet, matching: find.text('متوفر بالسيارة: 8 قطعة')),
    );
    expect(subtitle.style?.color, AppColors.darkTextSecondary);

    final searchField = tester.widget<TextField>(
      find.descendant(of: sheet, matching: find.byType(TextField)),
    );
    expect(searchField.decoration?.fillColor, AppColors.darkSurfaceSubtle);
    final returnIcon = tester.widget<Icon>(
      find.descendant(
        of: sheet,
        matching: find.byIcon(Icons.assignment_return_outlined),
      ),
    );
    expect(returnIcon.color, AppColors.darkWarning);
    expect(tester.takeException(), isNull);

    await tester.tap(sheetItem);
    await tester.pumpAndSettle();
    expect(find.text('إرجاع إلى المخزن العام'), findsOneWidget);
  });

  testWidgets('invoice receipt uses a black logo and thick dividers', (
    tester,
  ) async {
    const invoice = _testInvoice;

    for (final width in [ReceiptBuilder.width58, ReceiptBuilder.width80]) {
      ui.Image? receipt;
      await tester.runAsync(() async {
        receipt = await ReceiptBuilder.buildInvoice(
          invoice: invoice,
          companyName: 'الجملاني',
          currency: 'د.ع',
          widthPx: width,
        );
      });
      final image = receipt!;
      addTearDown(image.dispose);
      final byteData = await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      );
      expect(byteData, isNotNull);
      final pixels = byteData!.buffer.asUint8List();

      var hasLogoInk = false;
      var logoIsMonochrome = true;
      final logoBottom = (12 + (width >= ReceiptBuilder.width80 ? 96 : 74))
          .round();
      for (var y = 0; y < logoBottom; y++) {
        for (var x = 0; x < image.width; x++) {
          final offset = (y * image.width + x) * 4;
          final r = pixels[offset];
          final g = pixels[offset + 1];
          final b = pixels[offset + 2];
          if (r < 250 || g < 250 || b < 250) {
            hasLogoInk = true;
            if (r != g || g != b) logoIsMonochrome = false;
          }
        }
      }
      expect(hasLogoInk, isTrue);
      expect(logoIsMonochrome, isTrue);

      var currentThickness = 0.0;
      var thickestDivider = 0.0;
      const padding = 12;
      final dividerWidth = image.width - padding * 2;
      for (var y = 0; y < image.height; y++) {
        var darkness = 0.0;
        for (var x = padding; x < image.width - padding; x++) {
          final offset = (y * image.width + x) * 4;
          darkness += (255 - pixels[offset]) / 255;
        }
        final rowCoverage = darkness / dividerWidth;
        if (rowCoverage > 0.9) {
          currentThickness += rowCoverage;
          thickestDivider = thickestDivider > currentThickness
              ? thickestDivider
              : currentThickness;
        } else {
          currentThickness = 0;
        }
      }
      expect(thickestDivider, greaterThanOrEqualTo(1.8));
    }
  });

  testWidgets('invoice preview dialog adapts to dark mode', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          printerControllerProvider.overrideWith(_FakePrinterController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: Center(child: InvoicePreviewDialog(invoice: _testInvoice)),
          ),
        ),
      ),
    );
    await tester.pump();

    final dialogFinder = find.byKey(const Key('invoice-preview-dialog'));
    final dialog = tester.widget<Dialog>(dialogFinder);
    expect(dialog.backgroundColor, AppColors.darkSurface);

    final title = tester.widget<Text>(
      find.text('معاينة الفاتورة ${_testInvoice.numberLabel}'),
    );
    expect(title.style?.color, AppColors.darkTextPrimary);
    final shop = tester.widget<Text>(find.text('محل الجملاني'));
    expect(shop.style?.color, AppColors.darkTextSecondary);

    final stage = tester.widget<Container>(
      find.byKey(const Key('invoice-preview-stage')),
    );
    expect(stage.color, AppColors.darkBackground);

    final dividers = tester.widgetList<Divider>(
      find.descendant(of: dialogFinder, matching: find.byType(Divider)),
    );
    expect(dividers, hasLength(2));
    for (final divider in dividers) {
      expect(divider.color, AppColors.darkBorder);
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('invoice detail print action bar adapts to dark mode', (
    tester,
  ) async {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(distributor),
          invoiceDetailProvider.overrideWith((ref, id) async => _testInvoice),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const InvoiceDetailPage(invoiceId: 'invoice-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final actionBar = tester.widget<Container>(
      find.byKey(const Key('invoice-detail-action-bar')),
    );
    final decoration = actionBar.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.darkSurface);
    expect((decoration.border! as Border).top.color, AppColors.darkBorder);

    final moreIcon = tester.widget<Icon>(find.byIcon(Icons.more_vert));
    expect(moreIcon.color, AppColors.darkTextPrimary);
    expect(find.text('طباعة الفاتورة'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('إرسال للإدارة'), findsOneWidget);
  });

  testWidgets('login page uses shared themed card and primary button', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: LoginPage(),
          ),
        ),
      ),
    );

    expect(find.byType(AppCard), findsOneWidget);
    final cardContainer = tester.widget<AnimatedContainer>(
      find
          .descendant(
            of: find.byType(AppCard),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final cardDecoration = cardContainer.decoration! as BoxDecoration;
    expect(cardDecoration.color, AppColors.surface);
    expect(cardDecoration.borderRadius, AppRadius.borderMd);
    expect(
      cardDecoration.border,
      Border.all(color: AppColors.border, width: 1),
    );

    final button = tester.widget<AppButton>(find.byType(AppButton));
    expect(button.label, 'تسجيل الدخول');
    expect(button.isFullWidth, isTrue);

    final buttonContainer = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final buttonDecoration = buttonContainer.decoration! as BoxDecoration;
    expect(buttonDecoration.gradient, AppColors.primaryGradient);
    expect(buttonDecoration.borderRadius, AppRadius.borderMd);
  });
}
