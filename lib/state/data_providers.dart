import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/enums.dart';
import '../core/errors/app_error.dart';
import '../core/utils/formatters.dart';
import '../data/models/catalog_models.dart';
import '../data/models/chat_models.dart';
import '../data/models/expense_models.dart';
import '../data/models/fleet_models.dart';
import '../data/models/sales_models.dart';
import '../data/models/user_models.dart';
import '../data/services/offline_invoice_service.dart';
import '../features/customer/state/customer_cart_provider.dart';
import 'core_providers.dart';

// ==========================================================
//  سياق المندوب ولوحة الإدارة
// ==========================================================

final myContextProvider = FutureProvider<MyContext>((ref) async {
  const cache = OfflineInvoiceService();
  try {
    final ctx = await ref.watch(salesRepositoryProvider).myContext();
    await cache.cacheMyContext(ctx);
    final route = ctx.route;
    final uid = ctx.profile?.id;
    if (route != null && uid != null) {
      await cache.cacheRouteId(uid, route.id);
    }
    return ctx;
  } catch (e) {
    if (isNetworkError(e)) {
      final cached = await cache.loadCachedMyContext();
      if (cached != null) return cached;
    }
    rethrow;
  }
});

final dashboardStatsProvider = FutureProvider<DashboardStats>(
  (ref) => ref.watch(salesRepositoryProvider).dashboardStats(),
);

// ==========================================================
//  الإشعارات
// ==========================================================

final notificationsProvider = FutureProvider<List<AppNotification>>(
  (ref) => ref.watch(salesRepositoryProvider).listNotifications(),
);

final unreadNotificationsProvider = FutureProvider<int>(
  (ref) => ref.watch(salesRepositoryProvider).unreadNotificationsCount(),
);

// ==========================================================
//  المنتجات والمخزون
// ==========================================================

final productsProvider = FutureProvider<List<Product>>(
  (ref) => ref.watch(catalogRepositoryProvider).listProducts(),
);

final activeProductsProvider = FutureProvider<List<Product>>(
  (ref) => ref.watch(catalogRepositoryProvider).listProducts(onlyActive: true),
);

final centralStockProvider = FutureProvider<List<CentralStockRow>>(
  (ref) => ref.watch(catalogRepositoryProvider).listCentralStock(),
);

final vehicleStockProvider = FutureProvider.autoDispose
    .family<List<VehicleStockRow>, String>((ref, vehicleId) async {
  const cache = OfflineInvoiceService();
  try {
    final list =
        await ref.watch(catalogRepositoryProvider).listVehicleStock(vehicleId);
    await cache.cacheVehicleStock(vehicleId, list);
    return list;
  } catch (e) {
    if (isNetworkError(e)) {
      final cached = await cache.loadCachedVehicleStock(vehicleId);
      if (cached.isNotEmpty) return cached;
    }
    rethrow;
  }
});

final stockMovementsProvider =
    FutureProvider.autoDispose<List<StockMovement>>(
  (ref) => ref.watch(catalogRepositoryProvider).listStockMovements(limit: 150),
);

// ==========================================================
//  الأسطول
// ==========================================================

final vehiclesProvider = FutureProvider.autoDispose<List<Vehicle>>(
  (ref) => ref.watch(fleetRepositoryProvider).listVehicles(),
);

final activeVehiclesProvider = FutureProvider.autoDispose<List<Vehicle>>(
  (ref) => ref.watch(fleetRepositoryProvider).listVehicles(onlyActive: true),
);

final assignmentsProvider =
    FutureProvider.autoDispose<List<VehicleAssignment>>(
  (ref) => ref.watch(fleetRepositoryProvider).listAssignments(onlyActive: true),
);

final routesProvider = FutureProvider.autoDispose<List<DistributionRoute>>(
  (ref) => ref.watch(fleetRepositoryProvider).listRoutes(limit: 100),
);

final openRoutesProvider = FutureProvider.autoDispose<List<DistributionRoute>>(
  (ref) => ref.watch(fleetRepositoryProvider).listRoutes(onlyOpen: true),
);

final liveLocationsProvider =
    FutureProvider.autoDispose<List<VehicleLiveLocation>>(
  (ref) => ref.watch(fleetRepositoryProvider).listLiveLocations(),
);

final routePointsProvider = FutureProvider.autoDispose
    .family<List<RouteLocationPoint>, String>((ref, routeId) {
  return ref.watch(fleetRepositoryProvider).listRoutePoints(routeId);
});

// ==========================================================
//  المحلات والمستخدمون والفواتير
// ==========================================================

