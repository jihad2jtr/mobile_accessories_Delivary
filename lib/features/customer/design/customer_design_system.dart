import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/sales_models.dart';
import '../../../widgets/app_product_image.dart';

// ============================================================================
// نظام التصميم المركزي لصفحات العميل — «الجملاني للاتصالات»
// يتيح تغيير الألوان والزوايا والمسافات والخطوط والمكونات من مكان مركزي واحد.
// ============================================================================

class CustomerColors {
  CustomerColors._();

  // الهوية الأساسية
  static const Color brandOrange = Color(0xFFF97316);
  static const Color brandOrangeDark = Color(0xFFEA580C);
  static const Color brandOrangeSoft = Color(0xFFFFF7ED);
  static const Color brandOrangeSoftDark = Color(0xFF431407);
  static const Color brandOrangeBorder = Color(0xFFFED7AA);

  // الثانوي (كحلي داكن)
  static const Color navy = Color(0xFF0F172A);
  static const Color navyMid = Color(0xFF1E293B);
  static const Color navySoft = Color(0xFFF1F5F9);

  // دلالي
  static const Color success = Color(0xFF16A34A);
  static const Color successDarkMode = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFD97706);
  static const Color warningDarkMode = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerDarkMode = Color(0xFFFB7185);
  static const Color info = Color(0xFF2563EB);
  static const Color infoDarkMode = Color(0xFF60A5FA);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F172A) : const Color(0xFFF6F7F9);

  static Color card(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E293B) : const Color(0xFFFFFFFF);

  /// خلفية بيضاء نظيفة ومخصصة لعرض صور المنتجات بوضوح دون قص أو تشويش.
  static Color imageWell(BuildContext context) => const Color(0xFFFFFFFF);

  static Color surfaceSubtle(BuildContext context) =>
      isDark(context) ? const Color(0xFF273449) : const Color(0xFFF1F5F9);

  static Color border(BuildContext context) =>
      isDark(context) ? const Color(0xFF334155) : const Color(0xFFE5E7EB);

  static Color borderSubtle(BuildContext context) =>
      isDark(context) ? const Color(0xFF293548) : const Color(0xFFF1F5F9);

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? const Color(0xFFCBD5E1) : const Color(0xFF475569);

  static Color textMuted(BuildContext context) =>
      isDark(context) ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

  static Color primarySoft(BuildContext context) =>
      isDark(context) ? brandOrangeSoftDark : brandOrangeSoft;

  static Color primaryText(BuildContext context) =>
      isDark(context) ? const Color(0xFFFB923C) : brandOrangeDark;

  static Color successColor(BuildContext context) =>
      isDark(context) ? successDarkMode : success;

  static Color successBg(BuildContext context) =>
      successColor(context).withValues(alpha: isDark(context) ? 0.16 : 0.10);

  static Color warningColor(BuildContext context) =>
      isDark(context) ? warningDarkMode : warning;

  static Color warningBg(BuildContext context) =>
      warningColor(context).withValues(alpha: isDark(context) ? 0.16 : 0.10);

  static Color dangerColor(BuildContext context) =>
      isDark(context) ? dangerDarkMode : danger;

  static Color dangerBg(BuildContext context) =>
      dangerColor(context).withValues(alpha: isDark(context) ? 0.16 : 0.10);

  static Color infoColor(BuildContext context) =>
      isDark(context) ? infoDarkMode : info;

  static Color infoBg(BuildContext context) =>
      infoColor(context).withValues(alpha: isDark(context) ? 0.16 : 0.10);
}

class CustomerRadius {
  CustomerRadius._();

  static const double xs = 6.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double pill = 999.0;

  static const BorderRadius borderSm = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius borderMd = BorderRadius.all(Radius.circular(md));
  static const BorderRadius borderLg = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius borderXl = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius borderPill = BorderRadius.all(
    Radius.circular(pill),
  );
}

class CustomerSpacing {
  CustomerSpacing._();

  static const double xxs = 2.0;
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 32.0;
}

class CustomerShadows {
  CustomerShadows._();

