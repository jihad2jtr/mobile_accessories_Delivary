import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_tokens.dart';

export 'app_tokens.dart';

/// ثيم «الجملاني» — الهوية الجديدة المتوازنة والمريحة للعين.
///
/// 60% خلفيات (F8FAFC/FFFFFF) · 30% هيكل (1E293B Deep Slate Navy)
/// 10% تمييز (تدرج Coral-Orange من F97316 إلى F43F5E) مع دعم كامل للوضع الليلي.
class AppTheme {
  AppTheme._();

  static const double buttonHeight = AppHeights.button;
  static const double radius = AppRadius.md;
  static const double radiusSmall = AppRadius.sm;

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  /// يعطّل تدرج الثيم ويُبقي لون الزر المخصّص.
  /// يُستخدم مع الأزرار الثانوية (Tonal) وأزرار الحذف/النجاح.
  static Widget flatButtonBackground(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) => child ?? const SizedBox.shrink();

  /// تدرج Coral-Orange موحّد للأزرار الأساسية مع الحفاظ على تأثير اللمس.
  static ButtonLayerBuilder get _primaryGradientLayer =>
      (context, states, child) {
        if (states.contains(WidgetState.disabled)) {
          return child ?? const SizedBox.shrink();
        }
        return Ink(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          child: child,
        );
      };

