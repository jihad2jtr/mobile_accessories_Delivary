import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../models/sales_models.dart';
import '../models/user_models.dart';

/// المحلات + الفواتير + الإشعارات + لوحة الإدارة.
class SalesRepository {
  SalesRepository(this._client);

  final SupabaseClient _client;

  static const String _invoiceSelect =
      '*, shops(name), vehicles(name, plate_number), '
      'profiles!invoices_distributor_id_fkey(full_name)';

  // ==========================================================
  //  المحلات
  // ==========================================================
  Future<List<Shop>> listShops({String? search}) async {
    var query = _client.from('shops').select('*, distribution_lines(name)');
    if (search != null && search.trim().isNotEmpty) {
      final term = '%${search.trim()}%';
      query = query.or('name.ilike.$term,area.ilike.$term,phone.ilike.$term');
    }
    final rows = await query.order('name');
    return rows.map((e) => Shop.fromJson(e)).toList();
  }

  Future<Shop> createShop(Shop shop, String ownerId) async {
    final row = await _client
        .from('shops')
        .insert(shop.toInsert(ownerId))
        .select()
        .single();
    return Shop.fromJson(row);
  }

  Future<Shop> updateShop(String id, Map<String, dynamic> updates) async {
    final row =
        await _client.from('shops').update(updates).eq('id', id).select().single();
    return Shop.fromJson(row);
  }

