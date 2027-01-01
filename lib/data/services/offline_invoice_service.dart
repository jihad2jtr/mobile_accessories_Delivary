import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/catalog_models.dart';
import '../models/sales_models.dart';
import '../models/user_models.dart';

/// مسودة فاتورة محفوظة محلياً على جهاز المندوب عند انقطاع الإنترنت.
class OfflineInvoiceDraft {
  const OfflineInvoiceDraft({
    required this.localId,
    required this.userId,
    required this.shopId,
    required this.shopName,
    required this.routeId,
    required this.discount,
    required this.paymentStatus,
    required this.paidAmount,
    required this.thenApprove,
    required this.items,
    required this.createdAt,
    this.notes,
    this.adminNote,
    this.currency = 'USD',
    this.exchangeRate,
    this.serverInvoiceId,
    this.lastError,
  });

  final String localId;
  final String userId;
  final String shopId;
  final String shopName;
  final String routeId;
  final double discount;
  final String paymentStatus;
  final double paidAmount;
  final String? notes;
  final String? adminNote;
  final String currency;
  final double? exchangeRate;
  final String? serverInvoiceId;
  final bool thenApprove;
  final List<Map<String, dynamic>> items;
  final DateTime createdAt;
  final String? lastError;

  double get subtotal => items.fold<double>(
        0,
        (sum, item) =>
            sum +
            ((item['quantity'] as num?)?.toDouble() ?? 0) *
                ((item['unit_price'] as num?)?.toDouble() ?? 0),
      );

  double get total => (subtotal - discount).clamp(0, double.infinity);

  int get totalUnits => items.fold<int>(
        0,
        (sum, item) => sum + ((item['quantity'] as num?)?.toInt() ?? 0),
      );

  OfflineInvoiceDraft copyWith({
    String? serverInvoiceId,
    String? lastError,
    bool clearError = false,
  }) {
    return OfflineInvoiceDraft(
      localId: localId,
      userId: userId,
      shopId: shopId,
      shopName: shopName,
      routeId: routeId,
      discount: discount,
      paymentStatus: paymentStatus,
      paidAmount: paidAmount,
      notes: notes,
      adminNote: adminNote,
      currency: currency,
      exchangeRate: exchangeRate,
      serverInvoiceId: serverInvoiceId ?? this.serverInvoiceId,
      thenApprove: thenApprove,
      items: items,
      createdAt: createdAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, dynamic> toJson() => {
        'local_id': localId,
        'user_id': userId,
        'shop_id': shopId,
        'shop_name': shopName,
        'route_id': routeId,
        'discount': discount,
        'payment_status': paymentStatus,
        'paid_amount': paidAmount,
        'notes': notes,
        'admin_note': adminNote,
        'currency': currency,
        'exchange_rate': exchangeRate,
        'server_invoice_id': serverInvoiceId,
        'then_approve': thenApprove,
        'items': items,
        'created_at': createdAt.toIso8601String(),
        'last_error': lastError,
      };

  factory OfflineInvoiceDraft.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? const [];
    return OfflineInvoiceDraft(
      localId: json['local_id'] as String,
      userId: (json['user_id'] as String?) ?? '',
      shopId: json['shop_id'] as String,
      shopName: (json['shop_name'] as String?) ?? 'محل',
      routeId: json['route_id'] as String,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
      paymentStatus: (json['payment_status'] as String?) ?? 'unpaid',
      paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String?,
      adminNote: json['admin_note'] as String?,
      currency: (json['currency'] as String?) ?? 'USD',
      exchangeRate: (json['exchange_rate'] as num?)?.toDouble(),
      serverInvoiceId: json['server_invoice_id'] as String?,
      thenApprove: (json['then_approve'] as bool?) ?? true,
      items: rawItems
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '') ??
              DateTime.now(),
      lastError: json['last_error'] as String?,
    );
  }
}

/// خدمة التخزين المحلي للمسودات وبيانات العمل (المحلات، المخزون، الرحلة) عند انقطاع الإنترنت.
class OfflineInvoiceService {
  const OfflineInvoiceService();

  static const _draftsPrefix = 'offline_invoice_drafts_';
  static const _shopsCacheKey = 'offline_cache_shops';
  static const _stockCachePrefix = 'offline_cache_vehicle_stock_';
  static const _routeCachePrefix = 'offline_cache_route_';
  static const _profileCacheKey = 'offline_cache_profile';
  static const _myContextCacheKey = 'offline_cache_my_context';

