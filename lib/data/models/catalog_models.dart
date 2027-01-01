import '../../core/constants/enums.dart';
import '../../core/utils/formatters.dart';

/// تعريف المنتج (بدون أي كمية)
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.defaultPrice,
    required this.minStock,
    required this.isActive,
    this.discountPrice,
    this.sku,
    this.barcode,
    this.imageUrl,
    this.model3dUrl,
    this.category,
    this.notes,
    this.isSeries = false,
    this.seriesModels = const [],
    this.minOrderQty = 1,
    this.seriesStepQty = 10,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? sku;
  final String? barcode;
  final String? imageUrl;
  final String? model3dUrl;
  final String? category;
  final double defaultPrice;
  final double? discountPrice;
  final int minStock;
  final bool isActive;
  final String? notes;
  final bool isSeries;
  final List<String> seriesModels;
  final int minOrderQty;
  final int seriesStepQty;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasDiscount =>
      discountPrice != null &&
      discountPrice! > 0 &&
      discountPrice! < defaultPrice;

  double get effectivePrice => hasDiscount ? discountPrice! : defaultPrice;

  int get discountPercent => hasDiscount && defaultPrice > 0
      ? (((defaultPrice - discountPrice!) / defaultPrice) * 100).round()
      : 0;

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawNotes = json['notes'] as String?;
    final barcodeVal = (json['barcode'] as String?) ?? _extractTag(rawNotes, 'barcode');
    final imageVal = (json['image_url'] as String?) ?? _extractTag(rawNotes, 'image');

    return Product(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? '',
      sku: json['sku'] as String?,
      barcode: barcodeVal,
      imageUrl: imageVal,
      model3dUrl: json['model_3d_url'] as String?,
      category: json['category'] as String?,
      defaultPrice: Fmt.toDouble(json['default_price']) ?? 0,
      discountPrice: Fmt.toDouble(json['discount_price']),
      minStock: Fmt.toInt(json['min_stock']) ?? 0,
      isActive: (json['is_active'] as bool?) ?? true,
      notes: _cleanNotes(rawNotes),
      isSeries: (json['is_series'] as bool?) ?? false,
      seriesModels: _parseStringList(json['series_models']),
      minOrderQty: (Fmt.toInt(json['min_order_qty']) ?? 1).clamp(1, 1000000),
      seriesStepQty:
          (Fmt.toInt(json['series_step_qty']) ?? 10).clamp(1, 1000000),
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toInsert() => {
        'name': name,
        'sku': (sku?.trim().isEmpty ?? true) ? null : sku!.trim(),
        'barcode': (barcode?.trim().isEmpty ?? true) ? null : barcode!.trim(),
        'image_url': (imageUrl?.trim().isEmpty ?? true) ? null : imageUrl!.trim(),
        'model_3d_url':
            (model3dUrl?.trim().isEmpty ?? true) ? null : model3dUrl!.trim(),
        'category': (category?.trim().isEmpty ?? true) ? null : category!.trim(),
        'default_price': defaultPrice,
        'discount_price':
            (discountPrice != null && discountPrice! > 0) ? discountPrice : null,
        'min_stock': minStock,
        'is_active': isActive,
        'notes': notes,
        'is_series': isSeries,
        'series_models': isSeries ? seriesModels : const <String>[],
        'min_order_qty': minOrderQty < 1 ? 1 : minOrderQty,
        'series_step_qty': seriesStepQty < 1 ? 10 : seriesStepQty,
      };

  Map<String, dynamic> toUpdate() => toInsert();

  Product copyWith({
    String? id,
    String? name,
    String? sku,
    String? barcode,
    String? imageUrl,
    String? category,
    double? defaultPrice,
    int? minStock,
    bool? isActive,
    String? notes,
    bool? isSeries,
    List<String>? seriesModels,
    int? minOrderQty,
    int? seriesStepQty,
  }) =>
      Product(
        id: id ?? this.id,
        name: name ?? this.name,
        sku: sku ?? this.sku,
        barcode: barcode ?? this.barcode,
        imageUrl: imageUrl ?? this.imageUrl,
        model3dUrl: model3dUrl,
        category: category ?? this.category,
        defaultPrice: defaultPrice ?? this.defaultPrice,
        discountPrice: discountPrice,
        minStock: minStock ?? this.minStock,
        isActive: isActive ?? this.isActive,
        notes: notes ?? this.notes,
        isSeries: isSeries ?? this.isSeries,
        seriesModels: seriesModels ?? this.seriesModels,
        minOrderQty: minOrderQty ?? this.minOrderQty,
        seriesStepQty: seriesStepQty ?? this.seriesStepQty,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  static List<String> _parseStringList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static String? _extractTag(String? notes, String tag) {
    if (notes == null || notes.isEmpty) return null;
    final regex = RegExp(r'\[' + tag + r':(.*?)\]');
    final match = regex.firstMatch(notes);
    return match?.group(1)?.trim();
  }

  static String? _cleanNotes(String? notes) {
    if (notes == null || notes.isEmpty) return null;
    final cleaned = notes
        .replaceAll(RegExp(r'\[barcode:.*?\]'), '')
        .replaceAll(RegExp(r'\[image:.*?\]'), '')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }
}

/// صف المخزن العام = تعريف المنتج + الكمية (الإدارة فقط)
class CentralStockRow {
  const CentralStockRow({
    required this.product,
    required this.quantity,
    this.updatedAt,
  });

  final Product product;
  final int quantity;
  final DateTime? updatedAt;

  bool get isLow => quantity <= product.minStock;

  factory CentralStockRow.fromJson(Map<String, dynamic> json) {
    final productMap = json['products'];
    return CentralStockRow(
      product: Product.fromJson(
        productMap is Map
            ? Map<String, dynamic>.from(productMap)
            : <String, dynamic>{'id': json['product_id'], 'name': '-'},
      ),
      quantity: Fmt.toInt(json['quantity']) ?? 0,
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }
}

/// صف مخزون سيارة = كمية + بيانات المنتج
class VehicleStockRow {
  const VehicleStockRow({
    required this.id,
    required this.vehicleId,
    required this.productId,
    required this.quantity,
    required this.productName,
    required this.minStock,
    required this.defaultPrice,
    this.discountPrice,
    this.sku,
    this.barcode,
    this.imageUrl,
    this.model3dUrl,
    this.category,
    this.description,
    this.isSeries = false,
    this.seriesModels = const [],
    this.minOrderQty = 1,
    this.seriesStepQty = 10,
    this.productCreatedAt,
    this.updatedAt,
  });

  final String id;
  final String vehicleId;
  final String productId;
  final int quantity;
  final String productName;
  final String? sku;
  final String? barcode;
  final String? imageUrl;
  final String? model3dUrl;
  final String? category;
  final String? description;
  final int minStock;
  final double defaultPrice;
  final double? discountPrice;
  final bool isSeries;
  final List<String> seriesModels;
  final int minOrderQty;
  final int seriesStepQty;
  final DateTime? productCreatedAt;
  final DateTime? updatedAt;

  bool get isLow => quantity > 0 && quantity <= minStock;
  bool get isOut => quantity <= 0;
  bool get hasDiscount =>
      discountPrice != null &&
      discountPrice! > 0 &&
      discountPrice! < defaultPrice;
  double get effectivePrice => hasDiscount ? discountPrice! : defaultPrice;
  int get discountPercent => hasDiscount && defaultPrice > 0
      ? (((defaultPrice - discountPrice!) / defaultPrice) * 100).round()
      : 0;

  factory VehicleStockRow.fromJson(Map<String, dynamic> json) {
    final p = json['products'];
    final productMap =
        p is Map ? Map<String, dynamic>.from(p) : <String, dynamic>{};
    final rawNotes = productMap['notes'] as String?;
    final barcodeVal = (productMap['barcode'] as String?) ??
        Product._extractTag(rawNotes, 'barcode');
    final imageVal = (productMap['image_url'] as String?) ??
        Product._extractTag(rawNotes, 'image');

    return VehicleStockRow(
      id: json['id'] as String,
      vehicleId: json['vehicle_id'] as String,
      productId: json['product_id'] as String,
      quantity: Fmt.toInt(json['quantity']) ?? 0,
      productName: (productMap['name'] as String?) ?? '-',
      sku: productMap['sku'] as String?,
      barcode: barcodeVal,
      imageUrl: imageVal,
      model3dUrl: productMap['model_3d_url'] as String?,
      category: productMap['category'] as String?,
      description: Product._cleanNotes(rawNotes),
      minStock: Fmt.toInt(productMap['min_stock']) ?? 0,
      defaultPrice: Fmt.toDouble(productMap['default_price']) ?? 0,
      discountPrice: Fmt.toDouble(productMap['discount_price']),
      isSeries: (productMap['is_series'] as bool?) ?? false,
      seriesModels: Product._parseStringList(productMap['series_models']),
      minOrderQty:
          (Fmt.toInt(productMap['min_order_qty']) ?? 1).clamp(1, 1000000),
      seriesStepQty:
          (Fmt.toInt(productMap['series_step_qty']) ?? 10).clamp(1, 1000000),
      productCreatedAt:
          Fmt.parse(productMap['created_at']) ?? Fmt.parse(json['created_at']),
      updatedAt:
          Fmt.parse(json['updated_at']) ?? Fmt.parse(productMap['updated_at']),
    );
  }
}

/// حركة مخزون
class StockMovement {
  const StockMovement({
    required this.id,
    required this.movementType,
    required this.productId,
    required this.quantity,
    this.productName,
    this.vehicleId,
    this.routeId,
    this.invoiceId,
    this.centralStockAfter,
    this.vehicleStockAfter,
    this.note,
    this.createdBy,
    this.createdAt,
  });

  final int id;
  final MovementType movementType;
  final String productId;
  final String? productName;
  final int quantity;
  final String? vehicleId;
  final String? routeId;
  final String? invoiceId;
  final int? centralStockAfter;
  final int? vehicleStockAfter;
  final String? note;
  final String? createdBy;
  final DateTime? createdAt;

  bool get isInbound => quantity > 0;

  factory StockMovement.fromJson(Map<String, dynamic> json) => StockMovement(
        id: Fmt.toInt(json['id']) ?? 0,
        movementType: MovementType.fromDb(json['movement_type'] as String?),
        productId: (json['product_id'] as String?) ?? '',
        productName: json['product_name'] as String?,
        quantity: Fmt.toInt(json['quantity']) ?? 0,
        vehicleId: json['vehicle_id'] as String?,
        routeId: json['route_id'] as String?,
        invoiceId: json['invoice_id'] as String?,
        centralStockAfter: Fmt.toInt(json['central_stock_after']),
        vehicleStockAfter: Fmt.toInt(json['vehicle_stock_after']),
        note: json['note'] as String?,
        createdBy: json['created_by'] as String?,
        createdAt: Fmt.parse(json['created_at']),
      );
}

/// عرض وتخفيض (يُدار من الإدارة ويظهر للعميل عند فتح التطبيق)
class AppOffer {
  const AppOffer({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.isActive,
    this.description,
    this.productId,
    this.productName,
    this.createdAt,
  });

  final String id;
  final String title;
  final String? description;
  final String imageUrl;
  final String? productId;
  final String? productName;
  final bool isActive;
  final DateTime? createdAt;

  factory AppOffer.fromJson(Map<String, dynamic> json) {
    final prod = json['products'];
    final prodName =
        prod is Map ? prod['name'] as String? : json['product_name'] as String?;
    return AppOffer(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      imageUrl: (json['image_url'] as String?) ?? '',
      productId: json['product_id'] as String?,
      productName: prodName,
      isActive: (json['is_active'] as bool?) ?? true,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// إعدادات ضمان منتج (يُدار من الإدارة)
class ProductWarranty {
  const ProductWarranty({
    required this.id,
    required this.productId,
    required this.warrantyExpiresAt,
    required this.isActive,
    this.note,
    this.productName,
    this.barcode,
    this.sku,
    this.imageUrl,
    this.createdAt,
  });

  final String id;
  final String productId;
  final DateTime warrantyExpiresAt;
  final bool isActive;
  final String? note;
  final String? productName;
  final String? barcode;
  final String? sku;
  final String? imageUrl;
  final DateTime? createdAt;

  bool get isValid {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final exp = DateTime(
      warrantyExpiresAt.year,
      warrantyExpiresAt.month,
      warrantyExpiresAt.day,
    );
    return isActive && !exp.isBefore(today);
  }

  factory ProductWarranty.fromJson(Map<String, dynamic> json) {
    final prod = json['products'];
    final prodMap = prod is Map ? Map<String, dynamic>.from(prod) : null;
    return ProductWarranty(
      id: json['id'] as String,
      productId: json['product_id'] as String,
      warrantyExpiresAt:
          Fmt.parse(json['warranty_expires_at']) ?? DateTime.now(),
      isActive: (json['is_active'] as bool?) ?? true,
      note: json['note'] as String?,
      productName: prodMap?['name'] as String?,
      barcode: prodMap?['barcode'] as String?,
      sku: prodMap?['sku'] as String?,
      imageUrl: prodMap?['image_url'] as String?,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// نتيجة فحص حالة الضمان بالباركود
class WarrantyCheckResult {
  const WarrantyCheckResult({
    required this.found,
    this.hasWarranty = false,
    this.isValid = false,
    this.warrantyExpiresAt,
    this.note,
    this.productId,
    this.productName,
    this.barcode,
    this.sku,
    this.imageUrl,
  });

  final bool found;
  final bool hasWarranty;
  final bool isValid;
  final DateTime? warrantyExpiresAt;
  final String? note;
  final String? productId;
  final String? productName;
  final String? barcode;
  final String? sku;
  final String? imageUrl;

  factory WarrantyCheckResult.fromJson(Map<String, dynamic> json) =>
      WarrantyCheckResult(
        found: (json['found'] as bool?) ?? false,
        hasWarranty: (json['has_warranty'] as bool?) ?? false,
        isValid: (json['is_valid'] as bool?) ?? false,
        warrantyExpiresAt: Fmt.parse(json['warranty_expires_at']),
        note: json['note'] as String?,
        productId: json['product_id'] as String?,
        productName: json['product_name'] as String?,
        barcode: json['barcode'] as String?,
        sku: json['sku'] as String?,
        imageUrl: json['image_url'] as String?,
      );
}

/// جوال (الماركة، الاسم، السعر، الرام، الذاكرة)
class PhoneItem {
  const PhoneItem({
    required this.id,
    required this.brand,
    required this.modelName,
    required this.price,
    required this.ram,
    required this.storage,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String brand;
  final String modelName;
  final double price;
  final String ram;
  final String storage;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PhoneItem.fromJson(Map<String, dynamic> json) => PhoneItem(
        id: json['id'] as String,
        brand: (json['brand'] as String?) ?? '',
        modelName: (json['model_name'] as String?) ?? '',
        price: Fmt.toDouble(json['price']) ?? 0,
        ram: (json['ram'] as String?) ?? '',
        storage: (json['storage'] as String?) ?? '',
        isActive: (json['is_active'] as bool?) ?? true,
        createdAt: Fmt.parse(json['created_at']),
        updatedAt: Fmt.parse(json['updated_at']),
      );

  Map<String, dynamic> toPayload() => {
        'brand': brand.trim(),
        'model_name': modelName.trim(),
        'price': price,
        'ram': ram.trim(),
        'storage': storage.trim(),
        'is_active': isActive,
      };
}

/// عرض حسم على الكمية لمنتج محدد (مثال: 100 قطعة ← سعر 0.90$)
class ProductQuantityOffer {
  const ProductQuantityOffer({
    required this.id,
    required this.productId,
    required this.minQuantity,
    required this.discountType,
    required this.discountValue,
    this.title,
    this.isActive = true,
    this.productName,
    this.productDefaultPrice,
    this.productImageUrl,
    this.createdAt,
  });

  final String id;
  final String productId;
  final int minQuantity;
  final OfferDiscountType discountType;
  final double discountValue;
  final String? title;
  final bool isActive;
  final String? productName;
  final double? productDefaultPrice;
  final String? productImageUrl;
  final DateTime? createdAt;

  /// حساب سعر القطعة بعد تطبيق هذا العرض على السعر الأساسي.
  double applyToPrice(double basePrice) {
    final result = switch (discountType) {
      OfferDiscountType.fixedPrice => discountValue,
      OfferDiscountType.percent =>
        basePrice * (1 - (discountValue.clamp(0, 100) / 100)),
      OfferDiscountType.fixedAmount => basePrice - discountValue,
    };
    return double.parse(result.clamp(0, double.infinity).toStringAsFixed(2));
  }

  String shortBadge([double? basePrice]) {
    if (basePrice != null && basePrice > 0) {
      final eff = applyToPrice(basePrice);
      return '$minQuantity+ ← ${Fmt.moneyWithCurrency(eff)}';
    }
    return switch (discountType) {
      OfferDiscountType.fixedPrice =>
        '$minQuantity+ بسعر ${Fmt.moneyWithCurrency(discountValue)}',
      OfferDiscountType.percent =>
        '$minQuantity+ حسم ${Fmt.formatClean(discountValue)}%',
      OfferDiscountType.fixedAmount =>
        '$minQuantity+ حسم ${Fmt.moneyWithCurrency(discountValue)}/قطعة',
    };
  }

  factory ProductQuantityOffer.fromJson(Map<String, dynamic> json) {
    final prod = json['products'];
    final prodMap = prod is Map ? Map<String, dynamic>.from(prod) : null;
    return ProductQuantityOffer(
      id: json['id'] as String,
      productId: json['product_id'] as String,
      minQuantity: (Fmt.toInt(json['min_quantity']) ?? 1).clamp(1, 1000000),
      discountType: OfferDiscountType.fromDb(json['discount_type'] as String?),
      discountValue: Fmt.toDouble(json['discount_value']) ?? 0,
      title: json['title'] as String?,
      isActive: (json['is_active'] as bool?) ?? true,
      productName:
          (prodMap?['name'] as String?) ?? (json['product_name'] as String?),
      productDefaultPrice: Fmt.toDouble(prodMap?['default_price']),
      productImageUrl: prodMap?['image_url'] as String?,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// عرض حسم عند وصول إجمالي الفاتورة لرقم محدد (مثال: 500$ ← حسم 25$)
class InvoiceThresholdOffer {
  const InvoiceThresholdOffer({
    required this.id,
    required this.title,
    required this.minInvoiceTotal,
    required this.discountType,
    required this.discountValue,
    this.isActive = true,
    this.createdAt,
  });

  final String id;
  final String title;
  final double minInvoiceTotal;
  final InvoiceOfferDiscountType discountType;
  final double discountValue;
  final bool isActive;
  final DateTime? createdAt;

  double computeDiscount(double subtotal) {
    if (subtotal < minInvoiceTotal || subtotal <= 0) return 0;
    final raw = switch (discountType) {
      InvoiceOfferDiscountType.fixedAmount => discountValue,
      InvoiceOfferDiscountType.percent =>
        subtotal * (discountValue.clamp(0, 100) / 100),
    };
    return double.parse(raw.clamp(0, subtotal).toStringAsFixed(2));
  }

  String get discountBadge => switch (discountType) {
        InvoiceOfferDiscountType.fixedAmount =>
          'حسم ${Fmt.moneyWithCurrency(discountValue)}',
        InvoiceOfferDiscountType.percent =>
          'حسم ${Fmt.formatClean(discountValue)}%',
      };

  factory InvoiceThresholdOffer.fromJson(Map<String, dynamic> json) =>
      InvoiceThresholdOffer(
        id: json['id'] as String,
        title: (json['title'] as String?) ?? '',
        minInvoiceTotal: Fmt.toDouble(json['min_invoice_total']) ?? 0,
        discountType:
            InvoiceOfferDiscountType.fromDb(json['discount_type'] as String?),
        discountValue: Fmt.toDouble(json['discount_value']) ?? 0,
        isActive: (json['is_active'] as bool?) ?? true,
        createdAt: Fmt.parse(json['created_at']),
      );
}

/// سعر أو حسم مخصص لمنتج محدد لصالح محل محدد
class ShopProductDiscount {
  const ShopProductDiscount({
    required this.id,
    required this.shopId,
    required this.productId,
    required this.discountType,
    required this.discountValue,
    this.isActive = true,
    this.note,
    this.productName,
    this.productDefaultPrice,
    this.productImageUrl,
    this.createdAt,
  });

  final String id;
  final String shopId;
  final String productId;
  final OfferDiscountType discountType;
  final double discountValue;
  final bool isActive;
  final String? note;
  final String? productName;
  final double? productDefaultPrice;
  final String? productImageUrl;
  final DateTime? createdAt;

  double applyToPrice(double currentPrice) {
    final result = switch (discountType) {
      OfferDiscountType.fixedPrice => discountValue,
      OfferDiscountType.percent =>
        currentPrice * (1 - (discountValue.clamp(0, 100) / 100)),
      OfferDiscountType.fixedAmount => currentPrice - discountValue,
    };
    return double.parse(result.clamp(0, double.infinity).toStringAsFixed(2));
  }

  String get summaryLabel => switch (discountType) {
        OfferDiscountType.fixedPrice =>
          'سعر خاص: ${Fmt.moneyWithCurrency(discountValue)}',
        OfferDiscountType.percent =>
          'حسم خاص: ${Fmt.formatClean(discountValue)}%',
        OfferDiscountType.fixedAmount =>
          'حسم خاص: ${Fmt.moneyWithCurrency(discountValue)}/قطعة',
      };

  factory ShopProductDiscount.fromJson(Map<String, dynamic> json) {
    final prod = json['products'];
    final prodMap = prod is Map ? Map<String, dynamic>.from(prod) : null;
    return ShopProductDiscount(
      id: json['id'] as String,
      shopId: json['shop_id'] as String,
      productId: json['product_id'] as String,
      discountType: OfferDiscountType.fromDb(json['discount_type'] as String?),
      discountValue: Fmt.toDouble(json['discount_value']) ?? 0,
      isActive: (json['is_active'] as bool?) ?? true,
      note: json['note'] as String?,
      productName: prodMap?['name'] as String?,
      productDefaultPrice: Fmt.toDouble(prodMap?['default_price']),
      productImageUrl: prodMap?['image_url'] as String?,
      createdAt: Fmt.parse(json['created_at']),
    );
  }
}

/// صفحة ديناميكية في متجر العميل (تُدار من الأدمن مع تخصيص التصنيفات والمنتجات)
class CustomerStorePage {
  const CustomerStorePage({
    required this.id,
    required this.title,
    this.slug,
    this.subtitle,
    this.iconName = 'category',
    this.pageType = CustomerPageType.custom,
    this.categories = const [],
    this.excludedCategories = const [],
    this.productIds = const [],
    this.allowUnlimitedOrder = true,
    this.sortOrder = 0,
    this.isVisible = true,
    this.isSystem = false,
  });

  final String id;
  final String? slug;
  final String title;
  final String? subtitle;
  final String iconName;
  final CustomerPageType pageType;
  final List<String> categories;
  final List<String> excludedCategories;
  final List<String> productIds;
  final bool allowUnlimitedOrder;
  final int sortOrder;
  final bool isVisible;
  final bool isSystem;

  bool get isPhonesPage => pageType == CustomerPageType.phones;
  bool get isStockPage => pageType == CustomerPageType.stock;
  bool get isCustomCatalogPage => pageType == CustomerPageType.custom;

  static final RegExp _wsRegex = RegExp(r'\s+');

  static String normalizeCategory(String raw) => raw
      .trim()
      .replaceAll(_wsRegex, ' ')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .toLowerCase();

  /// يتحقق هل يطابق المنتج (أو صف المخزون) إعدادات هذه الصفحة.
  bool matchesItem({
    required String productId,
    required String? category,
    required bool isSeries,
  }) {
    final normCat = category == null ? '' : normalizeCategory(category);
    final hasExplicitInclude = categories.isNotEmpty || productIds.isNotEmpty;

    if (hasExplicitInclude) {
      if (productIds.contains(productId)) return true;
      for (final c in categories) {
        final nc = normalizeCategory(c);
        if (nc == 'سيريهات' && isSeries) return true;
        if (nc.isNotEmpty && nc == normCat) return true;
      }
      return false;
    }

    if (excludedCategories.isNotEmpty && normCat.isNotEmpty) {
      for (final ex in excludedCategories) {
        if (normalizeCategory(ex) == normCat) return false;
      }
    }
    return true;
  }

  CustomerStorePage copyWith({
    String? id,
    String? slug,
    String? title,
    String? subtitle,
    String? iconName,
    CustomerPageType? pageType,
    List<String>? categories,
    List<String>? excludedCategories,
    List<String>? productIds,
    bool? allowUnlimitedOrder,
    int? sortOrder,
    bool? isVisible,
    bool? isSystem,
  }) =>
      CustomerStorePage(
        id: id ?? this.id,
        slug: slug ?? this.slug,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        iconName: iconName ?? this.iconName,
        pageType: pageType ?? this.pageType,
        categories: categories ?? this.categories,
        excludedCategories: excludedCategories ?? this.excludedCategories,
        productIds: productIds ?? this.productIds,
        allowUnlimitedOrder: allowUnlimitedOrder ?? this.allowUnlimitedOrder,
        sortOrder: sortOrder ?? this.sortOrder,
        isVisible: isVisible ?? this.isVisible,
        isSystem: isSystem ?? this.isSystem,
      );

  factory CustomerStorePage.fromJson(Map<String, dynamic> json) =>
      CustomerStorePage(
        id: json['id'] as String,
        slug: json['slug'] as String?,
        title: (json['title'] as String?) ?? '',
        subtitle: json['subtitle'] as String?,
        iconName: (json['icon_name'] as String?) ?? 'category',
        pageType: CustomerPageType.fromDb(json['page_type'] as String?),
        categories: Product._parseStringList(json['categories']),
        excludedCategories:
            Product._parseStringList(json['excluded_categories']),
        productIds: Product._parseStringList(json['product_ids']),
        allowUnlimitedOrder: (json['allow_unlimited_order'] as bool?) ?? true,
        sortOrder: Fmt.toInt(json['sort_order']) ?? 0,
        isVisible: (json['is_visible'] as bool?) ?? true,
        isSystem: (json['is_system'] as bool?) ?? false,
      );

  Map<String, dynamic> toPayload() => {
        if (slug != null && slug!.trim().isNotEmpty) 'slug': slug!.trim(),
        'title': title.trim(),
        'subtitle': (subtitle?.trim().isEmpty ?? true) ? null : subtitle!.trim(),
        'icon_name': iconName,
        'page_type': pageType.db,
        'categories': categories,
        'excluded_categories': excludedCategories,
        'product_ids': productIds,
        'allow_unlimited_order': allowUnlimitedOrder,
        'sort_order': sortOrder,
        'is_visible': isVisible,
      };
}

/// منشور أو عرض من الإدارة يظهر في صفحة «الأخبار والمنشورات» (admin_posts).
class AdminPost {
  const AdminPost({
    required this.id,
    required this.title,
    this.body,
    this.category = AdminPostCategory.announcement,
    this.imageUrl,
    this.productId,
    this.productName,
    this.targetRole = 'all',
    this.isPinned = false,
    this.isActive = true,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String? body;
  final AdminPostCategory category;
  final String? imageUrl;
  final String? productId;
  final String? productName;
  final String targetRole; // all | customer | distributor
  final bool isPinned;
  final bool isActive;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasImage => imageUrl != null && imageUrl!.trim().isNotEmpty;

  AdminPost copyWith({
    String? id,
    String? title,
    String? body,
    AdminPostCategory? category,
    String? imageUrl,
    bool clearImage = false,
    String? productId,
    bool clearProduct = false,
    String? productName,
    String? targetRole,
    bool? isPinned,
    bool? isActive,
  }) =>
      AdminPost(
        id: id ?? this.id,
        title: title ?? this.title,
        body: body ?? this.body,
        category: category ?? this.category,
        imageUrl: clearImage ? null : (imageUrl ?? this.imageUrl),
        productId: clearProduct ? null : (productId ?? this.productId),
        productName: clearProduct ? null : (productName ?? this.productName),
        targetRole: targetRole ?? this.targetRole,
        isPinned: isPinned ?? this.isPinned,
        isActive: isActive ?? this.isActive,
        createdBy: createdBy,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  factory AdminPost.fromJson(Map<String, dynamic> json) {
    final prod = json['products'];
    final prodMap =
        prod is Map ? Map<String, dynamic>.from(prod) : <String, dynamic>{};
    final img = json['image_url'] as String?;
    return AdminPost(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      body: json['body'] as String?,
      category: AdminPostCategory.fromDb(json['category'] as String?),
      imageUrl: (img?.trim().isEmpty ?? true) ? null : img!.trim(),
      productId: json['product_id'] as String?,
      productName: prodMap['name'] as String?,
      targetRole: (json['target_role'] as String?) ?? 'all',
      isPinned: (json['is_pinned'] as bool?) ?? false,
      isActive: (json['is_active'] as bool?) ?? true,
      createdBy: json['created_by'] as String?,
      createdAt: Fmt.parse(json['created_at']),
      updatedAt: Fmt.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toPayload() => {
        'title': title.trim(),
        'body': (body?.trim().isEmpty ?? true) ? null : body!.trim(),
        'category': category.db,
        'image_url':
            (imageUrl?.trim().isEmpty ?? true) ? null : imageUrl!.trim(),
        'product_id': (productId?.isEmpty ?? true) ? null : productId,
        'target_role': targetRole,
        'is_pinned': isPinned,
        'is_active': isActive,
      };
}
