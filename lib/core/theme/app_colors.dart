import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» / «الجملاني» — الهوية التنفيذية الفاخرة (Executive Matte & Gold).
///
/// نظام لوني مريح للعين وعصري:
/// - خلفية كريمية دافئة وهادئة #F6F5F0 لتقليل إجهاد العين.
/// - أسطح بطاقات بيضاء نقية #FFFFFF بحدود ناعمة #E8E6DF.
/// - كحلي فحمي داكن #151D28 -> #10161F للبطاقات الرئيسية البارزة.
/// - ذهبي دافئ #E5C158 للعناصر النشطة والرموز الفاخرة، وكهرماني #E67E22 للتفاصيل التفاعلية.
/// - أسود فحمي #18181B للنصوص الرئيسية، ورمادي داكن #52525B، وفاتح #8E8E93.
class AppColors {
  AppColors._();

  // ─── الذهبي الدافئ والكهرماني (Brand Gold & Amber) ───
  static const Color gold = Color(0xFFE5C158);
  static const Color goldDark = Color(0xFFC9A234);
  static const Color goldLight = Color(0xFFF3D98B);
  static const Color goldSoft = Color(0xFFFDF8E8);
  static const Color goldBorder = Color(0xFFEDD99B);

  static const Color amber = Color(0xFFE67E22);
  static const Color badgeOrange = Color(0xFFD97724);

  // اللون الأساسي التفاعلي
  static const Color primary = Color(0xFFE67E22);
  static const Color primaryDark = Color(0xFFC8640D);
  static const Color primaryLight = Color(0xFFE5C158);
  static const Color primarySoft = Color(0xFFFDF6EA);
  static const Color primaryBorder = Color(0xFFF3D5A5);

  /// تدرج البطاقة الرئيسية الفاخرة (Primary Dark Card)
  static const LinearGradient heroDarkGradient = LinearGradient(
    colors: [Color(0xFF151D28), Color(0xFF10161F)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// تدرج الزر الذهبي/الكهرماني
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFE5C158), Color(0xFFD4A338)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─── الفحمي والكحلي الداكن (Obsidian & Dark Navy) ───
  static const Color obsidian = Color(0xFF18181B);
  static const Color dockDark = Color(0xFF161616);
  static const Color darkSlate = Color(0xFF151D28);
  static const Color darkSlateCard = Color(0xFF10161F);
  static const Color darkSlateMuted = Color(0xFF273140);

  // أسماء التوافق
  static const Color navy = Color(0xFF18181B);
  static const Color navyLight = Color(0xFF273140);
  static const Color navyMuted = Color(0xFF52525B);

  // ─── الخلفيات والأسطح الكريمية والبيضاء ───
  static const Color background = Color(0xFFF6F5F0); // كريمي دافئ وهادئ جداً
  static const Color surface = Color(0xFFFFFFFF); // أبيض نقي
  static const Color surfaceSubtle = Color(0xFFF1EFE8);
  static const Color surfaceMuted = Color(0xFFE8E6DF);

  // ─── أسطح محايدة دافئة للكروت (بدلاً من الباستيل المتعدد) ───
  static const Color pastelMint = Color(0xFFF6F5F0);
  static const Color pastelPeach = Color(0xFFFDF8E8);
  static const Color pastelIceGray = Color(0xFFF3F2EE);
  static const Color pastelLilac = Color(0xFFF7F5EF);

  // ─── الحالات الدلالية ───
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFECFDF3);
  static const Color successBorder = Color(0xFFBBF7D0);

  static const Color warning = Color(0xFFD97724);
  static const Color warningSoft = Color(0xFFFEF6E7);
  static const Color warningBorder = Color(0xFFF7DDA8);

  static const Color danger = Color(0xFFD9383A); // أحمر هادئ للتنبيهات الحرجة
  static const Color dangerSoft = Color(0xFFFDECEC); // خلفية وردية ناعمة
  static const Color dangerBorder = Color(0xFFF8C7C8);

  static const Color draft = Color(0xFF6B7280);
  static const Color draftSoft = Color(0xFFF3F4F6);

  static const Color info = Color(0xFF1E3A5F);
  static const Color infoSoft = Color(0xFFEEF3F8);
  static const Color infoBorder = Color(0xFFCBD8E6);

  static const Color accent = Color(0xFFE5C158);
  static const Color accentSoft = Color(0xFFFDF8E8);
  static const Color accentBorder = Color(0xFFEDD99B);

  static const Color purple = Color(0xFF6D28D9);
  static const Color purpleSoft = Color(0xFFF5F3FF);
  static const Color purpleBorder = Color(0xFFDDD6FE);

  // ─── النصوص والحدود ───
  static const Color textPrimary = Color(0xFF18181B); // أسود فحمي
  static const Color textSecondary = Color(0xFF52525B); // رمادي داكن
  static const Color muted = Color(0xFF8E8E93); // رمادي فاتح للتسميات الفرعية
  static const Color border = Color(0xFFE8E6DF); // حدود ناعمة 1px
  static const Color borderSubtle = Color(0xFFF1EFE8);
  static const Color borderStrong = Color(0xFFD6D3C9);
  static const Color divider = Color(0xFFE8E6DF);

  // ─── الأسطح الداكنة ───
  static const Color deepInk = Color(0xFF151D28);

  /// خلفية محايدة ناعمة لبطاقة المنتج
  static Color productPastel(String? category, [int salt = 0]) {
    const surfaces = [pastelMint, pastelPeach, pastelIceGray, pastelLilac];
    return surfaces[(salt.abs()) % surfaces.length];
  }

  /// لون الحالة حسب نوع الفاتورة
  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => success,
        'sent_to_admin' => info,
        'draft' => draft,
        'approved' => success,
        'printed' => primaryDark,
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
        'printed' => primarySoft,
        'cancelled' => dangerSoft,
        'partially_returned' => purpleSoft,
        _ => surfaceSubtle,
      };

  /// لون خلفية بطاقة الفاتورة
  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF4FAF6),
        'sent_to_admin' => const Color(0xFFF4F7FA),
        'draft' => const Color(0xFFFAFAFA),
        'approved' => const Color(0xFFF4FAF6),
        'printed' => const Color(0xFFFCF8F0),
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
        'printed' => primaryBorder,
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
