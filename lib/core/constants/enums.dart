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

/// نوع الحسم العام المخصص للمحل.
enum ShopDiscountType {
  none('none', 'بدون حسم'),
  percent('percent', 'نسبة مئوية (%)'),
  fixed('fixed', 'مبلغ ثابت (\$)');

  const ShopDiscountType(this.db, this.label);
  final String db;
  final String label;

  static ShopDiscountType fromDb(String? value) =>
      ShopDiscountType.values.firstWhere(
        (e) => e.db == value,
        orElse: () => ShopDiscountType.none,
      );
}

/// نوع الحسم في عروض الكمية أو أسعار المحل المخصصة للمنتجات.
enum OfferDiscountType {
  fixedPrice('fixed_price', 'سعر جديد للقطعة (\$)'),
  percent('percent', 'نسبة حسم (%)'),
  fixedAmount('fixed_amount', 'مبلغ حسم للقطعة (\$)');

  const OfferDiscountType(this.db, this.label);
  final String db;
  final String label;

  static OfferDiscountType fromDb(String? value) =>
      OfferDiscountType.values.firstWhere(
        (e) => e.db == value,
        orElse: () => OfferDiscountType.fixedPrice,
      );
}

/// نوع الحسم في عروض إجمالي الفاتورة.
enum InvoiceOfferDiscountType {
  fixedAmount('fixed_amount', 'مبلغ ثابت (\$)'),
  percent('percent', 'نسبة مئوية (%)');

  const InvoiceOfferDiscountType(this.db, this.label);
  final String db;
  final String label;

  static InvoiceOfferDiscountType fromDb(String? value) =>
      InvoiceOfferDiscountType.values.firstWhere(
        (e) => e.db == value,
        orElse: () => InvoiceOfferDiscountType.fixedAmount,
      );
}

/// مراحل تتبع الفاتورة والطلب للعميل.
enum OrderTrackingStage {
  received('received', 'تم استلام الطلب', 'تم استلام طلبك بنجاح وبانتظار المراجعة'),
  confirmed('confirmed', 'تم التأكيد', 'تمت الموافقة على الطلب واعتماد الفاتورة'),
  preparing('preparing', 'قيد التجهيز', 'جارٍ تحضير وتغليف البضاعة في المستودع'),
  outForDelivery(
    'out_for_delivery',
    'في الطريق للتوصيل',
    'خرجت الفاتورة مع المندوب في طريقها إليك',
  ),
  delivered('delivered', 'تم التسليم', 'تم تسليم الفاتورة للمحل بنجاح'),
  cancelled('cancelled', 'ملغاة / مرفوضة', 'تم إلغاء الطلب أو رفض الفاتورة');

  const OrderTrackingStage(this.db, this.label, this.description);
  final String db;
  final String label;
  final String description;

  bool get isCancelled => this == OrderTrackingStage.cancelled;
  bool get isDelivered => this == OrderTrackingStage.delivered;

  /// المراحل الخمس التصاعدية بدون حالة الإلغاء.
  static const List<OrderTrackingStage> activeSteps = [
    OrderTrackingStage.received,
    OrderTrackingStage.confirmed,
    OrderTrackingStage.preparing,
    OrderTrackingStage.outForDelivery,
    OrderTrackingStage.delivered,
  ];

  int get stepIndex => activeSteps.indexOf(this);

  OrderTrackingStage? get nextStep {
    final idx = stepIndex;
    if (idx < 0 || idx >= activeSteps.length - 1) return null;
    return activeSteps[idx + 1];
  }

  static OrderTrackingStage fromDb(String? value) =>
      OrderTrackingStage.values.firstWhere(
        (e) => e.db == value,
        orElse: () => OrderTrackingStage.received,
      );
}

/// نوع الرسالة داخل الشات.
enum ChatMessageType {
  text('text', 'نص'),
  image('image', 'صورة'),
  invoice('invoice', 'فاتورة'),
  invoiceRequest('invoice_request', 'طلب فاتورة'),
  system('system', 'تنبيه نظام');

  const ChatMessageType(this.db, this.label);
  final String db;
  final String label;

