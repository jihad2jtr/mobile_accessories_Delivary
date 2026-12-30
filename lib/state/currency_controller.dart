import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/enums.dart';

/// متحكم عملة عرض المنتجات للمستخدم (دولار أو سوري) مع حفظ الاختيار محلياً.
final customerCurrencyProvider =
    NotifierProvider<CustomerCurrencyController, AppCurrency>(
      CustomerCurrencyController.new,
    );

class CustomerCurrencyController extends Notifier<AppCurrency> {
  static const _prefKey = 'customer_display_currency';
  bool _userModified = false;

  @override
  AppCurrency build() {
    _loadSaved();
    return AppCurrency.usd;
  }

  Future<void> _loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved != null && !_userModified) {
        state = AppCurrency.fromDb(saved);
      }
    } catch (_) {}
  }

  Future<void> setCurrency(AppCurrency currency) async {
    _userModified = true;
    if (state == currency) return;
    state = currency;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, currency.code);
    } catch (_) {}
  }

  Future<void> toggle() async {
    await setCurrency(state.isUsd ? AppCurrency.syp : AppCurrency.usd);
  }
}
