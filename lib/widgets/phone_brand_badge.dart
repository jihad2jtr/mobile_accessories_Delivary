import 'package:flutter/material.dart';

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
