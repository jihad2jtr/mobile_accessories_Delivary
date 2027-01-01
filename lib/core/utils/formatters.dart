import 'package:intl/intl.dart';

import '../config/app_env.dart';
import '../constants/enums.dart';

/// تنسيق الأرقام والتواريخ بشكل موحّد في كل التطبيق.
///
/// ملاحظة: الأنماط رقمية فقط (بدون locale) لتفادي الحاجة إلى
/// تحميل بيانات التوطين في intl.
class Fmt {
  Fmt._();

  static final NumberFormat _money = NumberFormat('#,##0.00');
  static final NumberFormat _int = NumberFormat('#,##0');
  static final DateFormat _dateTime = DateFormat('yyyy/MM/dd  HH:mm');
  static final DateFormat _date = DateFormat('yyyy/MM/dd');
  static final DateFormat _time = DateFormat('HH:mm');

  /// إعداد تقريب الليرة السورية المتزامن مع إعدادات الأدمن (`'auto'` أو قيمة رقمية مثل `'5'`, `'10'`, `'50'`, `'100'`, `'500'`, `'1000'`, `'5000'`, `'1'`).
  static String sypRoundingMode = 'auto';

  /// قائمة الخيارات المتاحة للأدمن لتقريب الليرة السورية.
  static const List<({String value, String label})> sypRoundingOptions = [
    (value: 'auto', label: 'تلقائي ذكي'),
    (value: '1', label: 'بدون تقريب (1)'),
    (value: '5', label: 'أقرب 5 ل.س'),
    (value: '10', label: 'أقرب 10 ل.س'),
    (value: '25', label: 'أقرب 25 ل.س'),
    (value: '50', label: 'أقرب 50 ل.س'),
    (value: '100', label: 'أقرب 100 ل.س'),
    (value: '500', label: 'أقرب 500 ل.س'),
    (value: '1000', label: 'أقرب 1,000 ل.س'),
    (value: '5000', label: 'أقرب 5,000 ل.س'),
  ];

  /// تقريب مبلغ بالليرة السورية لأقرب قيمة مناسبة حسب إعداد الأدمن أو التلقائي الذكي.
  static int roundSyp(num rawSyp, {String? mode}) {
    if (rawSyp == 0) return 0;
    final negative = rawSyp < 0;
    final absVal = rawSyp.abs().toDouble();
    final effectiveMode = (mode ?? sypRoundingMode).trim().toLowerCase();

    int step;
    if (effectiveMode.isEmpty || effectiveMode == 'auto') {
      if (absVal < 20) {
        step = 1;
      } else if (absVal < 200) {
        step = 5;
      } else if (absVal < 1000) {
        step = 10;
      } else if (absVal < 10000) {
        step = 50;
      } else if (absVal < 50000) {
        step = 100;
      } else if (absVal < 250000) {
        step = 500;
      } else {
        step = 1000;
      }
    } else {
      step = int.tryParse(effectiveMode) ?? 1;
      if (step < 1) step = 1;
    }

    int rounded;
    if (step <= 1) {
      rounded = absVal.round();
    } else {
      rounded = (absVal / step).round() * step;
      if (rounded == 0 && absVal > 0) {
        rounded = absVal < (step / 2) ? absVal.round() : step;
        if (rounded == 0) rounded = 1;
      }
    }
    return negative ? -rounded : rounded;
  }

  static String money(num? value) =>
      value == null ? '-' : _money.format(value);

  static String moneyWithCurrency(num? value) =>
      value == null ? '-' : '${_money.format(value)} ${AppEnv.currency}';

  static String moneySyp(num? usdValue, double? usdSypRate, {String? roundingMode}) {
    if (usdValue == null || usdSypRate == null || usdSypRate <= 0) return '';
    final rounded = roundSyp(usdValue * usdSypRate, mode: roundingMode);
    return '${_int.format(rounded)} ل.س';
  }

  /// تنسيق قيمة مخزَّنة بالدولار حسب العملة المختارة (دولار أو ليرة سورية).
  static String moneyInCurrency(
    num? usdValue, {
    required AppCurrency currency,
    double? usdSypRate,
  }) {
    if (usdValue == null) return '-';
    if (currency.isSyp && usdSypRate != null && usdSypRate > 0) {
      return moneySyp(usdValue, usdSypRate);
    }
    return moneyWithCurrency(usdValue);
  }

  /// تنسيق الرقم فقط (بدون رمز العملة) حسب العملة المختارة.
  static String moneyNumberInCurrency(
    num? usdValue, {
    required AppCurrency currency,
    double? usdSypRate,
  }) {
    if (usdValue == null) return '-';
    if (currency.isSyp && usdSypRate != null && usdSypRate > 0) {
      return _int.format(roundSyp(usdValue * usdSypRate));
    }
    return _money.format(usdValue);
  }

  static String qty(num? value) => value == null ? '-' : _int.format(value);

  static String dateTime(DateTime? value) =>
      value == null ? '-' : _dateTime.format(value.toLocal());

  static String date(DateTime? value) =>
      value == null ? '-' : _date.format(value.toLocal());

  static String time(DateTime? value) =>
      value == null ? '-' : _time.format(value.toLocal());

  /// منذ كم من الوقت (بالعربية المختصرة)
  static String since(DateTime? value) {
    if (value == null) return '-';
    final diff = DateTime.now().difference(value.toLocal());
    if (diff.inSeconds < 60) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
    if (diff.inDays < 30) return 'منذ ${diff.inDays} ي';
    return date(value);
  }

  static String duration(Duration? d) {
    if (d == null) return '-';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h > 0) return '$h س $m د';
    return '$m د';
  }

  /// تنسيق رقم بصيغة نظيفة ومناسبة لحقول التعديل والإدخال (بدون أصفار عشرية زائدة).
  /// أمثلة: 1.7 -> "1.7" ، 2.0 -> "2" ، 1.75 -> "1.75" ، 0 -> "0"
  static String formatClean(num? value) {
    if (value == null) return '';
    if (value == 0) return '0';
    if (value % 1 == 0) return value.toInt().toString();
    return value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static DateTime? parse(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  static double? toDouble(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    final clean = value.toString().replaceAll(',', '.').trim();
    return double.tryParse(clean);
  }

  static int? toInt(Object? value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
