import 'package:flutter/material.dart';

/// شعار عريض بدون خلفية (شفاف) يظهر في وسط الصفحة فوق مجموعة كل ماركة.
class PhoneBrandWideLogo extends StatelessWidget {
  const PhoneBrandWideLogo({
    super.key,
    required this.brand,
    this.height = 38,
  });

  final String brand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = brand.trim().toLowerCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final darkInk = isDark ? Colors.white : const Color(0xFF0F172A);

    if (s.contains('samsung') ||
        s.contains('galaxy') ||
        s.contains('سامسونج') ||
        s.contains('سامسونغ')) {
      return SizedBox(
        width: 144,
        height: height + 6,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(144, height + 6),
              painter: _SamsungOvalPainter(),
            ),
            const Text(
              'SAMSUNG',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.2,
                height: 1.0,
              ),
            ),
          ],
        ),
      );
    }

    if (s.contains('apple') ||
        s.contains('iphone') ||
        s.contains('أبل') ||
        s.contains('ابل') ||
        s.contains('آيفون') ||
        s.contains('ايفون')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 24,
            height: 28,
            child: CustomPaint(painter: _AppleWordmarkPainter(color: darkInk)),
          ),
          const SizedBox(width: 7),
          Text(
            'Apple',
            style: TextStyle(
              color: darkInk,
              fontSize: 21,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              height: 1.0,
            ),
          ),
        ],
      );
    }

    if (s.contains('xiaomi') || s.contains('شاومي')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xFFFF6900),
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: const Text(
              'mi',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'XIAOMI',
            style: TextStyle(
              color: darkInk,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
              height: 1.0,
            ),
          ),
        ],
      );
    }

    if (s.contains('redmi') || s.contains('ريدمي')) {
      return const Text(
        'Redmi',
        style: TextStyle(
          color: Color(0xFFFF6900),
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
          height: 1.0,
        ),
      );
    }

    if (s.contains('poco') || s.contains('بوكو')) {
      return Text(
        'POCO',
        style: TextStyle(
          color: isDark ? const Color(0xFFFFD400) : const Color(0xFF111827),
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.4,
          height: 1.0,
        ),
      );
    }

    if (s.contains('honor') || s.contains('هونر') || s.contains('اونر')) {
      return ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          colors: [Color(0xFF00B4D8), Color(0xFF7C3AED)],
        ).createShader(bounds),
        child: const Text(
          'HONOR',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 3.2,
            height: 1.0,
          ),
        ),
      );
    }

    if (s.contains('huawei') || s.contains('هواوي')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 26,
            child: CustomPaint(painter: _HuaweiPetalsPainter()),
          ),
          const SizedBox(width: 7),
          Text(
            'HUAWEI',
            style: TextStyle(
              color: darkInk,
              fontSize: 19,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
              height: 1.0,
            ),
          ),
        ],
      );
    }

    if (s.contains('oppo') || s.contains('أوبو') || s.contains('اوبو')) {
      return const Text(
        'oppo',
        style: TextStyle(
          color: Color(0xFF009944),
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.4,
          height: 1.0,
        ),
      );
    }

    if (s.contains('realme') || s.contains('ريلمي')) {
      return Text(
        'realme',
        style: TextStyle(
          color: isDark ? const Color(0xFFFFC915) : const Color(0xFF111827),
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          height: 1.0,
        ),
      );
    }

    if (s.contains('vivo') || s.contains('فيفو')) {
      return const Text(
        'vivo',
        style: TextStyle(
          color: Color(0xFF415FFF),
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
          height: 1.0,
        ),
      );
    }

    if (s.contains('infinix') ||
        s.contains('انفنكس') ||
        s.contains('انفينكس')) {
      return Text(
        'Infinix',
        style: TextStyle(
          color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
          fontSize: 22,
          fontWeight: FontWeight.w900,
          fontStyle: FontStyle.italic,
          letterSpacing: 0.8,
          height: 1.0,
        ),
      );
    }

    if (s.contains('tecno') || s.contains('تكنو')) {
      return const Text(
        'TECNO',
        style: TextStyle(
          color: Color(0xFF0066FF),
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: 2.4,
          height: 1.0,
        ),
      );
    }

    if (s.contains('nokia') || s.contains('نوكيا')) {
      return const Text(
        'NOKIA',
        style: TextStyle(
          color: Color(0xFF124191),
          fontSize: 21,
          fontWeight: FontWeight.w900,
          letterSpacing: 3.0,
          height: 1.0,
        ),
      );
    }

    if (s.contains('oneplus') || s.contains('ون بلس')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFEB0028), width: 2),
            ),
            child: const Text(
              '1+',
              style: TextStyle(
                color: Color(0xFFEB0028),
                fontSize: 14,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 7),
          const Text(
            'OnePlus',
            style: TextStyle(
              color: Color(0xFFEB0028),
              fontSize: 19,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ],
      );
    }

    if (s.contains('itel') || s.contains('ايتل') || s.contains('آيتل')) {
      return const Text(
        'itel',
        style: TextStyle(
          color: Color(0xFFE60012),
          fontSize: 23,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.0,
          height: 1.0,
        ),
      );
    }

    return Text(
      brand,
      style: TextStyle(
        color: darkInk,
        fontSize: 19,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.0,
        height: 1.0,
      ),
    );
  }
}

