import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/catalog_models.dart';

/// سلة الجوالات المستقلة تماماً عن سلة الإكسسوارات (لفصل فواتير الهواتف عن الإكسسوارات).
class CustomerPhoneCartState {
  const CustomerPhoneCartState({this.quantities = const {}});

  final Map<String, int> quantities;

  bool get isEmpty => quantities.isEmpty;
  int get distinctCount => quantities.length;
  int get totalUnits => quantities.values.fold<int>(0, (s, q) => s + q);

  int qtyOf(String phoneId) => quantities[phoneId] ?? 0;

  double computeTotal(List<PhoneItem> phones) {
    final byId = {for (final p in phones) p.id: p};
    double sum = 0;
    quantities.forEach((id, qty) {
      final p = byId[id];
      if (p != null && qty > 0) {
        sum += p.price * qty;
      }
    });
    return double.parse(sum.toStringAsFixed(2));
  }

  List<({PhoneItem phone, int quantity})> resolveLines(List<PhoneItem> phones) {
    final byId = {for (final p in phones) p.id: p};
    final out = <({PhoneItem phone, int quantity})>[];
    quantities.forEach((id, qty) {
      final p = byId[id];
      if (p != null && qty > 0) {
        out.add((phone: p, quantity: qty));
      }
    });
    return out;
  }
}

class CustomerPhoneCartNotifier extends Notifier<CustomerPhoneCartState> {
  @override
  CustomerPhoneCartState build() => const CustomerPhoneCartState();

  void increment(String phoneId) {
    final next = Map<String, int>.from(state.quantities);
    next[phoneId] = (next[phoneId] ?? 0) + 1;
    state = CustomerPhoneCartState(quantities: next);
  }

  void decrement(String phoneId) {
    final cur = state.quantities[phoneId] ?? 0;
    if (cur <= 0) return;
    final next = Map<String, int>.from(state.quantities);
    if (cur <= 1) {
      next.remove(phoneId);
    } else {
      next[phoneId] = cur - 1;
    }
    state = CustomerPhoneCartState(quantities: next);
  }

  void setQuantity(String phoneId, int qty) {
    final next = Map<String, int>.from(state.quantities);
    if (qty <= 0) {
      next.remove(phoneId);
    } else {
      next[phoneId] = qty;
    }
    state = CustomerPhoneCartState(quantities: next);
  }

  void remove(String phoneId) {
    final next = Map<String, int>.from(state.quantities)..remove(phoneId);
    state = CustomerPhoneCartState(quantities: next);
  }

  void clear() {
    state = const CustomerPhoneCartState();
  }
}

final customerPhoneCartProvider =
    NotifierProvider<CustomerPhoneCartNotifier, CustomerPhoneCartState>(
      CustomerPhoneCartNotifier.new,
    );
