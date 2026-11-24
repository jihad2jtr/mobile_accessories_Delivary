import 'package:flutter/material.dart';

/// مقاييس التصميم المركزية لنظام «مسار» / «الجملاني».
///
/// توفر هذه الفئة قياسات موحّدة للزوايا، المسافات، الظلال، والارتفاعات
/// لتفادي القيم العشوائية وضمان التناسق البصري الكامل عبر التطبيق.
class AppRadius {
  AppRadius._();

  static const double xs = 6.0;
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 18.0;
  static const double xl = 24.0;
  static const double full = 999.0;

  static const BorderRadius borderXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderFull = BorderRadius.all(Radius.circular(full));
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

  static const EdgeInsets screenPadding = EdgeInsets.fromLTRB(16, 12, 16, 90);
  static const EdgeInsets cardPadding = EdgeInsets.all(14);
  static const EdgeInsets densePadding = EdgeInsets.symmetric(horizontal: 10, vertical: 8);
}

class AppHeights {
  AppHeights._();

  static const double button = 44.0;
  static const double buttonSm = 34.0;
  static const double input = 46.0;
  static const double bottomBar = 66.0;
  static const double iconTile = 38.0;
}

class AppShadows {
  AppShadows._();

  /// ظل ناعم جداً للعناصر المسطحة والكروت العادية
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: Color(0x06000000),
      blurRadius: 4,
      offset: Offset(0, 1.5),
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

  /// ظل العناصر المرتفعة كالأزرار البارزة والشريط السفلي
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x0D000000),
      blurRadius: 16,
      offset: Offset(0, -3),
    ),
  ];

  /// ظل النوافذ المنبثقة والقوائم المعلقة
  static const List<BoxShadow> modal = [
    BoxShadow(
      color: Color(0x16000000),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}

class AppTypography {
  AppTypography._();

  /// أرقام متساوية العرض للأسعار والكميات والمؤشرات
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static const TextStyle display = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
  );

  static const TextStyle titleSmall = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle bodyBold = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle micro = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
  );
}