  static List<BoxShadow> card(BuildContext context) {
    if (CustomerColors.isDark(context)) return const [];
    return const [
      BoxShadow(color: Color(0x0A0F172A), blurRadius: 10, offset: Offset(0, 2)),
    ];
  }

  static List<BoxShadow> subtle(BuildContext context) {
    if (CustomerColors.isDark(context)) return const [];
    return const [
      BoxShadow(color: Color(0x060F172A), blurRadius: 6, offset: Offset(0, 1)),
    ];
  }
}

class CustomerText {
  CustomerText._();

  static const String fontFamily = AppTypography.fontFamily;

  static TextStyle h1(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.35,
    color: CustomerColors.textPrimary(context),
  );

  static TextStyle h2(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    height: 1.35,
    color: CustomerColors.textPrimary(context),
  );

  static TextStyle cardTitle(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 13.5,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: CustomerColors.textPrimary(context),
  );

  static TextStyle body(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: CustomerColors.textSecondary(context),
  );

  static TextStyle caption(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: CustomerColors.textMuted(context),
  );

  static TextStyle price(BuildContext context, {double size = 15}) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: CustomerColors.primaryText(context),
    fontFeatures: AppTypography.tabularFigures,
  );

  static TextStyle oldPrice(BuildContext context) => TextStyle(
    fontFamily: fontFamily,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.lineThrough,
    color: CustomerColors.textMuted(context),
    fontFeatures: AppTypography.tabularFigures,
  );
}

// ============================================================================
// المكونات المشتركة لنظام التصميم
// ============================================================================

/// بطاقة نظيفة بحد رفيع وظل خفيف موحّد.
class CustomerCard extends StatelessWidget {
  const CustomerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius,
    this.color,
    this.borderColor,
    this.onTap,
    this.selected = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? CustomerRadius.borderMd;
    final resolvedBorder = selected
        ? CustomerColors.brandOrange
        : (borderColor ?? CustomerColors.border(context));
    final resolvedColor = color ?? CustomerColors.card(context);