final shopsProvider = FutureProvider<List<Shop>>((ref) async {
  const cache = OfflineInvoiceService();
  try {
    final list = await ref.watch(salesRepositoryProvider).listShops();
    await cache.cacheShops(list);
    return list;
  } catch (e) {
    if (isNetworkError(e)) {
      final cached = await cache.loadCachedShops();
      if (cached.isNotEmpty) return cached;
    }
    rethrow;
  }
});

final distributorsProvider = FutureProvider<List<Profile>>(
  (ref) => ref.watch(authRepositoryProvider).listDistributors(),
);

final usersProvider = FutureProvider.autoDispose<List<Profile>>(
  (ref) => ref.watch(authRepositoryProvider).listProfiles(),
);

final shopAccountProvider = FutureProvider.autoDispose
    .family<ShopAccount, String>((ref, shopId) {
  return ref.watch(salesRepositoryProvider).shopAccount(shopId);
});

/// فواتير محل معيّن (الأحدث أولاً).
final shopInvoicesProvider = FutureProvider.autoDispose
    .family<List<Invoice>, String>((ref, shopId) {
  return ref
      .watch(salesRepositoryProvider)
      .listInvoices(shopId: shopId, limit: 100);
});

/// فواتير بانتظار مراجعة الإدارة.
final pendingInvoicesProvider =
    FutureProvider.autoDispose<List<Invoice>>((ref) {
  return ref.watch(salesRepositoryProvider).listInvoices(
        statuses: const [
          InvoiceStatus.approved,
          InvoiceStatus.printed,
          InvoiceStatus.sentToAdmin,
        ],
      );
});

/// كل فواتير الإدارة (للمراجعة والعرض).
final allInvoicesProvider = FutureProvider<List<Invoice>>(
  (ref) => ref.watch(salesRepositoryProvider).listInvoices(limit: 200),
);

final myInvoicesProvider =
    FutureProvider.autoDispose.family<List<Invoice>, String>(
  (ref, distributorId) => ref
      .watch(salesRepositoryProvider)
      .listInvoices(distributorId: distributorId),
);

final invoiceDetailProvider =
    FutureProvider.autoDispose.family<Invoice?, String>(
  (ref, invoiceId) => ref.watch(salesRepositoryProvider).getInvoice(invoiceId),
);

// ==========================================================
//  المصروفات
// ==========================================================

class ExpenseFilter {
  const ExpenseFilter({
    this.distributorId,
    this.category,
    this.fromDate,
    this.toDate,
  });

  final String? distributorId;
  final String? category;
  final DateTime? fromDate;
  final DateTime? toDate;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ExpenseFilter &&
          distributorId == other.distributorId &&
          category == other.category &&
          fromDate == other.fromDate &&
          toDate == other.toDate;

  @override
  int get hashCode => Object.hash(distributorId, category, fromDate, toDate);
}

final expensesProvider =
    FutureProvider.autoDispose.family<List<Expense>, ExpenseFilter>(
  (ref, filter) => ref.watch(expenseRepositoryProvider).listExpenses(
        distributorId: filter.distributorId,
        category: filter.category,
        fromDate: filter.fromDate,
        toDate: filter.toDate,
      ),
);

// ==========================================================
//  خطوط التوزيع + سياق العميل + طلبات الفواتير
// ==========================================================

final distributionLinesProvider =
    FutureProvider.autoDispose<List<DistributionLine>>(
  (ref) => ref.watch(fleetRepositoryProvider).listLines(),
);

final customerLineContextProvider = FutureProvider<CustomerLineContext>(
  (ref) => ref.watch(salesRepositoryProvider).customerLineContext(),
);

final invoiceRequestsProvider = FutureProvider<List<InvoiceRequest>>(
  (ref) => ref.watch(salesRepositoryProvider).listInvoiceRequests(),
);

final whatsappSignupPhoneProvider = FutureProvider<String>(
  (ref) => ref.watch(authRepositoryProvider).getWhatsappSignupPhone(),
);

final usdSypRateProvider = FutureProvider<double>(
  (ref) => ref.watch(authRepositoryProvider).getUsdSypRate(),
);

final defaultCurrencyProvider = FutureProvider<AppCurrency>(
  (ref) => ref.watch(authRepositoryProvider).getDefaultCurrency(),
);

final sypRoundingStepProvider = FutureProvider<String>((ref) async {
  final mode = await ref.watch(authRepositoryProvider).getSypRoundingStep();
  Fmt.sypRoundingMode = mode;
  return mode;
});

