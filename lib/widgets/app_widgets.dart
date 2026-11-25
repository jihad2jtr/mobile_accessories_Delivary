import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

export 'teardrop_product_card.dart';

// ============================================================
//  مكتبة المكونات الموحدة لنظام التصميم (Design System Widgets)
// ============================================================

/// بطاقة موحدة هادئة: سطح أبيض، حد رفيع، وزوايا محدودة.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.margin,
    this.borderRadius,
    this.color,
    this.borderColor,
    this.onTap,
    this.isSelected = false,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final bool isSelected;
  final List<BoxShadow>? shadows;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = widget.borderRadius ?? AppRadius.borderMd;
    final effectiveBorderColor = widget.isSelected
        ? AppColors.primary
        : (widget.borderColor ?? AppColors.ofBorder(context));
    final effectiveBg = widget.color ??
        (widget.isSelected
            ? (AppColors.isDark(context)
                ? const Color(0xFF33240B)
                : AppColors.primarySoft)
            : AppColors.ofSurface(context));

    final cardContent = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      margin: widget.margin,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: effectiveRadius,
        border: Border.all(
          color: effectiveBorderColor,
          width: widget.isSelected ? 1.4 : 1.0,
        ),
        boxShadow: widget.shadows ?? (_pressed ? AppShadows.subtle : null),
      ),
      child: widget.child,
    );

    if (widget.onTap == null) {
      return cardContent;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap!();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.995 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: cardContent,
      ),
    );
  }
}

/// زر نظام موحد بجميع أشكاله (أساسي، ثانوي، تحذيري، ناعم).
class AppButton extends StatefulWidget {
  const AppButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.isFullWidth = false,
    this.variant = AppButtonVariant.primary,
    this.height = AppHeights.button,
    this.padding,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isFullWidth;
  final AppButtonVariant variant;
  final double height;
  final EdgeInsetsGeometry? padding;

  @override
  State<AppButton> createState() => _AppButtonState();
}

enum AppButtonVariant { primary, secondary, outline, ghost, danger }

class _AppButtonState extends State<AppButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null && !widget.isLoading;

    Color bg;
    Color fg;
    BorderSide border = BorderSide.none;

    switch (widget.variant) {
      case AppButtonVariant.primary:
        bg = isEnabled ? AppColors.primary : AppColors.ofSurfaceSubtle(context);
        fg = isEnabled ? Colors.white : AppColors.ofMuted(context);
        break;
      case AppButtonVariant.secondary:
        bg = isEnabled
            ? AppColors.ofSelectedTile(context)
            : AppColors.ofSurfaceSubtle(context);
        fg = isEnabled ? AppColors.primary : AppColors.ofMuted(context);
        border = BorderSide(
          color: isEnabled
              ? AppColors.ofSelectedTileBorder(context)
              : AppColors.ofBorder(context),
          width: 1,
        );
        break;
      case AppButtonVariant.outline:
        bg = Colors.transparent;
        fg = isEnabled
            ? AppColors.ofTextPrimary(context)
            : AppColors.ofMuted(context);
        border = BorderSide(
          color: AppColors.ofBorder(context),
          width: 1.1,
        );
        break;
      case AppButtonVariant.ghost:
        bg = Colors.transparent;
        fg = isEnabled ? AppColors.primary : AppColors.ofMuted(context);
        break;
      case AppButtonVariant.danger:
        bg = isEnabled
            ? AppColors.dangerSoft
            : AppColors.ofSurfaceSubtle(context);
        fg = isEnabled ? AppColors.danger : AppColors.ofMuted(context);
        border = BorderSide(
          color: isEnabled
              ? AppColors.dangerBorder
              : AppColors.ofBorder(context),
          width: 1,
        );
        break;
    }

    Widget inner = Row(
      mainAxisSize: widget.isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 18, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        ),
      ],
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: isEnabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: isEnabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: isEnabled ? () => setState(() => _pressed = false) : null,
      onTap: isEnabled
          ? () {
              HapticFeedback.lightImpact();
              widget.onPressed!();
            }
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.99 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: AnimatedContainer(
          duration: AppMotion.normal,
          height: widget.height,
          padding: widget.padding ??
              EdgeInsets.symmetric(
                horizontal: widget.height <= AppHeights.buttonSm ? 12 : 18,
              ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadius.borderSm,
            border: border == BorderSide.none ? null : Border.fromBorderSide(border),
          ),
          alignment: Alignment.center,
          child: inner,
        ),
      ),
    );
  }
}