    final box = Container(
      decoration: BoxDecoration(
        color: resolvedColor,
        borderRadius: radius,
        border: Border.all(color: resolvedBorder, width: selected ? 1.2 : 0.9),
        boxShadow: CustomerShadows.card(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
                borderRadius: radius,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    return box;
  }
}

enum CustomerButtonVariant { primary, navy, secondary, outline, danger }

/// زر عملي أنيق بلون موحد دون تدرجات مبالغ فيها.
class CustomerButton extends StatelessWidget {
  const CustomerButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = CustomerButtonVariant.primary,
    this.isLoading = false,
    this.isFullWidth = false,
    this.height = 42,
    this.padding,
    this.fontSize = 13.5,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final CustomerButtonVariant variant;
  final bool isLoading;
  final bool isFullWidth;
  final double height;
  final EdgeInsetsGeometry? padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;

    final Color bg;
    final Color fg;
    final Color? borderCol;

    switch (variant) {
      case CustomerButtonVariant.primary:
        bg = enabled
            ? CustomerColors.brandOrange
            : CustomerColors.surfaceSubtle(context);
        fg = enabled ? Colors.white : CustomerColors.textMuted(context);
        borderCol = null;
        break;
      case CustomerButtonVariant.navy:
        bg = enabled
            ? CustomerColors.navyMid
            : CustomerColors.surfaceSubtle(context);
        fg = enabled ? Colors.white : CustomerColors.textMuted(context);
        borderCol = null;
        break;
      case CustomerButtonVariant.secondary:
        bg = enabled
            ? CustomerColors.primarySoft(context)
            : CustomerColors.surfaceSubtle(context);
        fg = enabled
            ? CustomerColors.primaryText(context)
            : CustomerColors.textMuted(context);
        borderCol = enabled
            ? CustomerColors.brandOrange.withValues(alpha: 0.25)
            : CustomerColors.border(context);
        break;
      case CustomerButtonVariant.outline:
        bg = CustomerColors.card(context);
        fg = enabled
            ? CustomerColors.textPrimary(context)
            : CustomerColors.textMuted(context);
        borderCol = CustomerColors.border(context);
        break;
      case CustomerButtonVariant.danger:
        bg = enabled
            ? CustomerColors.dangerBg(context)
            : CustomerColors.surfaceSubtle(context);
        fg = enabled
            ? CustomerColors.dangerColor(context)
            : CustomerColors.textMuted(context);
        borderCol = enabled
            ? CustomerColors.dangerColor(context).withValues(alpha: 0.25)
            : CustomerColors.border(context);
        break;
    }

    final child = Row(
      mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          Icon(icon, size: 17, color: fg),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: CustomerText.fontFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: fg,
              height: 1.25,
            ),
          ),
        ),
      ],
    );

    return Material(
      color: bg,
      borderRadius: CustomerRadius.borderSm,
      child: InkWell(
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        borderRadius: CustomerRadius.borderSm,
        child: Container(
          height: height,
          width: isFullWidth ? double.infinity : null,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: CustomerRadius.borderSm,
            border: borderCol == null
                ? null
                : Border.all(color: borderCol, width: 1),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

/// شريط بحث أبيض بارز بحواف دائرية ناعمة (أسلوب أمازون).
class CustomerSearchBar extends StatelessWidget {
  const CustomerSearchBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    this.trailing,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.isNotEmpty;

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: CustomerColors.isDark(context)
            ? CustomerColors.card(context)
            : Colors.white,
        borderRadius: CustomerRadius.borderPill,
        border: Border.all(
          color: CustomerColors.isDark(context)
              ? CustomerColors.border(context)
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
        boxShadow: CustomerShadows.card(context),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: CustomerColors.textPrimary(context),
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 13,
                  color: CustomerColors.textMuted(context),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: CustomerColors.textPrimary(context),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 42,
                  minHeight: 42,
                ),
                suffixIcon: hasText
                    ? IconButton(
                        tooltip: 'مسح البحث',
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                          onClear?.call();
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: CustomerColors.textMuted(context),
                        ),
                      )
                    : null,
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
              ),
            ),
          ),
          if (trailing != null) ...[
            trailing!,
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// شارة حالة دلالية نظيفة.
class CustomerStatusBadge extends StatelessWidget {
  const CustomerStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4.5,
      ),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.10),
        borderRadius: CustomerRadius.borderSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: CustomerText.fontFamily,
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// وحدة عرض صورة المنتج على خلفية بيضاء نقية مع الحفاظ على نسبة الأبعاد دون قص.
class CustomerProductImageBox extends StatelessWidget {
  const CustomerProductImageBox({
    super.key,
    required this.imageUrl,
    this.size = 120,
    this.borderRadius = CustomerRadius.sm,
    this.padding = const EdgeInsets.all(8),
    this.backgroundColor,
    this.onTap,
  });

  final String? imageUrl;
  final double size;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? CustomerColors.imageWell(context),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: CustomerColors.borderSubtle(context),
          width: 0.8,
        ),
      ),
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxBound = constraints.maxWidth.isFinite &&
                  constraints.maxHeight.isFinite
              ? (constraints.maxWidth < constraints.maxHeight
                  ? constraints.maxWidth
                  : constraints.maxHeight)
              : size;
          final effectiveSize =
              maxBound > 0 && maxBound < size ? maxBound : size;
          return Center(
            child: AppProductThumbnail(
              imageUrl: imageUrl,
              size: effectiveSize,
              borderRadius: borderRadius > 4 ? borderRadius - 4 : 4,
              fit: BoxFit.contain,
              transparent: true,
            ),
          );
        },
      ),
    );

    if (onTap == null) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: content,
    );
  }
}

/// وحدة التحكم بالكمية (- / الكمية / +) بشكل متناسق لبطاقات المتجر والسلة.
class CustomerQtyStepper extends StatelessWidget {
  const CustomerQtyStepper({
    super.key,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
    this.maxQuantity,
    this.onQuantityTap,
    this.height = 36,
    this.expanded = false,
  });

