/// الأنواع والحالات المستخدمة في قاعدة البيانات (قيم مطابقة تماماً).
library;

enum UserRole {
  admin('admin', 'إدارة'),
  distributor('distributor', 'مندوب'),
  customer('customer', 'عميل');

  const UserRole(this.db, this.label);
  final String db;
  final String label;

  bool get isAdmin => this == UserRole.admin;
  bool get isDistributor => this == UserRole.distributor;
  bool get isCustomer => this == UserRole.customer;

  static UserRole fromDb(String? value) => UserRole.values.firstWhere(
        (e) => e.db == value,
        orElse: () => UserRole.distributor,
      );
}

enum InvoiceRequestStatus {
  pending('pending', 'قيد الانتظار'),
  accepted('accepted', 'مقبول'),
  rejected('rejected', 'مرفوض'),
  converted('converted', 'تم إنشاء الفاتورة');

  const InvoiceRequestStatus(this.db, this.label);
  final String db;
  final String label;

  static InvoiceRequestStatus fromDb(String? value) =>
      InvoiceRequestStatus.values.firstWhere(
        (e) => e.db == value,
        orElse: () => InvoiceRequestStatus.pending,
      );
}

enum AssignmentStatus {
  active('active', 'نشط'),
  ended('ended', 'منتهٍ');

  const AssignmentStatus(this.db, this.label);
  final String db;
  final String label;

  static AssignmentStatus fromDb(String? value) => AssignmentStatus.values
      .firstWhere((e) => e.db == value, orElse: () => AssignmentStatus.ended);
}

enum RouteStatus {
  open('open', 'مفتوحة'),
  closed('closed', 'مغلقة');

  const RouteStatus(this.db, this.label);
  final String db;
  final String label;

  bool get isOpen => this == RouteStatus.open;

  static RouteStatus fromDb(String? value) => RouteStatus.values
      .firstWhere((e) => e.db == value, orElse: () => RouteStatus.closed);
}

enum InvoiceStatus {
  draft('draft', 'مسودة'),
  approved('approved', 'معتمدة'),
  printed('printed', 'مطبوعة'),
  sentToAdmin('sent_to_admin', 'مرسلة للإدارة'),
  reviewed('reviewed', 'تمت المراجعة'),
  cancelled('cancelled', 'ملغاة'),
  partiallyReturned('partially_returned', 'مرتجع جزئي');

  const InvoiceStatus(this.db, this.label);
  final String db;
  final String label;

  bool get isDraft => this == InvoiceStatus.draft;
  bool get isCancelled => this == InvoiceStatus.cancelled;
  bool get isReviewed => this == InvoiceStatus.reviewed;
  bool get isSentToAdmin => this == InvoiceStatus.sentToAdmin;

  /// لم يتم إرسالها للإدارة بعد (مسودة، معتمدة، أو مطبوعة)
  bool get isNotSentToAdmin => const {
        InvoiceStatus.draft,
        InvoiceStatus.approved,
        InvoiceStatus.printed,
      }.contains(this);

  /// وصف حالة الفاتورة بالنسبة للإدارة
  String get cardLabel => switch (this) {
        InvoiceStatus.reviewed => 'تمت المراجعة',
        InvoiceStatus.sentToAdmin => 'مرسلة للإدارة',
        InvoiceStatus.draft => 'مسودة (لم تُرسل)',
        InvoiceStatus.approved => 'معتمدة (لم تُرسل)',
        InvoiceStatus.printed => 'مطبوعة (لم تُرسل)',
        InvoiceStatus.cancelled => 'ملغاة',
        InvoiceStatus.partiallyReturned => 'مرتجع جزئي',
      };
  bool get isApprovedLike => const {
        InvoiceStatus.approved,
        InvoiceStatus.printed,
        InvoiceStatus.sentToAdmin,
        InvoiceStatus.reviewed,
        InvoiceStatus.partiallyReturned,
      }.contains(this);
  bool get needsReview => const {
        InvoiceStatus.approved,
        InvoiceStatus.printed,
        InvoiceStatus.sentToAdmin,
      }.contains(this);

  /// الفاتورة قابلة للتعديل للمندوب (ما عدا الملغاة والمرتجعة جزئياً).
  bool get isEditable =>
      this != InvoiceStatus.cancelled && this != InvoiceStatus.partiallyReturned;

  /// الفاتورة قابلة للتعديل للإدارة قبل أو بعد قبولها/اعتمادها (ما عدا الملغاة والمرتجعة جزئياً).
  bool get isAdminEditable =>
      this != InvoiceStatus.cancelled && this != InvoiceStatus.partiallyReturned;

  static InvoiceStatus fromDb(String? value) => InvoiceStatus.values
      .firstWhere((e) => e.db == value, orElse: () => InvoiceStatus.draft);

  static InvoiceStatus? tryFromDb(String? value) {
    for (final e in InvoiceStatus.values) {
      if (e.db == value) return e;
    }
    return null;
  }
}

enum PaymentStatus {
  unpaid('unpaid', 'غير مدفوعة'),
  partial('partial', 'مدفوعة جزئياً'),
  paid('paid', 'مدفوعة');

  const PaymentStatus(this.db, this.label);
  final String db;
  final String label;

  static PaymentStatus fromDb(String? value) => PaymentStatus.values
      .firstWhere((e) => e.db == value, orElse: () => PaymentStatus.unpaid);

  static String labelOf(String? db) => PaymentStatus.fromDb(db).label;
}

enum MovementType {
  centralReceipt('central_receipt', 'استلام للمخزن العام'),
  adjustment('adjustment', 'تسوية مخزن عام'),
  loadToVehicle('load_to_vehicle', 'تحميل إلى سيارة'),
  sale('sale', 'بيع'),
  returnToStock('return', 'إرجاع'),
  vehicleAdjustment('vehicle_adjustment', 'تسوية مخزون سيارة');

  const MovementType(this.db, this.label);
  final String db;
  final String label;

  bool get isInbound => quantitySign > 0;

  int get quantitySign => switch (this) {
        MovementType.centralReceipt => 1,
        MovementType.returnToStock => 1,
        MovementType.adjustment => 0, // يحددها الرقم نفسه
        _ => -1,
      };

  static MovementType fromDb(String? value) => MovementType.values
      .firstWhere((e) => e.db == value,
          orElse: () => MovementType.adjustment);

  static String labelOf(String? db) => MovementType.fromDb(db).label;
}

/// العملة المستخدمة في العرض أو الفاتورة (دولار أو ليرة سورية).
enum AppCurrency {
  usd('USD', r'$', 'دولار'),
  syp('SYP', 'ل.س', 'سوري');

  const AppCurrency(this.code, this.symbol, this.label);
  final String code;
  final String symbol;
  final String label;

  bool get isUsd => this == AppCurrency.usd;
  bool get isSyp => this == AppCurrency.syp;

  static AppCurrency fromDb(String? value) {
    if (value?.trim().toUpperCase() == 'SYP') return AppCurrency.syp;
    return AppCurrency.usd;
  }
}
