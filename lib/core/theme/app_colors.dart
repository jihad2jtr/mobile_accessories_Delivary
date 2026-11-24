import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» / «الجملاني» — هوية «الورق الدافئ والتراكوتا».
///
/// نظام لوني هادئ ومتماسك: برتقالي محروق مائل للحمرة كلون أساسي،
/// ورمادي دافئ عميق للنصوص، وخلفيات ورقية كريمية، مع ألوان حالة
/// منخفضة التشبّع تحافظ على الوضوح دون إجهاد العين.
///
/// جميع الألوان تُدار من هنا فقط. لتغيير الهوية لاحقاً يكفي تعديل
/// قيم هذه الفئة، وستنعكس تلقائياً على كل الشاشات والمكوّنات.
class AppColors {
  AppColors._();

  // ─── الأساسية: برتقالي تراكوتا محروق ───
  static const Color primary = Color(0xFFBE4B2A); // لون العلامة الأساسي
  static const Color primaryDark = Color(0xFF9C3A1F); // حالة الضغط
  static const Color primaryLight = Color(0xFFD96F4C); // لمسات فاتحة
  static const Color primarySoft = Color(0xFFFBEEE8); // خلفية ناعمة للعناصر النشطة
  static const Color primaryBorder = Color(0xFFEEC9B9);

  // ─── الحبر الدافئ (بديل الكحلي القديم بنفس الأسماء للتوافق) ───
  static const Color navy = Color(0xFF2B211C); // نص أساسي بنّي فحمي عميق
  static const Color navyLight = Color(0xFF3D3029);
  static const Color navyMuted = Color(0xFF5A4B42);

  // ─── الخلفيات والأسطح الورقية ───
  static const Color background = Color(0xFFF7F3EF); // ورق دافئ مريح
  static const Color surface = Color(0xFFFFFFFF); // أسطح بيضاء نقية
  static const Color surfaceSubtle = Color(0xFFF2ECE6); // أسطح ثانوية دافئة
  static const Color surfaceMuted = Color(0xFFECE4DC);

  // ─── الحالات الدلالية (درجات أرضية متزنة) ───
  static const Color success = Color(0xFF2F7D5C);
  static const Color successSoft = Color(0xFFEDF6F1);
  static const Color successBorder = Color(0xFFC6E3D4);

  static const Color warning = Color(0xFFA76A14);
  static const Color warningSoft = Color(0xFFFBF3E3);
  static const Color warningBorder = Color(0xFFECD8AE);

  static const Color danger = Color(0xFFB33939);
  static const Color dangerSoft = Color(0xFFFBEDED);
  static const Color dangerBorder = Color(0xFFEDC6C6);

  static const Color info = Color(0xFF3F6C8A);
  static const Color infoSoft = Color(0xFFEEF3F7);
  static const Color infoBorder = Color(0xFFCADBE5);

  static const Color accent = Color(0xFF4E7A72); // أخضر مزرق هادئ
  static const Color accentSoft = Color(0xFFEEF5F3);
  static const Color accentBorder = Color(0xFFC9DED9);

  static const Color purple = Color(0xFF6E5A86);
  static const Color purpleSoft = Color(0xFFF3EFF7);
  static const Color purpleBorder = Color(0xFFDCD2E8);

  // ─── المحايدة والحدود ───
  static const Color textPrimary = Color(0xFF2B211C);
  static const Color textSecondary = Color(0xFF6B5A50);
  static const Color muted = Color(0xFF857166);
  static const Color border = Color(0xFFE7DED6);
  static const Color borderSubtle = Color(0xFFF1EAE4);
  static const Color borderStrong = Color(0xFFD5C8BD);
  static const Color divider = Color(0xFFEFE8E1);

  // ─── الأسطح الداكنة ───
  static const Color deepInk = Color(0xFF2B211C);

  /// لون الحالة حسب نوع الفاتورة
  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => success,
        'sent_to_admin' => info,
        'draft' => warning,
        'approved' => success,
        'printed' => accent,
        'cancelled' => danger,
        'partially_returned' => purple,
        _ => muted,
      };

  /// خلفية الطرف المخصص لحالة الطلب/الفاتورة
  static Color invoiceStatusBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => successSoft,
        'sent_to_admin' => infoSoft,
        'draft' => warningSoft,
        'approved' => successSoft,
        'printed' => accentSoft,
        'cancelled' => dangerSoft,
        'partially_returned' => purpleSoft,
        _ => surfaceSubtle,
      };

  /// لون خلفية بطاقة الفاتورة (تظليل خفيف جداً)
  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF4FAF7),
        'sent_to_admin' => const Color(0xFFF4F7F9),
        'draft' => const Color(0xFFFCF7EC),
        'approved' => const Color(0xFFF4FAF7),
        'printed' => const Color(0xFFF2F7F5),
        'cancelled' => const Color(0xFFFCF4F4),
        'partially_returned' => const Color(0xFFF8F4FA),
        _ => surface,
      };

  /// لون إطار بطاقة الفاتورة
  static Color invoiceCardBorder(String dbStatus) => switch (dbStatus) {
        'reviewed' => successBorder,
        'sent_to_admin' => infoBorder,
        'draft' => warningBorder,
        'approved' => successBorder,
        'printed' => accentBorder,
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
        _ => surfaceSubtle,
      };

  /// لون حركة المخزون
  static Color movementColor(String type, int quantity) {
    if (quantity > 0) return success;
    if (quantity < 0) return danger;
    return muted;
  }
}
