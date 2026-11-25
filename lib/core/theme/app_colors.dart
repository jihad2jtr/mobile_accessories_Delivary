import 'package:flutter/material.dart';

/// لوحة ألوان «مسار» / «الجملاني» — نظام التصميم الداكن الفاخر (Premium Modern Dark Theme)
/// مع دعم كامل للوضع النهاري الكريمي.
class AppColors {
  AppColors._();

  // ─── اللون المميز الرئيسي: أصفر كهرماني وذهبي راقٍ (#F59E0B / #FBBF24) ───
  static const Color gold = Color(0xFFFBBF24);
  static const Color goldDark = Color(0xFFD97706);
  static const Color goldLight = Color(0xFFFDE68A);
  static const Color goldSoft = Color(0xFFFFFBEB);
  static const Color goldBorder = Color(0xFFFDE68A);

  static const Color amber = Color(0xFFF59E0B);
  static const Color badgeOrange = Color(0xFFF59E0B);

  static const Color primary = Color(0xFFF59E0B);
  static const Color primaryDark = Color(0xFFD97706);
  static const Color primaryLight = Color(0xFFFBBF24);
  static const Color primarySoft = Color(0xFFFFFBEB);
  static const Color primaryBorder = Color(0xFFFCD34D);

  /// تدرج البطاقة الرئيسية الفاخرة (Hero KPI Card)
  static const LinearGradient heroDarkGradient = LinearGradient(
    colors: [Color(0xFF1A2332), Color(0xFF0F141C)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// تدرج الزر المختار (أصفر كهرماني دافئ)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ─── ألوان الداكن العميق (Deep Obsidian / Charcoal Navy) ───
  static const Color dockBlack = Color(0xFF0F141C);
  static const Color obsidian = Color(0xFF0B0F17);
  static const Color dockDark = Color(0xFF0F141C);
  static const Color darkSlate = Color(0xFF161F2E);
  static const Color darkSlateCard = Color(0xFF1A2332);
  static const Color darkSlateMuted = Color(0xFF253347);

  // أسماء التوافق
  static const Color navy = Color(0xFF18181B);
  static const Color navyLight = Color(0xFF1A2332);
  static const Color navyMuted = Color(0xFF64748B);

  // ─── الوضع النهاري (كريمي ناعم غير مائل للأصفر) ───
  static const Color background = Color(0xFFFAF9F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF3F2EE);
  static const Color surfaceMuted = Color(0xFFE7E5E0);

  // ─── الوضع الداكن (Premium Modern Dark Tokens) ───
  static const Color darkBackground = Color(0xFF0B0F17); // #0B0F17
  static const Color darkBackgroundAlt = Color(0xFF0F141C); // #0F141C
  static const Color darkSurface = Color(0xFF161F2E); // #161F2E
  static const Color darkSurfaceSubtle = Color(0xFF1A2332); // #1A2332
  static const Color darkSurfaceMuted = Color(0xFF222E40);
  static const Color darkBorder = Color(0xFF253347); // #253347
  static const Color darkTextPrimary = Color(0xFFFFFFFF); // #FFFFFF
  static const Color darkTextSecondary = Color(0xFF8E9EB5); // #8E9EB5
  static const Color darkMuted = Color(0xFF64748B); // #64748B

  // ─── أسطح محايدة للكروت ───
  static const Color pastelMint = Color(0xFFF6F5F2);
  static const Color pastelPeach = Color(0xFFFFFBEB);
  static const Color pastelIceGray = Color(0xFFF3F3F1);
  static const Color pastelLilac = Color(0xFFF7F6F3);

  // ─── الحالات الدلالية ───
  static const Color success = Color(0xFF10B981); // أخضر زمردي نيون
  static const Color successSoft = Color(0x1F10B981);
  static const Color successBorder = Color(0x4D10B981);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0x26F59E0B);
  static const Color warningBorder = Color(0x59F59E0B);

  static const Color danger = Color(0xFFEF4444); // أحمر مرجاني
  static const Color dangerSoft = Color(0x26EF4444); // rgba(239, 68, 68, 0.15)
  static const Color dangerBorder = Color(0x59EF4444);

  static const Color draft = Color(0xFF8E9EB5);
  static const Color draftSoft = Color(0x268E9EB5);

  static const Color info = Color(0xFF38BDF8);
  static const Color infoSoft = Color(0x1F38BDF8);
  static const Color infoBorder = Color(0x4D38BDF8);

  static const Color accent = Color(0xFFFBBF24);
  static const Color accentSoft = Color(0x26FBBF24);
  static const Color accentBorder = Color(0x59FBBF24);

  static const Color purple = Color(0xFFA78BFA);
  static const Color purpleSoft = Color(0x1FA78BFA);
  static const Color purpleBorder = Color(0x4DA78BFA);

  // ─── النصوص والحدود ───
  static const Color textPrimary = Color(0xFF18181B);
  static const Color textSecondary = Color(0xFF52525B);
  static const Color muted = Color(0xFF8E8E93);
  static const Color border = Color(0xFFE7E5E0);
  static const Color borderSubtle = Color(0xFFF2F0EB);
  static const Color borderStrong = Color(0xFFD4D1C8);
  static const Color divider = Color(0xFFE7E5E0);

  // ─── الأسطح الداكنة ───
  static const Color deepInk = Color(0xFF0F141C);

  // ─── دوال مساعدة متوافقة مع الوضع الليلي والنهاري ───
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color ofBg(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color ofSurface(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color ofSurfaceSubtle(BuildContext context) =>
      isDark(context) ? darkSurfaceSubtle : surfaceSubtle;

  static Color ofBorder(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color ofTextPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color ofTextSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color ofMuted(BuildContext context) =>
      isDark(context) ? darkMuted : muted;

  static Color productPastel(String? category, [int salt = 0]) {
    const surfaces = [pastelMint, pastelPeach, pastelIceGray, pastelLilac];
    return surfaces[(salt.abs()) % surfaces.length];
  }

  static Color invoiceStatus(String dbStatus) => switch (dbStatus) {
        'reviewed' => success,
        'sent_to_admin' => info,
        'draft' => draft,
        'approved' => success,
        'printed' => primary,
        'cancelled' => danger,
        'partially_returned' => purple,
        _ => muted,
      };

  static Color invoiceStatusBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => successSoft,
        'sent_to_admin' => infoSoft,
        'draft' => draftSoft,
        'approved' => successSoft,
        'printed' => warningSoft,
        'cancelled' => dangerSoft,
        'partially_returned' => purpleSoft,
        _ => surfaceSubtle,
      };

  static Color invoiceCardBg(String dbStatus) => switch (dbStatus) {
        'reviewed' => const Color(0xFFF4FAF6),
        'sent_to_admin' => const Color(0xFFF4F7FA),
        'draft' => const Color(0xFFFAFAFA),
        'approved' => const Color(0xFFF4FAF6),
        'printed' => const Color(0xFFFFFBEB),
        'cancelled' => const Color(0xFFFDF4F4),
        'partially_returned' => const Color(0xFFF8F4FA),
        _ => surface,
      };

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

  static Color paymentStatus(String dbStatus) => switch (dbStatus) {
        'paid' => success,
        'partial' => warning,
        'unpaid' => danger,
        _ => muted,
      };

  static Color paymentStatusBg(String dbStatus) => switch (dbStatus) {
        'paid' => successSoft,
        'partial' => warningSoft,
        'unpaid' => dangerSoft,
        _ => surfaceSubtle,
      };

  static Color movementColor(String type, int quantity) {
    if (quantity > 0) return success;
    if (quantity < 0) return danger;
    return muted;
  }
}