  final int quantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final int? maxQuantity;
  final VoidCallback? onQuantityTap;
  final double height;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final atMax = maxQuantity != null && quantity >= maxQuantity!;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: CustomerColors.surfaceSubtle(context),
        borderRadius: CustomerRadius.borderSm,
        border: Border.all(
          color: CustomerColors.brandOrange.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepperIconBtn(
            icon: quantity <= 1
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
            color: quantity <= 1
                ? CustomerColors.dangerColor(context)
                : CustomerColors.textPrimary(context),
            tooltip: quantity <= 1 ? 'حذف' : 'إنقاص الكمية',
            size: height,
            onTap: onDecrement,
          ),
          InkWell(
            onTap: onQuantityTap,
            borderRadius: CustomerRadius.borderSm,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(
                '$quantity',
                style: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CustomerColors.textPrimary(context),
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
          ),
          _StepperIconBtn(
            icon: Icons.add_rounded,
            color: atMax
                ? CustomerColors.textMuted(context)
                : CustomerColors.brandOrange,
            tooltip: 'زيادة الكمية',
            size: height,
            onTap: onIncrement,
          ),
        ],
      ),
    );
  }
}

/// حوار سريع لإدخال الكمية المطلوبة مباشرة بالرقم.
Future<int?> showCustomerQuantityInputDialog(
  BuildContext context, {
  required String productName,
  required int currentQuantity,
  int? maxQuantity,
}) async {
  final ctrl = TextEditingController(
    text: currentQuantity > 0 ? '$currentQuantity' : '1',
  );
  final result = await showDialog<int>(
    context: context,
    builder: (dCtx) => AlertDialog(
      title: Text(
        'تحديد الكمية',
        style: CustomerText.h2(dCtx),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CustomerText.caption(dCtx),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              labelText: maxQuantity != null
                  ? 'الكمية (الحد الأقصى: $maxQuantity)'
                  : 'الكمية المطلوبة (بدون حدود)',
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) {
              final parsed = int.tryParse(ctrl.text.trim());
              Navigator.of(dCtx).pop(parsed);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dCtx).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = int.tryParse(ctrl.text.trim());
            Navigator.of(dCtx).pop(parsed);
          },
          child: const Text('تأكيد'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}

class _StepperIconBtn extends StatelessWidget {
  const _StepperIconBtn({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.size,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: CustomerRadius.borderSm,
      child: SizedBox(
        width: size,
        height: size,
        child: Tooltip(
          message: tooltip,
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

/// عنوان الهيدر المدمج للعميل: اسم المتجر + اسم المحل.
class CustomerStoreTitle extends StatelessWidget {
  const CustomerStoreTitle({super.key, this.shopName, this.pageTitle});

  final String? shopName;
  final String? pageTitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pageTitle ?? 'الجملاني للاتصالات',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: CustomerText.fontFamily,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: CustomerColors.textPrimary(context),
            height: 1.2,
          ),
        ),
        if (shopName != null && shopName!.trim().isNotEmpty)
          Text(
            shopName!.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: CustomerText.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: CustomerColors.textMuted(context),
              height: 1.2,
            ),
          ),
      ],
    );
  }
}

/// زر الإشعارات المدمج لصفحات العميل مع عداد رقمي عند وجود تنبيهات غير مقروءة.
class CustomerNotificationButton extends StatelessWidget {
  const CustomerNotificationButton({
    super.key,
    required this.unread,
    required this.onTap,
  });

  final int unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: CustomerColors.surfaceSubtle(context),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: CustomerColors.border(context),
                  width: 0.9,
                ),
              ),
              child: Icon(
                unread > 0
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_outlined,
                color: CustomerColors.textPrimary(context),
                size: 20,
              ),
            ),
          ),
        ),
        if (unread > 0)
          PositionedDirectional(
            top: -3,
            end: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: CustomerColors.brandOrange,
                borderRadius: CustomerRadius.borderPill,
                border: Border.all(
                  color: CustomerColors.card(context),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                unread > 99 ? '99+' : '$unread',
                style: const TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// رصيد العميل أو حسابه بشكل أنيق ومختصر في الهيدر مع إمكانية عرض التفاصيل.
class CustomerHeaderBalanceBadge extends StatelessWidget {
  const CustomerHeaderBalanceBadge({super.key, required this.ctx});

  final CustomerLineContext ctx;

  @override
  Widget build(BuildContext context) {
    final net = ctx.netBalance;
    final isDebt = net < 0;
    final isCredit = net > 0;

    final Color fg = isDebt
        ? CustomerColors.dangerColor(context)
        : (isCredit
              ? CustomerColors.successColor(context)
              : CustomerColors.textSecondary(context));
    final Color bg = isDebt
        ? CustomerColors.dangerBg(context)
        : (isCredit
              ? CustomerColors.successBg(context)
              : CustomerColors.surfaceSubtle(context));

    final String label = isDebt
        ? '-${Fmt.money(net.abs())}'
        : (isCredit ? '+${Fmt.money(net)}' : 'مسدد');

    return Material(
      color: bg,
      borderRadius: CustomerRadius.borderPill,
      child: InkWell(
        borderRadius: CustomerRadius.borderPill,
        onTap: () => _showBalanceDialog(context, fg, isDebt, isCredit, net),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 136),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: CustomerRadius.borderPill,
            border: Border.all(color: fg.withValues(alpha: 0.22), width: 0.9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined, size: 14, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: CustomerText.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBalanceDialog(
    BuildContext context,
    Color fg,
    bool isDebt,
    bool isCredit,
    double net,
  ) {
    showDialog<void>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('تفاصيل الرصيد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CustomerColors.surfaceSubtle(dCtx),
                borderRadius: CustomerRadius.borderMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الرصيد الحالي',
                    style: CustomerText.body(
                      dCtx,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    isDebt
                        ? '-${Fmt.money(net.abs())} (عليه دين)'
                        : (isCredit
                              ? '+${Fmt.money(net)} (لك في ذمتنا)'
                              : 'مسدد'),
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'يُضاف المتبقي من أي فاتورة غير مسددة تلقائياً إلى الرصيد، ويمكن للإدارة تعديله أو تصفيره.',
              style: CustomerText.caption(dCtx).copyWith(height: 1.55),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}

/// حالات العرض الموحدة (تحميل، فارغ، خطأ) في صفحات العميل.
class CustomerStateView extends StatelessWidget {
  const CustomerStateView._({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  factory CustomerStateView.empty({
    required IconData icon,
    required String title,
    String? subtitle,
    String? actionLabel,
    IconData? actionIcon,
    VoidCallback? onAction,
  }) => CustomerStateView._(
    icon: icon,
    iconColor: CustomerColors.brandOrange,
    iconBg: CustomerColors.brandOrangeSoft,
    title: title,
    subtitle: subtitle,
    actionLabel: actionLabel,
    actionIcon: actionIcon,
    onAction: onAction,
  );

  factory CustomerStateView.error({
    required String message,
    VoidCallback? onRetry,
  }) => CustomerStateView._(
    icon: Icons.cloud_off_rounded,
    iconColor: CustomerColors.danger,
    iconBg: AppColors.dangerSoft,
    title: 'تعذر تحميل البيانات',
    subtitle: message,
    actionLabel: onRetry != null ? 'إعادة المحاولة' : null,
    actionIcon: Icons.refresh_rounded,
    onAction: onRetry,
  );

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  static Widget loading({String message = 'جاري التحميل...'}) {
    return Builder(
      builder: (context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: CustomerColors.brandOrange,
                ),
              ),
              const SizedBox(height: 14),
              Text(message, style: CustomerText.body(context)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBg = CustomerColors.isDark(context)
        ? iconColor.withValues(alpha: 0.16)
        : iconBg;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: effectiveBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 36, color: iconColor),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: CustomerText.h1(context).copyWith(fontSize: 16.5),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: CustomerText.body(context),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                CustomerButton(
                  label: actionLabel!,
                  icon: actionIcon,
                  onPressed: onAction,
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