class _SamsungOvalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.14);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width * 0.94,
      height: size.height * 0.80,
    );
    canvas.drawOval(rect, Paint()..color = const Color(0xFF1428A0));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AppleWordmarkPainter extends CustomPainter {
  const _AppleWordmarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final leaf = Path()
      ..moveTo(w * 0.50, h * 0.24)
      ..quadraticBezierTo(w * 0.52, h * 0.05, w * 0.68, h * 0.04)
      ..quadraticBezierTo(w * 0.66, h * 0.22, w * 0.50, h * 0.24)
      ..close();
    canvas.drawPath(leaf, paint);

    final body = Path()
      ..moveTo(w * 0.50, h * 0.30)
      ..cubicTo(w * 0.35, h * 0.25, w * 0.16, h * 0.34, w * 0.16, h * 0.54)
      ..cubicTo(w * 0.16, h * 0.76, w * 0.30, h * 0.96, w * 0.42, h * 0.96)
      ..cubicTo(w * 0.47, h * 0.96, w * 0.48, h * 0.92, w * 0.51, h * 0.92)
      ..cubicTo(w * 0.54, h * 0.92, w * 0.56, h * 0.96, w * 0.61, h * 0.96)
      ..cubicTo(w * 0.72, h * 0.96, w * 0.83, h * 0.80, w * 0.85, h * 0.68)
      ..cubicTo(w * 0.71, h * 0.63, w * 0.70, h * 0.44, w * 0.83, h * 0.38)
      ..cubicTo(w * 0.76, h * 0.28, w * 0.62, h * 0.26, w * 0.50, h * 0.30)
      ..close();
    canvas.drawPath(body, paint);
  }

  @override
  bool shouldRepaint(covariant _AppleWordmarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _HuaweiPetalsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.80);
    final paint = Paint()
      ..color = const Color(0xFFCF0A2C)
      ..style = PaintingStyle.fill;
    const angles = [-1.15, -0.70, -0.25, 0.25, 0.70, 1.15];
    for (final a in angles) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(a);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, -size.height * 0.34),
          width: size.width * 0.14,
          height: size.height * 0.46,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// شارة مصغرة تعرض الشعار الرسمي لماركة الجوال (يدعم الأسماء العربية والإنجليزية).
class PhoneBrandBadge extends StatelessWidget {
  const PhoneBrandBadge({
    super.key,
    required this.brand,
    this.size = 26,
  });

  final String brand;
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = _resolveAsset(brand);

    if (asset == null) {
      return SizedBox(
        width: size,
        height: size,
        child: _FallbackBrandBadge(brand: brand, size: size),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.16),
        child: Image.asset(
          asset,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) =>
              _FallbackBrandBadge(brand: brand, size: size),
        ),
      ),
    );
  }

  static String? _resolveAsset(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('apple') ||
        s.contains('iphone') ||
        s.contains('أبل') ||
        s.contains('ابل') ||
        s.contains('آيفون') ||
        s.contains('ايفون')) {
      return 'assets/brands/apple.png';
    }
    if (s.contains('samsung') ||
        s.contains('galaxy') ||
        s.contains('سامسونج') ||
        s.contains('سامسونغ')) {
      return 'assets/brands/samsung.png';
    }
    if (s.contains('xiaomi') ||
        s.contains('redmi') ||
        s.contains('poco') ||
        s.contains('شاومي') ||
        s.contains('ريدمي') ||
        s.contains('بوكو')) {
      return 'assets/brands/xiaomi.png';
    }
    if (s.contains('honor') || s.contains('هونر') || s.contains('اونر')) {
      return 'assets/brands/honor.png';
    }
    if (s.contains('huawei') || s.contains('هواوي')) {
      return 'assets/brands/huawei.png';
    }
    if (s.contains('oppo') || s.contains('أوبو') || s.contains('اوبو')) {
      return 'assets/brands/oppo.png';
    }
    if (s.contains('realme') || s.contains('ريلمي')) {
      return 'assets/brands/realme.png';
    }
    if (s.contains('vivo') || s.contains('فيفو')) {
      return 'assets/brands/vivo.png';
    }
    if (s.contains('infinix') ||
        s.contains('انفنكس') ||
        s.contains('انفينكس')) {
      return 'assets/brands/infinix.png';
    }
    if (s.contains('tecno') || s.contains('تكنو')) {
      return 'assets/brands/tecno.png';
    }
    if (s.contains('nokia') || s.contains('نوكيا')) {
      return 'assets/brands/nokia.png';
    }
    if (s.contains('oneplus') || s.contains('ون بلس')) {
      return 'assets/brands/oneplus.png';
    }
    if (s.contains('itel') || s.contains('ايتل') || s.contains('آيتل')) {
      return 'assets/brands/itel.png';
    }
    if (s.contains('google') || s.contains('pixel') || s.contains('جوجل')) {
      return 'assets/brands/google.png';
    }
    if (s.contains('motorola') || s.contains('moto') || s.contains('موتورولا')) {
      return 'assets/brands/motorola.png';
    }
    return null;
  }
}

class _FallbackBrandBadge extends StatelessWidget {
  const _FallbackBrandBadge({required this.brand, required this.size});

  final String brand;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = brand.trim().isNotEmpty
        ? brand.trim().characters.first.toUpperCase()
        : '?';
    final palette = [
      const Color(0xFFF97316),
      const Color(0xFF2563EB),
      const Color(0xFF0D9488),
      const Color(0xFF7C3AED),
      const Color(0xFFDB2777),
    ];
    final color = palette[brand.trim().length % palette.length];
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.48,
          fontWeight: FontWeight.w800,
          height: 1.0,
        ),
      ),
    );
  }
}
