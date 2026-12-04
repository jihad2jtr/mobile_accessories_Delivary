import 'package:flutter/material.dart';

/// شارة مصغرة تعرض شعار ولون ماركة الجوال (يدعم الأسماء العربية والإنجليزية).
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
    final key = _normalizeBrand(brand);

    return SizedBox(
      width: size,
      height: size,
      child: switch (key) {
        _BrandKind.apple => _AppleLogo(size: size),
        _BrandKind.samsung => _BrandCircleText(
          size: size,
          bg: const Color(0xFF1428A0),
          text: 'S',
        ),
        _BrandKind.xiaomi => _XiaomiLogo(size: size),
        _BrandKind.redmi => _BrandCircleText(
          size: size,
          bg: const Color(0xFFFF6900),
          text: 'R',
        ),
        _BrandKind.poco => _BrandCircleText(
          size: size,
          bg: const Color(0xFFFFD400),
          fg: const Color(0xFF0F172A),
          text: 'P',
        ),
        _BrandKind.honor => _BrandGradientText(
          size: size,
          colors: const [Color(0xFF00B4D8), Color(0xFF7C3AED)],
          text: 'H',
        ),
        _BrandKind.huawei => _HuaweiLogo(size: size),
        _BrandKind.oppo => _BrandCircleText(
          size: size,
          bg: const Color(0xFF009944),
          text: 'O',
        ),
        _BrandKind.realme => _BrandCircleText(
          size: size,
          bg: const Color(0xFFFFC915),
          fg: const Color(0xFF0F172A),
          text: 'R',
        ),
        _BrandKind.vivo => _BrandCircleText(
          size: size,
          bg: const Color(0xFF415FFF),
          text: 'V',
        ),
        _BrandKind.infinix => _BrandGradientText(
          size: size,
          colors: const [Color(0xFF16A34A), Color(0xFF0F172A)],
          text: 'X',
        ),
        _BrandKind.tecno => _BrandCircleText(
          size: size,
          bg: const Color(0xFF0066FF),
          text: 'T',
        ),
        _BrandKind.nokia => _BrandCircleText(
          size: size,
          bg: const Color(0xFF124191),
          text: 'N',
        ),
        _BrandKind.oneplus => _BrandCircleText(
          size: size,
          bg: const Color(0xFFEB0028),
          text: '1+',
          fontSizeRatio: 0.44,
        ),
        _BrandKind.itel => _BrandCircleText(
          size: size,
          bg: const Color(0xFFE60012),
          text: 'i',
        ),
        _BrandKind.google => _BrandGradientText(
          size: size,
          colors: const [Color(0xFF4285F4), Color(0xFF34A853)],
          text: 'G',
        ),
        _BrandKind.motorola => _BrandCircleText(
          size: size,
          bg: const Color(0xFF5C92FA),
          text: 'M',
        ),
        _BrandKind.other => _FallbackBrandBadge(brand: brand, size: size),
      },
    );
  }

  static _BrandKind _normalizeBrand(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.contains('apple') ||
        s.contains('iphone') ||
        s.contains('أبل') ||
        s.contains('ابل') ||
        s.contains('آيفون') ||
        s.contains('ايفون')) {
      return _BrandKind.apple;
    }
    if (s.contains('samsung') ||
        s.contains('galaxy') ||
        s.contains('سامسونج') ||
        s.contains('سامسونغ')) {
      return _BrandKind.samsung;
    }
    if (s.contains('redmi') || s.contains('ريدمي')) {
      return _BrandKind.redmi;
    }
    if (s.contains('poco') || s.contains('بوكو')) {
      return _BrandKind.poco;
    }
    if (s.contains('xiaomi') || s.contains('شاومي')) {
      return _BrandKind.xiaomi;
    }
    if (s.contains('honor') || s.contains('هونر') || s.contains('اونر')) {
      return _BrandKind.honor;
    }
    if (s.contains('huawei') || s.contains('هواوي')) {
      return _BrandKind.huawei;
    }
    if (s.contains('oppo') || s.contains('أوبو') || s.contains('اوبو')) {
      return _BrandKind.oppo;
    }
    if (s.contains('realme') || s.contains('ريلمي')) {
      return _BrandKind.realme;
    }
    if (s.contains('vivo') || s.contains('فيفو')) {
      return _BrandKind.vivo;
    }
    if (s.contains('infinix') ||
        s.contains('انفنكس') ||
        s.contains('انفينكس')) {
      return _BrandKind.infinix;
    }
    if (s.contains('tecno') || s.contains('تكنو')) {
      return _BrandKind.tecno;
    }
    if (s.contains('nokia') || s.contains('نوكيا')) {
      return _BrandKind.nokia;
    }
    if (s.contains('oneplus') || s.contains('ون بلس')) {
      return _BrandKind.oneplus;
    }
    if (s.contains('itel') || s.contains('ايتل') || s.contains('آيتل')) {
      return _BrandKind.itel;
    }
    if (s.contains('google') || s.contains('pixel') || s.contains('جوجل')) {
      return _BrandKind.google;
    }
    if (s.contains('motorola') || s.contains('moto') || s.contains('موتورولا')) {
      return _BrandKind.motorola;
    }
    return _BrandKind.other;
  }
}

