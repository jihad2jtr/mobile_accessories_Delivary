import 'package:flutter_dotenv/flutter_dotenv.dart';

/// قراءة متغيّرات البيئة من ملف `.env` مع دعم `--dart-define`.
///
/// تنبيه أمني: لا يوجد هنا أي مفتاح سري (service_role).
/// يُستخدم فقط رابط المشروع والمفتاح العام (publishable/anon).
class AppEnv {
  AppEnv._();

  static String _read(String key, {String fallback = ''}) {
    // 1) الأولوية لـ --dart-define
    const defineUrl = String.fromEnvironment('SUPABASE_URL');
    const defineKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    switch (key) {
      case 'SUPABASE_URL':
        if (defineUrl.isNotEmpty) return defineUrl;
        break;
      case 'SUPABASE_PUBLISHABLE_KEY':
        if (defineKey.isNotEmpty) return defineKey;
        break;
    }
    // 2) ثم ملف .env
    try {
      final value = dotenv.maybeGet(key);
      if (value != null && value.trim().isNotEmpty) return value.trim();
    } catch (_) {
      // الملف غير محمّل (مثلاً في الاختبارات)
    }
    return fallback;
  }

  static String get supabaseUrl => _read('SUPABASE_URL');

  static String get supabasePublishableKey =>
      _read('SUPABASE_PUBLISHABLE_KEY');

  static String get companyName =>
      _read('COMPANY_NAME', fallback: 'مسـار لتوزيع إكسسوارات الهواتف');

  static String get currency => _read('CURRENCY', fallback: r'$');

  /// هل تم ضبط الإعدادات بقيم حقيقية (وليست القيم الافتراضية)؟
  static bool get isConfigured {
    final url = supabaseUrl;
    final key = supabasePublishableKey;
    return url.startsWith('http') &&
        !url.contains('YOUR-PROJECT-REF') &&
        key.isNotEmpty &&
        !key.contains('YOUR-');
  }
}
