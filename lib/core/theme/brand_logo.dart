import 'package:flutter/material.dart';

import 'app_colors.dart';

/// الشعار الرسمي لـ «الجملاني للأكسسوارات».
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 56,
    this.color,
  });

  /// البعد (العرض والارتفاع).
  final double size;

  /// لون اختياري لفلترة الشعار.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cachePx = (size * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(32, 320);
    return Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      cacheWidth: cachePx,
      fit: BoxFit.contain,
      color: color,
      errorBuilder: (_, _, _) => CustomPaint(
        size: Size(size, size),
        painter: _BrandLogoPainter(color: color ?? AppColors.primary),
      ),
    );
  }
}

class _BrandLogoPainter extends CustomPainter {
  const _BrandLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // أشرطة مسطحة بثلاث درجات من لون العلامة (بدون تدرجات).
    final paints = [
      Paint()..color = color.withValues(alpha: 0.55),
      Paint()..color = color.withValues(alpha: 0.78),
      Paint()..color = color,
    ];

    // نسب الأبعاد بالنسبة للشعار.
    final barWidth = size.width * 0.16;
    final gap = size.width * 0.10;
    final cornerRadius = barWidth * 0.5;

    // نرسم الأشرطة عمودياً ثم نُدوّرها بأكملها.
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-0.5); // زاوية الميل (بالراديان) ≈ -28.6°

    final totalWidth = barWidth * 3 + gap * 2;
    final startX = -totalWidth / 2;
    final barHeight = size.height * 0.78;
    final top = -barHeight / 2;

    for (var i = 0; i < 3; i++) {
      final left = startX + i * (barWidth + gap);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        Radius.circular(cornerRadius),
      );
      canvas.drawRRect(rrect, paints[i]);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
