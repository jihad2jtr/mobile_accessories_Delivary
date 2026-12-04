import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/errors/app_error.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../shell/app_shell.dart';
import 'design/customer_design_system.dart';

enum _WarrantyUiState {
  idle,
  covered,
  notCovered,
  expired,
  notFound,
  invalidData,
}

/// صفحة فحص حالة الضمان للعميل:
/// منطقة مسح باركود كبيرة وواضحة مع زر تشغيل الكاميرا،
/// إدخال يدوي لرقم المنتج أو الباركود، وعرض النتيجة بوضوح في بطاقة احترافية.
class WarrantyCheckPage extends ConsumerStatefulWidget {
  const WarrantyCheckPage({super.key});

  @override
  ConsumerState<WarrantyCheckPage> createState() => _WarrantyCheckPageState();
}

class _WarrantyCheckPageState extends ConsumerState<WarrantyCheckPage> {
  MobileScannerController? _scanner;
  final TextEditingController _codeCtrl = TextEditingController();

  bool _cameraActive = false;
  bool _torchOn = false;
  bool _checking = false;
  String? _lastCode;
  String? _errorMessage;
  WarrantyCheckResult? _result;

  @override
  void dispose() {
    _scanner?.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startCamera() {
    _scanner ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    setState(() {
      _cameraActive = true;
      _errorMessage = null;
    });
  }

  void _stopCamera() {
    setState(() {
      _cameraActive = false;
      _torchOn = false;
    });
  }

  Future<void> _toggleTorch() async {
    if (_scanner == null) return;
    await _scanner!.toggleTorch();
    if (mounted) setState(() => _torchOn = !_torchOn);
  }

  bool _isValidCodeFormat(String code) {
    if (code.isEmpty) return false;
    // يجب أن يحتوي الرمز على حرف أو رقم على الأقل
    return RegExp(r'[A-Za-z0-9\u0600-\u06FF]').hasMatch(code);
  }

  Future<void> _checkCode(String rawCode) async {
    final code = rawCode.trim();
    if (_checking) return;

    if (!_isValidCodeFormat(code)) {
      HapticFeedback.selectionClick();
      setState(() {
        _result = null;
        _lastCode = code;
        _errorMessage =
            'يرجى إدخال باركود أو رمز منتج صحيح قبل تنفيذ الفحص.';
      });
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _checking = true;
      _lastCode = code;
      _errorMessage = null;
      _codeCtrl.text = code;
      _cameraActive = false;
      _torchOn = false;
    });

    try {
      final res = await ref
          .read(catalogRepositoryProvider)
          .checkWarrantyByCode(code);
      if (!mounted) return;
      setState(() {
        _result = res;
        _checking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _result = null;
        _errorMessage = describeError(e);
      });
    }
  }

  void _resetScan() {
    setState(() {
      _result = null;
      _lastCode = null;
      _errorMessage = null;
      _codeCtrl.clear();
    });
  }

