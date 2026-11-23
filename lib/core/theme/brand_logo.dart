import 'package:flutter/material.dart';

import 'app_colors.dart';

/// الشعار الرسمي لـ «الجملاني».
///
/// ثلاثة أشرطة مائلة متوازية باللون البرتقالي — تمثل مسارات التوزيع.
/// يُرسم برمجياً بلا ملف صورة، لذلك يبقى حاداً بأي دقة.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 56,
    this.color = AppColors.primary,
  });

  /// البعد (العرض والارتفاع).
  final double size;

  /// لون الشعار (افتراضيًا البرتقالي).
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _BrandLogoPainter(color: color),
    );
  }
}

class _BrandLogoPainter extends CustomPainter {
  const _BrandLogoPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // التدرج البرتقالي يمنح اللوغو نفس الطابع في الصور الأصلية.
    final rect = Offset.zero & size;
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [AppColors.primary, AppColors.primaryLight],
      ).createShader(rect);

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
      canvas.drawRRect(rrect, paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}
