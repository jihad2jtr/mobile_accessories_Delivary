import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';
import 'catalog_models.dart';
import 'fleet_models.dart';
import 'user_models.dart';

/// محل
class Shop {
  const Shop({
    required this.id,
    required this.name,
    required this.previousDebt,
    this.contactName,
    this.phone,
    this.address,
    this.area,
    this.latitude,
    this.longitude,
    this.lineId,
    this.lineName,
    this.discountType = ShopDiscountType.none,
    this.discountValue = 0,
    this.discountNote,
    this.debtNote,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? contactName;
  final String? phone;
  final String? address;
  final String? area;
  final double? latitude;
  final double? longitude;
  final String? lineId;
  final String? lineName;
  final ShopDiscountType discountType;
  final double discountValue;
  final String? discountNote;
  final double previousDebt;
  final String? debtNote;
  final String? notes;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasLocation => latitude != null && longitude != null;
  bool get hasCustomDiscount =>
      discountType != ShopDiscountType.none && discountValue > 0;

  String get discountLabel {
    if (!hasCustomDiscount) return 'بدون حسم';
    return switch (discountType) {
      ShopDiscountType.percent => 'حسم ${Fmt.formatClean(discountValue)}%',
      ShopDiscountType.fixed =>
        'حسم ${Fmt.moneyWithCurrency(discountValue)} على الفاتورة',
      ShopDiscountType.none => 'بدون حسم',
    };
  }

  double computeGeneralDiscount(double amount) {
    if (!hasCustomDiscount || amount <= 0) return 0;
    final raw = switch (discountType) {
      ShopDiscountType.percent => amount * (discountValue.clamp(0, 100) / 100),
      ShopDiscountType.fixed => discountValue,
      ShopDiscountType.none => 0.0,
    };
    return double.parse(raw.clamp(0, amount).toStringAsFixed(2));
  }

  factory Shop.fromJson(Map<String, dynamic> json) {
    final line = json['distribution_lines'];
    final lineMap =
        line is Map ? Map<String, dynamic>.from(line) : <String, dynamic>{};
    return Shop(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? '-',
      contactName: json['contact_name'] as String?,
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      area: json['area'] as String?,
      latitude: Fmt.toDouble(json['latitude']),
      longitude: Fmt.toDouble(json['longitude']),
      lineId: json['line_id'] as String?,
      lineName: lineMap['name'] as String?,
      discountType: ShopDiscountType.fromDb(json['discount_type'] as String?),
      discountValue: Fmt.toDouble(json['discount_value']) ?? 0,
      discountNote: json['discount_note'] as String?,
      previousDebt: Fmt.toDouble(json['previous_debt']) ?? 0,
      debtNote: json['debt_note'] as String?,
      notes: json['notes'] as String?,
      createdBy: json['created_by'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toInsert(String ownerId) => {
        'name': name,
        'contact_name':
            (contactName?.trim().isEmpty ?? true) ? null : contactName!.trim(),
        'phone': (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
        'address': (address?.trim().isEmpty ?? true) ? null : address!.trim(),
        'area': (area?.trim().isEmpty ?? true) ? null : area!.trim(),
        'latitude': latitude,
        'longitude': longitude,
        'line_id': lineId,
        'previous_debt': previousDebt,
        'debt_note': debtNote,
        'notes': notes,
        'created_by': ownerId,
      };
}

/// صنف فاتورة
class InvoiceItem {
  const InvoiceItem({
    required this.id,
    required this.invoiceId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.productId,
    this.phoneId,
    this.sku,
  });

  final String id;
  final String invoiceId;
  final String? productId;
  final String? phoneId;
  final String productName;
  final String? sku;
  final int quantity;
  final double unitPrice;
  final double lineTotal;

  bool get isPhoneItem => phoneId != null && phoneId!.isNotEmpty;

  factory InvoiceItem.fromJson(Map<String, dynamic> json) => InvoiceItem(
        id: json['id'] as String,
        invoiceId: json['invoice_id'] as String,
        productId: json['product_id'] as String?,
        phoneId: json['phone_id'] as String?,
        productName: (json['product_name'] as String?) ?? '-',
        sku: json['sku'] as String?,
        quantity: Fmt.toInt(json['quantity']) ?? 0,
        unitPrice: Fmt.toDouble(json['unit_price']) ?? 0,
        lineTotal: Fmt.toDouble(json['line_total']) ?? 0,
      );
}

/// فاتورة
class Invoice {
  const Invoice({
    required this.id,
    required this.distributorId,
    required this.shopId,
    required this.status,
    required this.subtotal,
    required this.discount,
    required this.total,
    required this.paymentStatus,
    required this.paidAmount,
    required this.remainingAmount,
    this.invoiceNumber,
    this.invoiceType = InvoiceType.accessories,
    this.mergedIntoInvoiceId,
    this.routeId,
    this.vehicleId,
    this.notes,
    this.adminNote,
    this.reviewNote,
    this.currency = AppCurrency.usd,
    this.exchangeRate,
    this.trackingStage = OrderTrackingStage.confirmed,
    this.trackingUpdatedAt,
    this.approvedAt,
    this.printedAt,
    this.printCount = 0,
    this.lastPrintError,
    this.reviewedAt,
    this.cancelledAt,
    this.cancelledBy,
    this.cancelledByName,
    this.cancelReason,
    this.createdAt,
    this.updatedAt,
    this.shopName,
    this.distributorName,
    this.vehicleName,
    this.vehiclePlate,
    this.routeName,
    this.items = const [],
  });

  final String id;
  final int? invoiceNumber;
  final InvoiceType invoiceType;
  final String? mergedIntoInvoiceId;
  final String? routeId;
  final String? vehicleId;
  final String distributorId;
  final String shopId;
  final InvoiceStatus status;
  final double subtotal;
  final double discount;
  final double total;
  final PaymentStatus paymentStatus;
  final double paidAmount;
  final double remainingAmount;
  final String? notes;
  final String? adminNote;
  final String? reviewNote;
  final AppCurrency currency;
  final double? exchangeRate;
  final OrderTrackingStage trackingStage;
  final DateTime? trackingUpdatedAt;
  final DateTime? approvedAt;
  final DateTime? printedAt;
  final int printCount;
  final String? lastPrintError;
  final DateTime? reviewedAt;
  final DateTime? cancelledAt;
  final String? cancelledBy;
  final String? cancelledByName;
  final String? cancelReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // حقول مُدمَجة (اختيارية)
  final String? shopName;
  final String? distributorName;
  final String? vehicleName;
  final String? vehiclePlate;
  final String? routeName;
  final List<InvoiceItem> items;

  bool get isPhonesInvoice => invoiceType.isPhones;
  bool get isMerged =>
      mergedIntoInvoiceId != null && mergedIntoInvoiceId!.isNotEmpty;
  bool get isDraft => status.isDraft;
  bool get isCancelled => status.isCancelled;
  bool get canEdit => status.isEditable;
  bool canEditFor({required bool isAdmin}) => isAdmin
      ? status.isAdminEditable
      : (status.isEditable && (isDraft || vehicleId != null));
  bool get canApprove => status.isDraft;
  bool get canPrint => status.isApprovedLike;

  String get numberLabel =>
      invoiceNumber == null ? '—' : '#$invoiceNumber';

  /// سعر الصرف المعتمد للفاتورة (المحفوظ عليها أولاً، وإلا السعر الحالي).
  double? effectiveRate(double? currentRate) =>
      (exchangeRate != null && exchangeRate! > 0) ? exchangeRate : currentRate;

  Invoice copyWith({
    List<InvoiceItem>? items,
    AppCurrency? currency,
    double? exchangeRate,
    InvoiceType? invoiceType,
  }) => Invoice(
        id: id,
        invoiceNumber: invoiceNumber,
        invoiceType: invoiceType ?? this.invoiceType,
        mergedIntoInvoiceId: mergedIntoInvoiceId,
        routeId: routeId,
        vehicleId: vehicleId,
        distributorId: distributorId,
        shopId: shopId,
        status: status,
        subtotal: subtotal,
        discount: discount,
        total: total,
        paymentStatus: paymentStatus,
        paidAmount: paidAmount,
        remainingAmount: remainingAmount,
        notes: notes,
        adminNote: adminNote,
        reviewNote: reviewNote,
        currency: currency ?? this.currency,
        exchangeRate: exchangeRate ?? this.exchangeRate,
        trackingStage: trackingStage,
        trackingUpdatedAt: trackingUpdatedAt,
        approvedAt: approvedAt,
        printedAt: printedAt,
        printCount: printCount,
        lastPrintError: lastPrintError,
        reviewedAt: reviewedAt,
        cancelledAt: cancelledAt,
        cancelledBy: cancelledBy,
        cancelledByName: cancelledByName,
        cancelReason: cancelReason,
        createdAt: createdAt,
        updatedAt: updatedAt,
        shopName: shopName,
        distributorName: distributorName,
        vehicleName: vehicleName,
        vehiclePlate: vehiclePlate,
        routeName: routeName,
        items: items ?? this.items,
      );

  factory Invoice.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final shop = map(json['shops']);
    final profile = map(json['profiles']);
    final cancelledByProfile = map(json['cancelled_by_profile']);
    final vehicle = map(json['vehicles']);
    final route = map(json['routes']);

    final rawItems = json['invoice_items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => InvoiceItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <InvoiceItem>[];

    return Invoice(
      id: json['id'] as String,
      invoiceNumber: Fmt.toInt(json['invoice_number']),
      invoiceType: InvoiceType.fromDb(json['invoice_type'] as String?),
      mergedIntoInvoiceId: json['merged_into_invoice_id'] as String?,
      routeId: json['route_id'] as String?,
      vehicleId: json['vehicle_id'] as String?,
      distributorId: (json['distributor_id'] as String?) ?? '',
      shopId: (json['shop_id'] as String?) ?? '',
      status: InvoiceStatus.fromDb(json['status'] as String?),
      subtotal: Fmt.toDouble(json['subtotal']) ?? 0,
      discount: Fmt.toDouble(json['discount']) ?? 0,
      total: Fmt.toDouble(json['total']) ?? 0,
      paymentStatus: PaymentStatus.fromDb(json['payment_status'] as String?),
      paidAmount: Fmt.toDouble(json['paid_amount']) ?? 0,
      remainingAmount: Fmt.toDouble(json['remaining_amount']) ?? 0,
      notes: json['notes'] as String?,
      adminNote: json['admin_note'] as String?,
      reviewNote: json['review_note'] as String?,
      currency: AppCurrency.fromDb(json['currency'] as String?),
      exchangeRate: Fmt.toDouble(json['exchange_rate']),
      trackingStage: json['tracking_stage'] != null
          ? OrderTrackingStage.fromDb(json['tracking_stage'] as String?)
          : (InvoiceStatus.fromDb(json['status'] as String?).isCancelled
              ? OrderTrackingStage.cancelled
              : OrderTrackingStage.confirmed),
      trackingUpdatedAt: Fmt.parse(json['tracking_updated_at']),
      approvedAt: Fmt.parse(json['approved_at']),
      printedAt: Fmt.parse(json['printed_at']),
      printCount: Fmt.toInt(json['print_count']) ?? 0,
      lastPrintError: json['last_print_error'] as String?,
      reviewedAt: Fmt.parse(json['reviewed_at']),
      cancelledAt: Fmt.parse(json['cancelled_at']),
      cancelledBy: json['cancelled_by'] as String?,
      cancelledByName: cancelledByProfile?['full_name'] as String?,
      cancelReason: json['cancel_reason'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
      shopName: shop?['name'] as String?,
      distributorName: profile?['full_name'] as String?,
      vehicleName: vehicle?['name'] as String?,
      vehiclePlate: vehicle?['plate_number'] as String?,
      routeName: route?['name'] as String?,
      items: items,
    );
  }
}

/// إشعار
class AppNotification {
  const AppNotification({
    required this.id,
    required this.targetRole,
    required this.type,
    required this.title,
    required this.isRead,
    this.recipientId,
    this.body,
    this.imageUrl,
    this.data = const {},
    this.createdAt,
  });

  final int id;
  final String targetRole;
  final String type;
  final String title;
  final String? body;
  final String? imageUrl;
  final Map<String, dynamic> data;
  final String? recipientId;
  final bool isRead;
  final DateTime? createdAt;

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final dataMap = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : <String, dynamic>{};
    final img = (json['image_url'] as String?) ??
        (dataMap['image_url'] as String?);
    return AppNotification(
      id: Fmt.toInt(json['id']) ?? 0,
      targetRole: (json['target_role'] as String?) ?? 'admin',
      type: (json['type'] as String?) ?? 'info',
      title: (json['title'] as String?) ?? '',
      body: json['body'] as String?,
      imageUrl: (img?.trim().isEmpty ?? true) ? null : img!.trim(),
      data: dataMap,
      recipientId: json['recipient_id'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// صنف في طلب فاتورة من العميل
class InvoiceRequestItem {
  const InvoiceRequestItem({
    required this.id,
    required this.requestId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.productId,
    this.phoneId,
  });

  final String id;
  final String requestId;
  final String? productId;
  final String? phoneId;
  final String productName;
  final int quantity;
  final double unitPrice;

  bool get isPhoneItem => phoneId != null && phoneId!.isNotEmpty;
  double get lineTotal => quantity * unitPrice;

  factory InvoiceRequestItem.fromJson(Map<String, dynamic> json) =>
      InvoiceRequestItem(
        id: json['id'] as String,
        requestId: json['request_id'] as String,
        productId: json['product_id'] as String?,
        phoneId: json['phone_id'] as String?,
        productName: (json['product_name'] as String?) ?? '-',
        quantity: Fmt.toInt(json['quantity']) ?? 1,
        unitPrice: Fmt.toDouble(json['unit_price']) ?? 0,
      );
}

/// طلب إنشاء فاتورة من العميل للموزع
class InvoiceRequest {
  const InvoiceRequest({
    required this.id,
    required this.shopId,
    required this.customerId,
    required this.status,
    this.invoiceType = InvoiceType.accessories,
    this.lineId,
    this.vehicleId,
    this.distributorId,
    this.notes,
    this.invoiceId,
    this.discountAmount = 0,
    this.discountSummary,
    this.trackingStage = OrderTrackingStage.received,
    this.trackingUpdatedAt,
    this.createdAt,
    this.shopName,
    this.lineName,
    this.customerName,
    this.items = const [],
  });

  final String id;
  final String shopId;
  final String customerId;
  final InvoiceRequestStatus status;
  final InvoiceType invoiceType;
  final String? lineId;
  final String? vehicleId;
  final String? distributorId;
  final String? notes;
  final String? invoiceId;
  final double discountAmount;
  final String? discountSummary;
  final OrderTrackingStage trackingStage;
  final DateTime? trackingUpdatedAt;
  final DateTime? createdAt;
  final String? shopName;
  final String? lineName;
  final String? customerName;
  final List<InvoiceRequestItem> items;

  bool get isPhonesRequest => invoiceType.isPhones;

  double get estimatedTotal =>
      items.fold<double>(0, (sum, item) => sum + item.lineTotal);

  double get netEstimatedTotal =>
      (estimatedTotal - discountAmount).clamp(0, double.infinity);

  factory InvoiceRequest.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final shop = map(json['shops']);
    final line = map(json['distribution_lines']);
    final cust = map(json['profiles']);
    final rawItems = json['invoice_request_items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) =>
                InvoiceRequestItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <InvoiceRequestItem>[];

    return InvoiceRequest(
      id: json['id'] as String,
      shopId: json['shop_id'] as String,
      customerId: json['customer_id'] as String,
      status: InvoiceRequestStatus.fromDb(json['status'] as String?),
      invoiceType: InvoiceType.fromDb(json['invoice_type'] as String?),
      lineId: json['line_id'] as String?,
      vehicleId: json['vehicle_id'] as String?,
      distributorId: json['distributor_id'] as String?,
      notes: json['notes'] as String?,
      invoiceId: json['invoice_id'] as String?,
      discountAmount: Fmt.toDouble(json['discount_amount']) ?? 0,
      discountSummary: json['discount_summary'] as String?,
      trackingStage: json['tracking_stage'] != null
          ? OrderTrackingStage.fromDb(json['tracking_stage'] as String?)
          : switch (InvoiceRequestStatus.fromDb(json['status'] as String?)) {
              InvoiceRequestStatus.rejected => OrderTrackingStage.cancelled,
              InvoiceRequestStatus.converted => OrderTrackingStage.confirmed,
              InvoiceRequestStatus.accepted => OrderTrackingStage.confirmed,
              InvoiceRequestStatus.pending => OrderTrackingStage.received,
            },
      trackingUpdatedAt: Fmt.parse(json['tracking_updated_at']),
      createdAt: Fmt.parse(json['created_at']),
      shopName: shop?['name'] as String?,
      lineName: line?['name'] as String?,
      customerName: cust?['full_name'] as String?,
      items: items,
    );
  }
}

/// سياق العميل الحالي: محله + الخط + السيارة + المندوب + مخزون السيارة
class CustomerLineContext {
  const CustomerLineContext({
    this.profile,
    this.shop,
    this.line,
    this.vehicle,
    this.distributor,
    this.stock = const [],
    this.manualBalance = 0,
    this.invoicesDebt = 0,
    this.netBalance = 0,
  });

  final Profile? profile;
  final Shop? shop;
  final DistributionLine? line;
  final Vehicle? vehicle;
  final Profile? distributor;
  final List<VehicleStockRow> stock;
  final double manualBalance;
  final double invoicesDebt;
  final double netBalance;

  bool get hasShop => shop != null;
  bool get hasLine => line != null;
  bool get isLineActive => line?.isActive == true && vehicle != null;

  factory CustomerLineContext.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? map(Object? v) =>
        v is Map ? Map<String, dynamic>.from(v) : null;

    final rawStock = json['stock'];
    final stock = rawStock is List
        ? rawStock
            .whereType<Map>()
            .map((e) => VehicleStockRow.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : <VehicleStockRow>[];

    final manual = Fmt.toDouble(json['manual_balance']) ?? 0;
    final debt = Fmt.toDouble(json['invoices_debt']) ?? 0;
    final net = Fmt.toDouble(json['net_balance']) ?? (manual - debt);

    return CustomerLineContext(
      profile: map(json['profile']) == null
          ? null
          : Profile.fromJson(map(json['profile'])!),
      shop: map(json['shop']) == null ? null : Shop.fromJson(map(json['shop'])!),
      line: map(json['line']) == null
          ? null
          : DistributionLine.fromJson(map(json['line'])!),
      vehicle: map(json['vehicle']) == null
          ? null
          : Vehicle.fromJson(map(json['vehicle'])!),
      distributor: map(json['distributor']) == null
          ? null
          : Profile.fromJson(map(json['distributor'])!),
      stock: stock,
      manualBalance: manual,
      invoicesDebt: debt,
      netBalance: net,
    );
  }
}

/// حدث في سجل تتبع الفاتورة أو الطلب
class InvoiceTrackingEvent {
  const InvoiceTrackingEvent({
    required this.id,
    required this.shopId,
    required this.stage,
    this.requestId,
    this.invoiceId,
    this.note,
    this.updatedBy,
    this.updatedByName,
    this.createdAt,
  });

  final String id;
  final String? requestId;
  final String? invoiceId;
  final String shopId;
  final OrderTrackingStage stage;
  final String? note;
  final String? updatedBy;
  final String? updatedByName;
  final DateTime? createdAt;

  factory InvoiceTrackingEvent.fromJson(Map<String, dynamic> json) =>
      InvoiceTrackingEvent(
        id: json['id'] as String,
        requestId: json['request_id'] as String?,
        invoiceId: json['invoice_id'] as String?,
        shopId: (json['shop_id'] as String?) ?? '',
        stage: OrderTrackingStage.fromDb(json['stage'] as String?),
        note: json['note'] as String?,
        updatedBy: json['updated_by'] as String?,
        updatedByName: json['updated_by_name'] as String?,
        createdAt: Fmt.parse(json['created_at']),
      );
}
