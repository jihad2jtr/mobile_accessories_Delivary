import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/enums.dart';
import '../data/models/sales_models.dart';
import '../data/models/user_models.dart';
import '../features/admin/admin_dashboard_page.dart';
import '../features/admin/admin_fleet_page.dart';
import '../features/admin/admin_more_page.dart';
import '../features/admin/admin_orders_page.dart';
import '../features/admin/admin_posts_manage_page.dart';
import '../features/admin/app_updates_page.dart';
import '../features/admin/broadcast_notifications_page.dart';
import '../features/admin/central_stock_page.dart';
import '../features/admin/customer_pages_settings_page.dart';
import '../features/admin/exchange_rate_page.dart';
import '../features/admin/live_map_page.dart';
import '../features/admin/offers_page.dart';
import '../features/admin/phones_page.dart';
import '../features/admin/products_page.dart';
import '../features/admin/shop_discounts_page.dart';
import '../features/admin/whatsapp_settings_page.dart';
import '../features/admin/stock_movements_page.dart';
import '../features/admin/users_page.dart';
import '../features/admin/warranties_page.dart';
import '../features/auth/login_page.dart';
import '../features/chat/chat_list_page.dart';
import '../features/chat/chat_room_page.dart';
import '../features/customer/customer_cart_page.dart';
import '../features/customer/customer_home_page.dart';
import '../features/customer/customer_requests_page.dart';
import '../features/customer/warranty_check_page.dart';
import '../features/distributor/distributor_home_page.dart';
import '../features/distributor/invoice_requests_page.dart';
import '../features/distributor/my_invoices_page.dart';
import '../features/distributor/vehicle_stock_page.dart';
import '../features/expenses/expenses_page.dart';
import '../features/invoices/invoice_detail_page.dart';
import '../features/invoices/invoice_editor_page.dart';
import '../features/news/admin_posts_feed_page.dart';
import '../features/settings/notifications_page.dart';
import '../features/settings/printer_settings_page.dart';
import '../features/settings/profile_page.dart';
import '../features/shops/shop_detail_page.dart';
import '../features/shops/shops_page.dart';
import '../features/splash/splash_page.dart';
import '../features/tracking/order_tracking_page.dart';
import '../state/auth_controller.dart';

/// يتحكم في إبقاء شاشة البداية حتى انتهاء أنيميشن الفتح بالكامل.
final splashAnimationDoneProvider = StateProvider<bool>((ref) => false);

