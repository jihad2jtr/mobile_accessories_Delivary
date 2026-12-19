import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/services/invoice_pdf_service.dart';
import '../../data/services/receipt_builder.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/printer_controller.dart';
import '../../widgets/app_widgets.dart';
import 'print_flow.dart';

/// يفتح حوار معاينة الفاتورة قبل الطباعة كصورة نقطية حقيقية مطابقة للورق الحراري.
Future<void> showInvoicePreviewDialog(
  BuildContext context,
  WidgetRef ref,
  Invoice invoice,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => InvoicePreviewDialog(invoice: invoice),
  );
}

class InvoicePreviewDialog extends ConsumerStatefulWidget {
  const InvoicePreviewDialog({super.key, required this.invoice});

  final Invoice invoice;

  @override
  ConsumerState<InvoicePreviewDialog> createState() =>
      _InvoicePreviewDialogState();
}

class _InvoicePreviewDialogState extends ConsumerState<InvoicePreviewDialog> {
  late Invoice _invoice;
  Uint8List? _imageBytes;
  bool _loading = true;
  String? _error;
  bool _is80 = true;
  bool _printing = false;
  bool _exportingA4 = false;

  @override
  void initState() {
    super.initState();
    _invoice = widget.invoice;
    final settings = ref.read(printerControllerProvider).valueOrNull;
    _is80 = settings?.paper80 ?? true;
    _renderPreview();
  }

  Future<void> _renderPreview() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (_invoice.items.isEmpty && _invoice.id.isNotEmpty) {
        final full = await ref
            .read(salesRepositoryProvider)
            .getInvoice(_invoice.id);
        if (full != null) {
          _invoice = full;
        }
      }

      final width = _is80 ? ReceiptBuilder.width80 : ReceiptBuilder.width58;
      final rate = ref.read(usdSypRateProvider).valueOrNull ??
          await ref.read(usdSypRateProvider.future);
      final uiImage = await ReceiptBuilder.buildInvoice(
        invoice: _invoice,
        companyName: AppEnv.companyName,
        currency: AppEnv.currency,
        widthPx: width,
        usdSypRate: rate,
      );

      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
      uiImage.dispose();

      if (byteData == null) {
        throw 'تعذّر إنشاء صورة المعاينة';
      }

      if (mounted) {
        setState(() {
          _imageBytes = byteData.buffer.asUint8List();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _print() async {
    setState(() => _printing = true);
    try {
      final success = await printInvoiceWithFeedback(
        context,
        ref,
        _invoice,
      );
      if (success && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _exportA4({required bool share}) async {
    if (_exportingA4) return;
    setState(() => _exportingA4 = true);
    try {
      if (_invoice.items.isEmpty && _invoice.id.isNotEmpty) {
        final full = await ref
            .read(salesRepositoryProvider)
            .getInvoice(_invoice.id);
        if (full != null) _invoice = full;
      }
      double? rate = ref.read(usdSypRateProvider).valueOrNull;
      if (rate == null) {
        try {
          rate = await ref.read(usdSypRateProvider.future);
        } catch (_) {
          rate = null;
        }
      }
      if (share) {
        await InvoicePdfService.shareInvoicePdf(_invoice, usdSypRate: rate);
      } else {
        await InvoicePdfService.printInvoice(_invoice, usdSypRate: rate);
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _exportingA4 = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        key: const Key('invoice-preview-dialog'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radius),
        ),
        backgroundColor: AppColors.ofSurface(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 480,
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---------- شريط العنوان ----------
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 36,
                        height: 36,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'معاينة الفاتورة ${invoice.numberLabel}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                          Text(
                            invoice.shopName ?? 'محل غير معروف',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.ofTextSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // اختيار مقاس الورق
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      segments: const [
                        ButtonSegment(value: false, label: Text('58mm')),
                        ButtonSegment(value: true, label: Text('80mm')),
                      ],
                      selected: {_is80},
                      onSelectionChanged: (val) {
                        setState(() => _is80 = val.first);
                        _renderPreview();
                      },
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'إغلاق',
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: AppColors.ofDivider(context)),

              // ---------- منطقة العرض (صورة الفاتورة الحرارية) ----------
              Expanded(
                child: Container(
                  key: const Key('invoice-preview-stage'),
                  color: AppColors.ofBg(context),
                  child: _loading
                      ? const LoadingView(message: 'جاري تجهيز شكل الفاتورة...')
                      : _error != null
                      ? ErrorView(message: _error!, onRetry: _renderPreview)
                      : InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 2.5,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            child: Center(
                              child: Container(
                                key: const Key('invoice-preview-paper'),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: AppColors.ofBorder(context),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.shadow.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(8),
                                child: Image.memory(
                                  _imageBytes!,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              Divider(height: 1, color: AppColors.ofDivider(context)),

              // ---------- شريط الإجراءات السفلي ----------
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    if (isAdmin) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: _exportingA4 || _loading
                              ? null
                              : () => _exportA4(share: false),
                          icon: _exportingA4
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.picture_as_pdf_outlined,
                                  size: 17,
                                ),
                          label: const Text(
                            'طباعة A4',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.outlined(
                        tooltip: 'مشاركة PDF (A4)',
                        onPressed: _exportingA4 || _loading
                            ? null
                            : () => _exportA4(share: true),
                        icon: const Icon(Icons.share_outlined, size: 18),
                      ),
                      const SizedBox(width: 6),
                    ] else ...[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('إغلاق'),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: isAdmin ? 1 : 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: _printing || _loading ? null : _print,
                        icon: _printing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Icon(Icons.print_outlined, size: 18),
                        label: Text(
                          _printing ? 'جاري الإرسال...' : 'طباعة حراري',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
