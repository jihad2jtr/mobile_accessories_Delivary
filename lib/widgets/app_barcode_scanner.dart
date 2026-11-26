import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../core/theme/app_colors.dart';

/// يفتح شاشة ماسح الباركود بالكاميرا مع دعم الفلاش، تبديل الكاميرا، والإدخال اليدوي.
///
/// يدعم الباركود الشريطي فقط (1D Linear Barcode) ويتجاهل الباركود المربع (QR Code / 2D).
Future<String?> showBarcodeScanner(
  BuildContext context, {
  String title = 'مسح الباركود الشريطي',
  String? hint = 'وجّه الكاميرا نحو الباركود الشريطي (الخطوط) فقط',
  bool continuous = false,
  FutureOr<bool> Function(String barcode)? onScan,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => AppBarcodeScannerPage(
        title: title,
        hint: hint,
        continuous: continuous,
        onScan: onScan,
      ),
    ),
  );
}

class AppBarcodeScannerPage extends StatefulWidget {
  const AppBarcodeScannerPage({
    super.key,
    this.title = 'مسح الباركود الشريطي',
    this.hint = 'وجّه الكاميرا نحو الباركود الشريطي (الخطوط) فقط',
    this.continuous = false,
    this.onScan,
  });

  final String title;
  final String? hint;
  final bool continuous;
  final FutureOr<bool> Function(String barcode)? onScan;

  @override
  State<AppBarcodeScannerPage> createState() => _AppBarcodeScannerPageState();
}

