import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/enums.dart';
import '../../../core/utils/ui_helpers.dart';
import '../../../data/models/sales_models.dart';
import '../../../data/services/invoice_pdf_service.dart';
import '../../../state/core_providers.dart';
import '../../../state/data_providers.dart';
import '../design/customer_design_system.dart';

/// مساعد موحد لتحويل طلب الفاتورة إلى مستند PDF وطباعته أو مشاركته للعميل.
class CustomerInvoicePdfHelper {
  CustomerInvoicePdfHelper._();

  static String shortCodeForId(String id) {
    final clean = id.replaceAll('-', '');
    final part = clean.length >= 6 ? clean.substring(0, 6) : clean;
    return part.toUpperCase();
  }

  static Future<Invoice> resolveInvoice(
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    if (req.invoiceId != null) {
      try {
        final inv = await ref
            .read(salesRepositoryProvider)
            .getInvoice(req.invoiceId!);
        if (inv != null) return inv;
      } catch (_) {
        // نستخدم بيانات الطلب نفسها إذا تعذر جلب الفاتورة
      }
    }

    final ctx = ref.read(customerLineContextProvider).valueOrNull;
    final shopName =
        req.shopName ?? ctx?.shop?.name ?? ctx?.profile?.displayName;
    final distributorName = ctx?.distributor?.displayName;
    final rawId = req.invoiceId ?? req.id;
    final invoiceId = rawId.length >= 8 ? rawId : rawId.padRight(8, '0');

    return Invoice(
      id: invoiceId,
      invoiceType: req.invoiceType,
      distributorId: req.distributorId ?? ctx?.distributor?.id ?? '',
      distributorName: distributorName,
      shopId: req.shopId,
      status: req.invoiceId != null
          ? InvoiceStatus.approved
          : InvoiceStatus.draft,
      subtotal: req.estimatedTotal,
      discount: req.discountAmount,
      total: req.netEstimatedTotal,
      paymentStatus: PaymentStatus.unpaid,
      paidAmount: 0,
      remainingAmount: req.netEstimatedTotal,
      shopName: shopName,
      notes: req.notes,
      createdAt: req.createdAt ?? DateTime.now(),
      items: req.items
          .map(
            (e) => InvoiceItem(
              id: e.id,
              invoiceId: invoiceId,
              productId: e.productId,
              phoneId: e.phoneId,
              productName: e.productName,
              quantity: e.quantity,
              unitPrice: e.unitPrice,
              lineTotal: e.lineTotal,
            ),
          )
          .toList(),
    );
  }

  static Future<void> exportRequestPdf(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req, {
    required bool share,
  }) async {
    final inv = await resolveInvoice(ref, req);
    double? rate = ref.read(usdSypRateProvider).valueOrNull;
    if (rate == null) {
      try {
        rate = await ref.read(usdSypRateProvider.future);
      } catch (_) {
        rate = null;
      }
    }
    if (share) {
      await InvoicePdfService.shareInvoicePdf(inv, usdSypRate: rate);
    } else {
      await InvoicePdfService.printInvoice(inv, usdSypRate: rate);
    }
  }
}

/// صف أزرار (طباعة الفاتورة / مشاركة PDF) القابل لإعادة الاستخدام في البطاقات والتفاصيل.
class CustomerPdfActionsBar extends ConsumerStatefulWidget {
  const CustomerPdfActionsBar({
    super.key,
    required this.req,
    this.compact = false,
  });

  final InvoiceRequest req;
  final bool compact;

  @override
  ConsumerState<CustomerPdfActionsBar> createState() =>
      _CustomerPdfActionsBarState();
}

class _CustomerPdfActionsBarState
    extends ConsumerState<CustomerPdfActionsBar> {
  bool _busy = false;

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await CustomerInvoicePdfHelper.exportRequestPdf(
        context,
        ref,
        widget.req,
        share: share,
      );
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.compact ? 38.0 : 44.0;
    return Row(
      children: [
        Expanded(
          child: CustomerButton(
            label: 'مشاركة PDF',
            icon: Icons.picture_as_pdf_outlined,
            variant: CustomerButtonVariant.outline,
            height: height,
            isLoading: _busy,
            onPressed: _busy ? null : () => _export(share: true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: CustomerButton(
            label: 'طباعة الفاتورة',
            icon: Icons.print_outlined,
            height: height,
            isLoading: _busy,
            onPressed: _busy ? null : () => _export(share: false),
          ),
        ),
      ],
    );
  }
}

/// زر طباعة PDF مصغر مباشر على بطاقة الطلب.
class CustomerPdfQuickPrintButton extends ConsumerStatefulWidget {
  const CustomerPdfQuickPrintButton({super.key, required this.req});

  final InvoiceRequest req;

  @override
  ConsumerState<CustomerPdfQuickPrintButton> createState() =>
      _CustomerPdfQuickPrintButtonState();
}

class _CustomerPdfQuickPrintButtonState
    extends ConsumerState<CustomerPdfQuickPrintButton> {
  bool _busy = false;

  Future<void> _print() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await CustomerInvoicePdfHelper.exportRequestPdf(
        context,
        ref,
        widget.req,
        share: false,
      );
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'طباعة الفاتورة PDF',
      child: Material(
        color: CustomerColors.primarySoft(context),
        borderRadius: CustomerRadius.borderSm,
        child: InkWell(
          onTap: _busy ? null : _print,
          borderRadius: CustomerRadius.borderSm,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: CustomerRadius.borderSm,
              border: Border.all(
                color: CustomerColors.brandOrange.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_busy)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: CustomerColors.brandOrangeDark,
                    ),
                  )
                else
                  const Icon(
                    Icons.print_outlined,
                    size: 15,
                    color: CustomerColors.brandOrangeDark,
                  ),
                const SizedBox(width: 4),
                Text(
                  'طباعة PDF',
                  style: CustomerText.caption(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: CustomerColors.brandOrangeDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