  Future<void> cacheProfile(Profile profile) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'id': profile.id,
        'full_name': profile.fullName,
        'phone': profile.phone,
        'role': profile.role.db,
        'is_active': profile.isActive,
        'shop_id': profile.shopId,
        'customer_balance': profile.customerBalance,
        'block_orders': profile.blockOrders,
        'block_phones': profile.blockPhones,
        'is_banned': profile.isBanned,
        'permissions': profile.permissions,
      };
      await prefs.setString(_profileCacheKey, jsonEncode(data));
    } catch (_) {
      // لا يُوقف فشل التخزين المؤقت عرض البيانات الحية
    }
  }

  Future<Profile?> loadCachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return Profile.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCachedSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileCacheKey);
    await prefs.remove(_myContextCacheKey);
    await prefs.remove(_shopsCacheKey);
    final dynamicKeys = prefs
        .getKeys()
        .where(
          (k) =>
              k.startsWith(_stockCachePrefix) ||
              k.startsWith(_routeCachePrefix),
        )
        .toList();
    for (final k in dynamicKeys) {
      await prefs.remove(k);
    }
  }

  Future<void> cacheMyContext(MyContext ctx) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final p = ctx.profile;
      final a = ctx.assignment;
      final v = ctx.vehicle;
      final r = ctx.route;
      final data = {
        'profile': p == null
            ? null
            : {
                'id': p.id,
                'full_name': p.fullName,
                'phone': p.phone,
                'role': p.role.db,
                'is_active': p.isActive,
                'shop_id': p.shopId,
                'customer_balance': p.customerBalance,
                'permissions': p.permissions,
              },
        'assignment': a == null
            ? null
            : {
                'id': a.id,
                'vehicle_id': a.vehicleId,
                'distributor_id': a.distributorId,
                'status': a.status.db,
                'notes': a.notes,
              },
        'vehicle': v == null
            ? null
            : {
                'id': v.id,
                'name': v.name,
                'plate_number': v.plateNumber,
                'model': v.model,
                'capacity_note': v.capacityNote,
                'is_active': v.isActive,
                'notes': v.notes,
              },
        'route': r == null
            ? null
            : {
                'id': r.id,
                'name': r.name,
                'vehicle_id': r.vehicleId,
                'distributor_id': r.distributorId,
                'assignment_id': r.assignmentId,
                'status': r.status.db,
                'started_at': r.startedAt?.toIso8601String(),
                'start_odometer': r.startOdometer,
                'notes': r.notes,
              },
      };
      await prefs.setString(_myContextCacheKey, jsonEncode(data));
    } catch (_) {
      // لا يُوقف فشل التخزين المؤقت عرض البيانات الحية
    }
  }

  Future<MyContext?> loadCachedMyContext() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_myContextCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return MyContext.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<OfflineInvoiceDraft>> loadDrafts(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_draftsPrefix$userId');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = <OfflineInvoiceDraft>[];
      for (final item in list) {
        try {
          parsed.add(
            OfflineInvoiceDraft.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        } catch (_) {
          // تجاهل عنصر تالف واحد دون فقدان بقية المسودات
        }
      }
      return parsed;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveDrafts(String userId, List<OfflineInvoiceDraft> drafts) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(drafts.map((d) => d.toJson()).toList());
    await prefs.setString('$_draftsPrefix$userId', encoded);
  }

  Future<void> cacheShops(List<Shop> shops) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = shops
          .map(
            (s) => {
              'id': s.id,
              'name': s.name,
              'contact_name': s.contactName,
              'phone': s.phone,
              'address': s.address,
              'area': s.area,
              'latitude': s.latitude,
              'longitude': s.longitude,
              'previous_debt': s.previousDebt,
              'debt_note': s.debtNote,
              'notes': s.notes,
              'discount_type': s.discountType.db,
              'discount_value': s.discountValue,
              'discount_note': s.discountNote,
              'line_id': s.lineId,
              if (s.lineName != null)
                'distribution_lines': {'name': s.lineName},
            },
          )
          .toList();
      await prefs.setString(_shopsCacheKey, jsonEncode(data));
    } catch (_) {
      // لا يُوقف فشل التخزين المؤقت عرض البيانات الحية
    }
  }

  Future<List<Shop>> loadCachedShops() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_shopsCacheKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Shop.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> cacheVehicleStock(
    String vehicleId,
    List<VehicleStockRow> stock,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = stock
          .map(
            (r) => {
              'id': r.id,
              'vehicle_id': r.vehicleId,
              'product_id': r.productId,
              'quantity': r.quantity,
              'products': {
                'name': r.productName,
                'sku': r.sku,
                'barcode': r.barcode,
                'category': r.category,
                'description': r.description,
                'image_url': (r.imageUrl != null &&
                        !r.imageUrl!.trimLeft().startsWith('data:image'))
                    ? r.imageUrl
                    : null,
                'model_3d_url': r.model3dUrl,
                'min_stock': r.minStock,
                'min_order_qty': r.minOrderQty,
                'is_series': r.isSeries,
                'series_models': r.seriesModels,
                'series_step_qty': r.seriesStepQty,
                'default_price': r.defaultPrice,
                'discount_price': r.discountPrice,
              },
            },
          )
          .toList();
      await prefs.setString('$_stockCachePrefix$vehicleId', jsonEncode(data));
    } catch (_) {
      // لا يُوقف فشل التخزين المؤقت عرض البيانات الحية
    }
  }

  Future<List<VehicleStockRow>> loadCachedVehicleStock(String vehicleId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_stockCachePrefix$vehicleId');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map(
            (e) => VehicleStockRow.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> cacheRouteId(String userId, String routeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_routeCachePrefix$userId', routeId);
  }

  Future<String?> loadCachedRouteId(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_routeCachePrefix$userId');
  }
}