  Future<void> deleteShop(String id) async {
    try {
      await _client.rpc('delete_shop', params: {'p_shop_id': id});
      return;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' ||
          e.message.contains('delete_shop') ||
          e.message.contains('function') ||
          e.code == '42883') {
        // فحص الفواتير أولاً لتجنب خطأ القيود الغامض
        final invoices = await _client
            .from('invoices')
            .select('id')
            .eq('shop_id', id)
            .limit(1);
        if (invoices.isNotEmpty) {
          throw AppException('لا يمكن حذف هذا المحل لوجود فواتير مسجلة مرتبطة به.');
        }

        // فحص الديون
        final shopRow = await _client
            .from('shops')
            .select('previous_debt')
            .eq('id', id)
            .maybeSingle();
        if (shopRow != null) {
          final debt = (shopRow['previous_debt'] as num?)?.toDouble() ?? 0.0;
          if (debt > 0) {
            throw AppException('لا يمكن حذف المحل لوجود دين سابق مسجل عليه.');
          }
        }

        await _client.from('shops').delete().eq('id', id);
        return;
      }
      rethrow;
    }
  }

  /// حساب المحل (الديون) عبر RPC
  Future<ShopAccount> shopAccount(String shopId) async {
    final res = await _client.rpc('get_shop_account', params: {
      'p_shop_id': shopId,
    });
    return ShopAccount(Map<String, dynamic>.from(res as Map));
  }

  Future<void> updateShopDebt({
    required String shopId,
    required double previousDebt,
    String? debtNote,
  }) async {
    await _client.rpc('admin_update_shop_debt', params: {
      'p_shop_id': shopId,
      'p_previous_debt': previousDebt,
      'p_debt_note': debtNote,
    });
  }

  // ==========================================================
  //  الفواتير
  // ==========================================================
  Future<List<Invoice>> listInvoices({
    List<InvoiceStatus>? statuses,
    String? distributorId,
    String? shopId,
    String? routeId,
    int limit = 200,
  }) async {
    var query = _client.from('invoices').select(_invoiceSelect);
    if (statuses != null && statuses.isNotEmpty) {
      query = query.inFilter('status', statuses.map((e) => e.db).toList());
    }
    if (distributorId != null) query = query.eq('distributor_id', distributorId);
    if (shopId != null) query = query.eq('shop_id', shopId);
    if (routeId != null) query = query.eq('route_id', routeId);
    final rows =
        await query.order('created_at', ascending: false).limit(limit);
    return rows.map((e) => Invoice.fromJson(e)).toList();
  }

  /// فاتورة واحدة مع أصنافها
  Future<Invoice?> getInvoice(String invoiceId) async {
    final row = await _client
        .from('invoices')
        .select(
          '*, shops(name, phone, address, area, latitude, longitude, previous_debt), '
          'vehicles(name, plate_number), routes(name), '
          'profiles!invoices_distributor_id_fkey(full_name), '
          'cancelled_by_profile:profiles!invoices_cancelled_by_fkey(full_name), '
          'invoice_items(*)',
        )
        .eq('id', invoiceId)
        .maybeSingle();
    if (row == null) return null;
    final invoice = Invoice.fromJson(row);
    final sorted = [...invoice.items]..sort(
        (a, b) => a.productName.compareTo(b.productName),
      );
    return invoice.copyWith(items: sorted);
  }

  /// حفظ/تعديل مسودة الفاتورة (RPC ذرية) — تعيد معرّف الفاتورة
  Future<String> saveInvoice({
    String? invoiceId,
    required String shopId,
    required String routeId,
    required double discount,
    required String paymentStatus,
    required double paidAmount,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final res = await _client.rpc('save_invoice', params: {
      'p_invoice_id': invoiceId,
      'p_shop_id': shopId,
      'p_route_id': routeId,
      'p_discount': discount,
      'p_payment_status': paymentStatus,
      'p_paid_amount': paidAmount,
      'p_notes': notes,
      'p_items': items,
    });
    return res.toString();
  }

  /// اعتماد الفاتورة (RPC ذرية) — الأهم
  Future<Map<String, dynamic>> approveInvoice(String invoiceId) async {
    final res = await _client.rpc('approve_invoice', params: {
      'p_invoice_id': invoiceId,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> cancelInvoice(
    String invoiceId, {
    String? reason,
  }) async {
    final res = await _client.rpc('cancel_invoice', params: {
      'p_invoice_id': invoiceId,
      'p_reason': reason,
    });
    if (res is Map) return Map<String, dynamic>.from(res);
    return {'ok': true};
  }

  Future<int> markInvoicePrinted(String invoiceId) async {
    final res = await _client.rpc('mark_invoice_printed', params: {
      'p_invoice_id': invoiceId,
    });
    return (Map<String, dynamic>.from(res as Map)['print_count'] as num?)
            ?.toInt() ??
        0;
  }

  Future<void> markInvoiceSentToAdmin(String invoiceId) async {
    await _client.rpc('mark_invoice_sent_to_admin', params: {
      'p_invoice_id': invoiceId,
    });
  }

  Future<void> logPrintError(String invoiceId, String error) async {
    await _client.rpc('log_print_error', params: {
      'p_invoice_id': invoiceId,
      'p_error': error,
    });
  }

  /// مراجعة الفاتورة (الإدارة) → reviewed
  Future<void> reviewInvoice(String invoiceId, {String? note}) async {
    await _client.rpc('admin_review_invoice', params: {
      'p_invoice_id': invoiceId,
      'p_note': note,
    });
  }

  // ==========================================================
  //  الإشعارات
  // ==========================================================
  Future<List<AppNotification>> listNotifications({
    bool onlyUnread = false,
    int limit = 100,
  }) async {
    var query = _client.from('notifications').select();
    if (onlyUnread) query = query.eq('is_read', false);
    final rows =
        await query.order('created_at', ascending: false).limit(limit);
    return rows.map((e) => AppNotification.fromJson(e)).toList();
  }

  Future<int> unreadNotificationsCount() async {
    final res = await _client
        .from('notifications')
        .select('id')
        .eq('is_read', false)
        .count(CountOption.exact);
    return res.count;
  }

  Future<void> markNotificationRead(int id) async {
    await _client.from('notifications').update({'is_read': true}).eq('id', id);
  }

  Future<void> markAllNotificationsRead({required bool isAdminUser}) async {
    var query = _client.from('notifications').update({'is_read': true}).eq('is_read', false);
    if (isAdminUser) {
      query = query.eq('target_role', 'admin');
    }
    await query;
  }

  // ==========================================================
  //  لوحة الإدارة + سياق المندوب
  // ==========================================================
  Future<DashboardStats> dashboardStats() async {
    final res = await _client.rpc('admin_get_dashboard_stats');
    if (res is Map) return DashboardStats(Map<String, dynamic>.from(res));
    return DashboardStats.empty;
  }

  Future<MyContext> myContext() async {
    final res = await _client.rpc('get_my_context');
    if (res is Map) return MyContext.fromJson(Map<String, dynamic>.from(res));
    return const MyContext();
  }

  // ==========================================================
  //  سياق العميل وطلبات الفواتير
  // ==========================================================
  Future<CustomerLineContext> customerLineContext() async {
    final res = await _client.rpc('customer_get_my_line_context');
    if (res is Map) {
      return CustomerLineContext.fromJson(Map<String, dynamic>.from(res));
    }
    return const CustomerLineContext();
  }

  Future<String> requestInvoice({
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    final res = await _client.rpc('customer_request_invoice', params: {
      'p_items': items,
      'p_notes': notes,
    });
    return res.toString();
  }

  Future<List<InvoiceRequest>> listInvoiceRequests({
    String? status,
    int limit = 100,
  }) async {
    var query = _client.from('invoice_requests').select(
          '*, shops(name), distribution_lines(name), '
          'profiles!invoice_requests_customer_id_fkey(full_name), '
          'invoice_request_items(*)',
        );
    if (status != null) {
      query = query.eq('status', status);
    }
    final rows =
        await query.order('created_at', ascending: false).limit(limit);
    return rows.map((e) => InvoiceRequest.fromJson(e)).toList();
  }

  Future<void> respondInvoiceRequest({
    required String requestId,
    required InvoiceRequestStatus status,
    String? invoiceId,
  }) async {
    await _client.rpc('distributor_respond_invoice_request', params: {
      'p_request_id': requestId,
      'p_status': status.db,
      'p_invoice_id': invoiceId,
    });
  }

  /// اعتماد طلب عميل من المخزون العام بواسطة الإدارة
  Future<String> adminConvertInvoiceRequest(String requestId) async {
    final res = await _client.rpc(
      'admin_convert_invoice_request',
      params: {'p_request_id': requestId},
    );
    return res.toString();
  }

  Future<void> cancelInvoiceRequest(String requestId) async {
    await _client.rpc('customer_cancel_invoice_request', params: {
      'p_request_id': requestId,
    });
  }

  Future<void> updateInvoiceRequest({
    required String requestId,
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    await _client.rpc('customer_update_invoice_request', params: {
      'p_request_id': requestId,
      'p_items': items,
      'p_notes': notes,
    });
  }
}
