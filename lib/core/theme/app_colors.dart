import 'package:flutter/material.dart';

/// لوحة ألوان «الجملاني» — الهوية الجديدة المتوازنة والمريحة للعين.
///
/// 60 % خلفيات: #F8FAFC scaffold, #FFFFFF cards بحدود #E2E8F0
/// 30 % هيكل:  #1E293B (Deep Slate Navy) للشريط الجانبي والتنقل السفلي
/// 10 % تمييز: #F97316 → #F43F5E (Coral-Orange) للأزرار والعناصر النشطة
class AppColors {
  AppColors._();

  // ═══════════════════════════════════════════════════════════════
  //  10 % ACCENT — Coral-Orange
  // ═══════════════════════════════════════════════════════════════
  static const Color primary = Color(0xFFF97316);
  static const Color primaryDark = Color(0xFFEA580C);
  static const Color primaryLight = Color(0xFFFB923C);
  static const Color primarySoft = Color(0xFFFFF7ED);
  static const Color primaryBorder = Color(0xFFFED7AA);
  static const Color primarySoftDark = Color(0xFF431407);
  static const Color primaryBorderDark = Color(0xFF9A3412);

  // ═══════════════════════════════════════════════════════════════
  //  ACCENT FAMILY — Coral Rose · Teal · Sky Blue
  // ═══════════════════════════════════════════════════════════════
  static const Color coral = Color(0xFFF43F5E);
  static const Color coralDark = Color(0xFFE11D48);
  static const Color coralLight = Color(0xFFFB7185);
  static const Color coralSoft = Color(0xFFFFF1F2);
  static const Color coralBorder = Color(0xFFFECDD3);

  static const Color teal = Color(0xFF14B8A6);
  static const Color tealDark = Color(0xFF0F766E);
  static const Color tealLight = Color(0xFF5EEAD4);
  static const Color tealSoft = Color(0xFFF0FDFA);
  static const Color tealSoftDark = Color(0xFF134E4A);
  static const Color tealBorder = Color(0xFF99F6E4);

  static const Color sky = Color(0xFF3B82F6);
  static const Color skyDark = Color(0xFF1D4ED8);
  static const Color skyLight = Color(0xFF60A5FA);
  static const Color skySoft = Color(0xFFEFF6FF);
  static const Color skyBorder = Color(0xFFBFDBFE);

  /// Amber accent kept for hero card & badges (compatibility aliases).
  static const Color gold = primary;
  static const Color goldDark = primaryDark;
  static const Color goldLight = primaryLight;
  static const Color goldSoft = primarySoft;
  static const Color goldBorder = primaryBorder;

  static const Color amber = primary;
  static const Color badgeOrange = coral;
  static const Color accent = primary;
  static const Color accentSoft = Color(0x26F97316);
  static const Color accentBorder = Color(0x59F97316);