/// راوتر التطبيق مع حماية المسارات حسب حالة الدخول والدور.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshListenable(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (_, state) {
      final auth = ref.read(authControllerProvider);
      final splashDone = ref.read(splashAnimationDoneProvider);
      return resolveAuthRedirect(
        profile: auth.valueOrNull,
        isLoading: auth.isLoading,
        location: state.matchedLocation,
        splashDone: splashDone,
      );
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SplashPage()),
      GoRoute(path: '/login', builder: (_, _) => const LoginPage()),

      // تبويبات العميل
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
        path: '/customer-chat',
        builder: (_, state) => CustomerChatEntryPage(
          attachInvoiceId: state.uri.queryParameters['attachInvoiceId'],
          attachRequestId: state.uri.queryParameters['attachRequestId'],
        ),
      ),
      GoRoute(
        path: '/track-order',
        builder: (_, state) => OrderTrackingPage(
          requestId: state.uri.queryParameters['requestId'],
          invoiceId: state.uri.queryParameters['invoiceId'],
        ),
      ),
      GoRoute(path: '/chats', builder: (_, _) => const ChatListPage()),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) => ChatRoomPage(
          conversationId: state.pathParameters['id']!,
          attachInvoiceId: state.uri.queryParameters['attachInvoiceId'],
          attachRequestId: state.uri.queryParameters['attachRequestId'],
        ),
      ),

      // تبويبات المندوب
      GoRoute(path: '/home', builder: (_, _) => const DistributorHomePage()),
      GoRoute(
        path: '/invoice-requests',
        builder: (_, _) => const DistributorInvoiceRequestsPage(),
      ),
      GoRoute(path: '/invoices', builder: (_, _) => const MyInvoicesPage()),
      GoRoute(path: '/stock', builder: (_, _) => const VehicleStockPage()),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsPage(),
      ),
      GoRoute(
        path: '/news',
        builder: (_, _) => const AdminPostsFeedPage(),
      ),
      GoRoute(
        path: '/admin-posts',
        builder: (_, _) => const AdminPostsManagePage(),
      ),
      GoRoute(path: '/expenses', builder: (_, _) => const ExpensesPage()),
      GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),

      // تبويبات الإدارة
      GoRoute(
        path: '/dashboard',
        builder: (_, _) => const AdminDashboardPage(),
      ),
      GoRoute(
        path: '/central-stock',
        builder: (_, _) => const CentralStockPage(),
      ),
      GoRoute(
        path: '/orders',
        builder: (_, state) =>
            AdminOrdersPage(initialTab: state.uri.queryParameters['tab']),
      ),
      GoRoute(path: '/fleet', builder: (_, _) => const AdminFleetPage()),
      GoRoute(path: '/more', builder: (_, _) => const AdminMorePage()),

      // الفواتير
      GoRoute(
        path: '/invoice/new',
        builder: (_, state) =>
            InvoiceEditorPage(initialShop: state.extra as Shop?),
      ),
      GoRoute(
        path: '/invoice/:id',
        builder: (_, state) =>
            InvoiceDetailPage(invoiceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/invoice/:id/edit',
        builder: (_, state) =>
            InvoiceEditorPage(invoiceId: state.pathParameters['id']),
      ),

      // المحلات والديون
      GoRoute(path: '/shops', builder: (_, _) => const ShopsPage()),
      GoRoute(
        path: '/shop/:id',
        builder: (_, state) =>
            ShopDetailPage(shopId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/shop/:id/discounts',
        builder: (_, state) =>
            ShopDiscountsPage(shopId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/broadcast-notifications',
        builder: (_, _) => const BroadcastNotificationsPage(),
      ),

      // أدوات مشتركة / إدارة
      GoRoute(path: '/products', builder: (_, _) => const ProductsPage()),
      GoRoute(path: '/phones', builder: (_, _) => const PhonesPage()),
      GoRoute(path: '/offers', builder: (_, _) => const OffersPage()),
      GoRoute(
        path: '/whatsapp-settings',
        builder: (_, _) => const WhatsappSettingsPage(),
      ),
      GoRoute(
        path: '/exchange-rate',
        builder: (_, _) => const ExchangeRatePage(),
      ),
      GoRoute(path: '/warranties', builder: (_, _) => const WarrantiesPage()),
      GoRoute(path: '/app-updates', builder: (_, _) => const AppUpdatesPage()),
      GoRoute(
        path: '/customer-pages-settings',
        builder: (_, _) => const CustomerPagesSettingsPage(),
      ),
      GoRoute(path: '/users', builder: (_, _) => const UsersPage()),
      GoRoute(path: '/printer', builder: (_, _) => const PrinterSettingsPage()),
      GoRoute(path: '/live-map', builder: (_, _) => const LiveMapPage()),
      GoRoute(
        path: '/stock-movements',
        builder: (_, _) => const StockMovementsPage(),
      ),
    ],
    errorBuilder: (_, state) => Scaffold(
      appBar: AppBar(title: const Text('خطأ')),
      body: Center(child: Text('المسار غير موجود: ${state.uri}')),
    ),
  );
});

