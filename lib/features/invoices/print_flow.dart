import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_env.dart';
import '../../core/errors/app_error.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/printer_controller.dart';

/// يطبع الفاتورة عبر الطابعة الحرارية مع تسجيل النتيجة على الخادم.
///
/// يعيد true عند نجاح الإرسال إلى الطابعة.
Future<bool> printInvoiceWithFeedback(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
) async {
  final settings = ref.read(printerControllerProvider).valueOrNull;
  if (settings == null || !settings.isConfigured) {
    AppFeedback.info(context, 'لم يتم إعداد الطابعة — افتح إعدادات الطابعة');
    return false;
  }

  final printer = ref.read(printerServiceProvider);
  final sales = ref.read(salesRepositoryProvider);

  try {
    double? rate = ref.read(usdSypRateProvider).valueOrNull;
    if (rate == null) {
      try {
        rate = await ref.read(usdSypRateProvider.future);
      } catch (_) {
        rate = null;
      }
    }
    await printer.printInvoice(
      invoice: invoice,
      settings: settings,
      companyName: AppEnv.companyName,
      currency: AppEnv.currency,
      usdSypRate: rate,
    );
    await sales.markInvoicePrinted(invoice.id);
    if (context.mounted) {
      AppFeedback.success(context, 'تم إرسال الفاتورة إلى الطابعة');
    }
    return true;
  } catch (e) {
    final message = describeError(e);
    try {
      await sales.logPrintError(invoice.id, message);
    } catch (_) {
      // تجاهل فشل تسجيل الخطأ
    }
    if (context.mounted) AppFeedback.error(context, message);
    return false;
  }
}
