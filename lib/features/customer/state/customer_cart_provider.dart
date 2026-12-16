import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/catalog_models.dart';
import '../../../data/models/sales_models.dart';

/// يحوّل منتجاً من الكتالوج العام إلى صف عرض متوافق مع بطاقات المتجر والسلة.
VehicleStockRow productToCatalogStockRow(Product product) => VehicleStockRow(
      id: 'catalog-${product.id}',
      vehicleId: '',
      productId: product.id,
      quantity: 0,
      productName: product.name,
      minStock: product.minStock,
      defaultPrice: product.defaultPrice,
      discountPrice: product.discountPrice,
      sku: product.sku,
      barcode: product.barcode,
      imageUrl: product.imageUrl,
      model3dUrl: product.model3dUrl,
      category: product.category,
      description: product.notes,
      isSeries: product.isSeries,
      seriesModels: product.seriesModels,
      minOrderQty: product.minOrderQty,
      productCreatedAt: product.createdAt,
      updatedAt: product.updatedAt,
    );

/// حالة سلة التسوق: الكميات المختارة + المنتجات المسموح بطلبها دون حد كمية + تفصيل السيريهات.
class CustomerCartState {
  const CustomerCartState({
    this.quantities = const <String, int>{},
    this.unlimitedIds = const <String>{},
    this.seriesSelections = const <String, Map<String, int>>{},
  });

  final Map<String, int> quantities;
  final Set<String> unlimitedIds;
  final Map<String, Map<String, int>> seriesSelections;

  int qtyOf(String productId) => quantities[productId] ?? 0;
  bool isUnlimited(String productId) => unlimitedIds.contains(productId);
  Map<String, int> seriesOf(String productId) =>
      seriesSelections[productId] ?? const <String, int>{};
  bool get isEmpty => quantities.isEmpty;
  int get totalRawUnits =>
      quantities.values.fold<int>(0, (sum, q) => sum + (q > 0 ? q : 0));
}

/// عنصر واحد داخل سلة التسوق مع ربطه ببيانات المخزون أو الكتالوج العام.
class CustomerCartLine {
  const CustomerCartLine({
    required this.row,
    required this.quantity,
    this.isUnlimited = false,
    this.seriesBreakdown = const <String, int>{},
  });

  final VehicleStockRow row;
  final int quantity;
  final bool isUnlimited;
  final Map<String, int> seriesBreakdown;

  bool get hasSeriesBreakdown => seriesBreakdown.isNotEmpty;
  double get unitPrice => row.effectivePrice;
  double get originalUnitPrice => row.defaultPrice;
  double get lineTotal => quantity * unitPrice;
  double get lineOriginalTotal => quantity * originalUnitPrice;
  bool get hasDiscount => row.hasDiscount;

  String formatSeriesBreakdown() {
    if (seriesBreakdown.isEmpty) return '';
    return seriesBreakdown.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key} × ${e.value}')
        .join(' • ');
  }
}

/// ملخص السلة المحسوب من بيانات المخزون والكتالوج العام.
class CustomerCartSummary {
  const CustomerCartSummary({
    required this.lines,
    required this.totalUnits,
    required this.subtotal,
    required this.total,
  });

  final List<CustomerCartLine> lines;
  final int totalUnits;
  final double subtotal;
  final double total;

  int get distinctCount => lines.length;
  bool get isEmpty => lines.isEmpty;
  double get savings => (subtotal - total) > 0.009 ? (subtotal - total) : 0;

  /// يولّد نص تفصيل السيريهات لإرفاقه مع ملاحظات الطلب.
  String buildSeriesNotesSummary() {
    final seriesLines = lines.where((l) => l.hasSeriesBreakdown).toList();
    if (seriesLines.isEmpty) return '';
    final buffer = StringBuffer('تفصيل السيريهات:');
    for (final line in seriesLines) {
      final breakdown = line.seriesBreakdown.entries
          .where((e) => e.value > 0)
          .map((e) => '${e.key} × ${e.value}')
          .join('، ');
      if (breakdown.isNotEmpty) {
        buffer.write(
          '\n• ${line.row.productName} (${line.quantity} قطعة): $breakdown',
        );
      }
    }
    return buffer.toString();
  }

  static CustomerCartSummary fromStock(
    CustomerCartState cart,
    List<VehicleStockRow> stock, {
    List<Product>? allProducts,
  }) {
    if (cart.isEmpty) {
      return const CustomerCartSummary(
        lines: [],
        totalUnits: 0,
        subtotal: 0,
        total: 0,
      );
    }

    final stockById = <String, VehicleStockRow>{
      for (final row in stock) row.productId: row,
    };
    final productsById = <String, Product>{
      if (allProducts != null)
        for (final p in allProducts) p.id: p,
    };

    final lines = <CustomerCartLine>[];
    var totalUnits = 0;
    var subtotal = 0.0;
    var total = 0.0;

    for (final entry in cart.quantities.entries) {
      final productId = entry.key;
      final rawQty = entry.value;
      if (rawQty <= 0) continue;

      final isUnlimited = cart.isUnlimited(productId);
      var row = stockById[productId];
      if (row == null) {
        if (!isUnlimited) continue;
        final product = productsById[productId];
        if (product == null) continue;
        row = productToCatalogStockRow(product);
      }

      final int effectiveQty;
      if (isUnlimited) {
        effectiveQty = rawQty;
      } else {
        if (row.quantity <= 0) continue;
        effectiveQty = rawQty > row.quantity ? row.quantity : rawQty;
      }

      final line = CustomerCartLine(
        row: row,
        quantity: effectiveQty,
        isUnlimited: isUnlimited,
        seriesBreakdown: cart.seriesOf(productId),
      );
      lines.add(line);
      totalUnits += effectiveQty;
      subtotal += line.lineOriginalTotal;
      total += line.lineTotal;
    }

    return CustomerCartSummary(
      lines: lines,
      totalUnits: totalUnits,
      subtotal: subtotal,
      total: total,
    );
  }
}

