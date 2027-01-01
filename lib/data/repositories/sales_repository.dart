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

  /// تحديث الحسم العام المخصص لمحل (الإدارة فقط)
  Future<Shop> updateShopDiscount({
    required String shopId,
    required ShopDiscountType discountType,
    required double discountValue,
    String? discountNote,
  }) async {
    final res = await _client.rpc('admin_update_shop_discount', params: {
      'p_shop_id': shopId,
      'p_discount_type': discountType.db,
      'p_discount_value': discountValue,
      'p_discount_note': discountNote,
    });
    return Shop.fromJson(Map<String, dynamic>.from(res as Map));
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

  /// حفظ/تعديل الفاتورة (مسودة أو معتمدة) عبر RPC ذرية — تعيد معرّف الفاتورة
  Future<String> saveInvoice({
    String? invoiceId,
    required String shopId,
    String? routeId,
    required double discount,
    required String paymentStatus,
    required double paidAmount,
    String? notes,
    String? adminNote,
    AppCurrency currency = AppCurrency.usd,
    double? exchangeRate,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await _client.rpc('save_invoice', params: {
        'p_invoice_id': invoiceId,
        'p_shop_id': shopId,
        'p_route_id': routeId,
        'p_discount': discount,
        'p_payment_status': paymentStatus,
        'p_paid_amount': paidAmount,
        'p_notes': notes,
        'p_items': items,
        'p_admin_note': adminNote,
        'p_currency': currency.code,
        'p_exchange_rate': exchangeRate,
      });
      return res.toString();
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') {
        final res = await _client.rpc('save_invoice', params: {
          'p_invoice_id': invoiceId,
          'p_shop_id': shopId,
          'p_route_id': routeId,
          'p_discount': discount,
          'p_payment_status': paymentStatus,
          'p_paid_amount': paidAmount,
          'p_notes': notes,
          'p_items': items,
          'p_admin_note': adminNote,
        });
        return res.toString();
      }
      rethrow;
    }
  }

  /// تبديل عملة الفاتورة (دولار USD أو ليرة سورية SYP)
  Future<void> setInvoiceCurrency({
    required String invoiceId,
    required AppCurrency currency,
    double? exchangeRate,
  }) async {
    await _client.rpc('set_invoice_currency', params: {
      'p_invoice_id': invoiceId,
      'p_currency': currency.code,
      'p_exchange_rate': exchangeRate,
    });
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

  /// دمج فاتورتين لنفس المحل في فاتورة واحدة ذرياً.
  Future<Map<String, dynamic>> mergeInvoices({
    required String targetInvoiceId,
    required String sourceInvoiceId,
    String? note,
  }) async {
    final res = await _client.rpc('merge_invoices', params: {
      'p_target_invoice_id': targetInvoiceId,
      'p_source_invoice_id': sourceInvoiceId,
      'p_note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
    });
    return res is Map ? Map<String, dynamic>.from(res) : {'ok': true};
  }

  // ==========================================================
  //  الإشعارات
  // ==========================================================
  Future<List<AppNotification>> listNotifications({
    bool onlyUnread = false,
    int limit = 100,
  }) async {
    try {
      final rows = await _client.rpc('list_my_notifications', params: {
        'p_only_unread': onlyUnread,
        'p_limit': limit,
      });
      if (rows is List) {
        return rows
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
      // fallback إذا لم تُنفَّذ هجرة الملف 41 بعد
    }
    var query = _client.from('notifications').select();
    if (onlyUnread) query = query.eq('is_read', false);
    final rows =
        await query.order('created_at', ascending: false).limit(limit);
    return rows.map((e) => AppNotification.fromJson(e)).toList();
  }

  Future<int> unreadNotificationsCount() async {
    try {
      final res = await _client.rpc('get_my_unread_notifications_count');
      if (res is num) return res.toInt();
    } catch (_) {}
    final res = await _client
        .from('notifications')
        .select('id')
        .eq('is_read', false)
        .count(CountOption.exact);
    return res.count;
  }

  Future<void> markNotificationRead(int id) async {
    try {
      await _client.rpc('mark_my_notification_read', params: {
        'p_notification_id': id,
      });
      return;
    } catch (_) {}
    await _client.from('notifications').update({'is_read': true}).eq('id', id);
  }

  Future<void> markAllNotificationsRead({required bool isAdminUser}) async {
    try {
      await _client.rpc('mark_all_my_notifications_read');
      return;
    } catch (_) {}
    var query = _client
        .from('notifications')
        .update({'is_read': true})
        .eq('is_read', false);
    if (isAdminUser) {
      query = query.eq('target_role', 'admin');
    }
    await query;
  }

  /// إرسال إشعار عام (أو لمستخدم محدد) مع صورة اختيارية + Push فوري.
  Future<AppNotification> adminSendBroadcastNotification({
    required String title,
    required String body,
    String targetRole = 'all',
    String? imageUrl,
    String? recipientId,
    Map<String, dynamic>? extraData,
  }) async {
    final res = await _client.rpc('admin_send_broadcast_notification', params: {
      'p_title': title.trim(),
      'p_body': body.trim(),
      'p_target_role': targetRole,
      'p_image_url': (imageUrl?.trim().isEmpty ?? true) ? null : imageUrl!.trim(),
      'p_recipient_id': recipientId,
      'p_data': extraData ?? const <String, dynamic>{},
    });
    final notif = AppNotification.fromJson(Map<String, dynamic>.from(res as Map));

    await _sendPush(
      targetRole: notif.targetRole,
      recipientId: notif.recipientId,
      type: notif.type,
      title: notif.title,
      body: notif.body ?? '',
      imageUrl: notif.imageUrl,
      data: {
        'notification_id': notif.id,
        if (notif.imageUrl != null) 'image_url': notif.imageUrl,
        ...?extraData,
      },
    );

    return notif;
  }

  /// سجل الإشعارات العامة المرسلة من الإدارة.
  Future<List<AppNotification>> listBroadcastNotifications({int limit = 50}) async {
    try {
      final rows = await _client
          .from('notifications')
          .select()
          .inFilter('type', const ['broadcast', 'admin_message'])
          .order('created_at', ascending: false)
          .limit(limit);
      return rows
          .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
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

  Future<void> _sendPush({
    required String targetRole,
    String? recipientId,
    required String type,
    required String title,
    required String body,
    String? imageUrl,
    Map<String, dynamic>? data,
  }) async {
    try {
      await _client.functions.invoke(
        'send-push-notification',
        body: {
          'record': {
            'target_role': targetRole,
            'recipient_id': ?recipientId,
            'type': type,
            'title': title,
            'body': body,
            if (imageUrl != null && imageUrl.isNotEmpty) 'image_url': imageUrl,
            'data': ?data,
          },
        },
      );
    } catch (_) {
      // لا نُفشل العملية الأساسية إذا تعذر الإرسال السحابي
    }
  }

  Future<String> requestInvoice({
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    final res = await _client.rpc('customer_request_invoice', params: {
      'p_items': items,
      'p_notes': notes,
    });
    final requestId = res.toString();

    // إرسال إشعار Push مباشر للمندوب (أو للإدارة عند عدم وجود رحلة)
    try {
      final row = await _client
          .from('invoice_requests')
          .select('distributor_id, shops(name)')
          .eq('id', requestId)
          .maybeSingle();
      final distId = row?['distributor_id'] as String?;
      final shopMap = row?['shops'];
      final shopName = shopMap is Map ? (shopMap['name'] as String?) : null;
      final fromLabel = shopName != null && shopName.isNotEmpty
          ? ' من $shopName'
          : '';

      await _sendPush(
        targetRole: distId != null ? 'distributor' : 'admin',
        recipientId: distId,
        type: 'invoice_request',
        title: 'طلب فاتورة جديد$fromLabel',
        body: 'طلب العميل إنشاء فاتورة (${items.length} أصناف)',
        data: {'request_id': requestId, 'invoice_type': 'accessories'},
      );
    } catch (_) {}

    return requestId;
  }

  /// إرسال طلب فاتورة جوالات منفصل عن الإكسسوارات.
  Future<String> requestPhoneInvoice({
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    final res = await _client.rpc('customer_request_phone_invoice', params: {
      'p_items': items,
      'p_notes': notes,
    });
    final requestId = res.toString();

    try {
      final row = await _client
          .from('invoice_requests')
          .select('shops(name)')
          .eq('id', requestId)
          .maybeSingle();
      final shopMap = row?['shops'];
      final shopName = shopMap is Map ? (shopMap['name'] as String?) : null;
      final fromLabel = shopName != null && shopName.isNotEmpty
          ? ' من $shopName'
          : '';

      await _sendPush(
        targetRole: 'admin',
        type: 'invoice_request',
        title: 'طلب فاتورة جوالات جديد$fromLabel',
        body: 'طلب العميل فاتورة جوالات منفصلة (${items.length} موديلات)',
        data: {'request_id': requestId, 'invoice_type': 'phones'},
      );
    } catch (_) {}

    return requestId;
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

    try {
      final row = await _client
          .from('invoice_requests')
          .select('customer_id')
          .eq('id', requestId)
          .maybeSingle();
      final customerId = row?['customer_id'] as String?;
      if (customerId != null && customerId.isNotEmpty) {
        final (title, body) = switch (status) {
          InvoiceRequestStatus.converted => (
              'تم إنشاء فاتورتك',
              'تم تجهيز الفاتورة ويمكنك الآن عرضها أو طباعتها بصيغة PDF.',
            ),
          InvoiceRequestStatus.accepted => (
              'تم قبول طلب الفاتورة',
              'تمت الموافقة على طلبك وجارٍ تجهيز الفاتورة.',
            ),
          _ => (
              'تم رفض طلب الفاتورة',
              'عذراً، تم رفض طلب الفاتورة من قبل الإدارة أو الموزع.',
            ),
        };
        await _sendPush(
          targetRole: 'customer',
          recipientId: customerId,
          type: 'invoice_request_update',
          title: title,
          body: body,
          data: {
            'request_id': requestId,
            'invoice_id': ?invoiceId,
          },
        );
      }
    } catch (_) {}
  }

  /// اعتماد طلب عميل من المخزون العام بواسطة الإدارة
  Future<String> adminConvertInvoiceRequest(String requestId) async {
    final res = await _client.rpc(
      'admin_convert_invoice_request',
      params: {'p_request_id': requestId},
    );
    final invoiceId = res.toString();

    try {
      final row = await _client
          .from('invoice_requests')
          .select('customer_id')
          .eq('id', requestId)
          .maybeSingle();
      final customerId = row?['customer_id'] as String?;
      if (customerId != null && customerId.isNotEmpty) {
        await _sendPush(
          targetRole: 'customer',
          recipientId: customerId,
          type: 'invoice_request_converted',
          title: 'تم اعتماد فاتورتك من الإدارة',
          body: 'تم تجهيز الفاتورة من المخزون العام ويمكنك الآن سحبها أو طباعتها بصيغة PDF.',
          data: {'request_id': requestId, 'invoice_id': invoiceId},
        );
      }
    } catch (_) {}

    return invoiceId;
  }

  /// إسناد طلب عميل إلى مندوب معيّن ليقوم المندوب باعتماده من مخزونه
  Future<void> adminAssignInvoiceRequest({
    required String requestId,
    required String distributorId,
    String? shopName,
  }) async {
    await _client.rpc(
      'admin_assign_invoice_request',
      params: {
        'p_request_id': requestId,
        'p_distributor_id': distributorId,
      },
    );

    try {
      final fromLabel =
          shopName != null && shopName.isNotEmpty ? ' من $shopName' : '';
      await _sendPush(
        targetRole: 'distributor',
        recipientId: distributorId,
        type: 'invoice_request',
        title: 'تم إسناد طلب فاتورة لك$fromLabel',
        body: 'أسندت الإدارة طلب فاتورة عميل إليك لاعتماده من مخزونك.',
        data: {'request_id': requestId},
      );
    } catch (_) {}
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

  // ==========================================================
  //  نظام تتبع الفواتير والطلبات (مراحل + سجل أحداث + إشعار فوري)
  // ==========================================================
  Future<void> updateOrderTrackingStage({
    required OrderTrackingStage stage,
    String? requestId,
    String? invoiceId,
    String? note,
  }) async {
    final res = await _client.rpc('update_order_tracking_stage', params: {
      'p_stage': stage.db,
      'p_request_id': requestId,
      'p_invoice_id': invoiceId,
      'p_note': (note?.trim().isEmpty ?? true) ? null : note!.trim(),
    });

    // إرسال إشعار Push لكل عملاء المحل المرتبطين بالفاتورة
    try {
      if (res is Map) {
        final rawIds = res['customer_ids'];
        final stageLabel =
            (res['stage_label'] as String?) ?? stage.label;
        if (rawIds is List) {
          for (final id in rawIds) {
            final cid = id?.toString();
            if (cid == null || cid.isEmpty) continue;
            await _sendPush(
              targetRole: 'customer',
              recipientId: cid,
              type: 'invoice_tracking',
              title: 'تحديث حالة الفاتورة — $stageLabel',
              body: (note?.trim().isNotEmpty ?? false)
                  ? note!.trim()
                  : stage.description,
              data: {
                'stage': stage.db,
                'request_id': ?requestId,
                'invoice_id': ?invoiceId,
              },
            );
          }
        }
      }
    } catch (_) {}
  }

  Future<List<InvoiceTrackingEvent>> listTrackingEvents({
    String? requestId,
    String? invoiceId,
  }) async {
    if (requestId == null && invoiceId == null) return [];
    try {
      var query = _client.from('invoice_tracking_events').select();
      if (requestId != null && invoiceId != null) {
        query = query.or('request_id.eq.$requestId,invoice_id.eq.$invoiceId');
      } else if (requestId != null) {
        query = query.eq('request_id', requestId);
      } else if (invoiceId != null) {
        query = query.eq('invoice_id', invoiceId);
      }
      final rows = await query.order('created_at', ascending: true);
      return rows
          .map(
            (e) => InvoiceTrackingEvent.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }
}
