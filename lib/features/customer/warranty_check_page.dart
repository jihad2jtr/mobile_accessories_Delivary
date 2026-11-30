import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// صفحة فحص حالة الضمان للمستخدم/العميل:
/// تفتح مباشرة مع قارئ شيفرة (باركود) لتصوير شيفرة المنتج وعرض تاريخ الانتهاء وملاحظة الإدارة.
class WarrantyCheckPage extends ConsumerStatefulWidget {
  const WarrantyCheckPage({super.key});

  @override
  ConsumerState<WarrantyCheckPage> createState() => _WarrantyCheckPageState();
}

class _WarrantyCheckPageState extends ConsumerState<WarrantyCheckPage> {
  final MobileScannerController _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextEditingController _codeCtrl = TextEditingController();

  bool _checking = false;
  String? _lastCode;
  WarrantyCheckResult? _result;

  @override
  void dispose() {
    _scanner.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkCode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _checking) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _checking = true;
      _lastCode = code;
      _codeCtrl.text = code;
    });
    try {
      final res = await ref
          .read(catalogRepositoryProvider)
          .checkWarrantyByCode(code);
      if (mounted) {
        setState(() {
          _result = res;
          _checking = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _checking = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  void _resetScan() {
    setState(() {
      _result = null;
      _lastCode = null;
      _codeCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return AppShell(
      title: 'فحص الضمان',
      actions: [
        ExecutiveNotificationButton(
          unread: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          // ترويسة توضيحية
          AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.ofPrimarySoft(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'فحص حالة ضمان المنتج',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                      Text(
                        'قم بتصوير شيفرة (باركود) المنتج بالكاميرا أو أدخل الرمز يدوياً.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // قارئ الشيفرة المباشر
          if (_result == null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 240,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MobileScanner(
                      controller: _scanner,
                      onDetect: (capture) {
                        final code = capture.barcodes
                            .map((b) => b.rawValue)
                            .whereType<String>()
                            .firstOrNull;
                        if (code != null &&
                            code.trim().isNotEmpty &&
                            code.trim() != _lastCode) {
                          _checkCode(code);
                        }
                      },
                    ),
                    Center(
                      child: Container(
                        width: 210,
                        height: 130,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.primary,
                            width: 2.5,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      left: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'وجّه الكاميرا نحو شيفرة المنتج',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // إدخال يدوي احتياطي
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'أو أدخل الباركود / رمز المنتج',
                    prefixIcon: Icon(Icons.qr_code_2_rounded),
                    isDense: true,
                  ),
                  onSubmitted: _checkCode,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _checking ? null : () => _checkCode(_codeCtrl.text),
                child: _checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('فحص'),
              ),
            ],
          ),

          // نتيجة فحص الضمان
          if (_result != null) ...[
            const SizedBox(height: 16),
            _WarrantyResultCard(
              result: _result!,
              scannedCode: _lastCode ?? '',
              onScanAgain: _resetScan,
            ),
          ],
        ],
      ),
    );
  }
}

class _WarrantyResultCard extends StatelessWidget {
  const _WarrantyResultCard({
    required this.result,
    required this.scannedCode,
    required this.onScanAgain,
  });

  final WarrantyCheckResult result;
  final String scannedCode;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    if (!result.found) {
      return AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 46,
              color: AppColors.ofDanger(context),
            ),
            const SizedBox(height: 10),
            Text(
              'لم يتم العثور على منتج بهذه الشيفرة ($scannedCode)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onScanAgain,
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('تصوير شيفرة أخرى'),
              ),
            ),
          ],
        ),
      );
    }

    final hasWarranty = result.hasWarranty;
    final isValid = result.isValid;
    final statusColor = !hasWarranty
        ? AppColors.ofWarning(context)
        : (isValid
              ? AppColors.ofSuccess(context)
              : AppColors.ofDanger(context));
    final statusLabel = !hasWarranty
        ? 'لا يوجد ضمان مسجل لهذا المنتج'
        : (isValid ? 'الضمان ساري المفعول' : 'انتهت مدة الضمان');

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppProductThumbnail(
                imageUrl: result.imageUrl,
                size: 62,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.productName ?? 'منتج',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    if (result.barcode != null && result.barcode!.isNotEmpty)
                      Text(
                        'الباركود: ${result.barcode}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: statusColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(
                  !hasWarranty
                      ? Icons.info_outline_rounded
                      : (isValid
                            ? Icons.verified_rounded
                            : Icons.cancel_outlined),
                  color: statusColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hasWarranty && result.warrantyExpiresAt != null) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'تاريخ انتهاء الضمان:',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
                Text(
                  Fmt.date(result.warrantyExpiresAt),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ],
            ),
          ],
          if (hasWarranty &&
              result.note != null &&
              result.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.ofPrimarySoft(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ملاحظة الضمان:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.note!,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onScanAgain,
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('فحص منتج آخر'),
          ),
        ],
      ),
    );
  }
}
