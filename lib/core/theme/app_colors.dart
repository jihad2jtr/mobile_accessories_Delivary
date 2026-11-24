import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» / «الجملاني» — هوية حديثة فاخرة وهادئة للعين (Royal Sapphire & Cool Slate).
///
/// تم استبدال الألوان القديمة بالكامل بنظام ألوان عصري يجمع بين الأزرق الملكي النيلي (Royal Sapphire)،
/// ودرجات الرمادي الكحلي الهادئ (Slate Titanium)، وخلفيات باردة نقية ومريحة تقلل إجهاد العين
/// بنسبة 100% أثناء العمل اليومي وتمنح التطبيق طابعاً تقنياً ومؤسسياً رفيع المستوى.
class AppColors {
  AppColors._();

  // ─── الأساسية (الأزرق الملكي والنيلي الفاخر) ───
  static const Color primary = Color(0xFF2563EB); // أزرق ملكي عصري ومريح للعين
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color primaryLight = Color(0xFF3B82F6);
  static const Color primarySoft = Color(0xFFEFF6FF); // خلفية ناعمة جداً للعناصر النشطة
  static const Color primaryBorder = Color(0xFFBFDBFE);

  // ─── درجات الكحلي / Slate Titanium ───
  static const Color navy = Color(0xFF0F172A); // كحلي غامق فخم للنصوص والعناوين
  static const Color navyLight = Color(0xFF1E293B);
  static const Color navyMuted = Color(0xFF334155);

  // ─── الخلفيات والأسطح ───
  static const Color background = Color(0xFFF8FAFC); // خلفية التطبيق العامة الباردة والمريحة
  static const Color surface = Color(0xFFFFFFFF); // أسطح الكروت والقوائم البيضاء النقية
  static const Color surfaceSubtle = Color(0xFFF1F5F9); // أسطح ناعمة محايدة

  // ─── الحالات الدلالية المتزنة ───
  static const Color success = Color(0xFF10B981); // أخضر زمردي هادئ
  static const Color successSoft = Color(0xFFECFDF5);
  static const Color successBorder = Color(0xFFA7F3D0);

  static const Color accent = Color(0xFF0EA5E9); // سماوي حديث
  static const Color accentSoft = Color(0xFFF0F9FF);

  static const Color warning = Color(0xFFF59E0B); // كهرماني ذهبي متزن
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color warningBorder = Color(0xFFFDE68A);

  static const Color danger = Color(0xFFEF4444); // أحمر قرمزي ناعم غير حاد
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);

  static const Color info = Color(0xFF0284C7); // أزرق بحري
  static const Color infoSoft = Color(0xFFF0F9FF);
  static const Color infoBorder = Color(0xFFBAE6FD);

  static const Color purple = Color(0xFF8B5CF6); // بنفسجي خزامى
  static const Color purpleSoft = Color(0xFFF5F3FF);
  static const Color purpleBorder = Color(0xFFDDD6FE);

  // ─── المحايدة والحدود ───
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color muted = Color(0xFF94A3B8);
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderSubtle = Color(0xFFF1F5F9);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color divider = Color(0xFFF1F5F9);

  // ─── التدرجات المدروسة ───
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
  );

  static const LinearGradient navyGradient = LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );

  /// لون الحالة حسب نوع الفاتورة
  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => success,
        'sent_to_admin' => primary,
        'draft' => warning,
        'approved' => const Color(0xFF0284C7),
        'printed' => const Color(0xFF6366F1),
        'cancelled' => danger,
        'partially_returned' => purple,
        _ => muted,
      };

  /// خلفية الطرف المخصص لحالة الطلب/الفاتورة
  static Color invoiceStatusBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => successSoft,
        'sent_to_admin' => primarySoft,
        'draft' => warningSoft,
        'approved' => const Color(0xFFF0F9FF),
        'printed' => const Color(0xFFEEF2FF),
        'cancelled' => dangerSoft,
        'partially_returned' => purpleSoft,
        _ => const Color(0xFFF8FAFC),
      };

  /// لون خلفية بطاقة الفاتورة
  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF0FDF4),
        'sent_to_admin' => const Color(0xFFEFF6FF),
        'draft' => const Color(0xFFFFFBEB),
        'approved' => const Color(0xFFF0F9FF),
        'printed' => const Color(0xFFEEF2FF),
        'cancelled' => const Color(0xFFFEF2F2),
        'partially_returned' => const Color(0xFFFAF5FF),
        _ => surface,
      };

  /// لون إطار بطاقة الفاتورة
  static Color invoiceCardBorder(String dbStatus) => switch (dbStatus) {
        'reviewed' => successBorder,
        'sent_to_admin' => primaryBorder,
        'draft' => warningBorder,
        'approved' => const Color(0xFFBAE6FD),
        'printed' => const Color(0xFFC7D2FE),
        'cancelled' => dangerBorder,
        'partially_returned' => purpleBorder,
        _ => border,
      };

  /// لون حالة الدفع
  static Color paymentStatus(String dbStatus) => switch (dbStatus) {
        'paid' => success,
        'partial' => warning,
        'unpaid' => danger,
        _ => muted,
      };

  /// خلفية حالة الدفع
  static Color paymentStatusBg(String dbStatus) => switch (dbStatus) {
        'paid' => successSoft,
        'partial' => warningSoft,
        'unpaid' => dangerSoft,
        _ => const Color(0xFFF8FAFC),
      };

  /// لون حركة المخزون
  static Color movementColor(String type, int quantity) {
    if (quantity > 0) return success;
    if (quantity < 0) return danger;
    return muted;
  }
}