final orderControlsProvider =
    FutureProvider<({bool allowPhoneOrders, bool allowAccessoryOrders})>(
  (ref) => ref.watch(authRepositoryProvider).getOrderControlsConfig(),
);

final adminPostsProvider = FutureProvider.autoDispose<List<AdminPost>>(
  (ref) => ref.watch(catalogRepositoryProvider).listAdminPosts(),
);

final activeAdminPostsProvider = FutureProvider<List<AdminPost>>(
  (ref) =>
      ref.watch(catalogRepositoryProvider).listAdminPosts(onlyActive: true),
);

final appUpdateConfigProvider = FutureProvider<AppUpdateConfig>(
  (ref) => ref.watch(authRepositoryProvider).getAppUpdateConfig(),
);

final customerPagesConfigProvider = FutureProvider<CustomerPagesConfig>(
  (ref) => ref.watch(authRepositoryProvider).getCustomerPagesConfig(),
);

// ==========================================================
//  العروض والتخفيضات
// ==========================================================

final offersProvider = FutureProvider.autoDispose<List<AppOffer>>(
  (ref) => ref.watch(catalogRepositoryProvider).listOffers(),
);

final activeOfferProvider = FutureProvider<AppOffer?>(
  (ref) async {
    final list = await ref
        .watch(catalogRepositoryProvider)
        .listOffers(onlyActive: true);
    return list.isEmpty ? null : list.first;
  },
);

final warrantiesProvider = FutureProvider.autoDispose<List<ProductWarranty>>(
  (ref) => ref.watch(catalogRepositoryProvider).listWarranties(),
);

// ==========================================================
//  الجوالات
// ==========================================================

final phonesProvider = FutureProvider.autoDispose<List<PhoneItem>>(
  (ref) => ref.watch(catalogRepositoryProvider).listPhones(),
);

final activePhonesProvider = FutureProvider<List<PhoneItem>>(
  (ref) => ref.watch(catalogRepositoryProvider).listPhones(onlyActive: true),
);

// ==========================================================
//  عروض الكميات + عروض الفاتورة + حسومات المحلات
// ==========================================================

final productQuantityOffersProvider =
    FutureProvider.autoDispose<List<ProductQuantityOffer>>(
  (ref) => ref.watch(catalogRepositoryProvider).listProductQuantityOffers(),
);

final activeProductQuantityOffersProvider =
    FutureProvider<List<ProductQuantityOffer>>((ref) async {
  try {
    return await ref
        .watch(catalogRepositoryProvider)
        .listProductQuantityOffers(onlyActive: true);
  } catch (_) {
    return const [];
  }
});

final invoiceThresholdOffersProvider =
    FutureProvider.autoDispose<List<InvoiceThresholdOffer>>(
  (ref) => ref.watch(catalogRepositoryProvider).listInvoiceThresholdOffers(),
);

final activeInvoiceThresholdOffersProvider =
    FutureProvider<List<InvoiceThresholdOffer>>((ref) async {
  try {
    return await ref
        .watch(catalogRepositoryProvider)
        .listInvoiceThresholdOffers(onlyActive: true);
  } catch (_) {
    return const [];
  }
});

final shopProductDiscountsProvider = FutureProvider.autoDispose
    .family<List<ShopProductDiscount>, String>((ref, shopId) {
  return ref
      .watch(catalogRepositoryProvider)
      .listShopProductDiscounts(shopId: shopId);
});

final activeShopProductDiscountsProvider =
    FutureProvider.family<List<ShopProductDiscount>, String>(
        (ref, shopId) async {
  try {
    return await ref
        .watch(catalogRepositoryProvider)
        .listShopProductDiscounts(shopId: shopId, onlyActive: true);
  } catch (_) {
    return const [];
  }
});

// ==========================================================
//  صفحات المتجر الديناميكية للعميل
// ==========================================================

final customerStorePagesProvider =
    FutureProvider.autoDispose<List<CustomerStorePage>>(
  (ref) => ref.watch(catalogRepositoryProvider).listCustomerStorePages(),
);

final visibleCustomerStorePagesProvider =
    FutureProvider<List<CustomerStorePage>>((ref) async {
  try {
    return await ref
        .watch(catalogRepositoryProvider)
        .listCustomerStorePages(onlyVisible: true);
  } catch (_) {
    return const [];
  }
});

// ==========================================================
//  الإشعارات العامة المرسلة
// ==========================================================

final broadcastNotificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>(
  (ref) => ref.watch(salesRepositoryProvider).listBroadcastNotifications(),
);

