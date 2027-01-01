import 'dart:convert';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../models/user_models.dart';
import '../services/app_update_service.dart';

/// المصادقة وإدارة المستخدمين.
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;
  static String? _cachedAppVersion;

  GoTrueClient get _auth => _client.auth;

  User? get currentUser => _auth.currentUser;
  Session? get currentSession => _auth.currentSession;
  String? get currentUserId => _auth.currentUser?.id;
  Stream<AuthState> get authStateChanges => _auth.onAuthStateChange;

  bool get isSignedIn => _auth.currentSession != null;

  /// تسجيل الدخول
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithPassword(email: email.trim(), password: password);
  }

  /// إنشاء حساب جديد.
  ///
  /// الدور يُثبّته Trigger على قاعدة البيانات = distributor دائماً،
  /// ولا يمكن للمستخدم رفع دوره من التطبيق.
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) {
    return _auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      },
    );
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> sendPasswordReset(String email) =>
      _auth.resetPasswordForEmail(email.trim());

  /// جلب ملف المستخدم
  Future<Profile?> fetchProfile([String? userId]) async {
    final id = userId ?? currentUserId;
    if (id == null) return null;
    final row =
        await _client.from('profiles').select().eq('id', id).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  /// تعديل بياناتي (الاسم/الهاتف) عبر RPC — لا يمسّ الدور.
  Future<Profile> updateMyProfile({
    required String fullName,
    String? phone,
  }) async {
    final data = await _client.rpc('update_my_profile', params: {
      'p_full_name': fullName,
      'p_phone': phone,
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// قائمة المستخدمين (الإدارة)
  Future<List<Profile>> listProfiles({UserRole? role}) async {
    var query = _client.from('profiles').select();
    if (role != null) {
      query = query.eq('role', role.db);
    }
    final rows = await query.order('created_at', ascending: false);
    return rows.map((e) => Profile.fromJson(e)).toList();
  }

  /// قائمة المندوبين فقط
  Future<List<Profile>> listDistributors() =>
      listProfiles(role: UserRole.distributor);

  Future<void> setUserRole(String userId, UserRole role) async {
    await _client.rpc('admin_set_user_role', params: {
      'p_user_id': userId,
      'p_role': role.db,
    });
  }

  Future<void> assignUserShop(String userId, String? shopId) async {
    await _client.rpc('admin_assign_user_shop', params: {
      'p_user_id': userId,
      'p_shop_id': shopId,
    });
  }

  /// إنشاء حساب جديد (الإدارة فقط) مع تحديد الدور وربط المحل عند الحاجة.
  Future<Profile> adminCreateUser({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    required UserRole role,
    String? shopId,
  }) async {
    final data = await _client.rpc('admin_create_user', params: {
      'p_email': email.trim(),
      'p_password': password,
      'p_full_name': fullName.trim(),
      'p_phone': (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
      'p_role': role.db,
      'p_shop_id': role == UserRole.customer ? shopId : null,
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<String?> adminGetUserEmail(String userId) async {
    final res = await _client.rpc('admin_get_user_email', params: {
      'p_user_id': userId,
    });
    return res as String?;
  }

  /// تعديل البريد وكلمة المرور وبيانات المستخدم (الإدارة فقط).
  Future<Profile> adminUpdateUserCredentials({
    required String userId,
    String? email,
    String? password,
    String? fullName,
    String? phone,
  }) async {
    final data = await _client.rpc('admin_update_user_credentials', params: {
      'p_user_id': userId,
      'p_email': (email?.trim().isEmpty ?? true) ? null : email!.trim(),
      'p_password': (password?.isEmpty ?? true) ? null : password,
      'p_full_name': (fullName?.trim().isEmpty ?? true) ? null : fullName!.trim(),
      'p_phone': phone,
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> setUserActive(String userId, bool isActive) async {
    await _client.rpc('admin_set_user_active', params: {
      'p_user_id': userId,
      'p_is_active': isActive,
    });
  }

  /// حذف مستخدم (الإدارة فقط)
  Future<void> deleteUser(String userId) async {
    await _client.rpc('admin_delete_user', params: {
      'p_user_id': userId,
    });
  }

  /// حفظ رمز جهاز المستخدم للإشعارات (FCM Token)
  Future<void> saveFcmToken(String token) async {
    if (currentUserId == null) return;
    try {
      await _client.rpc('update_my_fcm_token', params: {'p_token': token});
    } catch (_) {
      // إذا لم تكن الدالة منفذة بعد نتجاوز بصمت
    }
  }

  /// تحديث آخر ظهور وإصدار التطبيق للمستخدم الحالي
  Future<void> updateLastSeen() async {
    if (currentUserId == null) return;
    try {
      _cachedAppVersion ??= await const AppUpdateService().getCurrentVersion();
      await _client.rpc(
        'update_my_last_seen',
        params: {'p_app_version': _cachedAppVersion},
      );
    } catch (_) {
      // تجاهل بصمت إذا لم يُنفذ السكربت بعد
    }
  }

  /// جلب رقم واتساب الإدارة لطلب إنشاء حساب (متاح قبل تسجيل الدخول).
  Future<String> getWhatsappSignupPhone() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'whatsapp_signup_phone')
          .maybeSingle();
      return (row?['value'] as String?)?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// تعديل رقم واتساب الإدارة لطلب إنشاء حساب (الإدارة فقط).
  Future<void> adminSetWhatsappSignupPhone(String phone) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'whatsapp_signup_phone',
      'p_value': phone.trim(),
    });
  }

  /// تعديل رصيد العميل/المستخدم من صفحة المستخدمين (الإدارة فقط).
  Future<Profile> adminSetUserBalance(
    String userId,
    double balance, {
    String? note,
  }) async {
    final data = await _client.rpc('admin_set_user_balance', params: {
      'p_user_id': userId,
      'p_balance': balance,
      if (note != null && note.trim().isNotEmpty) 'p_note': note.trim(),
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// جلب سجل تغييرات رصيد مستخدم معين
  Future<List<CustomerBalanceLog>> listUserBalanceLogs(String userId) async {
    try {
      final rows = await _client
          .from('customer_balance_logs')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(100);
      return rows
          .map((e) => CustomerBalanceLog.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// جلب سعر صرف الدولار (USD/SYP) من قاعدة البيانات
  Future<double> getUsdSypRate() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'usd_syp_rate')
          .maybeSingle();
      final val = double.tryParse((row?['value'] as String?)?.trim() ?? '');
      return (val != null && val > 0) ? val : 0;
    } catch (_) {
      return 0;
    }
  }

  /// حفظ سعر صرف الدولار (الإدارة فقط)
  Future<void> adminSetUsdSypRate(double rate) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'usd_syp_rate',
      'p_value': rate.toString(),
    });
  }

  /// جلب العملة الافتراضية المحددة من الأدمن (SYP أو USD)
  Future<AppCurrency> getDefaultCurrency() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'default_currency')
          .maybeSingle();
      final val = (row?['value'] as String?)?.trim().toUpperCase();
      if (val == 'USD') return AppCurrency.usd;
      if (val == 'SYP') return AppCurrency.syp;
      return AppCurrency.syp;
    } catch (_) {
      return AppCurrency.syp;
    }
  }

  /// تعيين العملة الافتراضية للتطبيق (الإدارة فقط)
  Future<void> adminSetDefaultCurrency(AppCurrency currency) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'default_currency',
      'p_value': currency.code,
    });
  }

  /// جلب وضع تقريب الليرة السورية (`auto` أو رقم مثل `5`, `10`, `50`, `100`, `500`, `1000`, `5000`)
  Future<String> getSypRoundingStep() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'syp_rounding_step')
          .maybeSingle();
      final val = (row?['value'] as String?)?.trim();
      return (val != null && val.isNotEmpty) ? val : 'auto';
    } catch (_) {
      return 'auto';
    }
  }

  /// تعيين وضع تقريب الليرة السورية (الإدارة فقط)
  Future<void> adminSetSypRoundingStep(String mode) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'syp_rounding_step',
      'p_value': mode.trim().isEmpty ? 'auto' : mode.trim(),
    });
  }

  /// جلب إعدادات إيقاف/تفعيل طلب الجوالات والإكسسوارات
  Future<({bool allowPhoneOrders, bool allowAccessoryOrders})>
      getOrderControlsConfig() async {
    try {
      final rows = await _client
          .from('app_settings')
          .select('key, value')
          .inFilter('key', const ['allow_phone_orders', 'allow_accessory_orders']);
      bool allowPhones = true;
      bool allowAccessories = true;
      for (final r in rows) {
        final k = r['key'] as String?;
        final v = (r['value'] as String?)?.trim().toLowerCase() ?? 'true';
        final flag = v != 'false' && v != '0' && v != 'off';
        if (k == 'allow_phone_orders') allowPhones = flag;
        if (k == 'allow_accessory_orders') allowAccessories = flag;
      }
      return (
        allowPhoneOrders: allowPhones,
        allowAccessoryOrders: allowAccessories,
      );
    } catch (_) {
      return (allowPhoneOrders: true, allowAccessoryOrders: true);
    }
  }

  /// تفعيل أو إيقاف طلب الجوالات (الإدارة فقط)
  Future<void> adminSetAllowPhoneOrders(bool allow) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'allow_phone_orders',
      'p_value': allow ? 'true' : 'false',
    });
  }

  /// تفعيل أو إيقاف طلب الإكسسوارات (الإدارة فقط)
  Future<void> adminSetAllowAccessoryOrders(bool allow) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'allow_accessory_orders',
      'p_value': allow ? 'true' : 'false',
    });
  }

  /// تعيين صلاحيات المندوب المرنة (الإدارة فقط)
  Future<Profile> adminSetUserPermissions({
    required String userId,
    required Map<String, bool> permissions,
  }) async {
    final data = await _client.rpc('admin_set_user_permissions', params: {
      'p_user_id': userId,
      'p_permissions': permissions,
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// جلب سعر الصرف التلقائي من Liranews API
  Future<({double value, double buy, double sell, String? updatedAt})>
      fetchLiveUsdSypRate() async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await httpClient.getUrl(
        Uri.parse('https://liranews.info/api/public/v1/price/usdsypd'),
      );
      final res = await req.close();
      if (res.statusCode != 200) {
        throw Exception('فشل الاتصال بخدمة سعر الصرف (${res.statusCode})');
      }
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final data = json['usdsypd'] as Map<String, dynamic>?;
      if (data == null) {
        throw Exception('صيغة البيانات غير صالحة');
      }
      final val = (data['value'] as num?)?.toDouble() ?? 0;
      final buy = (data['buy'] as num?)?.toDouble() ?? val;
      final sell = (data['sell'] as num?)?.toDouble() ?? val;
      final updatedAt = data['price_updated_at'] as String?;
      if (val <= 0) {
        throw Exception('سعر الصرف المستلم غير صالح');
      }
      return (value: val, buy: buy, sell: sell, updatedAt: updatedAt);
    } finally {
      httpClient.close();
    }
  }

  /// تعديل قيود وحظر المستخدم (حظر الطلب، حظر الجوالات، الحظر النهائي)
  Future<Profile> adminSetUserRestrictions({
    required String userId,
    bool? blockOrders,
    bool? blockPhones,
    bool? isBanned,
  }) async {
    final data = await _client.rpc('admin_set_user_restrictions', params: {
      'p_user_id': userId,
      'p_block_orders': ?blockOrders,
      'p_block_phones': ?blockPhones,
      'p_is_banned': ?isBanned,
    });
    return Profile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// إرسال إشعار خاص لمستخدم محدد (إشعار داخلي + Push).
  /// يُعيد `null` عند نجاح الإشعار الداخلي وإشعار Push معاً، أو رسالة تحذير
  /// عربية توضّح سبب عدم إرسال Push إن تم حفظ الإشعار الداخلي فقط.
  Future<String?> adminSendUserNotification({
    required String recipientId,
    required String title,
    required String body,
  }) async {
    final row = await _client.rpc('admin_send_user_notification', params: {
      'p_recipient_id': recipientId,
      'p_title': title.trim(),
      'p_body': body.trim(),
    });
    final rowMap =
        row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{};

    try {
      final res = await _client.functions.invoke(
        'send-push-notification',
        body: {
          'record': {
            if (rowMap['id'] != null) 'id': rowMap['id'],
            if (rowMap['target_role'] != null)
              'target_role': rowMap['target_role'],
            'recipient_id': recipientId,
            'type': 'admin_message',
            'title': title.trim(),
            'body': body.trim(),
          },
        },
      );
      final data = res.data;
      if (data is Map && data['skipped'] == true) {
        return 'تم حفظ الإشعار داخل التطبيق، لكن لم يُرسَل إشعار Push: المستخدم ليس لديه رمز FCM مسجّل بعد';
      }
      if (data is Map && data['ok'] == false) {
        return 'تم حفظ الإشعار داخل التطبيق، لكن فشل إرسال Push من Firebase';
      }
      return null;
    } catch (_) {
      return 'تم حفظ الإشعار داخل التطبيق، لكن تعذر استدعاء خدمة إشعارات Push';
    }
  }

  /// جلب إعدادات التحديث الداخلي للتطبيق
  Future<AppUpdateConfig> getAppUpdateConfig() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'app_update')
          .maybeSingle();
      final raw = (row?['value'] as String?)?.trim() ?? '';
      if (raw.isEmpty) return const AppUpdateConfig();
      final map = jsonDecode(raw);
      if (map is Map) {
        return AppUpdateConfig.fromJson(Map<String, dynamic>.from(map));
      }
      return const AppUpdateConfig();
    } catch (_) {
      return const AppUpdateConfig();
    }
  }

  /// حفظ إعدادات التحديث الداخلي للتطبيق (الإدارة فقط)
  Future<void> adminSetAppUpdateConfig(AppUpdateConfig config) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'app_update',
      'p_value': jsonEncode(config.toJson()),
    });
  }

  /// جلب إعدادات إظهار وإخفاء صفحات العميل
  Future<CustomerPagesConfig> getCustomerPagesConfig() async {
    try {
      final row = await _client
          .from('app_settings')
          .select('value')
          .eq('key', 'customer_pages_visibility')
          .maybeSingle();
      final raw = (row?['value'] as String?)?.trim() ?? '';
      if (raw.isEmpty) return const CustomerPagesConfig();
      final map = jsonDecode(raw);
      if (map is Map) {
        return CustomerPagesConfig.fromJson(Map<String, dynamic>.from(map));
      }
      return const CustomerPagesConfig();
    } catch (_) {
      return const CustomerPagesConfig();
    }
  }

  /// حفظ إعدادات إظهار وإخفاء صفحات العميل (الإدارة فقط)
  Future<void> adminSetCustomerPagesConfig(CustomerPagesConfig config) async {
    await _client.rpc('admin_set_app_setting', params: {
      'p_key': 'customer_pages_visibility',
      'p_value': jsonEncode(config.toJson()),
    });
  }
}
