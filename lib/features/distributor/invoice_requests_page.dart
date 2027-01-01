import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة طلبات إنشاء الفواتير الواردة من العملاء للموزع.
class DistributorInvoiceRequestsPage extends ConsumerWidget {
  const DistributorInvoiceRequestsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(invoiceRequestsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('طلبات الفواتير من العملاء'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(invoiceRequestsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(invoiceRequestsProvider);
          await ref.read(invoiceRequestsProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(message: 'جاري تحميل الطلبات'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(invoiceRequestsProvider),
          ),
          data: (requests) {
            if (requests.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message: 'لا توجد طلبات فواتير من العملاء حالياً',
                    icon: Icons.inbox_outlined,
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _DistributorRequestCard(
                req: requests[i],
                onConvert: () => _convertToInvoice(context, ref, requests[i]),
                onReject: () => _reject(context, ref, requests[i]),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _convertToInvoice(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    try {
      if (req.isPhonesRequest) {
        if (context.mounted) {
          AppFeedback.info(
            context,
            'طلبات الجوالات تُعتمد مباشرة من الإدارة كفاتورة جوالات منفصلة',
          );
        }
        return;
      }
      final ctx = await ref.read(myContextProvider.future);
      if (!ctx.hasOpenRoute) {
        if (context.mounted) {
          AppFeedback.info(context, 'يجب بدء رحلة التوزيع أولاً لإنشاء الفاتورة');
        }
        return;
      }

      final combinedNotes = [
        if (req.notes != null && req.notes!.trim().isNotEmpty) req.notes!.trim(),
        if (req.discountSummary != null && req.discountSummary!.trim().isNotEmpty)
          'الحسم التلقائي: ${req.discountSummary!.trim()}',
      ].join('\n');

      final invoiceId = await ref.read(salesRepositoryProvider).saveInvoice(
            shopId: req.shopId,
            routeId: ctx.route!.id,
            discount: req.discountAmount,
            paymentStatus: PaymentStatus.unpaid.db,
            paidAmount: 0,
            items: req.items
                .where((e) => e.productId != null)
                .map((e) => {
                      'product_id': e.productId,
                      'quantity': e.quantity,
                      'unit_price': e.unitPrice,
                    })
                .toList(),
            notes: combinedNotes.isEmpty ? null : combinedNotes,
          );

      await ref.read(salesRepositoryProvider).respondInvoiceRequest(
            requestId: req.id,
            status: InvoiceRequestStatus.converted,
            invoiceId: invoiceId,
          );

      ref.invalidate(invoiceRequestsProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم إنشاء مسودة الفاتورة بنجاح');
        context.push('/invoice/$invoiceId/edit');
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _reject(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'رفض الطلب',
      message: 'هل تريد رفض طلب الفاتورة من ${req.shopName ?? 'العميل'}؟',
      confirmLabel: 'رفض',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(salesRepositoryProvider).respondInvoiceRequest(
            requestId: req.id,
            status: InvoiceRequestStatus.rejected,
          );
      ref.invalidate(invoiceRequestsProvider);
      if (context.mounted) AppFeedback.info(context, 'تم رفض الطلب');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _DistributorRequestCard extends StatelessWidget {
  const _DistributorRequestCard({
    required this.req,
    required this.onConvert,
    required this.onReject,
  });

  final InvoiceRequest req;
  final VoidCallback onConvert;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final color = switch (req.status) {
      InvoiceRequestStatus.pending => AppColors.ofWarning(context),
      InvoiceRequestStatus.accepted => AppColors.ofInfo(context),
      InvoiceRequestStatus.converted => AppColors.ofSuccess(context),
      InvoiceRequestStatus.rejected => AppColors.ofDanger(context),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(
                icon: Icons.storefront_rounded,
                color: color,
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req.shopName ?? 'محل',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    if (req.lineName != null)
                      Text(
                        req.lineName!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                  ],
                ),
              ),
              StatusChip(
                label: req.invoiceType.label,
                color: req.isPhonesRequest ? AppColors.sky : AppColors.teal,
                compact: true,
              ),
              const SizedBox(width: 4),
              StatusChip(label: req.status.label, color: color, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in req.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${item.productName} × ${item.quantity}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ),
                  Text(
                    Fmt.money(item.lineTotal),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                ],
              ),
            ),
          if (req.notes != null && req.notes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'ملاحظة: ${req.notes}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],
          const Divider(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                Fmt.dateTime(req.createdAt),
                style: TextStyle(fontSize: 11, color: AppColors.ofMuted(context)),
              ),
              Text(
                req.discountAmount > 0
                    ? 'الصافي: ${Fmt.money(req.netEstimatedTotal)} (حسم ${Fmt.money(req.discountAmount)})'
                    : 'الإجمالي: ${Fmt.money(req.netEstimatedTotal)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          if (req.status == InvoiceRequestStatus.pending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onConvert,
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: const Text('إنشاء فاتورة'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.ofDanger(context),
                  ),
                  child: const Text('رفض'),
                ),
              ],
            ),
          ] else if (req.invoiceId != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => context.push('/invoice/${req.invoiceId}'),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('عرض الفاتورة'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
