import 'package:flutter/material.dart';

/// مقاييس التصميم المركزية لنظام «مسار» / «الجملاني» — هوية «الدمعة العضوية (Organic Teardrop)».
///
/// توفر هذه الفئة قياسات موحّدة للزوايا، المنحنيات العضوية غير المتماثلة،
/// المسافات، الظلال المشتتة، والارتفاعات لضمان التناسق البصري الكامل.
class AppRadius {
  AppRadius._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 28.0;
  static const double full = 999.0;

  static const BorderRadius borderXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderFull = BorderRadius.all(Radius.circular(full));

  // ─── زوايا الدمعة العضوية (Organic Teardrop Radii) ───

  /// زوايا كرت المنتج الدمعي الأساسي (نمط A: 40px 14px 40px 14px)
  static const BorderRadius teardropCardA = BorderRadius.only(
    topLeft: Radius.circular(40),
    topRight: Radius.circular(14),
    bottomRight: Radius.circular(40),
    bottomLeft: Radius.circular(14),
  );

  /// زوايا كرت المنتج الدمعي المتناوب (نمط B: 14px 40px 14px 40px)
  static const BorderRadius teardropCardB = BorderRadius.only(
    topLeft: Radius.circular(14),
    topRight: Radius.circular(40),
    bottomRight: Radius.circular(14),
    bottomLeft: Radius.circular(40),
  );

  /// زوايا هيكل الشريط السفلي العائم (32px 14px 32px 14px)
  static const BorderRadius teardropBar = BorderRadius.only(
    topLeft: Radius.circular(32),
    topRight: Radius.circular(14),
    bottomRight: Radius.circular(32),
    bottomLeft: Radius.circular(14),
  );

  /// زوايا زر إنشاء فاتورة المركزي العائم (28px 28px 6px 28px)
  static const BorderRadius teardropFab = BorderRadius.only(
    topLeft: Radius.circular(28),
    topRight: Radius.circular(28),
    bottomRight: Radius.circular(6),
    bottomLeft: Radius.circular(28),
  );

  /// زوايا كبسولة التبويب النشط في الشريط السفلي (14px 4px 14px 4px)
  static const BorderRadius teardropActiveTab = BorderRadius.only(
    topLeft: Radius.circular(14),
    topRight: Radius.circular(4),
    bottomRight: Radius.circular(14),
    bottomLeft: Radius.circular(4),
  );
}

class AppSpacing {
  AppSpacing._();

  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 32.0;

  static const EdgeInsets screenPadding = EdgeInsets.fromLTRB(16, 14, 16, 96);
  static const EdgeInsets screenPaddingCompact = EdgeInsets.fromLTRB(14, 10, 14, 88);
  static const EdgeInsets cardPadding = EdgeInsets.all(16);
  static const EdgeInsets densePadding = EdgeInsets.symmetric(horizontal: 12, vertical: 9);
}

class AppHeights {
  AppHeights._();

  static const double button = 46.0;
  static const double buttonSm = 36.0;
  static const double input = 48.0;
  static const double bottomBar = 70.0;
  static const double appBar = 56.0;
  static const double iconTile = 40.0;
  static const double chip = 28.0;
}

class AppIconSizes {
  AppIconSizes._();

  static const double xs = 14.0;
  static const double sm = 16.0;
  static const double md = 20.0;
  static const double lg = 22.0;
  static const double xl = 26.0;
  static const double hero = 34.0;
}

class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 180);
  static const Duration slow = Duration(milliseconds: 260);
  static const Curve curve = Curves.easeOutCubic;
}

class AppShadows {
  AppShadows._();

  /// ظل ناعم جداً للعناصر المسطحة والكروت العادية
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: Color(0x05000000),
      blurRadius: 3,
      offset: Offset(0, 1),
    ),
  ];

  /// ظل كروت المنتجات العضوية (مشتت وفائق النعومة)
  static const List<BoxShadow> teardropCard = [
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 20,
      offset: Offset(0, 4),
    ),
  ];

  /// ظل بطاقات القوائم والأقسام
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x07000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];

  /// ظل المنصة العائمة للشريط السفلي (عميق وفخم)
  static const List<BoxShadow> floatingBar = [
    BoxShadow(
      color: Color(0x1F192231),
      blurRadius: 30,
      offset: Offset(0, 12),
    ),
  ];

  /// وهج دافئ لزر إنشاء الفاتورة (+)
  static const List<BoxShadow> fabGlow = [
    BoxShadow(
      color: Color(0x73F37A20),
      blurRadius: 22,
      offset: Offset(0, 10),
    ),
  ];

  /// ظل العناصر المرتفعة
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 12,
      offset: Offset(0, -2),
    ),
  ];

  /// ظل النوافذ المنبثقة والقوائم المعلقة
  static const List<BoxShadow> modal = [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 22,
      offset: Offset(0, 8),
    ),
  ];
}

class AppTypography {
  AppTypography._();

  /// الخط العربي الموحد للتطبيق (IBM Plex Sans Arabic).
  static const String fontFamily = 'IBMPlexSansArabic';

  /// أرقام متساوية العرض للأسعار والكميات والمؤشرات
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static const TextStyle display = TextStyle(
    fontSize: 23,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.4,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.45,
  );

  static const TextStyle titleSmall = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    height: 1.45,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.55,
  );

  static const TextStyle bodyBold = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.55,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );

  static const TextStyle micro = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );
}
