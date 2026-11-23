import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» — برتقالي رئيسي + كحلي + خلفية فاتحة دافئة.
class AppColors {
  AppColors._();

  // الأساسية
  static const Color primary = Color(0xFFF36B0A);
  static const Color primaryDark = Color(0xFFCF5805);
  static const Color primaryLight = Color(0xFFFF9A4D);
  static const Color navy = Color(0xFF172033);
  static const Color navyLight = Color(0xFF27324A);
  static const Color background = Color(0xFFFAF9F7);
  static const Color surface = Color(0xFFFFFFFF);

  // الحالات
  static const Color success = Color(0xFF1F9D6B);
  static const Color accent = Color(0xFF10B981);
  static const Color warning = Color(0xFFE0A21B);
  static const Color danger = Color(0xFFDC3545);
  static const Color info = Color(0xFF2C7BE5);
  static const Color purple = Color(0xFF7C3AED);

  // محايدة
  static const Color muted = Color(0xFF8A8F98);
  static const Color border = Color(0xFFE7E4DF);
  static const Color divider = Color(0xFFEFEDEA);

  // التدرجات
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primaryLight],
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
  );

  static const LinearGradient navyGradient = LinearGradient(
    colors: [navy, navyLight],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );

  /// لون الحالة حسب نوع الفاتورة
  /// - أخضر: تم مراجعته من الإدارة
  /// - أزرق: مرسلة للإدارة
  /// - برتقالي إلى أصفر: لم يتم إرساله للإدارة (مسودة، معتمدة، مطبوعة)
  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFF16A34A), // أخضر - تمت المراجعة من الإدارة
        'sent_to_admin' => const Color(0xFF2563EB), // أزرق - مرسلة للإدارة
        'draft' => const Color(0xFFD97706), // أصفر كهرماني - مسودة (لم تُرسل)
        'approved' => const Color(0xFFEA580C), // برتقالي دافئ - معتمدة (لم تُرسل)
        'printed' => const Color(0xFFF59E0B), // أصفر برتقالي - مطبوعة (لم تُرسل)
        'cancelled' => const Color(0xFFDC2626), // أحمر - ملغاة
        'partially_returned' => const Color(0xFF7C3AED), // بنفسجي - مرتجع جزئي
        _ => muted,
      };

  /// خلفية الطرف المخصص لحالة الطلب/الفاتورة (الجزء الأخير الملون)
  static Color invoiceStatusBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFDCFCE7), // أخضر ناعم - تمت المراجعة من الإدارة
        'sent_to_admin' => const Color(0xFFDBEAFE), // أزرق ناعم - مرسلة للإدارة
        'draft' => const Color(0xFFFEF3C7), // أصفر كهرماني ناعم - لم تُرسل
        'approved' => const Color(0xFFFFEDD5), // برتقالي ناعم - لم تُرسل
        'printed' => const Color(0xFFFEF3C7), // كهرماني ناعم - لم تُرسل
        'cancelled' => const Color(0xFFFEE2E2), // أحمر ناعم
        'partially_returned' => const Color(0xFFF3E8FF), // بنفسجي ناعم
        _ => const Color(0xFFF3F4F6),
      };

  /// لون خلفية بطاقة/مستطيل الفاتورة حسب حالتها
  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF0FDF4), // خلفية خضراء ناعمة جداً
        'sent_to_admin' => const Color(0xFFEFF6FF), // خلفية زرقاء فاتحة ناعمة
        'draft' => const Color(0xFFFFFBEB), // خلفية كهرمانية فاتحة دافئة
        'approved' => const Color(0xFFFFF7ED), // خلفية برتقالية فاتحة دافئة
        'printed' => const Color(0xFFFFFBEB), // خلفية كهرمانية فاتحة
        'cancelled' => const Color(0xFFFEF2F2), // خلفية حمراء باهتة
        'partially_returned' => const Color(0xFFFAF5FF), // خلفية بنفسجية باهتة
        _ => surface,
      };

  /// لون إطار بطاقة/مستطيل الفاتورة حسب حالتها
  static Color invoiceCardBorder(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFF86EFAC), // إطار أخضر ناعم وواضح
        'sent_to_admin' => const Color(0xFF93C5FD), // إطار أزرق ناعم وواضح
        'draft' => const Color(0xFFFDE68A), // إطار كهرماني ناعم
        'approved' => const Color(0xFFFED7AA), // إطار برتقالي ناعم
        'printed' => const Color(0xFFFDE68A), // إطار أصفر كهرماني ناعم
        'cancelled' => const Color(0xFFFECACA), // إطار أحمر ناعم
        'partially_returned' => const Color(0xFFDDD6FE), // إطار بنفسجي ناعم
        _ => border,
      };

  /// لون حالة الدفع (مدفوعة، جزئياً، غير مدفوعة)
  static Color paymentStatus(String dbStatus) => switch (dbStatus) {
        'paid' => const Color(0xFF16A34A), // أخضر - مدفوعة
        'partial' => const Color(0xFFD97706), // أصفر/برتقالي - جزئي
        'unpaid' => const Color(0xFFDC2626), // أحمر - غير مدفوعة
        _ => muted,
      };

  /// خلفية الطرف المخصص لحالة الدفع
  static Color paymentStatusBg(String dbStatus) => switch (dbStatus) {
        'paid' => const Color(0xFFDCFCE7), // أخضر فاتح
        'partial' => const Color(0xFFFEF3C7), // أصفر/كهرماني فاتح
        'unpaid' => const Color(0xFFFEE2E2), // أحمر فاتح
        _ => const Color(0xFFF3F4F6),
      };

  /// لون حركة المخزون
  static Color movementColor(String type, int quantity) {
    if (quantity > 0) return success;
    if (quantity < 0) return danger;
    return muted;
  }
}
