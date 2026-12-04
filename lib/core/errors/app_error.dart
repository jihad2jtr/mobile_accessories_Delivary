import 'package:supabase_flutter/supabase_flutter.dart';

/// خطأ يحمل رسالة عربية جاهزة للعرض.
class AppException implements Exception {
  AppException(this.message, {this.details});

  final String message;
  final String? details;

  @override
  String toString() => message;
}

/// تحويل أي خطأ إلى رسالة عربية واضحة للمستخدم.
///
/// رسائل `RAISE EXCEPTION` من دوال RPC تصل عبر `PostgrestException.message`
/// فتُعرض كما هي (وهي مكتوبة بالعربية أصلاً).
String describeError(Object error) {
  if (error is AppException) return error.message;

  if (error is PostgrestException) {
    final msg = error.message.trim();
    if (msg.contains('violates foreign key constraint') ||
        error.code == '23503') {
      if (msg.contains('invoices') || msg.contains('shop_id')) {
        return 'لا يمكن حذف المحل لوجود فواتير مسجلة مرتبطة به.';
      }
      if (msg.contains('vehicle_stock') || msg.contains('vehicle_id')) {
        return 'لا يمكن حذف السيارة لوجود سجلات مخزون أو بيانات مرتبطة بها.';
      }
      return 'لا يمكن إتمام عملية الحذف لارتباط هذا السجل ببيانات أخرى في النظام.';
    }
    if (msg.isNotEmpty) return msg;
    return 'خطأ في قاعدة البيانات (${error.code ?? '-'})';
  }

  if (error is AuthException) {
    return _authMessage(error);
  }

  final text = error.toString();
  if (isNetworkError(error) || text.contains('TimeoutException')) {
    return 'لا يوجد نت، حاول مرة أخرى';
  }
  return text.replaceFirst('Exception: ', '');
}

/// يحدد ما إذا كان الخطأ ناتجاً عن انقطاع الإنترنت أو تعذر الوصول للخادم.
bool isNetworkError(Object error) {
  if (error is AuthRetryableFetchException) return true;
  final lower = error.toString().toLowerCase();
  return _isNetworkErrorText(lower) || lower.contains('timeoutexception');
}

bool _isNetworkErrorText(String text) {
  final lower = text.toLowerCase();
  return lower.contains('socketexception') ||
      lower.contains('clientexception') ||
      lower.contains('failed host lookup') ||
      lower.contains('network is unreachable') ||
      lower.contains('no address associated with hostname') ||
      lower.contains('connection refused') ||
      lower.contains('connection reset') ||
      lower.contains('connection closed') ||
      lower.contains('connection timed out') ||
      lower.contains('handshakeexception') ||
      lower.contains('failed to fetch') ||
      lower.contains('xmlhttprequest') ||
      lower.contains('authretryablefetchexception') ||
      lower.contains('network error');
}

String _authMessage(AuthException error) {
  if (error is AuthRetryableFetchException) {
    return 'لا يوجد نت، حاول مرة أخرى';
  }
  final msg = error.message.toLowerCase();
  if (_isNetworkErrorText(msg) || msg.contains('network')) {
    return 'لا يوجد نت، حاول مرة أخرى';
  }
  if (msg.contains('invalid login credentials')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة';
  }
  if (msg.contains('email not confirmed')) {
    return 'لم يتم تأكيد البريد الإلكتروني بعد';
  }
  if (msg.contains('user already registered') ||
      msg.contains('already been registered')) {
    return 'هذا البريد مسجّل مسبقاً';
  }
  if (msg.contains('password should be at least')) {
    return 'كلمة المرور قصيرة جداً (6 أحرف على الأقل)';
  }
  if (msg.contains('rate limit') || msg.contains('too many')) {
    return 'محاولات كثيرة، انتظر قليلاً ثم أعد المحاولة';
  }
  return error.message.isNotEmpty ? error.message : 'فشل تسجيل الدخول';
}
