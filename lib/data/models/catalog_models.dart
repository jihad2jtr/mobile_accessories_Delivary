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
  }) =>
      Product(
        id: id ?? this.id,
        name: name ?? this.name,
        sku: sku ?? this.sku,
        barcode: barcode ?? this.barcode,
        imageUrl: imageUrl ?? this.imageUrl,
        category: category ?? this.category,
        defaultPrice: defaultPrice ?? this.defaultPrice,
        minStock: minStock ?? this.minStock,
        isActive: isActive ?? this.isActive,
        notes: notes ?? this.notes,
        isSeries: isSeries ?? this.isSeries,
        seriesModels: seriesModels ?? this.seriesModels,
        minOrderQty: minOrderQty ?? this.minOrderQty,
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
