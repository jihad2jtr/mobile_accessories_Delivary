import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';
import 'fleet_models.dart';

/// ملف المستخدم (profiles)
class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.phone,
    this.shopId,
    this.customerBalance = 0,
    this.blockOrders = false,
    this.blockPhones = false,
    this.isBanned = false,
    this.permissions = const {},
    this.lastSeenAt,
    this.appVersion,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String fullName;
  final String? phone;
  final UserRole role;
  final bool isActive;
  final String? shopId;
  final double customerBalance;
  final bool blockOrders;
  final bool blockPhones;
  final bool isBanned;
  final Map<String, bool> permissions;
  final DateTime? lastSeenAt;
  final String? appVersion;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isAdmin => role.isAdmin;
  bool get isDistributor => role == UserRole.distributor;
  bool get isCustomer => role == UserRole.customer;
  bool get isPermanentlyBanned => isBanned || !isActive;
  bool get isOnline =>
      lastSeenAt != null &&
      DateTime.now().difference(lastSeenAt!).inMinutes < 4;

  /// التحقق من امتلاك صلاحية معينة (الأدمن يملك جميع الصلاحيات دائماً).
  bool hasPermission(DistributorPermission perm) {
    if (isAdmin) return true;
    if (!isDistributor || isPermanentlyBanned) return false;
    return permissions[perm.key] == true;
  }

  int get enabledPermissionsCount =>
      DistributorPermission.values.where((p) => permissions[p.key] == true).length;

  String get displayName => fullName.trim().isEmpty ? 'مستخدم' : fullName;

  factory Profile.fromJson(Map<String, dynamic> json) {
    final rawPerms = json['permissions'];
    final parsedPerms = <String, bool>{};
    if (rawPerms is Map) {
      rawPerms.forEach((k, v) {
        parsedPerms[k.toString()] = v == true || v.toString().toLowerCase() == 'true';
      });
    }
    return Profile(
      id: json['id'] as String,
      fullName: (json['full_name'] as String?) ?? '',
      phone: json['phone'] as String?,
      role: UserRole.fromDb(json['role'] as String?),
      isActive: (json['is_active'] as bool?) ?? true,
      shopId: json['shop_id'] as String?,
      customerBalance: Fmt.toDouble(json['customer_balance']) ?? 0,
      blockOrders: (json['block_orders'] as bool?) ?? false,
      blockPhones: (json['block_phones'] as bool?) ?? false,
      isBanned: (json['is_banned'] as bool?) ?? false,
      permissions: parsedPerms,
      lastSeenAt: Fmt.parse(json['last_seen_at']),
      appVersion: json['app_version'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }
}

/// سجل حركة رصيد المستخدم/العميل (customer_balance_logs)
class CustomerBalanceLog {
  const CustomerBalanceLog({
    required this.id,
    required this.userId,
    required this.amountDelta,
    required this.balanceAfter,
    required this.source,
    this.invoiceId,
    this.note,
    this.createdAt,
  });

  final String id;
  final String userId;
  final double amountDelta;
  final double balanceAfter;
  final String source;
  final String? invoiceId;
  final String? note;
  final DateTime? createdAt;

  factory CustomerBalanceLog.fromJson(Map<String, dynamic> json) =>
      CustomerBalanceLog(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        amountDelta: Fmt.toDouble(json['amount_delta']) ?? 0,
        balanceAfter: Fmt.toDouble(json['balance_after']) ?? 0,
        source: (json['source'] as String?) ?? 'manual',
        invoiceId: json['invoice_id'] as String?,
        note: json['note'] as String?,
        createdAt: Fmt.parse(json['created_at']),
      );
}

/// سياق المندوب الحالي (سيارة + إسناد + رحلة) — من get_my_context
class MyContext {
  const MyContext({this.profile, this.assignment, this.vehicle, this.route});

  final Profile? profile;
  final VehicleAssignment? assignment;
  final Vehicle? vehicle;
  final DistributionRoute? route;

  bool get hasVehicle => vehicle != null;
  bool get hasOpenRoute => route != null;

  factory MyContext.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;
    return MyContext(
      profile: map(json['profile']) == null
          ? null
          : Profile.fromJson(map(json['profile'])!),
      assignment: map(json['assignment']) == null
          ? null
          : VehicleAssignment.fromJson(map(json['assignment'])!),
      vehicle: map(json['vehicle']) == null
          ? null
          : Vehicle.fromJson(map(json['vehicle'])!),
      route: map(json['route']) == null
          ? null
          : DistributionRoute.fromJson(map(json['route'])!),
    );
  }
}

/// إحصائيات لوحة الإدارة — من admin_get_dashboard_stats
class DashboardStats {
  const DashboardStats(this._raw);

  final Map<String, dynamic> _raw;

  int _int(String key) => Fmt.toInt(_raw[key]) ?? 0;
  double _dbl(String key) => Fmt.toDouble(_raw[key]) ?? 0;

  int get activeVehicles => _int('active_vehicles');
  int get assignedVehicles => _int('assigned_vehicles');
  int get distributors => _int('distributors');
  int get openRoutes => _int('open_routes');
  int get draftInvoices => _int('draft_invoices');
  int get newInvoices => _int('new_invoices');
  int get unreviewedInvoices => _int('unreviewed_invoices');
  int get reviewedInvoices => _int('reviewed_invoices');
  int get products => _int('products');
  int get shops => _int('shops');
  int get lowStockProducts => _int('low_stock_products');
  int get unreadNotifications => _int('unread_notifications');
  double get todaySalesTotal => _dbl('today_sales_total');