// ==========================================================
//  تتبع الفواتير والطلبات
// ==========================================================

class TrackingQuery {
  const TrackingQuery({this.requestId, this.invoiceId});

  final String? requestId;
  final String? invoiceId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackingQuery &&
          requestId == other.requestId &&
          invoiceId == other.invoiceId;

  @override
  int get hashCode => Object.hash(requestId, invoiceId);
}

final trackingEventsProvider = FutureProvider.autoDispose
    .family<List<InvoiceTrackingEvent>, TrackingQuery>((ref, query) {
  return ref.watch(salesRepositoryProvider).listTrackingEvents(
        requestId: query.requestId,
        invoiceId: query.invoiceId,
      );
});

// ==========================================================
//  الشات مع العملاء
// ==========================================================

final chatConversationsProvider = FutureProvider<List<ChatConversation>>(
  (ref) => ref.watch(chatRepositoryProvider).listConversations(),
);

final chatConversationDetailProvider = FutureProvider.autoDispose
    .family<ChatConversation?, String>((ref, conversationId) {
  return ref.watch(chatRepositoryProvider).getConversationById(conversationId);
});

final chatMessagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, conversationId) {
  return ref.watch(chatRepositoryProvider).listMessages(conversationId);
});

final customerMyConversationProvider =
    FutureProvider.autoDispose<ChatConversation>(
  (ref) => ref.watch(chatRepositoryProvider).getOrCreateConversation(),
);

final unreadChatCountProvider =
    FutureProvider.family<int, bool>((ref, isCustomer) async {
  try {
    return await ref
        .watch(chatRepositoryProvider)
        .totalUnreadCount(isCustomer: isCustomer);
  } catch (_) {
    return 0;
  }
});

/// ملخص سلة العميل المشترك والمخزّن مؤقتاً (يُحسب مرة واحدة ويُستخدم في الشريط السفلي والصفحة الرئيسية).
final customerCartSummaryProvider = Provider<CustomerCartSummary?>((ref) {
  final ctx = ref.watch(customerLineContextProvider).valueOrNull;
  if (ctx == null) return null;
  final cart = ref.watch(customerCartProvider);
  final allProducts = cart.unlimitedIds.isNotEmpty
      ? ref.watch(activeProductsProvider).valueOrNull
      : null;
  final qtyOffers =
      ref.watch(activeProductQuantityOffersProvider).valueOrNull ?? const [];
  final invOffers =
      ref.watch(activeInvoiceThresholdOffersProvider).valueOrNull ?? const [];
  final shopId = ctx.shop?.id;
  final shopProdDiscounts = (shopId != null && shopId.isNotEmpty)
      ? (ref.watch(activeShopProductDiscountsProvider(shopId)).valueOrNull ??
          const <ShopProductDiscount>[])
      : const <ShopProductDiscount>[];

  return CustomerCartSummary.fromStock(
    cart,
    ctx.stock,
    allProducts: allProducts,
    quantityOffers: qtyOffers,
    invoiceOffers: invOffers,
    shop: ctx.shop,
    shopProductDiscounts: shopProdDiscounts,
  );
});

/// مسح ذاكرة المزودات المرتبطة بالجلسة عند تسجيل الخروج أو تبديل الحساب.
void invalidateSessionDataProviders(Ref ref) {
  ref.invalidate(myContextProvider);
  ref.invalidate(dashboardStatsProvider);
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadNotificationsProvider);
  ref.invalidate(productsProvider);
  ref.invalidate(activeProductsProvider);
  ref.invalidate(centralStockProvider);
  ref.invalidate(shopsProvider);
  ref.invalidate(distributorsProvider);
  ref.invalidate(allInvoicesProvider);
  ref.invalidate(invoiceRequestsProvider);
  ref.invalidate(customerLineContextProvider);
  ref.invalidate(customerPagesConfigProvider);
  ref.invalidate(activeOfferProvider);
  ref.invalidate(activePhonesProvider);
  ref.invalidate(activeProductQuantityOffersProvider);
  ref.invalidate(activeInvoiceThresholdOffersProvider);
  ref.invalidate(activeShopProductDiscountsProvider);
  ref.invalidate(visibleCustomerStorePagesProvider);
  ref.invalidate(defaultCurrencyProvider);
  ref.invalidate(sypRoundingStepProvider);
  ref.invalidate(orderControlsProvider);
  ref.invalidate(activeAdminPostsProvider);
  ref.invalidate(chatConversationsProvider);
  ref.invalidate(unreadChatCountProvider);
}