/// حقل بحث موحد يعتمد على FocusRing الموحد في الثيم.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    required this.hintText,
    this.onChanged,
    this.onClear,
    this.prefixIcon = Icons.search_rounded,
    this.suffixWidget,
    this.isCompact = false,
  });

  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final IconData prefixIcon;
  final Widget? suffixWidget;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(
        fontSize: isCompact ? 12.5 : 13.5,
        color: AppColors.ofTextPrimary(context),
        fontWeight: FontWeight.w500,
        height: isCompact ? 1.3 : 1.4,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: isCompact
            ? TextStyle(fontSize: 12, color: AppColors.ofMuted(context))
            : null,
        fillColor: AppColors.ofSurface(context),
        contentPadding: isCompact
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        prefixIconConstraints: isCompact
            ? const BoxConstraints(minWidth: 34, minHeight: 34)
            : const BoxConstraints(minWidth: 42, minHeight: 42),
        suffixIconConstraints: isCompact
            ? const BoxConstraints(minWidth: 34, minHeight: 34)
            : const BoxConstraints(minWidth: 42, minHeight: 42),
        prefixIcon: Icon(
          prefixIcon,
          size: isCompact ? 17 : AppIconSizes.md,
          color: AppColors.ofMuted(context),
        ),
        suffixIcon: suffixWidget ??
            (onClear != null && (controller?.text.isNotEmpty ?? false)
                ? IconButton(
                    tooltip: 'مسح',
                    icon: Icon(Icons.close_rounded, size: isCompact ? 16 : 18),
                    onPressed: onClear,
                  )
                : null),
      ),
    );
  }
}

/// أيقونة مربعة بحواف دائرية محدودة مع تفاعل لمسي وشارة رقمية اختيارية.
class AppIconTile extends StatefulWidget {
  const AppIconTile({
    super.key,
    required this.icon,
    this.color = AppColors.primary,
    this.size = AppHeights.iconTile,
    this.badge,
    this.onTap,
    this.label,
    this.enabled = true,
  });

  final IconData icon;
  final Color color;
  final double size;
  final int? badge;
  final VoidCallback? onTap;
  final String? label;
  final bool enabled;

  @override
  State<AppIconTile> createState() => _AppIconTileState();
}

class _AppIconTileState extends State<AppIconTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveColor =
        widget.enabled ? widget.color : AppColors.muted.withValues(alpha: 0.55);
    final tile = Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: effectiveColor.withValues(alpha: _pressed ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: effectiveColor.withValues(alpha: _pressed ? 0.30 : 0.16),
              width: 1,
            ),
          ),
          child: Icon(
            widget.icon,
            color: effectiveColor,
            size: widget.size * 0.47,
          ),
        ),
        if (widget.badge != null && widget.badge! > 0)
          PositionedDirectional(
            top: -5,
            start: -5,
            child: AppBadge(count: widget.badge!),
          ),
      ],
    );

    final content = widget.label == null
        ? tile
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile,
              const SizedBox(height: 6),
              Text(
                widget.label!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: widget.enabled ? AppColors.textPrimary : AppColors.muted,
                ),
              ),
            ],
          );

    if (widget.onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: content,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: content,
        ),
      ),
    );
  }
}

/// شارة رقمية دلالية موحدة.
class AppBadge extends StatelessWidget {
  const AppBadge({
    super.key,
    required this.count,
    this.max = 99,
    this.color = AppColors.danger,
  });

  final int count;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = count > max ? '$max+' : '$count';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.surface, width: 1.5),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1.2,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}

/// قرص دائري (Gauge) لعرض حالة حيّة بقيمة ونسبة.
class StatGauge extends StatelessWidget {
  const StatGauge({
    super.key,
    required this.value,
    required this.label,
    this.displayValue,
    this.color = AppColors.primary,
    this.icon,
    this.size = 92,
  });

  final double value;
  final String label;
  final String? displayValue;
  final Color color;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(size, size),
                painter: _GaugePainter(
                  progress: value.clamp(0, 1),
                  color: color,
                  trackColor: AppColors.divider,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null)
                    Icon(icon, size: 15, color: color.withValues(alpha: 0.8)),
                  Text(
                    displayValue ?? '${(value * 100).round()}%',
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.11;
    final rect =
        Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawCircle(rect.center, rect.width / 2, track);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.progress != progress || old.color != color;
}

/// حاوية موحّدة لصفوف متلاصقة مفصولة بخطوط رفيعة بتصميم نظيف.
class UnifiedList extends StatelessWidget {
  const UnifiedList({
    super.key,
    required this.children,
    this.padding,
    this.header,
    this.footer,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final Widget? header;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          const Divider(height: 1, thickness: 1, indent: 14, endIndent: 14),
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: header,
            ),
            const Divider(height: 1, thickness: 1),
          ],
          Padding(
            padding: padding ?? const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
          if (footer != null) ...[
            const Divider(height: 1, thickness: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: footer,
            ),
          ],
        ],
      ),
    );
  }
}

/// صف بيانات (تسمية / قيمة) مع تنسيق أرقام أنيق.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.icon,
    this.dense = false,
    this.trailing,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final IconData? icon;
  final bool dense;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: dense ? 6 : 9),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppIconSizes.sm, color: AppColors.ofMuted(context)),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: dense ? 11.5 : 12.5,
                color: AppColors.ofTextSecondary(context),
                fontWeight: FontWeight.w500,
                height: 1.45,
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: dense ? 12 : 13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.ofTextPrimary(context),
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
  }
}

