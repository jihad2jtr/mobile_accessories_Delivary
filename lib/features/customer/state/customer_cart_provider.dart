import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/catalog_models.dart';
import '../../../data/models/sales_models.dart';

/// عنصر واحد داخل سلة التسوق مع ربطه ببيانات المخزون الفعلية.
class CustomerCartLine {
  const CustomerCartLine({
    required this.row,
    required this.quantity,
  });

  final VehicleStockRow row;
  final int quantity;

  double get unitPrice => row.effectivePrice;
  double get originalUnitPrice => row.defaultPrice;
  double get lineTotal => quantity * unitPrice;
  double get lineOriginalTotal => quantity * originalUnitPrice;
  bool get hasDiscount => row.hasDiscount;
}

/// ملخص السلة المحسوب من بيانات المخزون الحقيقية.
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

  static CustomerCartSummary fromStock(
    Map<String, int> cart,
    List<VehicleStockRow> stock,
  ) {
    if (cart.isEmpty || stock.isEmpty) {
      return const CustomerCartSummary(
        lines: [],
        totalUnits: 0,
        subtotal: 0,
        total: 0,
      );
    }

    final lines = <CustomerCartLine>[];
    var totalUnits = 0;
    var subtotal = 0.0;
    var total = 0.0;

    for (final row in stock) {
      final rawQty = cart[row.productId] ?? 0;
      if (rawQty <= 0 || row.quantity <= 0) continue;
      final clamped = rawQty > row.quantity ? row.quantity : rawQty;
      final line = CustomerCartLine(row: row, quantity: clamped);
      lines.add(line);
      totalUnits += clamped;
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
class CustomerCartNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const <String, int>{};

  int qtyOf(String productId) => state[productId] ?? 0;

  /// زيادة كمية منتج بمقدار 1 مع احترام الحد المتوفر في المخزون.
  /// يُعيد false إذا وصلت الكمية للحد الأقصى المتوفر.
  bool increment(VehicleStockRow row) {
    final current = state[row.productId] ?? 0;
    if (current + 1 > row.quantity) return false;
    state = {...state, row.productId: current + 1};
    return true;
  }

  /// إنقاص كمية منتج بمقدار 1 (أو إزالته عند الوصول للصفر).
  void decrement(String productId) {
    final current = state[productId] ?? 0;
    if (current <= 0) return;
    final next = current - 1;
    final updated = Map<String, int>.from(state);
    if (next <= 0) {
      updated.remove(productId);
    } else {
      updated[productId] = next;
    }
    state = updated;
  }

  /// تعيين كمية محددة مع التحقق من الحد المتوفر.
  bool setQuantity(VehicleStockRow row, int qty) {
    if (qty <= 0) {
      remove(row.productId);
      return true;
    }
    if (qty > row.quantity) return false;
    state = {...state, row.productId: qty};
    return true;
  }

  void remove(String productId) {
    if (!state.containsKey(productId)) return;
    final updated = Map<String, int>.from(state)..remove(productId);
    state = updated;
  }

  void clear() {
    if (state.isEmpty) return;
    state = const <String, int>{};
  }
}

final customerCartProvider =
    NotifierProvider<CustomerCartNotifier, Map<String, int>>(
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