String? resolveAuthRedirect({
  required Profile? profile,
  required bool isLoading,
  required String location,
  bool splashDone = true,
}) {
  final onAuthRoute = location == '/login';

  // لا يفتح التطبيق أو ينتقل من شاشة البداية إلا بعد انتهاء الأنيميشن.
  if (location == '/' && !splashDone) {
    return null;
  }

  // لم تُقرأ الجلسة بعد، أو عملية دخول/تسجيل جارية: أبقِ المستخدم حيث هو.
  if (profile == null && isLoading) {
    if (location == '/' || onAuthRoute) return null;
    return '/';
  }

  // غير مسجّل الدخول: مسموح فقط بصفحات الدخول.
  if (profile == null) {
    return onAuthRoute ? null : '/login';
  }

  // مسجّل الدخول: امنعه من العودة لصفحات الدخول أو شاشة البداية.
  if (onAuthRoute || location == '/') {
    if (profile.isAdmin) return '/dashboard';
    if (profile.isCustomer) return '/customer-home';
    return '/home';
  }

  // الحسابات المحظورة تبقى في صفحتها الرئيسية حيث تعرض شاشة الحظر فقط.
  if (profile.isPermanentlyBanned) {
    final bannedHome = profile.isAdmin
        ? '/dashboard'
        : (profile.isCustomer ? '/customer-home' : '/home');
    return location == bannedHome ? null : bannedHome;
  }

  // صفحات المندوب الخاصة غير متاحة للإدارة.
  if (profile.isAdmin && (location == '/invoices' || location == '/stock')) {
    return '/dashboard';
  }

  // الصفحات الإدارية غير متاحة للمندوب إلا إذا مُنحت له الصلاحية المخصصة من الإدارة.
  if (profile.isDistributor) {
    final allowCentralStock =
        profile.hasPermission(DistributorPermission.canViewCentralStock);
    final allowStockMovements =
        profile.hasPermission(DistributorPermission.canViewStockMovements);
    final allowOffers =
        profile.hasPermission(DistributorPermission.canViewOffers);
    final allowDiscounts =
        profile.hasPermission(DistributorPermission.canManageDiscounts);
    final allowProducts =
        profile.hasPermission(DistributorPermission.canViewProducts);
    final allowPhones =
        profile.hasPermission(DistributorPermission.canViewPhones);

    final blocked = location == '/dashboard' ||
        (location == '/central-stock' && !allowCentralStock) ||
        location == '/orders' ||
        location == '/fleet' ||
        location == '/more' ||
        location == '/users' ||
        location == '/app-updates' ||
        location == '/customer-pages-settings' ||
        location == '/broadcast-notifications' ||
        location == '/admin-posts' ||
        (location == '/offers' && !allowOffers) ||
        location == '/exchange-rate' ||
        location == '/whatsapp-settings' ||
        location == '/warranties' ||
        (location == '/stock-movements' && !allowStockMovements) ||
        (location == '/products' && !allowProducts) ||
        (location == '/phones' && !allowPhones) ||
        (location.endsWith('/discounts') && !allowDiscounts);

    if (blocked) {
      return '/home';
    }
  }

  // العميل يُحصر في صفحاته + الإشعارات + الأخبار + التتبع + الشات فقط.
  if (profile.isCustomer &&
      location != '/customer-home' &&
      location != '/customer-requests' &&
      location != '/customer-cart' &&
      location != '/customer-chat' &&
      location != '/track-order' &&
      !location.startsWith('/chat/') &&
      location != '/warranty-check' &&
      location != '/notifications' &&
      location != '/news') {
    return '/customer-home';
  }

  return null;
}

/// يُبلِّغ الـ Router بأي تغيير في حالة المصادقة لإعادة تقييم التحويلات.
class _AuthRefreshListenable extends ChangeNotifier {
  _AuthRefreshListenable(Ref ref) {
    ref.listen<AsyncValue<Profile?>>(
      authControllerProvider,
      (_, _) => notifyListeners(),
    );
    ref.listen<bool>(
      splashAnimationDoneProvider,
      (_, _) => notifyListeners(),
    );
  }
}