/// شريحة حالة ملوّنة بخلفية ناعمة وحدود متناسقة (زوايا محدودة لا كبسولة).
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6.5 : 8.5,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(AppRadius.xs),
        border: Border.all(color: color.withValues(alpha: 0.22), width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: color),
            const SizedBox(width: 3.5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// شريحة تصفية موحدة (محددة/غير محددة) بدل الأنماط العشوائية المتفرقة.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: AppColors.ofSelectedTile(context),
      backgroundColor: AppColors.ofSurface(context),
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.ofBorder(context),
        width: selected ? 1.2 : 0.9,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 15,
              color: selected
                  ? (isDark ? AppColors.primaryLight : AppColors.primaryDark)
                  : AppColors.ofMuted(context),
            ),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected
            ? (isDark ? AppColors.primaryLight : AppColors.primaryDark)
            : AppColors.ofTextSecondary(context),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    );
  }
}

/// عنوان قسم مع شريط لوني دقيق وزر إجراء اختياري.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.icon});

  final String title;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 15,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          if (icon != null) ...[
            Icon(icon, size: 15, color: AppColors.amber),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.ofTextPrimary(context),
                height: 1.4,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

/// حالة فراغ بتصميم هادئ وأيقونة داخل مربع ناعم.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: AppColors.ofSelectedTile(context),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: AppColors.ofSelectedTileBorder(context),
                  width: 1,
                ),
              ),
              child: Icon(
                icon,
                size: 30,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.ofTextSecondary(context),
                fontWeight: FontWeight.w500,
                height: 1.6,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// مؤشر تحميل هادئ وغير مزعج.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(
              message!,
              style: TextStyle(
                color: AppColors.ofTextSecondary(context),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// عرض خطأ بتصميم ودود مع خيار إعادة المحاولة.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.dangerBorder, width: 1),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 28,
                color: AppColors.danger,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppColors.ofTextPrimary(context),
                fontWeight: FontWeight.w500,
                height: 1.6,
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              AppButton(
                label: 'إعادة المحاولة',
                icon: Icons.refresh_rounded,
                variant: AppButtonVariant.secondary,
                height: AppHeights.buttonSm,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// بطاقة إحصائية للمؤشرات مع تفاعل لمسي ناعم.
class StatTile extends StatefulWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color = AppColors.primary,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  State<StatTile> createState() => _StatTileState();
}

class _StatTileState extends State<StatTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tileContent = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: AppRadius.borderMd,
        border: Border.all(
          color: _pressed
              ? widget.color.withValues(alpha: 0.55)
              : AppColors.ofBorder(context),
          width: 1.0,
        ),
        boxShadow: _pressed ? AppShadows.subtle : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.xs),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.22),
                  width: 0.8,
                ),
              ),
              child: Icon(widget.icon, size: 18, color: widget.color),
            ),
            const SizedBox(height: 9),
          ],
          Text(
            widget.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: AppColors.ofTextPrimary(context),
              height: 1.3,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.ofTextSecondary(context),
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ),
    );

    if (widget.onTap == null) {
      return tileContent;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: tileContent,
      ),
    );
  }
}

/// كبسولة إحصائية مصغرة ومضغوطة لشاشات المخزون والقوائم توضع في أعلى الشاشات.
class CompactStatChip extends StatelessWidget {
  const CompactStatChip({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color = AppColors.primary,
    this.isActive = false,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5.5),
      decoration: BoxDecoration(
        color: isActive
            ? color.withValues(alpha: 0.12)
            : AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isActive ? color : AppColors.ofBorder(context),
          width: isActive ? 1.4 : 1.0,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.15),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 12, color: color),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: isActive ? color : AppColors.ofTextPrimary(context),
                    height: 1.1,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color:
                        isActive ? color : AppColors.ofTextSecondary(context),
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return chip;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap?.call();
        },
        borderRadius: BorderRadius.circular(10),
        child: chip,
      ),
    );
  }
}

/// بطاقة قسم موحدة للأدمن والمندوب (أيقونة نظيفة بدون خلفية ملونة + عنوان واضح).
class SectionGridCard extends StatelessWidget {
  const SectionGridCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
    this.subtitle,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final int? badge;
  final String? subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final txtPrimary = AppColors.ofTextPrimary(context);
    final mutedCol = AppColors.ofMuted(context);
    final iconColor = enabled ? AppColors.primary : mutedCol.withValues(alpha: 0.5);
    final labelColor = enabled ? txtPrimary : mutedCol;

    return Material(
      color: AppColors.ofSurface(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: enabled && onTap != null
            ? () {
                HapticFeedback.selectionClick();
                onTap!();
              }
            : null,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.ofBorder(context), width: 1),
            boxShadow: AppShadows.subtle,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 34,
                        color: iconColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: labelColor,
                          height: 1.2,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (badge != null && badge! > 0)
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: const BoxDecoration(
                      color: AppColors.badgeOrange,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badge! > 99 ? '99+' : '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريط إجراء سفلي ثابت لحفظ أو تأكيد العمليات.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        border: Border(
          top: BorderSide(color: AppColors.ofBorder(context), width: 0.9),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: children[i]),
            ],
          ],
        ),
      ),
    );
  }
}