  static const DashboardStats empty = DashboardStats(<String, dynamic>{});
}

/// حساب المحل (الديون) — من get_shop_account
class ShopAccount {
  const ShopAccount(this._raw);

  final Map<String, dynamic> _raw;

  double _dbl(String key) => Fmt.toDouble(_raw[key]) ?? 0;
  int _int(String key) => Fmt.toInt(_raw[key]) ?? 0;

  String? get shopId => _raw['shop_id'] as String?;
  String get shopName => (_raw['shop_name'] as String?) ?? '-';
  String? get debtNote => _raw['debt_note'] as String?;

  double get previousDebt => _dbl('previous_debt');
  double get invoicesTotal => _dbl('invoices_total');
  double get paidTotal => _dbl('paid_total');
  double get unpaidTotal => _dbl('unpaid_total');
  double get currentDebt => _dbl('current_debt');
  int get invoicesCount => _int('invoices_count');

  bool get hasDebt => currentDebt > 0;
}

/// إعدادات التحديث الداخلي للتطبيق (تُدار من الأدمن عبر app_settings)
class AppUpdateConfig {
  const AppUpdateConfig({
    this.version = '',
    this.minVersion = '',
    this.downloadUrl = '',
    this.notes = '',
    this.isActive = false,
  });

  final String version;
  final String minVersion;
  final String downloadUrl;
  final String notes;
  final bool isActive;

  bool get isConfigured =>
      isActive && version.trim().isNotEmpty && downloadUrl.trim().isNotEmpty;

  /// يقارن رقم الإصدار المخزّن (`1.0.2`) برقم الإصدار المثبّت (`1.0.0`).
  bool isNewerThan(String currentVersion) {
    if (!isConfigured) return false;
    return _compareVersions(version, currentVersion) > 0;
  }

  /// يعيد true إذا كان الإصدار المثبّت أقدم من الحد الأدنى المسموح (إيقاف الإصدارات القديمة).
  bool isForceUpdateRequired(String currentVersion) {
    if (minVersion.trim().isEmpty || downloadUrl.trim().isEmpty) return false;
    return _compareVersions(minVersion, currentVersion) > 0;
  }

  static int _compareVersions(String a, String b) {
    final aParts = _parseVersionParts(a);
    final bParts = _parseVersionParts(b);
    final maxLen = aParts.length > bParts.length
        ? aParts.length
        : bParts.length;
    for (var i = 0; i < maxLen; i++) {
      final av = i < aParts.length ? aParts[i] : 0;
      final bv = i < bParts.length ? bParts[i] : 0;
      if (av > bv) return 1;
      if (av < bv) return -1;
    }
    return 0;
  }

  static List<int> _parseVersionParts(String v) {
    final clean = v.split('+').first.trim();
    return clean
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  factory AppUpdateConfig.fromJson(Map<String, dynamic> json) =>
      AppUpdateConfig(
        version: (json['version'] as String?) ?? '',
        minVersion: (json['min_version'] as String?) ?? '',
        downloadUrl: (json['download_url'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
        isActive: (json['is_active'] as bool?) ?? false,
      );

  Map<String, dynamic> toJson() => {
    'version': version.trim(),
    'min_version': minVersion.trim(),
    'download_url': downloadUrl.trim(),
    'notes': notes.trim(),
    'is_active': isActive,
  };
}

/// إعدادات إظهار وإخفاء صفحات العميل (أكسسوارات، جوالات، اكسسوارات الهواتف، منتجات أخرى)
class CustomerPagesConfig {
  const CustomerPagesConfig({
    this.showAccessories = true,
    this.showPhones = true,
    this.showAllProducts = true,
    this.showOtherProducts = true,
  });

  final bool showAccessories;
  final bool showPhones;
  final bool showAllProducts;
  final bool showOtherProducts;

  bool get hasAnyVisible =>
      showAccessories || showPhones || showAllProducts || showOtherProducts;

  CustomerPagesConfig copyWith({
    bool? showAccessories,
    bool? showPhones,
    bool? showAllProducts,
    bool? showOtherProducts,
  }) => CustomerPagesConfig(
    showAccessories: showAccessories ?? this.showAccessories,
    showPhones: showPhones ?? this.showPhones,
    showAllProducts: showAllProducts ?? this.showAllProducts,
    showOtherProducts: showOtherProducts ?? this.showOtherProducts,
  );

  factory CustomerPagesConfig.fromJson(Map<String, dynamic> json) =>
      CustomerPagesConfig(
        showAccessories: (json['show_accessories'] as bool?) ?? true,
        showPhones: (json['show_phones'] as bool?) ?? true,
        showAllProducts: (json['show_all_products'] as bool?) ?? true,
        showOtherProducts: (json['show_other_products'] as bool?) ?? true,
      );

  Map<String, dynamic> toJson() => {
    'show_accessories': showAccessories,
    'show_phones': showPhones,
    'show_all_products': showAllProducts,
    'show_other_products': showOtherProducts,
  };
}