  static ButtonStyle _primaryButtonStyle({
    required Color disabledBackground,
    required Color disabledForeground,
  }) {
    return FilledButton.styleFrom(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.white,
      disabledBackgroundColor: disabledBackground,
      disabledForegroundColor: disabledForeground,
      minimumSize: const Size(64, AppHeights.button),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      textStyle: const TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
    ).copyWith(backgroundBuilder: _primaryGradientLayer);
  }

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final surf = isDark ? AppColors.darkSurface : AppColors.surface;
    final surfSubtle = isDark
        ? AppColors.darkSurfaceSubtle
        : AppColors.surfaceSubtle;
    final surfMuted = isDark
        ? AppColors.darkSurfaceMuted
        : AppColors.surfaceMuted;
    final txtPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final txtSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.muted;
    final borderCol = isDark ? AppColors.darkBorder : AppColors.border;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: AppColors.white,
          primaryContainer: isDark
              ? AppColors.primarySoftDark
              : AppColors.primarySoft,
          onPrimaryContainer: isDark
              ? AppColors.primaryLight
              : AppColors.primaryDark,
          secondary: AppColors.coral,
          onSecondary: AppColors.white,
          secondaryContainer: isDark
              ? AppColors.dangerSoftDark
              : AppColors.coralSoft,
          onSecondaryContainer: isDark
              ? AppColors.coralLight
              : AppColors.coralDark,
          tertiary: AppColors.teal,
          onTertiary: AppColors.white,
          tertiaryContainer: isDark
              ? AppColors.tealSoftDark
              : AppColors.tealSoft,
          onTertiaryContainer: isDark
              ? AppColors.tealLight
              : AppColors.tealDark,
          surface: surf,
          onSurface: txtPrimary,
          onSurfaceVariant: txtSecondary,
          surfaceContainerLowest: surf,
          surfaceContainerLow: bg,
          surfaceContainer: surfSubtle,
          surfaceContainerHigh: surfMuted,
          surfaceContainerHighest: surfMuted,
          error: AppColors.danger,
          onError: AppColors.white,
          errorContainer: isDark
              ? AppColors.dangerSoftDark
              : AppColors.dangerSoft,
          onErrorContainer: isDark ? AppColors.dangerLight : AppColors.danger,
          outline: isDark ? AppColors.darkBorder : AppColors.borderStrong,
          outlineVariant: borderCol,
          shadow: AppColors.shadow.withValues(alpha: 0.10),
          scrim: AppColors.scrim.withValues(alpha: 0.45),
          inverseSurface: AppColors.charcoal,
          onInverseSurface: AppColors.white,
          inversePrimary: AppColors.primaryLight,
        );

    final textTheme = TextTheme(
      displayLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: txtPrimary,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: txtPrimary,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: txtPrimary,
      ),
      headlineLarge: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: txtPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: txtPrimary,
      ),
      headlineSmall: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: txtPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        height: 1.4,
        color: txtPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.45,
        color: txtPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.45,
        color: txtPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: txtPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: txtPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: txtSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: txtPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: txtPrimary,
      ),
      labelSmall: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        height: 1.4,
        color: mutedCol,
      ),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppTypography.fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: bg,
      canvasColor: surf,
      dividerColor: borderCol,
      visualDensity: const VisualDensity(horizontal: -0.5, vertical: -0.5),
      splashFactory: InkSparkle.splashFactory,
    );

    final primaryButtonStyle = _primaryButtonStyle(
      disabledBackground: surfMuted,
      disabledForeground: mutedCol,
    );

    return base.copyWith(
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.25),
        selectionHandleColor: AppColors.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surf,
        foregroundColor: txtPrimary,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: AppHeights.appBar,
        titleSpacing: 8,
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(AppRadius.md),
          ),
          side: BorderSide(color: borderCol, width: 1.0),
        ),
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtPrimary,
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          height: 1.4,
        ),
        iconTheme: IconThemeData(color: txtPrimary, size: 25),
        actionsIconTheme: IconThemeData(color: AppColors.primary, size: 24),
      ),
      cardTheme: CardThemeData(
        color: surf,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: borderCol, width: 1.0),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surf,
        surfaceTintColor: AppColors.transparent,
        elevation: 10,
        shadowColor: AppColors.shadow.withValues(alpha: 0.16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          side: BorderSide(color: borderCol, width: 0.9),
        ),
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtSecondary,
          fontSize: 13.5,
          height: 1.55,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surf,
        modalBackgroundColor: surf,
        surfaceTintColor: AppColors.transparent,
        showDragHandle: true,
        dragHandleColor: borderCol,
        dragHandleSize: const Size(36, 4),
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: surf,
          selectedBackgroundColor: isDark
              ? AppColors.primarySoftDark
              : AppColors.primarySoft,
          selectedForegroundColor: isDark
              ? AppColors.primaryLight
              : AppColors.primaryDark,
          foregroundColor: txtSecondary,
          side: BorderSide(color: borderCol),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: isDark ? AppColors.primaryLight : AppColors.primaryDark,
        unselectedLabelColor: mutedCol,
        indicatorColor: AppColors.primary,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: borderCol,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13.5,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surf,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        hintStyle: TextStyle(
          color: mutedCol,
          fontSize: 13,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: TextStyle(
          color: txtSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: TextStyle(
          color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: mutedCol,
        suffixIconColor: mutedCol,
        helperStyle: TextStyle(color: mutedCol, fontSize: 11.5),
        errorStyle: const TextStyle(
          color: AppColors.danger,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: borderCol, width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: borderCol, width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButtonStyle),
      filledButtonTheme: FilledButtonThemeData(style: primaryButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: txtPrimary,
          minimumSize: const Size(64, AppHeights.button),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          side: BorderSide(color: borderCol, width: 1.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark
              ? AppColors.primaryLight
              : AppColors.primaryDark,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          visualDensity: VisualDensity.compact,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: txtPrimary,
          highlightColor: AppColors.primary.withValues(alpha: 0.14),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surf,
        selectedColor: isDark
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        secondarySelectedColor: isDark
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        disabledColor: surfSubtle,
        side: BorderSide(color: borderCol),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: txtSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surf,
        surfaceTintColor: AppColors.transparent,
        indicatorColor: isDark
            ? AppColors.primarySoftDark
            : AppColors.primarySoft,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        elevation: 0,
        height: AppHeights.bottomBar,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 10.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : txtSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppIconSizes.lg,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : txtSecondary,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.charcoal,
        actionTextColor: AppColors.primaryLight,
        contentTextStyle: const TextStyle(
          color: AppColors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          height: 1.45,
        ),
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      dividerTheme: DividerThemeData(color: borderCol, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: txtSecondary,
        textColor: txtPrimary,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtSecondary,
          fontSize: 12,
          height: 1.45,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: borderCol,
        circularTrackColor: borderCol,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.white
              : mutedCol,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : surfMuted,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : borderCol,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.transparent,
        ),
        checkColor: const WidgetStatePropertyAll(AppColors.white),
        side: BorderSide(color: borderCol, width: 1.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xs),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : borderCol,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surf,
        surfaceTintColor: AppColors.transparent,
        elevation: 8,
        shadowColor: AppColors.shadow.withValues(alpha: 0.16),
        textStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: txtPrimary,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: borderCol, width: 0.9),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.charcoal,
          borderRadius: BorderRadius.circular(AppRadius.xs),
        ),
        textStyle: const TextStyle(
          color: AppColors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
        waitDuration: const Duration(milliseconds: 500),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(borderCol),
        radius: const Radius.circular(AppRadius.full),
        thickness: const WidgetStatePropertyAll(4),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: surf,
        surfaceTintColor: AppColors.transparent,
        elevation: 1,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadiusDirectional.horizontal(
            end: Radius.circular(AppRadius.xl),
          ),
        ),
      ),
    );
  }
}
