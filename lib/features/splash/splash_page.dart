import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../core/config/app_env.dart';
import '../../core/theme/app_colors.dart';

/// شاشة البداية مع أنيميشن دخول متدرج وسيارة توزيع مرسومة بالكامل.
class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _driveController;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _titleFade;
  late final Animation<double> _roadFade;

  @override
  void initState() {
    super.initState();

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 950),
      vsync: this,
    )..forward();

    _driveController = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    );

    _driveController.forward().whenComplete(() {
      if (!mounted) return;
      ref.read(splashAnimationDoneProvider.notifier).state = true;
      _driveController.repeat();
    });

    _logoFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _logoScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutBack),
      ),
    );
    _titleFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.25, 0.80, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.18),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic),
      ),
    );
    _roadFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _driveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.deepInk,
      body: Stack(
        children: [
          // إضاءة محيطية ناعمة في الخلفية
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _driveController,
                builder: (context, _) {
                  final pulse =
                      0.5 + 0.5 * math.sin(_driveController.value * 2 * math.pi);
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.25),
                        radius: 0.85 + pulse * 0.06,
                        colors: [
                          AppColors.primary.withValues(alpha: 0.16 + pulse * 0.05),
                          AppColors.navy.withValues(alpha: 0.25),
                          AppColors.deepInk,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // الشعار الرسمي للجملاني مع أنيميشن دخول
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: Container(
                            width: 118,
                            height: 118,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: AppColors.primaryLight.withValues(
                                  alpha: 0.55,
                                ),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                  blurRadius: 34,
                                  offset: const Offset(0, 10),
                                ),
                                BoxShadow(
                                  color: AppColors.shadow.withValues(
                                    alpha: 0.24,
                                  ),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.store_rounded,
                                size: 56,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // اسم التطبيق والعنوان الفرعي مع انزلاق ناعم
                      FadeTransition(
                        opacity: _titleFade,
                        child: SlideTransition(
                          position: _titleSlide,
                          child: Column(
                            children: [
                              const Text(
                                'الجملاني للأكسسوارات',
                                style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  height: 1.3,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'AL-JUMLANI ACCESSORIES',
                                style: TextStyle(
                                  color: AppColors.primaryLight,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2.6,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                AppEnv.companyName,
                                style: TextStyle(
                                  color: AppColors.white.withValues(alpha: 0.72),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 36),

                      // مشهد الطريق والسيارة المرسومة الكبيرة
                      FadeTransition(
                        opacity: _roadFade,
                        child: _AnimatedTruckScene(controller: _driveController),
                      ),

                      const SizedBox(height: 20),

                      // نص التحميل والمزامنة
                      FadeTransition(
                        opacity: _roadFade,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppColors.primaryLight,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'جاري فحص الوردية والاتصال السحابي...',
                              style: TextStyle(
                                color: AppColors.white.withValues(alpha: 0.72),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// مشهد الطريق والسيارة المرسومة بحجم كبير وحركة مستمرة من اليسار إلى اليمين.
class _AnimatedTruckScene extends StatelessWidget {
  const _AnimatedTruckScene({required this.controller});

  final AnimationController controller;

  static const double _truckWidth = 156;
  static const double _truckHeight = 82;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: double.infinity,
        height: 112,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final roadWidth = constraints.maxWidth;
            return AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final t = controller.value;
                // حركة سلسة تبدأ من خارج اليسار وتخرج من اليمين
                final eased = Curves.easeInOutSine.transform(t);
                final startX = -_truckWidth - 24;
                final endX = roadWidth + 24;
                final carX = startX + (endX - startX) * eased;

                // اهتزاز خفيف جداً للهيكل يحاكي حركة السيارة على الطريق
                final bounce = math.sin(t * math.pi * 16) * 1.1;
                // دوران العجلات بالتناسب مع المسافة
                final wheelAngle = t * math.pi * 14;

                return ClipRect(
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      // طبقة الطريق والخطوط المتقطعة المتحركة
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 30,
                        child: CustomPaint(
                          painter: _RoadPainter(progress: t),
                        ),
                      ),

                      // السيارة المرسومة بالكامل + خطوط السرعة + ضوء المصباح
                      Positioned(
                        left: carX,
                        bottom: 14 + bounce.abs() * 0.4,
                        child: CustomPaint(
                          size: const Size(_truckWidth, _truckHeight),
                          painter: _DeliveryTruckPainter(
                            wheelAngle: wheelAngle,
                            bodyBounce: bounce,
                          ),
                        ),
                      ),

                      // شعار التطبيق على صندوق السيارة
                      Positioned(
                        left: carX + _truckWidth * 0.29,
                        bottom: 14 +
                            bounce.abs() * 0.4 +
                            41 -
                            bounce * 0.55,
                        child: Container(
                          width: 26,
                          height: 26,
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.45),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.store_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// رسم الطريق الإسفلتي مع الخطوط المتقطعة المتحركة والتوهج البرتقالي.
class _RoadPainter extends CustomPainter {
  const _RoadPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final roadTop = 4.0;
    final roadRect = Rect.fromLTWH(0, roadTop, size.width, size.height - roadTop);

    // أرضية الطريق
    final roadPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          AppColors.transparent,
          Colors.white.withValues(alpha: 0.08),
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.08),
          AppColors.transparent,
        ],
        stops: const [0.0, 0.15, 0.5, 0.85, 1.0],
      ).createShader(roadRect);
    canvas.drawRect(roadRect, roadPaint);

    // حافة الطريق العلوية المضيئة
    final borderPaint = Paint()
      ..strokeWidth = 2.0
      ..shader = const LinearGradient(
        colors: [
          AppColors.transparent,
          AppColors.primaryBorder,
          AppColors.primary,
          AppColors.primaryBorder,
          AppColors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, roadTop, size.width, 2));
    canvas.drawLine(
      Offset(0, roadTop),
      Offset(size.width, roadTop),
      borderPaint,
    );

    // خطوط منتصف الطريق المتقطعة المتحركة
    const dashWidth = 20.0;
    const dashGap = 18.0;
    const step = dashWidth + dashGap;
    final offset = (progress * step * 4) % step;
    final dashY = roadTop + (size.height - roadTop) * 0.52;

    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    for (double x = -step - offset; x < size.width + step; x += step) {
      // تلاشي تدريجي عند الأطراف
      final centerNorm = (x / size.width).clamp(0.0, 1.0);
      final edgeAlpha = math.sin(centerNorm * math.pi).clamp(0.0, 1.0);
      dashPaint.color = Colors.white.withValues(alpha: 0.32 * edgeAlpha);
      canvas.drawLine(
        Offset(x, dashY),
        Offset(x + dashWidth, dashY),
        dashPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoadPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// رسم شاحنة / سيارة التوزيع بتصميم احترافي مفصل (صندوق، كابينة، زجاج، مصابيح، وعجلات دوّارة).
class _DeliveryTruckPainter extends CustomPainter {
  const _DeliveryTruckPainter({
    required this.wheelAngle,
    required this.bodyBounce,
  });

  final double wheelAngle;
  final double bodyBounce;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wheelRadius = 11.5;
    final wheelY = h - wheelRadius;
    final rearWheelX = w * 0.30;
    final frontWheelX = w * 0.77;

    // 1. ظل الشاحنة على الأرض
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.54, h - 1.5),
        width: w * 0.78,
        height: 7,
      ),
      shadowPaint,
    );

    // 2. خطوط السرعة خلف الشاحنة (يسار)
    _drawSpeedLines(canvas, w, h);

    // 3. شعاع المصباح الأمامي المضيء
    final beamOrigin = Offset(w * 0.93, h - 22 + bodyBounce * 0.5);
    final beamPath = Path()
      ..moveTo(beamOrigin.dx, beamOrigin.dy - 3)
      ..lineTo(beamOrigin.dx + 34, beamOrigin.dy - 14)
      ..lineTo(beamOrigin.dx + 34, beamOrigin.dy + 14)
      ..lineTo(beamOrigin.dx, beamOrigin.dy + 3)
      ..close();
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          const Color(0xFFFDE68A).withValues(alpha: 0.55),
          const Color(0xFFFDE68A).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(beamOrigin.dx, beamOrigin.dy - 14, 34, 28));
    canvas.drawPath(beamPath, beamPaint);

    // تطبيق اهتزاز الهيكل على جسم الشاحنة فقط (بينما العجلات ثابتة على الطريق)
    canvas.save();
    canvas.translate(0, bodyBounce * 0.55);

    // 4. الشاصي السفلي (القاعدة المعدنية)
    final chassisRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h - 18, w * 0.78, 7),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      chassisRect,
      Paint()..color = const Color(0xFF1E293B),
    );

    // 5. صندوق الشحن الخلفي (Cargo Box)
    final cargoRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.13, h - 68, w * 0.49, 51),
      topLeft: const Radius.circular(9),
      topRight: const Radius.circular(5),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(2),
    );
    final cargoPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFE2E8F0),
        ],
      ).createShader(cargoRect.outerRect);
    canvas.drawRRect(cargoRect, cargoPaint);

    // إطار خفيف لصندوق الشحن
    canvas.drawRRect(
      cargoRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.9),
    );

    // شريط العلامة التجارية البرتقالي والذهبي على جانب الصندوق
    final stripeRect = Rect.fromLTWH(w * 0.13, h - 38, w * 0.49, 10);
    final stripePaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.primaryDark,
          AppColors.primary,
          AppColors.gold,
        ],
      ).createShader(stripeRect);
    canvas.drawRect(stripeRect, stripePaint);

    // خطوط تفصيلية خفيفة على الصندوق
    final ribPaint = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..strokeWidth = 1.1;
    canvas.drawLine(
      Offset(w * 0.22, h - 63),
      Offset(w * 0.22, h - 41),
      ribPaint,
    );
    canvas.drawLine(
      Offset(w * 0.53, h - 63),
      Offset(w * 0.53, h - 41),
      ribPaint,
    );

    // 6. كابينة السائق الأمامية (Cab) بتصميم انسيابي حديث
    final cabPath = Path()
      ..moveTo(w * 0.625, h - 60)
      ..lineTo(w * 0.77, h - 60)
      ..quadraticBezierTo(w * 0.83, h - 60, w * 0.87, h - 45)
      ..lineTo(w * 0.92, h - 35)
      ..quadraticBezierTo(w * 0.95, h - 32, w * 0.95, h - 24)
      ..lineTo(w * 0.95, h - 16)
      ..lineTo(w * 0.625, h - 16)
      ..close();

    final cabPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryLight,
          AppColors.primary,
          AppColors.primaryDark,
        ],
      ).createShader(Rect.fromLTWH(w * 0.625, h - 60, w * 0.33, 44));
    canvas.drawPath(cabPath, cabPaint);

    // زجاج الكابينة الأمامي المائل
    final windowPath = Path()
      ..moveTo(w * 0.66, h - 55)
      ..lineTo(w * 0.765, h - 55)
      ..quadraticBezierTo(w * 0.81, h - 55, w * 0.845, h - 42)
      ..lineTo(w * 0.845, h - 38)
      ..lineTo(w * 0.66, h - 38)
      ..close();
    canvas.drawPath(
      windowPath,
      Paint()..color = const Color(0xFF0F172A),
    );

    // لمعة زجاجية مائلة
    final glarePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.70, h - 52),
      Offset(w * 0.675, h - 41),
      glarePaint,
    );
    canvas.drawLine(
      Offset(w * 0.74, h - 52),
      Offset(w * 0.715, h - 41),
      glarePaint,
    );

    // مقبض باب الكابينة
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.665, h - 31, 6, 2.5),
        const Radius.circular(1.2),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // مرآة جانبية
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.785, h - 44, 4.5, 7),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFF1E293B),
    );

    // صدام أمامي + مصباح أمامي LED
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.90, h - 20, w * 0.065, 5.5),
        const Radius.circular(2.5),
      ),
      Paint()..color = const Color(0xFF334155),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.915, h - 27, 5.5, 5),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFFEF08A),
    );

    // مصباح خلفي أحمر
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.125, h - 25, 4, 6.5),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFFEF4444),
    );

    // أقواس العجلات الداكنة
    _drawWheelArch(canvas, rearWheelX, wheelY, wheelRadius + 3.2);
    _drawWheelArch(canvas, frontWheelX, wheelY, wheelRadius + 3.2);

    canvas.restore();

    // 7. العجلات الدوّارة (خارج اهتزاز الهيكل لتبقى ثابتة على الطريق)
    _drawWheel(canvas, Offset(rearWheelX, wheelY), wheelRadius, wheelAngle);
    _drawWheel(canvas, Offset(frontWheelX, wheelY), wheelRadius, wheelAngle);
  }

  void _drawSpeedLines(Canvas canvas, double w, double h) {
    final lines = [
      (y: h - 52.0, len: 22.0, alpha: 0.45),
      (y: h - 40.0, len: 30.0, alpha: 0.65),
      (y: h - 27.0, len: 18.0, alpha: 0.40),
    ];
    for (final line in lines) {
      final startX = w * 0.10 - line.len;
      final rect = Rect.fromLTWH(startX, line.y, line.len, 2.5);
      final paint = Paint()
        ..shader = LinearGradient(
          colors: [
            AppColors.transparent,
            AppColors.primaryLight.withValues(alpha: line.alpha),
          ],
        ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
        paint,
      );
    }
  }

  void _drawWheelArch(Canvas canvas, double cx, double cy, double r) {
    final archPaint = Paint()..color = AppColors.deepInk;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: r),
      math.pi,
      math.pi,
      true,
      archPaint,
    );
  }

  void _drawWheel(Canvas canvas, Offset center, double radius, double angle) {
    // الإطار المطاطي الخارجي
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF475569),
    );

    // الجنط المعدني الداخلي
    final rimRadius = radius * 0.56;
    canvas.drawCircle(
      center,
      rimRadius,
      Paint()..color = const Color(0xFFE2E8F0),
    );

    // أذرع الجنط الدوّارة
    final spokePaint = Paint()
      ..color = const Color(0xFF334155)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final a = angle + i * (math.pi / 2);
      final dx = math.cos(a) * (rimRadius - 1);
      final dy = math.sin(a) * (rimRadius - 1);
      canvas.drawLine(center, Offset(center.dx + dx, center.dy + dy), spokePaint);
    }

    // صرة العجلة الوسطى
    canvas.drawCircle(
      center,
      2.6,
      Paint()..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(covariant _DeliveryTruckPainter oldDelegate) =>
      oldDelegate.wheelAngle != wheelAngle ||
      oldDelegate.bodyBounce != bodyBounce;
}
