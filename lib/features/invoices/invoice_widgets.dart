import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/sales_models.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// شريحة حالة الفاتورة بالنسبة للإدارة والمراجعة.
StatusChip invoiceStatusChip(Invoice invoice) {
  final status = invoice.status;
  final color = AppColors.invoiceStatus(status.db);
  final IconData icon = switch (status) {
    InvoiceStatus.reviewed => Icons.check_circle_outline_rounded,
    InvoiceStatus.sentToAdmin => Icons.send_rounded,
    InvoiceStatus.draft => Icons.edit_note_rounded,
    InvoiceStatus.approved => Icons.task_alt_rounded,
    InvoiceStatus.printed => Icons.print_outlined,
    InvoiceStatus.cancelled => Icons.cancel_outlined,
    InvoiceStatus.partiallyReturned => Icons.assignment_return_outlined,
  };

  return StatusChip(
    label: status.cardLabel,
    color: color,
    icon: icon,
    compact: true,
  );
}

/// شريحة حالة الدفع.
StatusChip paymentStatusChip(Invoice invoice) {
  final payment = invoice.paymentStatus;
  final color = AppColors.paymentStatus(payment.db);
  final IconData icon = switch (payment) {
    PaymentStatus.paid => Icons.check_circle_rounded,
    PaymentStatus.partial => Icons.hourglass_bottom_rounded,
    PaymentStatus.unpaid => Icons.cancel_outlined,
  };

  return StatusChip(
    label: payment.label,
    color: color,
    icon: icon,
    compact: true,
  );
}

/// بطاقة مستطيل الفاتورة في القوائم بتصميم حديث ومريح:
/// - تصميم مضغوط وأنيق (Compact & Modern).
/// - عند الضغط على الجزء غير الملوّن: تظهر الفاتورة للمعاينة والطباعة (onPreview).
/// - عند الضغط على الجزء الملوّن (الطرف الأيسر): تظهر بيانات وتفاصيل الفاتورة (onTap).
class InvoiceTile extends ConsumerWidget {
  const InvoiceTile({
    super.key,
    required this.invoice,
    required this.onTap,
    this.showDistributor = false,
    this.onPreview,
    this.usdSypRate,
  });

  final Invoice invoice;
  final VoidCallback onTap;
  final bool showDistributor;
  final VoidCallback? onPreview;
  final double? usdSypRate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor = AppColors.invoiceStatus(invoice.status.db);
    final statusBg = AppColors.invoiceStatusBg(invoice.status.db);
    final currentRate =
        usdSypRate ?? ref.watch(usdSypRateProvider).valueOrNull;
    final effectiveRate = invoice.effectiveRate(currentRate);
    final formattedTotal = Fmt.moneyInCurrency(
      invoice.total,
      currency: invoice.currency,
      usdSypRate: effectiveRate,
    );

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2.5),
        decoration: BoxDecoration(
          color: AppColors.ofSurface(context),
          borderRadius: AppRadius.borderSm,
          border: Border.all(color: AppColors.ofBorder(context), width: 0.9),
          boxShadow: AppShadows.subtle,
        ),
        clipBehavior: Clip.antiAlias,
        child: Directionality(
          // ترتيب LTR يضمن أن الجزء الملوّن يكون دائماً في الطرف الأيسر (الجزء الأخير للمستطيل)
          textDirection: TextDirection.ltr,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. الجزء الملوّن (الطرف الأيسر): تفاصيل الفاتورة
                _OrderStatusSide(
                  invoice: invoice,
                  statusColor: statusColor,
                  statusBg: statusBg,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onTap();
                  },
                ),
                // 2. الجزء غير الملوّن: معاينة وطباعة الفاتورة
                Expanded(
                  child: Material(
                    color: AppColors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (onPreview != null) {
                          onPreview!();
                        } else {
                          onTap();
                        }
                      },
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // السطر العلوي: اسم المحل + نوع الفاتورة
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      invoice.shopName ?? 'محل غير معروف',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ofTextPrimary(context),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusChip(
                                    label: invoice.invoiceType.label,
                                    color: invoice.isPhonesInvoice
                                        ? AppColors.sky
                                        : AppColors.teal,
                                    icon: invoice.isPhonesInvoice
                                        ? Icons.smartphone_rounded
                                        : Icons.headphones_outlined,
                                    compact: true,
                                  ),
                                ],
                              ),
                            const SizedBox(height: 2),
                            // السطر الأوسط: رقم الفاتورة والوقت والمندوب
                            Row(
                              children: [
                                Text(
                                  '${invoice.numberLabel} · ${Fmt.since(invoice.createdAt)}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.muted,
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                                if (showDistributor &&
                                    invoice.distributorName != null) ...[
                                  const Text(
                                    ' · ',
                                    style: TextStyle(color: AppColors.muted),
                                  ),
                                  Flexible(
                                    child: Text(
                                      invoice.distributorName!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            // السطر السفلي: المبلغ الإجمالي + شريحة حالة الدفع
                            Row(
                              children: [
                                const Text(
                                  'الإجمالي: ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  formattedTotal,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                                const Spacer(),
                                paymentStatusChip(invoice),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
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

/// الجزء الملوّن في الطرف الأيسر من مستطيل الفاتورة
class _OrderStatusSide extends StatelessWidget {
  const _OrderStatusSide({
    required this.invoice,
    required this.statusColor,
    required this.statusBg,
    required this.onTap,
  });

  final Invoice invoice;
  final Color statusColor;
  final Color statusBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = invoice.status;
    final (icon, label, sub) = switch (status) {
      InvoiceStatus.reviewed => (
        Icons.verified_rounded,
        'تمت المراجعة',
        'من الأدمن',
      ),
      InvoiceStatus.sentToAdmin => (
        Icons.send_rounded,
        'مرسلة للإدارة',
        'قيد المراجعة',
      ),
      InvoiceStatus.draft => (Icons.edit_note_rounded, 'مسودة', 'لم تُرسل'),
      InvoiceStatus.approved => (Icons.task_alt_rounded, 'معتمدة', 'لم تُرسل'),
      InvoiceStatus.printed => (Icons.print_outlined, 'مطبوعة', 'لم تُرسل'),
      InvoiceStatus.cancelled => (Icons.cancel_outlined, 'ملغاة', 'غير معتمدة'),
      InvoiceStatus.partiallyReturned => (
        Icons.assignment_return_outlined,
        'مرتجع جزئي',
        'تم التعديل',
      ),
    };

    return Material(
      color: statusBg,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 76,
          constraints: const BoxConstraints(minHeight: 72),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: statusColor, width: 3.5),
              right: BorderSide(color: AppColors.ofDivider(context), width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: statusColor, size: 16),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
              Text(
                sub,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w600,
                  color: statusColor.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
