import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» / «الجملاني» — هوية «الدمعة العضوية والباستيل الداكن».
///
/// نظام لوني عصري فخم:
/// - برتقالي حيوي متوهج #F37A20 مع تدرج للزر الرئيسي (+).
/// - كحلي فحمي عميق #192231 للنصوص والكبسولات الداكنة.
/// - خلفية ورقية عاجية دافئة #FBF9F5 مريحة تحت أشعة الشمس.
/// - خلفيات باستيل ناعمة لكروت المنتجات (نعناعي، خوخي، ثلجي، ليلكي).
/// - ألوان حالات دلالية واضحة ومتوازنة.
class AppColors {
  AppColors._();

  // ─── الأساسية: برتقالي حيوي وتدرجه ───
  static const Color primary = Color(0xFFF37A20); // لون العلامة وأزرار الحث على الشراء
  static const Color primaryDark = Color(0xFFE66C12); // حالة الضغط ونهاية التدرج
  static const Color primaryLight = Color(0xFFFF8C38); // بداية التدرج ولمسات فاتحة
  static const Color primarySoft = Color(0xFFFEF3EB); // خلفية ناعمة خفيفة بلون الخوخ
  static const Color primaryBorder = Color(0xFFFCD9C0);

  /// تدرج الزر الرئيسي العائم (+)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFF8C38), Color(0xFFE66C12)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─── الكحلي الفحمي العميق (Dark Slate / Charcoal) ───
  static const Color darkSlate = Color(0xFF192231); // نصوص أساسية وكبسولات السعر
  static const Color darkSlateCard = Color(0xFF1F2937); // الرؤوس الداكنة
  static const Color darkSlateMuted = Color(0xFF2D3748);

  // أسماء التوافق القديمة (navy)
  static const Color navy = Color(0xFF192231);
  static const Color navyLight = Color(0xFF1F2937);
  static const Color navyMuted = Color(0xFF4B5563);

  // ─── الخلفيات والأسطح الورقية ───
  static const Color background = Color(0xFFFBF9F5); // خلفية دافئة عاجية ناعمة مريحة للشمس
  static const Color surface = Color(0xFFFFFFFF); // أسطح بيضاء نقية
  static const Color surfaceSubtle = Color(0xFFF7F5F0); // أسطح ثانوية ناعمة
  static const Color surfaceMuted = Color(0xFFECEAE4);

  // ─── خلفيات كروت المنتجات الباستيل (Product Card Pastels) ───
  static const Color pastelMint = Color(0xFFEBF6F2);    // سماعات وملحقات صوت
  static const Color pastelPeach = Color(0xFFFDF1E6);   // شواحن جدارية وبطاريات
  static const Color pastelIceGray = Color(0xFFECEEF2); // كيابل وتوصيلات
  static const Color pastelLilac = Color(0xFFEFEFF8);   // كفرات وحمايات

  // ─── الحالات الدلالية ───
  static const Color success = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFE6F8EF);
  static const Color successBorder = Color(0xFFA7F3D0);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color warningBorder = Color(0xFFFDE68A);

  static const Color danger = Color(0xFFEF4444);
  static const Color dangerSoft = Color(0xFFFEE2E2);
  static const Color dangerBorder = Color(0xFFFECACA);

  static const Color draft = Color(0xFF6B7280);
  static const Color draftSoft = Color(0xFFF3F4F6);

  static const Color info = Color(0xFF3B82F6);
  static const Color infoSoft = Color(0xFFEFF6FF);
  static const Color infoBorder = Color(0xFFBFDBFE);

  static const Color accent = Color(0xFF10B981);
  static const Color accentSoft = Color(0xFFE6F8EF);
  static const Color accentBorder = Color(0xFFA7F3D0);

  static const Color purple = Color(0xFF8B5CF6);
  static const Color purpleSoft = Color(0xFFF5F3FF);
  static const Color purpleBorder = Color(0xFFDDD6FE);

  // ─── المحايدة والحدود ───
  static const Color textPrimary = Color(0xFF192231);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color muted = Color(0xFF9CA3AF);
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderSubtle = Color(0xFFF3F4F6);
  static const Color borderStrong = Color(0xFFD1D5DB);
  static const Color divider = Color(0xFFE5E7EB);

  // ─── الأسطح الداكنة ───
  static const Color deepInk = Color(0xFF192231);

  /// لون الباستيل المناسب للمنتج بناءً على تصنيفه أو اسمه
  static Color productPastel(String? category, [int salt = 0]) {
    final cat = (category ?? '').toLowerCase();
    if (cat.contains('سماع') || cat.contains('audio') || cat.contains('head') || cat.contains('ear')) {
      return pastelMint;
    }
    if (cat.contains('شاحن') || cat.contains('charger') || cat.contains('power') || cat.contains('بطار')) {
      return pastelPeach;
    }
    if (cat.contains('كيبل') || cat.contains('كابل') || cat.contains('cable') || cat.contains('سلك')) {
      return pastelIceGray;
    }
    if (cat.contains('كفر') || cat.contains('غطاء') || cat.contains('حماي') || cat.contains('case') || cat.contains('glass')) {
      return pastelLilac;
    }
    const pastels = [pastelMint, pastelPeach, pastelIceGray, pastelLilac];
    return pastels[(salt.abs()) % pastels.length];
  }

  /// لون الحالة حسب نوع الفاتورة
  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => success,
        'sent_to_admin' => info,
        'draft' => draft,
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
        'draft' => draftSoft,
        'approved' => successSoft,
        'printed' => accentSoft,
        'cancelled' => dangerSoft,
        'partially_returned' => purpleSoft,
        _ => surfaceSubtle,
      };

  /// لون خلفية بطاقة الفاتورة
  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF4FAF7),
        'sent_to_admin' => const Color(0xFFF4F7FB),
        'draft' => const Color(0xFFFAFAFA),
        'approved' => const Color(0xFFF4FAF7),
        'printed' => const Color(0xFFF2F9F5),
        'cancelled' => const Color(0xFFFDF4F4),
        'partially_returned' => const Color(0xFFF8F4FA),
        _ => surface,
      };

  /// لون إطار بطاقة الفاتورة
  static Color invoiceCardBorder(String dbStatus) => switch (dbStatus) {
        'reviewed' => successBorder,
        'sent_to_admin' => infoBorder,
        'draft' => border,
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
