import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/sales_models.dart';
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

/// بطاقة مستطيل الفاتورة في القوائم:
/// - تصميم نحيف وصغير (Compact & Slim).
/// - عند الضغط على الجزء غير الملوّن: تظهر الفاتورة (معاينة/طباعة onPreview).
/// - عند الضغط على الجزء الملوّن (الطرف الأيسر): تظهر بيانات وتفاصيل الفاتورة (onTap).
/// - تمت إزالة أيقونة العين للاعتماد على الضغط المباشر على الجزء غير الملوّن.
class InvoiceTile extends StatelessWidget {
  const InvoiceTile({
    super.key,
    required this.invoice,
    required this.onTap,
    this.showDistributor = false,
    this.onPreview,
  });

  final Invoice invoice;
  final VoidCallback onTap;
  final bool showDistributor;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final statusColor = AppColors.invoiceStatus(invoice.status.db);
    final statusBg = AppColors.invoiceStatusBg(invoice.status.db);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border, width: 0.85),
        boxShadow: const [
          BoxShadow(
            color: Color(0x04000000),
            blurRadius: 3,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Directionality(
        // ترتيب LTR يضمن أن الجزء الملوّن يكون دائماً في الطرف الأيسر (الجزء الأخير للمستطيل)
        textDirection: TextDirection.ltr,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. الجزء الملوّن (الطرف الأيسر): عند الضغط عليه تظهر بيانات وتفاصيل الفاتورة
              _OrderStatusSide(
                invoice: invoice,
                statusColor: statusColor,
                statusBg: statusBg,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
              ),
              // 2. الجزء غير الملوّن: عند الضغط عليه تظهر الفاتورة للمعاينة/الطباعة
              Expanded(
                child: Material(
                  color: Colors.transparent,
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
                        padding: const EdgeInsets.fromLTRB(9, 4.5, 9, 4.5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // السطر العلوي: اسم المحل
                            Text(
                              invoice.shopName ?? 'محل غير معروف',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            // السطر الأوسط: رقم الفاتورة والوقت والمندوب
                            Row(
                              children: [
                                Text(
                                  '${invoice.numberLabel} · ${Fmt.since(invoice.createdAt)}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.muted,
                                    fontFeatures: [FontFeature.tabularFigures()],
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
                                        fontSize: 10.5,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2.5),
                            // السطر السفلي: المبلغ الإجمالي + شريحة حالة الدفع
                            Row(
                              children: [
                                const Text(
                                  'الإجمالي: ',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.muted,
                                  ),
                                ),
                                Text(
                                  Fmt.moneyWithCurrency(invoice.total),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.navy,
                                    fontFeatures: [FontFeature.tabularFigures()],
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
    );
  }
}

/// الجزء الأخير الملوّن في الطرف الأيسر من مستطيل الفاتورة:
/// مقترن بحالة مراجعة الطلب من قبل الأدمن، وعند الضغط عليه تظهر بيانات وتفاصيل الفاتورة.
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
      InvoiceStatus.draft => (
          Icons.edit_note_rounded,
          'مسودة',
          'لم تُرسل',
        ),
      InvoiceStatus.approved => (
          Icons.task_alt_rounded,
          'معتمدة',
          'لم تُرسل',
        ),
      InvoiceStatus.printed => (
          Icons.print_outlined,
          'مطبوعة',
          'لم تُرسل',
        ),
      InvoiceStatus.cancelled => (
          Icons.cancel_outlined,
          'ملغاة',
          'غير معتمدة',
        ),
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
          width: 72,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: statusColor, width: 3),
              right: const BorderSide(
                color: AppColors.divider,
                width: 1,
              ),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: statusColor,
                size: 15,
              ),
              const SizedBox(height: 1),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: statusColor,
                ),
              ),
              Text(
                sub,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  color: statusColor.withValues(alpha: 0.88),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