class _AppBarcodeScannerPageState extends State<AppBarcodeScannerPage>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  late final AnimationController _animController;
  late final Animation<double> _laserAnimation;

  bool _isTorchOn = false;
  bool _isProcessing = false;
  String? _lastScannedCode;
  String? _statusMessage;
  bool _statusSuccess = true;
  Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    // ضبط الماسح ليدعم حصراً الباركود الشريطي (1D) واستبعاد الباركود المربع تماماً
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 800,
      facing: CameraFacing.back,
      torchEnabled: false,
      formats: const [
        BarcodeFormat.code128,
        BarcodeFormat.code39,
        BarcodeFormat.code93,
        BarcodeFormat.codabar,
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.itf14,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
      ],
    );

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _laserAnimation = Tween<double>(begin: 0.05, end: 0.95).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    _animController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final barcode = barcodes.first;
    final format = barcode.format;

    // رفض الباركود المربع (QR Code, Data Matrix, Aztec, etc.)
    if (format == BarcodeFormat.qrCode ||
        format == BarcodeFormat.dataMatrix ||
        format == BarcodeFormat.aztec) {
      if (mounted) {
        setState(() {
          _statusMessage =
              'الباركود المربع (QR) غير مدعوم، يرجى مسح باركود شريطي';
          _statusSuccess = false;
        });
        _statusTimer?.cancel();
        _statusTimer = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _statusMessage = null);
        });
      }
      return;
    }

    final raw = barcode.rawValue?.trim();
    if (raw == null || raw.isEmpty) return;

    // منع التكرار الفوري لنفس الرمز في الوضع المستمر خلال فترة قصيرة
    if (widget.continuous && raw == _lastScannedCode) return;

    _lastScannedCode = raw;
    _isProcessing = true;
    HapticFeedback.mediumImpact();
    SystemSound.play(SystemSoundType.click);

    if (!widget.continuous) {
      if (mounted) Navigator.of(context).pop(raw);
      return;
    }

    // الوضع المستمر
    bool success = true;
    if (widget.onScan != null) {
      try {
        final res = await widget.onScan!(raw);
        success = res;
      } catch (_) {
        success = false;
      }
    }

    if (mounted) {
      setState(() {
        _statusMessage = success ? 'تم مسح: $raw' : 'صنف غير معروف: $raw';
        _statusSuccess = success;
      });

      _statusTimer?.cancel();
      _statusTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _statusMessage = null;
            _lastScannedCode = null;
          });
        }
      });
    }

    await Future.delayed(const Duration(milliseconds: 700));
    _isProcessing = false;
  }

  Future<void> _manualInput() async {
    final textCtrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'إدخال الرمز يدوياً',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'أدخل رقم أو باركود الصنف...',
            prefixIcon: Icon(Icons.qr_code_2),
          ),
          keyboardType: TextInputType.text,
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'إلغاء',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textCtrl.text.trim()),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      if (!widget.continuous) {
        if (mounted) Navigator.of(context).pop(result);
      } else if (widget.onScan != null) {
        final ok = await widget.onScan!(result);
        if (mounted) {
          setState(() {
            _statusMessage = ok
                ? 'تم إدخال: $result'
                : 'صنف غير معروف: $result';
            _statusSuccess = ok;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cameraBackdrop,
      body: Stack(
        children: [
          // كاميرا المسح
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      color: AppColors.white70,
                      size: 56,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'تعذر فتح الكاميرا: ${error.errorCode.name}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.white70,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _manualInput,
                      icon: const Icon(Icons.edit),
                      label: const Text('إدخال الرمز يدوياً'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // طبقة التعتيم مع نافذة الفحص المستطيلة المخصصة للباركود الشريطي
          LayoutBuilder(
            builder: (context, constraints) {
              final scanWidth = constraints.maxWidth * 0.85;
              final scanHeight = (scanWidth * 0.44).clamp(120.0, 180.0);
              return Stack(
                children: [
                  ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      AppColors.scrim.withValues(alpha: 0.55),
                      BlendMode.srcOut,
                    ),
                    child: Stack(
                      children: [
                        Container(
                          decoration: const BoxDecoration(
                            color: AppColors.transparent,
                            backgroundBlendMode: BlendMode.dstOut,
                          ),
                        ),
                        Center(
                          child: Container(
                            width: scanWidth,
                            height: scanHeight,
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // إطار الزوايا وخط الليزر
                  Center(
                    child: SizedBox(
                      width: scanWidth,
                      height: scanHeight,
                      child: Stack(
                        children: [
                          CustomPaint(
                            size: Size(scanWidth, scanHeight),
                            painter: _ScannerFramePainter(
                              color: AppColors.primary,
                              strokeWidth: 3.5,
                              cornerLength: 26,
                            ),
                          ),
                          AnimatedBuilder(
                            animation: _laserAnimation,
                            builder: (context, child) {
                              return Positioned(
                                top: scanHeight * _laserAnimation.value,
                                left: 8,
                                right: 8,
                                child: Container(
                                  height: 2.2,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.85,
                                        ),
                                        blurRadius: 8,
                                        spreadRadius: 1.5,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  // شارة توجيهية تحت الإطار
                  Positioned(
                    left: 0,
                    right: 0,
                    top: (constraints.maxHeight / 2) + (scanHeight / 2) + 14,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.scrim.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.view_week_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'الباركود الشريطي فقط (1D)',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),

          // الشريط العلوي وأزرار التحكم
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      _CircleIconButton(
                        icon: Icons.close,
                        tooltip: 'إغلاق',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      _CircleIconButton(
                        icon: _isTorchOn
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        color: _isTorchOn ? AppColors.warning : AppColors.white,
                        tooltip: 'الفلاش',
                        onTap: () async {
                          await _controller.toggleTorch();
                          setState(() => _isTorchOn = !_isTorchOn);
                        },
                      ),
                      const SizedBox(width: 8),
                      _CircleIconButton(
                        icon: Icons.flip_camera_ios_outlined,
                        tooltip: 'تبديل الكاميرا',
                        onTap: () => _controller.switchCamera(),
                      ),
                    ],
                  ),
                ),
                const Spacer(),

                // رسالة توجيهية أو إشعار بنتيجة المسح
                if (_statusMessage != null)
                  Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _statusSuccess
                          ? AppColors.success
                          : AppColors.danger,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (_statusSuccess
                                      ? AppColors.success
                                      : AppColors.danger)
                                  .withValues(alpha: 0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _statusSuccess
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          color: AppColors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _statusMessage!,
                            style: const TextStyle(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      widget.hint ??
                          (widget.continuous
                              ? 'وجّه الكاميرا نحو باركود الصنف لمسح مستمر'
                              : 'وجّه الكاميرا نحو باركود الصنف للمسح المباشر'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                const SizedBox(height: 20),

                // الأزرار السفلية: إدخال يدوي + إنهاء
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _manualInput,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.white,
                            side: const BorderSide(color: AppColors.white30),
                            backgroundColor: AppColors.white.withValues(
                              alpha: 0.1,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.keyboard_outlined, size: 18),
                          label: const Text(
                            'إدخال يدوي',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      if (widget.continuous) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.done_all_rounded, size: 18),
                            label: const Text(
                              'تم الانتهاء',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.color = AppColors.white,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white.withValues(alpha: 0.15),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        icon: Icon(icon, color: color, size: 20),
        tooltip: tooltip,
        onPressed: () {
          HapticFeedback.selectionClick();
          onTap();
        },
      ),
    );
  }
}

class _ScannerFramePainter extends CustomPainter {
  _ScannerFramePainter({
    required this.color,
    required this.strokeWidth,
    required this.cornerLength,
  });

  final Color color;
  final double strokeWidth;
  final double cornerLength;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    const r = 16.0;

    // Top-Left
    canvas.drawPath(
      Path()
        ..moveTo(0, cornerLength)
        ..lineTo(0, r)
        ..arcToPoint(Offset(r, 0), radius: const Radius.circular(r))
        ..lineTo(cornerLength, 0),
      paint,
    );

    // Top-Right
    canvas.drawPath(
      Path()
        ..moveTo(w - cornerLength, 0)
        ..lineTo(w - r, 0)
        ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
        ..lineTo(w, cornerLength),
      paint,
    );

    // Bottom-Left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - cornerLength)
        ..lineTo(0, h - r)
        ..arcToPoint(Offset(r, h), radius: const Radius.circular(r))
        ..lineTo(cornerLength, h),
      paint,
    );

    // Bottom-Right
    canvas.drawPath(
      Path()
        ..moveTo(w - cornerLength, h)
        ..lineTo(w - r, h)
        ..arcToPoint(Offset(w, h - r), radius: const Radius.circular(r))
        ..lineTo(w, h - cornerLength),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerFramePainter oldDelegate) => false;
}
