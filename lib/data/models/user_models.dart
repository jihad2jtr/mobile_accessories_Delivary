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
    this.lastSeenAt,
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
  final DateTime? lastSeenAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isAdmin => role.isAdmin;
  bool get isDistributor => role == UserRole.distributor;
  bool get isCustomer => role == UserRole.customer;

  String get displayName => fullName.trim().isEmpty ? 'مستخدم' : fullName;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        fullName: (json['full_name'] as String?) ?? '',
        phone: json['phone'] as String?,
        role: UserRole.fromDb(json['role'] as String?),
        isActive: (json['is_active'] as bool?) ?? true,
        shopId: json['shop_id'] as String?,
        customerBalance: Fmt.toDouble(json['customer_balance']) ?? 0,
        lastSeenAt: Fmt.parse(json['last_seen_at']),
        createdAt: Fmt.parse(json['created_at']),
        updatedAt: Fmt.parse(json['updated_at']),
      );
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
  const MyContext({
    this.profile,
    this.assignment,
    this.vehicle,
    this.route,
  });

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