enum _BrandKind {
  apple,
  samsung,
  xiaomi,
  redmi,
  poco,
  honor,
  huawei,
  oppo,
  realme,
  vivo,
  infinix,
  tecno,
  nokia,
  oneplus,
  itel,
  google,
  motorola,
  other,
}

class _BrandCircleText extends StatelessWidget {
  const _BrandCircleText({
    required this.size,
    required this.bg,
    required this.text,
    this.fg = Colors.white,
    this.fontSizeRatio = 0.52,
  });

  final double size;
  final Color bg;
  final Color fg;
  final String text;
  final double fontSizeRatio;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: bg.withValues(alpha: 0.28),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: size * fontSizeRatio,
          fontWeight: FontWeight.w900,
          height: 1.0,
          letterSpacing: -0.4,
        ),
      ),
    );
  }
}

class _BrandGradientText extends StatelessWidget {
  const _BrandGradientText({
    required this.size,
    required this.colors,
    required this.text,
  });

  final double size;
  final List<Color> colors;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.28),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.50,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
    );
  }
}

class _XiaomiLogo extends StatelessWidget {
  const _XiaomiLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFF6900),
        borderRadius: BorderRadius.circular(size * 0.30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6900).withValues(alpha: 0.30),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        'mi',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.44,
          fontWeight: FontWeight.w900,
          height: 1.0,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}

class _AppleLogo extends StatelessWidget {
  const _AppleLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.20),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.20),
      child: CustomPaint(painter: _ApplePainter()),
    );
  }
}

class _ApplePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // ورقة التفاحة
    final leaf = Path()
      ..moveTo(w * 0.50, h * 0.24)
      ..quadraticBezierTo(w * 0.52, h * 0.05, w * 0.68, h * 0.04)
      ..quadraticBezierTo(w * 0.66, h * 0.22, w * 0.50, h * 0.24)
      ..close();
    canvas.drawPath(leaf, paint);

    // جسم التفاحة مع القضمة الجانبية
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HuaweiLogo extends StatelessWidget {
  const _HuaweiLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFCF0A2C),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFCF0A2C).withValues(alpha: 0.28),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.18),
      child: CustomPaint(painter: _HuaweiPainter()),
    );
  }
}

class _HuaweiPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.76);
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // بتلات شعار هواوي (مروحة)
    const angles = [-1.15, -0.70, -0.25, 0.25, 0.70, 1.15];
    for (final a in angles) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(a);
      final petal = Rect.fromCenter(
        center: Offset(0, -size.height * 0.34),
        width: size.width * 0.14,
        height: size.height * 0.46,
      );
      canvas.drawOval(petal, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
    // لون ثابت مشتق من اسم الماركة لتمييز كل ماركة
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