/// إدارة حالة سلة التسوق للعميل بشكل مشترك بين صفحة المتجر وصفحة السلة وشريط التنقل.
class CustomerCartNotifier extends Notifier<CustomerCartState> {
  @override
  CustomerCartState build() => const CustomerCartState();

  int qtyOf(String productId) => state.qtyOf(productId);

  /// زيادة كمية منتج بمقدار 1 مع احترام الحد المتوفر إلا إذا كان الطلب بدون حدود.
  /// يُعيد false إذا وصلت الكمية للحد الأقصى المتوفر.
  bool increment(VehicleStockRow row, {bool unlimited = false}) {
    final isUnlimited = unlimited || state.isUnlimited(row.productId);
    final current = state.qtyOf(row.productId);
    if (!isUnlimited && current + 1 > row.quantity) return false;
    state = CustomerCartState(
      quantities: {...state.quantities, row.productId: current + 1},
      unlimitedIds: isUnlimited
          ? {...state.unlimitedIds, row.productId}
          : state.unlimitedIds,
      seriesSelections: state.seriesSelections,
    );
    return true;
  }

  /// إنقاص كمية منتج بمقدار 1 (أو إزالته عند الوصول للصفر).
  void decrement(String productId) {
    final current = state.qtyOf(productId);
    if (current <= 0) return;
    final next = current - 1;
    final updatedQty = Map<String, int>.from(state.quantities);
    final updatedUnlimited = Set<String>.from(state.unlimitedIds);
    final updatedSeries = Map<String, Map<String, int>>.from(
      state.seriesSelections,
    );
    if (next <= 0) {
      updatedQty.remove(productId);
      updatedUnlimited.remove(productId);
      updatedSeries.remove(productId);
    } else {
      updatedQty[productId] = next;
    }
    state = CustomerCartState(
      quantities: updatedQty,
      unlimitedIds: updatedUnlimited,
      seriesSelections: updatedSeries,
    );
  }

  /// تعيين كمية محددة مع التحقق من الحد المتوفر إلا إذا كان الطلب بدون حدود.
  bool setQuantity(
    VehicleStockRow row,
    int qty, {
    bool unlimited = false,
  }) {
    if (qty <= 0) {
      remove(row.productId);
      return true;
    }
    final isUnlimited = unlimited || state.isUnlimited(row.productId);
    if (!isUnlimited && qty > row.quantity) return false;
    state = CustomerCartState(
      quantities: {...state.quantities, row.productId: qty},
      unlimitedIds: isUnlimited
          ? {...state.unlimitedIds, row.productId}
          : state.unlimitedIds,
      seriesSelections: state.seriesSelections,
    );
    return true;
  }

  /// حفظ اختيار الموديلات والكميات لمنتج سيريه في السلة.
  void setSeriesQuantities(
    VehicleStockRow row,
    Map<String, int> modelQuantities, {
    bool unlimited = true,
  }) {
    final cleaned = <String, int>{};
    var total = 0;
    for (final entry in modelQuantities.entries) {
      final k = entry.key.trim();
      final v = entry.value;
      if (k.isNotEmpty && v > 0) {
        cleaned[k] = v;
        total += v;
      }
    }
    if (total <= 0) {
      remove(row.productId);
      return;
    }
    final isUnlimited = unlimited || state.isUnlimited(row.productId);
    state = CustomerCartState(
      quantities: {...state.quantities, row.productId: total},
      unlimitedIds: isUnlimited
          ? {...state.unlimitedIds, row.productId}
          : state.unlimitedIds,
      seriesSelections: {
        ...state.seriesSelections,
        row.productId: cleaned,
      },
    );
  }

  void remove(String productId) {
    if (!state.quantities.containsKey(productId) &&
        !state.unlimitedIds.contains(productId) &&
        !state.seriesSelections.containsKey(productId)) {
      return;
    }
    final updatedQty = Map<String, int>.from(state.quantities)
      ..remove(productId);
    final updatedUnlimited = Set<String>.from(state.unlimitedIds)
      ..remove(productId);
    final updatedSeries = Map<String, Map<String, int>>.from(
      state.seriesSelections,
    )..remove(productId);
    state = CustomerCartState(
      quantities: updatedQty,
      unlimitedIds: updatedUnlimited,
      seriesSelections: updatedSeries,
    );
  }

  void clear() {
    if (state.isEmpty &&
        state.unlimitedIds.isEmpty &&
        state.seriesSelections.isEmpty) {
      return;
    }
    state = const CustomerCartState();
  }
}

final customerCartProvider =
    NotifierProvider<CustomerCartNotifier, CustomerCartState>(
  CustomerCartNotifier.new,
);

/// يحمل آخر طلب فاتورة أرسله العميل لإتاحة طباعته مباشرة كـ PDF فور الإرسال.
class RecentSubmittedRequestNotifier extends Notifier<InvoiceRequest?> {
  @override
  InvoiceRequest? build() => null;

  void set(InvoiceRequest request) => state = request;
  void clear() => state = null;
}

final recentSubmittedRequestProvider =
    NotifierProvider<RecentSubmittedRequestNotifier, InvoiceRequest?>(
  RecentSubmittedRequestNotifier.new,
);