  static ChatMessageType fromDb(String? value) =>
      ChatMessageType.values.firstWhere(
        (e) => e.db == value,
        orElse: () => ChatMessageType.text,
      );
}

/// نوع صفحة العميل الديناميكية.
enum CustomerPageType {
  custom('custom', 'صفحة منتجات مخصصة'),
  stock('stock', 'المتوفر في المخزون/السيارة'),
  phones('phones', 'نشرة أسعار الجوالات');

  const CustomerPageType(this.db, this.label);
  final String db;
  final String label;

  static CustomerPageType fromDb(String? value) =>
      CustomerPageType.values.firstWhere(
        (e) => e.db == value,
        orElse: () => CustomerPageType.custom,
      );
}

/// نوع الفاتورة أو طلب الفاتورة (إكسسوارات أو جوالات).
enum InvoiceType {
  accessories('accessories', 'إكسسوارات'),
  phones('phones', 'جوالات');

  const InvoiceType(this.db, this.label);
  final String db;
  final String label;

  bool get isPhones => this == InvoiceType.phones;
  bool get isAccessories => this == InvoiceType.accessories;

  static InvoiceType fromDb(String? value) =>
      value?.trim().toLowerCase() == 'phones'
          ? InvoiceType.phones
          : InvoiceType.accessories;
}

/// تصنيف منشور الإدارة في صفحة الأخبار والمنشورات.
enum AdminPostCategory {
  announcement('announcement', 'إعلان إداري'),
  offer('offer', 'عرض خاص'),
  newArrival('new_arrival', 'وصول بضاعة جديدة'),
  priceUpdate('price_update', 'تحديث أسعار');

  const AdminPostCategory(this.db, this.label);
  final String db;
  final String label;

  static AdminPostCategory fromDb(String? value) =>
      AdminPostCategory.values.firstWhere(
        (e) => e.db == value,
        orElse: () => AdminPostCategory.announcement,
      );
}

/// الصلاحيات المرنة القابلة للتخصيص لكل مندوب من قِبل الإدارة.
enum DistributorPermission {
  canViewProducts(
    'can_view_products',
    'استعراض المنتجات والأسعار',
    'فتح قائمة المنتجات والاطلاع على الأسعار والتصنيفات',
  ),
  canViewPhones(
    'can_view_phones',
    'استعراض نشرة الجوالات',
    'الاطلاع على أسعار ومواصفات الجوالات النشطة',
  ),
  canViewCentralStock(
    'can_view_central_stock',
    'الاطلاع على المخزن العام',
    'معاينة الكميات المتوفرة في المستودع الرئيسي',
  ),
  canViewStockMovements(
    'can_view_stock_movements',
    'سجل حركات المخزون',
    'مشاهدة حركات الإدخال والإخراج والتسويات',
  ),
  canViewOffers(
    'can_view_offers',
    'الاطلاع على العروض والتخفيضات',
    'مشاهدة عروض الصور وعروض الكميات وعروض الفاتورة',
  ),
  canManageShopDebt(
    'can_manage_shop_debt',
    'تعديل الديون السابقة للمحلات',
    'تعديل الدين السابق وملاحظة الدين لملف المحل',
  ),
  canManageDiscounts(
    'can_manage_discounts',
    'إدارة حسومات المحلات',
    'تعديل حسم المحل العام وأسعار المنتجات المخصصة',
  ),
  canMergeInvoices(
    'can_merge_invoices',
    'دمج فاتورتين لنفس المحل',
    'دمج فاتورتين متوافقتين للمحل نفسه في فاتورة واحدة',
  ),
  canCancelApprovedInvoices(
    'can_cancel_approved_invoices',
    'إلغاء الفواتير المعتمدة (مرتجع)',
    'إلغاء فاتورة معتمدة وإرجاع بضاعتها للمخزون',
  ),
  canViewAllChats(
    'can_view_all_chats',
    'الوصول لكل محادثات العملاء',
    'مشاهدة والرد على جميع محادثات العملاء وبدء محادثة جديدة',
  );

  const DistributorPermission(this.key, this.title, this.description);
  final String key;
  final String title;
  final String description;
}
