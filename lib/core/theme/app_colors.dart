import 'package:flutter/material.dart';

/// لوحة ألوان «الجملاني» — نظام 60-30-10 المتسق والشامل.
///
/// 60 % خلفيات: #F8F9FA scaffold, #FFFFFF cards بحدود #E4E4E7
/// 30 % هيكل:  #18181B (Charcoal) نصوص/AppBar/Drawer + #52525B ثانوي
/// 10 % تمييز: #F97316 (Vibrant Orange) أزرار/أيقونات نشطة/إبراز
class AppColors {
  AppColors._();

  // ═══════════════════════════════════════════════════════════════
  //  10 % ACCENT — Vibrant Orange
  // ═══════════════════════════════════════════════════════════════
  static const Color primary = Color(0xFFF97316);
  static const Color primaryDark = Color(0xFFEA580C);
  static const Color primaryLight = Color(0xFFFB923C);
  static const Color primarySoft = Color(0xFFFFF7ED);
  static const Color primaryBorder = Color(0xFFFED7AA);

  /// Amber accent kept for hero card & badges
  static const Color gold = Color(0xFFF97316);
  static const Color goldDark = Color(0xFFEA580C);
  static const Color goldLight = Color(0xFFFB923C);
  static const Color goldSoft = Color(0xFFFFF7ED);
  static const Color goldBorder = Color(0xFFFED7AA);

  static const Color amber = Color(0xFFF97316);
  static const Color badgeOrange = Color(0xFFF97316);
  static const Color accent = Color(0xFFF97316);
  static const Color accentSoft = Color(0x26F97316);
  static const Color accentBorder = Color(0x59F97316);

  /// تدرج البطاقة الرئيسية (Hero KPI Card) — Charcoal gradient
  static const LinearGradient heroDarkGradient = LinearGradient(
    colors: [Color(0xFF1F2937), Color(0xFF18181B)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// تدرج الزر المختار (Vibrant Orange)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFB923C), Color(0xFFF97316)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ═══════════════════════════════════════════════════════════════
  //  30 % STRUCTURE — Charcoal Black & Warm Grays
  // ═══════════════════════════════════════════════════════════════
  static const Color charcoal = Color(0xFF18181B);
  static const Color dockBlack = Color(0xFF18181B);
  static const Color obsidian = Color(0xFF18181B);
  static const Color dockDark = Color(0xFF18181B);
  static const Color darkSlate = Color(0xFF27272A);
  static const Color darkSlateCard = Color(0xFF27272A);
  static const Color darkSlateMuted = Color(0xFF3F3F46);
  static const Color deepInk = Color(0xFF18181B);

  // توافقية مع أسماء قديمة
  static const Color navy = Color(0xFF18181B);
  static const Color navyLight = Color(0xFF27272A);
  static const Color navyMuted = Color(0xFF71717A);

  // ═══════════════════════════════════════════════════════════════
  //  60 % BACKGROUNDS — Light mode
  // ═══════════════════════════════════════════════════════════════
  static const Color background = Color(0xFFF8F9FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF4F4F5);
  static const Color surfaceMuted = Color(0xFFE4E4E7);

  // ═══════════════════════════════════════════════════════════════
  //  DARK MODE TOKENS
  // ═══════════════════════════════════════════════════════════════
  static const Color darkBackground = Color(0xFF09090B);
  static const Color darkBackgroundAlt = Color(0xFF18181B);
  static const Color darkSurface = Color(0xFF1C1C1F);
  static const Color darkSurfaceSubtle = Color(0xFF27272A);
  static const Color darkSurfaceMuted = Color(0xFF3F3F46);
  static const Color darkBorder = Color(0xFF3F3F46);
  static const Color darkTextPrimary = Color(0xFFFAFAFA);
  static const Color darkTextSecondary = Color(0xFFA1A1AA);
  static const Color darkMuted = Color(0xFF71717A);

  // ═══════════════════════════════════════════════════════════════
  //  NEUTRAL PASTEL SURFACES (product cards)
  // ═══════════════════════════════════════════════════════════════
  static const Color pastelMint = Color(0xFFF4F4F5);
  static const Color pastelPeach = Color(0xFFFFF7ED);
  static const Color pastelIceGray = Color(0xFFF4F4F5);
  static const Color pastelLilac = Color(0xFFF4F4F5);

  // ═══════════════════════════════════════════════════════════════
  //  SEMANTIC STATUS COLORS
  // ═══════════════════════════════════════════════════════════════
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0x1F16A34A);
  static const Color successBorder = Color(0x4D16A34A);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0x26F59E0B);
  static const Color warningBorder = Color(0x59F59E0B);

  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0x26DC2626);
  static const Color dangerBorder = Color(0x59DC2626);

  static const Color draft = Color(0xFF71717A);
  static const Color draftSoft = Color(0x2671717A);

  static const Color info = Color(0xFF2563EB);
  static const Color infoSoft = Color(0x1F2563EB);
  static const Color infoBorder = Color(0x4D2563EB);

  static const Color purple = Color(0xFF7C3AED);
  static const Color purpleSoft = Color(0x1F7C3AED);
  static const Color purpleBorder = Color(0x4D7C3AED);

  // ═══════════════════════════════════════════════════════════════
  //  TEXT & BORDERS
  // ═══════════════════════════════════════════════════════════════
  static const Color textPrimary = Color(0xFF18181B);
  static const Color textSecondary = Color(0xFF52525B);
  static const Color muted = Color(0xFF71717A);
  static const Color border = Color(0xFFE4E4E7);
  static const Color borderSubtle = Color(0xFFF4F4F5);
  static const Color borderStrong = Color(0xFFD4D4D8);
  static const Color divider = Color(0xFFE4E4E7);

  // ═══════════════════════════════════════════════════════════════
  //  ADAPTIVE HELPERS (light/dark aware)
  // ═══════════════════════════════════════════════════════════════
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

  /// Drawer/AppBar background — always charcoal
  static Color ofStructure(BuildContext context) =>
      isDark(context) ? darkBackground : charcoal;

  /// Drawer item selected bg
  static Color ofSelectedTile(BuildContext context) =>
      isDark(context) ? const Color(0xFF3B1A04) : primarySoft;

  /// Drawer item selected border
  static Color ofSelectedTileBorder(BuildContext context) =>
      isDark(context) ? const Color(0xFF7C3608) : primaryBorder;

  // ═══════════════════════════════════════════════════════════════
  //  UTILITY METHODS (invoice status, payment, etc.)
  // ═══════════════════════════════════════════════════════════════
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
        'reviewed' => const Color(0xFFF0FDF4),
        'sent_to_admin' => const Color(0xFFEFF6FF),
        'draft' => const Color(0xFFFAFAFA),
        'approved' => const Color(0xFFF0FDF4),
        'printed' => const Color(0xFFFFF7ED),
        'cancelled' => const Color(0xFFFEF2F2),
        'partially_returned' => const Color(0xFFF5F3FF),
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
