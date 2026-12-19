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

  static String money(num? value) =>
      value == null ? '-' : _money.format(value);

  static String moneyWithCurrency(num? value) =>
      value == null ? '-' : '${_money.format(value)} ${AppEnv.currency}';

  static String moneySyp(num? usdValue, double? usdSypRate) {
    if (usdValue == null || usdSypRate == null || usdSypRate <= 0) return '';
    return '${_int.format((usdValue * usdSypRate).round())} ل.س';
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
      return _int.format((usdValue * usdSypRate).round());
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