  _WarrantyUiState get _uiState {
    if (_errorMessage != null) return _WarrantyUiState.invalidData;
    final res = _result;
    if (res == null) return _WarrantyUiState.idle;
    if (!res.found) return _WarrantyUiState.notFound;
    if (!res.hasWarranty) return _WarrantyUiState.notCovered;
    return res.isValid ? _WarrantyUiState.covered : _WarrantyUiState.expired;
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final ctxVal = ref.watch(customerLineContextProvider).valueOrNull;

    return AppShell(
      titleWidget: CustomerStoreTitle(
        pageTitle: 'فحص الضمان',
        shopName: ctxVal?.shop?.name ?? ctxVal?.profile?.displayName,
      ),
      actions: [
        if (ctxVal != null) ...[
          CustomerHeaderBalanceBadge(ctx: ctxVal),
          const SizedBox(width: 8),
        ],
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 12),
          child: CustomerNotificationButton(
            unread: unread,
            onTap: () => context.push('/notifications'),
          ),
        ),
      ],
      body: ColoredBox(
        color: CustomerColors.canvas(context),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
          children: [
            // عنوان وشرح مختصر لطريقة الفحص
            CustomerCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: CustomerColors.primarySoft(context),
                      borderRadius: CustomerRadius.borderMd,
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      color: CustomerColors.brandOrange,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التحقق من ضمان المنتج',
                          style: CustomerText.h2(context),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'شغّل الكاميرا لمسح الباركود الموجود على العبوة، أو أدخل رقم المنتج يدوياً للتحقق من سريان الضمان وتاريخ انتهائه.',
                          style: CustomerText.body(context).copyWith(
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // منطقة مسح الباركود الكبيرة والواضحة + زر تشغيل الكاميرا
            _BarcodeScanArea(
              cameraActive: _cameraActive,
              torchOn: _torchOn,
              scanner: _scanner,
              onStartCamera: _startCamera,
              onStopCamera: _stopCamera,
              onToggleTorch: _toggleTorch,
              onDetectCode: (code) {
                if (code.trim().isNotEmpty && code.trim() != _lastCode) {
                  _checkCode(code);
                }
              },
            ),
            const SizedBox(height: 12),

            // حقل الإدخال اليدوي + زر تنفيذ الفحص
            CustomerCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'الفحص اليدوي برقم المنتج أو الباركود',
                    style: CustomerText.cardTitle(context),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) {
                            if (_errorMessage != null) {
                              setState(() => _errorMessage = null);
                            } else {
                              setState(() {});
                            }
                          },
                          onSubmitted: _checkCode,
                          style: TextStyle(
                            fontFamily: CustomerText.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: CustomerColors.textPrimary(context),
                          ),
                          decoration: InputDecoration(
                            hintText: 'أدخل الباركود أو SKU...',
                            hintStyle: TextStyle(
                              fontFamily: CustomerText.fontFamily,
                              fontSize: 12.5,
                              color: CustomerColors.textMuted(context),
                            ),
                            prefixIcon: const Icon(
                              Icons.qr_code_2_rounded,
                              size: 20,
                            ),
                            suffixIcon: _codeCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'مسح الحقل',
                                    onPressed: _resetScan,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                  )
                                : null,
                            filled: true,
                            fillColor: CustomerColors.surfaceSubtle(context),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: CustomerRadius.borderSm,
                              borderSide: BorderSide(
                                color: CustomerColors.border(context),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: CustomerRadius.borderSm,
                              borderSide: BorderSide(
                                color: CustomerColors.border(context),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: CustomerRadius.borderSm,
                              borderSide: const BorderSide(
                                color: CustomerColors.brandOrange,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CustomerButton(
                        label: 'فحص',
                        icon: Icons.search_rounded,
                        height: 46,
                        isLoading: _checking,
                        onPressed: _checking
                            ? null
                            : () => _checkCode(_codeCtrl.text),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // عرض نتيجة الفحص داخل بطاقة احترافية
            if (_uiState != _WarrantyUiState.idle) ...[
              const SizedBox(height: 14),
              _WarrantyResultCard(
                uiState: _uiState,
                result: _result,
                scannedCode: _lastCode ?? '',
                errorMessage: _errorMessage,
                onScanAgain: _resetScan,
                onOpenCamera: _startCamera,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BarcodeScanArea extends StatelessWidget {
  const _BarcodeScanArea({
    required this.cameraActive,
    required this.torchOn,
    required this.scanner,
    required this.onStartCamera,
    required this.onStopCamera,
    required this.onToggleTorch,
    required this.onDetectCode,
  });

  final bool cameraActive;
  final bool torchOn;
  final MobileScannerController? scanner;
  final VoidCallback onStartCamera;
  final VoidCallback onStopCamera;
  final VoidCallback onToggleTorch;
  final ValueChanged<String> onDetectCode;

  @override
  Widget build(BuildContext context) {
    if (!cameraActive || scanner == null) {
      return CustomerCard(
        padding: EdgeInsets.zero,
        child: Container(
          constraints: const BoxConstraints(minHeight: 224),
          width: double.infinity,
          decoration: BoxDecoration(
            color: CustomerColors.navy,
            borderRadius: CustomerRadius.borderMd,
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: CustomerRadius.borderLg,
                  border: Border.all(
                    color: CustomerColors.brandOrange.withValues(alpha: 0.55),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: CustomerColors.brandOrange,
                  size: 36,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'منطقة مسح الباركود',
                style: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'وجّه الكاميرا نحو باركود المنتج للفحص الفوري',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: CustomerText.fontFamily,
                  fontSize: 12,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              const SizedBox(height: 16),
              CustomerButton(
                label: 'تشغيل الكاميرا',
                icon: Icons.videocam_rounded,
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                onPressed: onStartCamera,
              ),
            ],
          ),
        ),
      );
    }

    return CustomerCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 250,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: scanner!,
              onDetect: (capture) {
                final code = capture.barcodes
                    .map((b) => b.rawValue)
                    .whereType<String>()
                    .firstOrNull;
                if (code != null) onDetectCode(code);
              },
              errorBuilder: (ctx, err) => ColoredBox(
                color: CustomerColors.navy,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.videocam_off_outlined,
                        color: Color(0xFFCBD5E1),
                        size: 42,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'تعذر تشغيل الكاميرا. تأكد من منح صلاحية الكاميرا أو استخدم الإدخال اليدوي.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: CustomerText.fontFamily,
                          fontSize: 12.5,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 12),
                      CustomerButton(
                        label: 'إغلاق الكاميرا',
                        variant: CustomerButtonVariant.outline,
                        height: 36,
                        onPressed: onStopCamera,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // إطار التوجيه
            Center(
              child: Container(
                width: 220,
                height: 130,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: CustomerColors.brandOrange,
                    width: 2.2,
                  ),
                  borderRadius: CustomerRadius.borderMd,
                ),
              ),
            ),
            // أزرار التحكم بالكاميرا (إضاءة + إيقاف)
            PositionedDirectional(
              top: 10,
              end: 10,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CameraOverlayButton(
                    icon: torchOn
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                    tooltip: 'الفلاش',
                    onTap: onToggleTorch,
                  ),
                  const SizedBox(width: 8),
                  _CameraOverlayButton(
                    icon: Icons.close_rounded,
                    tooltip: 'إيقاف الكاميرا',
                    onTap: onStopCamera,
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 10,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: CustomerColors.navy.withValues(alpha: 0.75),
                    borderRadius: CustomerRadius.borderPill,
                  ),
                  child: const Text(
                    'ضع الباركود داخل الإطار البرتقالي',
                    style: TextStyle(
                      fontFamily: CustomerText.fontFamily,
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraOverlayButton extends StatelessWidget {
  const _CameraOverlayButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CustomerColors.navy.withValues(alpha: 0.72),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }
}

class _WarrantyResultCard extends StatelessWidget {
  const _WarrantyResultCard({
    required this.uiState,
    required this.result,
    required this.scannedCode,
    required this.errorMessage,
    required this.onScanAgain,
    required this.onOpenCamera,
  });

  final _WarrantyUiState uiState;
  final WarrantyCheckResult? result;
  final String scannedCode;
  final String? errorMessage;
  final VoidCallback onScanAgain;
  final VoidCallback onOpenCamera;

  @override
  Widget build(BuildContext context) {
    if (uiState == _WarrantyUiState.invalidData) {
      return _SimpleResultCard(
        icon: Icons.error_outline_rounded,
        color: CustomerColors.dangerColor(context),
        bgColor: CustomerColors.dangerBg(context),
        title: 'بيانات غير صحيحة',
        subtitle:
            errorMessage ?? 'يرجى التحقق من رمز المنتج المدخل والمحاولة مجدداً.',
        onReset: onScanAgain,
        onOpenCamera: onOpenCamera,
      );
    }

    if (uiState == _WarrantyUiState.notFound || result == null) {
      return _SimpleResultCard(
        icon: Icons.search_off_rounded,
        color: CustomerColors.dangerColor(context),
        bgColor: CustomerColors.dangerBg(context),
        title: 'المنتج غير موجود',
        subtitle:
            'لم يتم العثور على منتج مسجل بالرمز "$scannedCode". تأكد من الرمز أو الباركود ثم أعد المحاولة.',
        onReset: onScanAgain,
        onOpenCamera: onOpenCamera,
      );
    }

    final res = result!;
    final isCovered = uiState == _WarrantyUiState.covered;
    final isExpired = uiState == _WarrantyUiState.expired;

    final Color statusColor = isCovered
        ? CustomerColors.successColor(context)
        : (isExpired
              ? CustomerColors.dangerColor(context)
              : CustomerColors.warningColor(context));
    final Color statusBg = isCovered
        ? CustomerColors.successBg(context)
        : (isExpired
              ? CustomerColors.dangerBg(context)
              : CustomerColors.warningBg(context));
    final IconData statusIcon = isCovered
        ? Icons.verified_rounded
        : (isExpired
              ? Icons.event_busy_rounded
              : Icons.gpp_maybe_outlined);
    final String statusTitle = isCovered
        ? 'المنتج مشمول بالضمان'
        : 'المنتج غير مشمول بالضمان';
    final String statusSubtitle = isCovered
        ? 'الضمان ساري المفعول'
        : (isExpired
              ? 'انتهت مدة الضمان المسجلة لهذا المنتج'
              : 'لا يوجد ضمان مسجل لهذا المنتج');

    int? daysLeft;
    if (isCovered && res.warrantyExpiresAt != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final exp = DateTime(
        res.warrantyExpiresAt!.year,
        res.warrantyExpiresAt!.month,
        res.warrantyExpiresAt!.day,
      );
      daysLeft = exp.difference(today).inDays;
    }

    return CustomerCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // شارة حالة الضمان الرئيسية
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: CustomerRadius.borderMd,
              border: Border.all(color: statusColor.withValues(alpha: 0.30)),
            ),
            child: Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusTitle,
                        style: CustomerText.h2(context).copyWith(
                          color: statusColor,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusSubtitle,
                        style: CustomerText.caption(context).copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // بطاقة بيانات المنتج
          Row(
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: CustomerProductImageBox(
                  imageUrl: res.imageUrl,
                  size: 58,
                  borderRadius: CustomerRadius.sm,
                  padding: const EdgeInsets.all(4),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      res.productName ?? 'منتج',
                      style: CustomerText.cardTitle(context).copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (res.barcode != null && res.barcode!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        'الباركود: ${res.barcode}',
                        style: CustomerText.caption(context),
                      ),
                    ],
                    if (res.sku != null && res.sku!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'رمز المنتج: ${res.sku}',
                        style: CustomerText.caption(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          if (res.hasWarranty && res.warrantyExpiresAt != null) ...[
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'تاريخ انتهاء الضمان',
                    style: CustomerText.body(context),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        Fmt.date(res.warrantyExpiresAt),
                        style: CustomerText.cardTitle(context).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (daysLeft != null && daysLeft >= 0)
                        CustomerStatusBadge(
                          label: daysLeft == 0
                              ? 'ينتهي اليوم'
                              : 'متبقي $daysLeft يوم',
                          color: statusColor,
                          backgroundColor: statusBg,
                          compact: true,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],

          if (res.hasWarranty &&
              res.note != null &&
              res.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CustomerColors.primarySoft(context),
                borderRadius: CustomerRadius.borderSm,
                border: Border.all(
                  color: CustomerColors.brandOrange.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ملاحظة الضمان',
                    style: CustomerText.caption(context).copyWith(
                      fontWeight: FontWeight.w700,
                      color: CustomerColors.primaryText(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    res.note!,
                    style: CustomerText.body(context).copyWith(
                      color: CustomerColors.textPrimary(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CustomerButton(
                  label: 'فحص منتج آخر',
                  icon: Icons.refresh_rounded,
                  variant: CustomerButtonVariant.outline,
                  onPressed: onScanAgain,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomerButton(
                  label: 'مسح بالكاميرا',
                  icon: Icons.qr_code_scanner_rounded,
                  onPressed: onOpenCamera,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SimpleResultCard extends StatelessWidget {
  const _SimpleResultCard({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.title,
    required this.subtitle,
    required this.onReset,
    required this.onOpenCamera,
  });

  final IconData icon;
  final Color color;
  final Color bgColor;
  final String title;
  final String subtitle;
  final VoidCallback onReset;
  final VoidCallback onOpenCamera;

  @override
  Widget build(BuildContext context) {
    return CustomerCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: color),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: CustomerText.h2(context).copyWith(color: color),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: CustomerText.body(context),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: CustomerButton(
                  label: 'مسح الرمز',
                  icon: Icons.refresh_rounded,
                  variant: CustomerButtonVariant.outline,
                  onPressed: onReset,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomerButton(
                  label: 'تشغيل الكاميرا',
                  icon: Icons.videocam_rounded,
                  onPressed: onOpenCamera,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