  /// تدرج البطاقة الرئيسية (Hero KPI Card) — Deep Slate Navy
  static const LinearGradient heroDarkGradient = LinearGradient(
    colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// تدرج الزر الأساسي والتمييز النشط (Orange Brand Gradient موحد مع واجهة العميل)
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primaryLight],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// تدرج أفقي للعناصر النشطة في التنقل
  static const LinearGradient activePillGradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
  );

  // ═══════════════════════════════════════════════════════════════
  //  30 % STRUCTURE — Deep Slate Navy
  // ═══════════════════════════════════════════════════════════════
  static const Color charcoal = Color(0xFF1E293B);
  static const Color dockBlack = Color(0xFF1E293B);
  static const Color obsidian = Color(0xFF1E293B);
  static const Color dockDark = Color(0xFF1E293B);
  static const Color darkSlate = Color(0xFF334155);
  static const Color darkSlateCard = Color(0xFF334155);
  static const Color darkSlateMuted = Color(0xFF475569);
  static const Color deepInk = Color(0xFF1E293B);

  // توافقية مع أسماء قديمة
  static const Color navy = Color(0xFF1E293B);
  static const Color navyLight = Color(0xFF334155);
  static const Color navyMuted = Color(0xFF64748B);

  // ألوان النص والأيقونات فوق الأسطح الداكنة
  static const Color onDark = Color(0xFFFFFFFF);
  static const Color onDarkMuted = Color(0xFFCBD5E1);
  static const Color onDarkSubtle = Color(0xFF94A3B8);

  // ═══════════════════════════════════════════════════════════════
  //  60 % BACKGROUNDS — Light mode
  // ═══════════════════════════════════════════════════════════════
  static const Color background = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF1F5F9);
  static const Color surfaceMuted = Color(0xFFE2E8F0);

  // ═══════════════════════════════════════════════════════════════
  //  DARK MODE TOKENS
  // ═══════════════════════════════════════════════════════════════
  static const Color darkBackground = Color(0xFF0F172A);
  static const Color darkBackgroundAlt = Color(0xFF1E293B);
  static const Color darkSurface = Color(0xFF1E293B);
  static const Color darkSurfaceSubtle = Color(0xFF334155);
  static const Color darkSurfaceMuted = Color(0xFF475569);
  static const Color darkBorder = Color(0xFF475569);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkMuted = Color(0xFF94A3B8);
  static const Color darkSuccess = Color(0xFF4ADE80);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkDanger = Color(0xFFFB7185);
  static const Color darkInfo = Color(0xFF60A5FA);

  // ═══════════════════════════════════════════════════════════════
  //  NEUTRAL PASTEL SURFACES (product cards)
  // ═══════════════════════════════════════════════════════════════
  static const Color pastelMint = Color(0xFFF0FDFA);
  static const Color pastelPeach = Color(0xFFFFF7ED);
  static const Color pastelIceGray = Color(0xFFEFF6FF);
  static const Color pastelLilac = Color(0xFFFFF1F2);

  // ═══════════════════════════════════════════════════════════════
  //  SEMANTIC STATUS COLORS
  // ═══════════════════════════════════════════════════════════════
  static const Color success = Color(0xFF16A34A);
  static const Color successCard = Color(0xFFF0FDF4);
  static const Color successSoft = Color(0x1F16A34A);
  static const Color successBorder = Color(0x4D16A34A);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0x26F59E0B);
  static const Color warningBorder = Color(0x59F59E0B);

  static const Color danger = Color(0xFFE11D48);
  static const Color dangerLight = Color(0xFFFDA4AF);
  static const Color dangerSoft = Color(0x26E11D48);
  static const Color dangerSoftDark = Color(0xFF4C0519);
  static const Color dangerBorder = Color(0x59E11D48);

  static const Color draft = Color(0xFF64748B);
  static const Color draftSoft = Color(0x2664748B);

  static const Color info = Color(0xFF3B82F6);
  static const Color infoSoft = Color(0x1F3B82F6);
  static const Color infoBorder = Color(0x4D3B82F6);

  static const Color purple = Color(0xFF8B5CF6);
  static const Color purpleSoft = Color(0xFFF5F3FF);
  static const Color purpleBorder = Color(0xFFDDD6FE);

  // ═══════════════════════════════════════════════════════════════
  //  TEXT & BORDERS
  // ═══════════════════════════════════════════════════════════════
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color muted = Color(0xFF64748B);
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderSubtle = Color(0xFFF1F5F9);
  static const Color borderStrong = Color(0xFFCBD5E1);
  static const Color divider = Color(0xFFE2E8F0);

  // ═══════════════════════════════════════════════════════════════
  //  OVERLAYS & SPECIAL SURFACES
  // ═══════════════════════════════════════════════════════════════
  static const Color transparent = Color(0x00000000);
  static const Color white = Color(0xFFFFFFFF);
  static const Color white70 = Color(0xB3FFFFFF);
  static const Color white54 = Color(0x8AFFFFFF);
  static const Color white30 = Color(0x4DFFFFFF);

  static const Color shadow = Color(0xFF0F172A);
  static const Color shadowSubtle = Color(0x0A0F172A);
  static const Color shadowCard = Color(0x0D0F172A);
  static const Color shadowFloatingBar = Color(0x2E0F172A);
  static const Color shadowFabGlow = Color(0x4DF97316);
  static const Color shadowElevated = Color(0x140F172A);
  static const Color shadowModal = Color(0x1F0F172A);
  static const Color scrim = Color(0xFF0F172A);
  static const Color printInk = Color(0xFF000000);
  static const Color cameraBackdrop = Color(0xFF000000);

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

  /// Drawer and bottom navigation background.
  static Color ofStructure(BuildContext context) =>
      isDark(context) ? darkBackground : charcoal;

  /// Soft selected surface for secondary controls.
  static Color ofSelectedTile(BuildContext context) =>
      isDark(context) ? primarySoftDark : primarySoft;

  /// Soft selected border for secondary controls.
  static Color ofSelectedTileBorder(BuildContext context) =>
      isDark(context) ? primaryBorderDark : primaryBorder;

  static Color ofPrimarySoft(BuildContext context) => ofSelectedTile(context);

  static Color ofPrimaryBorder(BuildContext context) =>
      ofSelectedTileBorder(context);

  static Color ofPrimaryText(BuildContext context) =>
      isDark(context) ? primaryLight : primaryDark;

  static Color ofSuccess(BuildContext context) =>
      isDark(context) ? darkSuccess : success;

  static Color ofWarning(BuildContext context) =>
      isDark(context) ? darkWarning : warning;

  static Color ofDanger(BuildContext context) =>
      isDark(context) ? darkDanger : danger;

  static Color ofInfo(BuildContext context) =>
      isDark(context) ? darkInfo : info;

  static Color ofDivider(BuildContext context) => ofBorder(context);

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
    'reviewed' => successCard,
    'sent_to_admin' => skySoft,
    'draft' => background,
    'approved' => successCard,
    'printed' => primarySoft,
    'cancelled' => coralSoft,
    'partially_returned' => purpleSoft,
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
