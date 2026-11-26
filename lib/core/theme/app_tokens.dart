import 'package:flutter/material.dart';

import 'app_colors.dart';

/// مقاييس التصميم المركزية لنظام «الجملاني» — 60-30-10 Design System.
class AppRadius {
  AppRadius._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double full = 999.0;

  static const BorderRadius borderXs = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderFull = BorderRadius.all(
    Radius.circular(full),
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
  static const EdgeInsets screenPaddingCompact = EdgeInsets.fromLTRB(
    14,
    10,
    14,
    88,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(16);
  static const EdgeInsets densePadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 9,
  );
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

  static const double xs = 15.0;
  static const double sm = 18.0;
  static const double md = 22.0;
  static const double lg = 25.0;
  static const double xl = 28.0;
  static const double hero = 36.0;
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

  /// ظل ناعم جداً للكروت العادية
  static const List<BoxShadow> subtle = [
    BoxShadow(
      color: AppColors.shadowSubtle,
      blurRadius: 10,
      offset: Offset(0, 2),
    ),
  ];

  /// ظل بطاقات القوائم والأقسام
  static const List<BoxShadow> card = [
    BoxShadow(
      color: AppColors.shadowCard,
      blurRadius: 14,
      offset: Offset(0, 3),
    ),
  ];

  /// ظل المنصة العائمة للشريط السفلي
  static const List<BoxShadow> floatingBar = [
    BoxShadow(
      color: AppColors.shadowFloatingBar,
      blurRadius: 22,
      offset: Offset(0, -4),
    ),
  ];

  /// وهج Coral-Orange للأزرار البارزة
  static const List<BoxShadow> fabGlow = [
    BoxShadow(
      color: AppColors.shadowFabGlow,
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  /// ظل العناصر المرتفعة
  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: AppColors.shadowElevated,
      blurRadius: 12,
      offset: Offset(0, -2),
    ),
  ];

  /// ظل النوافذ المنبثقة
  static const List<BoxShadow> modal = [
    BoxShadow(
      color: AppColors.shadowModal,
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}

class AppTypography {
  AppTypography._();

  static const String fontFamily = 'IBMPlexSansArabic';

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
