import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/services/invoice_pdf_service.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';
import 'customer_home_page.dart';

/// صفحة طلبات الفواتير الخاصة بالعميل (مع إمكانية التعديل والإلغاء قبل القبول).
class CustomerRequestsPage extends ConsumerWidget {
  const CustomerRequestsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(invoiceRequestsProvider);
    final ctx = ref.watch(customerLineContextProvider).valueOrNull;
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;

    return AppShell(
      title: 'طلباتي',
      actions: [
        if (ctx != null) CustomerBalanceChip(ctx: ctx),
        const SizedBox(width: 6),
        ExecutiveNotificationButton(
          unread: unread,
          onTap: () => context.push('/notifications'),
        ),
      ],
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
                    message: 'لم تقم بإرسال أي طلبات فواتير بعد',
                    icon: Icons.receipt_long_outlined,
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final req = requests[i];
                return _RequestCard(
                  req: req,
                  onTap: req.status == InvoiceRequestStatus.pending
                      ? () => _showRequestActions(context, ref, req)
                      : null,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showRequestActions(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.edit_outlined,
                color: AppColors.primary,
              ),
              title: const Text('تعديل الطلب'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                Icons.cancel_outlined,
                color: AppColors.ofDanger(ctx),
              ),
              title: Text(
                'إلغاء الطلب',
                style: TextStyle(color: AppColors.ofDanger(ctx)),
              ),
              onTap: () => Navigator.of(ctx).pop('cancel'),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted || action == null) return;
    if (action == 'edit') {
      await _editRequest(context, ref, req);
    } else if (action == 'cancel') {
      await _cancelRequest(context, ref, req);
    }
  }

  Future<void> _cancelRequest(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'إلغاء الطلب',
      message: 'هل أنت متأكد من إلغاء هذا الطلب؟',
      confirmLabel: 'إلغاء الطلب',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(salesRepositoryProvider).cancelInvoiceRequest(req.id);
      ref.invalidate(invoiceRequestsProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم إلغاء الطلب بنجاح');
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _editRequest(
    BuildContext context,
    WidgetRef ref,
    InvoiceRequest req,
  ) async {
    final edited = await showDialog<bool>(
      context: context,
      builder: (_) => _EditRequestDialog(req: req),
    );
    if (edited == true && context.mounted) {
      ref.invalidate(invoiceRequestsProvider);
      AppFeedback.success(context, 'تم تعديل الطلب بنجاح');
    }
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.req, this.onTap});

  final InvoiceRequest req;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (req.status) {
      InvoiceRequestStatus.pending => AppColors.ofWarning(context),
      InvoiceRequestStatus.accepted => AppColors.ofInfo(context),
      InvoiceRequestStatus.converted => AppColors.ofSuccess(context),
      InvoiceRequestStatus.rejected => AppColors.ofDanger(context),
    };

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'طلب فاتورة',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              StatusChip(label: req.status.label, color: color, compact: true),
            ],
          ),
          const SizedBox(height: 6),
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
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.ofMuted(context),
                ),
              ),
              Text(
                'الإجمالي التقديري: ${Fmt.money(req.estimatedTotal)}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          if (req.status == InvoiceRequestStatus.pending) ...[
            const SizedBox(height: 6),
            Text(
              'اضغط على الطلب للتعديل أو الإلغاء',
              style: TextStyle(fontSize: 11, color: AppColors.ofMuted(context)),
            ),
          ],
          if (req.status == InvoiceRequestStatus.converted ||
              req.invoiceId != null) ...[
            const SizedBox(height: 10),
            _CustomerPdfActions(req: req),
          ],
        ],
      ),
    );
  }
}

class _CustomerPdfActions extends ConsumerStatefulWidget {
  const _CustomerPdfActions({required this.req});

  final InvoiceRequest req;

  @override
  ConsumerState<_CustomerPdfActions> createState() =>
      _CustomerPdfActionsState();
}

class _CustomerPdfActionsState extends ConsumerState<_CustomerPdfActions> {
  bool _busy = false;

  Future<Invoice> _resolveInvoice() async {
    if (widget.req.invoiceId != null) {
      try {
        final inv = await ref
            .read(salesRepositoryProvider)
            .getInvoice(widget.req.invoiceId!);
        if (inv != null) return inv;
      } catch (_) {
        // نستخدم بيانات الطلب كبديل إذا تعذر جلب الفاتورة
      }
    }
    return Invoice(
      id: widget.req.invoiceId ?? widget.req.id,
      distributorId: widget.req.distributorId ?? '',
      shopId: widget.req.shopId,
      status: InvoiceStatus.approved,
      subtotal: widget.req.estimatedTotal,
      discount: 0,
      total: widget.req.estimatedTotal,
      paymentStatus: PaymentStatus.unpaid,
      paidAmount: 0,
      remainingAmount: widget.req.estimatedTotal,
      shopName: widget.req.shopName,
      notes: widget.req.notes,
      createdAt: widget.req.createdAt,
      items: widget.req.items
          .map(
            (e) => InvoiceItem(
              id: e.id,
              invoiceId: widget.req.invoiceId ?? widget.req.id,
              productId: e.productId,
              productName: e.productName,
              quantity: e.quantity,
              unitPrice: e.unitPrice,
              lineTotal: e.lineTotal,
            ),
          )
          .toList(),
    );
  }

  Future<void> _export({required bool share}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final inv = await _resolveInvoice();
      final rate = ref.read(usdSypRateProvider).valueOrNull ??
          await ref.read(usdSypRateProvider.future);
      if (share) {
        await InvoicePdfService.shareInvoicePdf(inv, usdSypRate: rate);
      } else {
        await InvoicePdfService.printInvoice(inv, usdSypRate: rate);
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(share: true),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
            label: const Text('مشاركة PDF'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: _busy ? null : () => _export(share: false),
            icon: const Icon(Icons.print_outlined, size: 17),
            label: const Text('طباعة الفاتورة'),
          ),
        ),
      ],
    );
  }
}

class _EditRequestDialog extends ConsumerStatefulWidget {
  const _EditRequestDialog({required this.req});

  final InvoiceRequest req;

  @override
  ConsumerState<_EditRequestDialog> createState() => _EditRequestDialogState();
}

class _EditRequestDialogState extends ConsumerState<_EditRequestDialog> {
  late final Map<String, int> _quantities;
  late final TextEditingController _notes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _quantities = {
      for (final item in widget.req.items) item.productId: item.quantity,
    };
    _notes = TextEditingController(text: widget.req.notes ?? '');
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final items = _quantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'product_id': e.key, 'quantity': e.value})
        .toList();

    if (items.isEmpty) {
      AppFeedback.info(context, 'يجب أن يحتوي الطلب على صنف واحد على الأقل');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref
          .read(salesRepositoryProvider)
          .updateInvoiceRequest(
            requestId: widget.req.id,
            items: items,
            notes: _notes.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'تعديل الطلب',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in widget.req.items)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.productName,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            final q = _quantities[item.productId] ?? 0;
                            if (q > 0) _quantities[item.productId] = q - 1;
                          }),
                    icon: Icon(
                      Icons.remove_circle_outline_rounded,
                      color: AppColors.ofDanger(context),
                      size: 20,
                    ),
                  ),
                  Text(
                    '${_quantities[item.productId] ?? 0}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            final q = _quantities[item.productId] ?? 0;
                            _quantities[item.productId] = q + 1;
                          }),
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}
