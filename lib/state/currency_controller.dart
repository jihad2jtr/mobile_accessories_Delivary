import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/enums.dart';
import 'data_providers.dart';

/// متحكم عملة عرض المنتجات للمستخدم:
/// يأخذ قيمته الابتدائية من العملة الافتراضية التي يحددها الأدمن في قاعدة البيانات،
/// مع إمكانية التبديل اليدوي الفوري للعميل خلال الجلسة.
final customerCurrencyProvider =
    NotifierProvider<CustomerCurrencyController, AppCurrency>(
      CustomerCurrencyController.new,
    );

class CustomerCurrencyController extends Notifier<AppCurrency> {
  bool _userOverrode = false;

  @override
  AppCurrency build() {
    try {
      ref.listen<AsyncValue<AppCurrency>>(defaultCurrencyProvider, (_, next) {
        final adminDefault = next.valueOrNull;
        if (adminDefault != null && !_userOverrode && state != adminDefault) {
          state = adminDefault;
        }
      });
      final currentDefault = ref.read(defaultCurrencyProvider).valueOrNull;
      return currentDefault ?? AppCurrency.syp;
    } catch (_) {
      return AppCurrency.syp;
    }
  }

  Future<void> setCurrency(AppCurrency currency, {bool fromAdmin = false}) async {
    if (!fromAdmin) _userOverrode = true;
    if (state == currency) return;
    state = currency;
  }

  Future<void> syncAdminDefault(AppCurrency currency) async {
    _userOverrode = false;
    state = currency;
  }

  Future<void> toggle() async {
    await setCurrency(state.isSyp ? AppCurrency.usd : AppCurrency.syp);
  }
}
