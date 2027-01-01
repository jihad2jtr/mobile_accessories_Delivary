import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// فتح نافذة دمج فاتورتين لنفس المحل (تُبقي الفاتورة المستهدفة وتدمج أصناف ومجاميع الثانية فيها).
Future<bool> showMergeInvoiceSheet(
  BuildContext context,
  WidgetRef ref, {
  required Invoice baseInvoice,
}) async {
  if (baseInvoice.isCancelled ||
      baseInvoice.status == InvoiceStatus.partiallyReturned) {
    AppFeedback.info(context, 'لا يمكن دمج فاتورة ملغاة أو مرتجعة جزئياً');
    return false;
  }

  final merged = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.ofSurface(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _MergeInvoiceSheet(baseInvoice: baseInvoice),
  );
  return merged == true;
}

class _MergeInvoiceSheet extends ConsumerStatefulWidget {
  const _MergeInvoiceSheet({required this.baseInvoice});

  final Invoice baseInvoice;

  @override
  ConsumerState<_MergeInvoiceSheet> createState() => _MergeInvoiceSheetState();
}

class _MergeInvoiceSheetState extends ConsumerState<_MergeInvoiceSheet> {
  Invoice? _selectedSource;
  final _noteCtrl = TextEditingController();
  bool _merging = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndMerge() async {
    final source = _selectedSource;
    if (source == null || _merging) return;
    final target = widget.baseInvoice;

    final ok = await AppFeedback.confirm(
      context,
      title: 'تأكيد دمج الفاتورتين',
      message:
          'سيتم دمج أصناف ومجاميع الفاتورة ${source.numberLabel} داخل الفاتورة ${target.numberLabel} للمحل «${target.shopName ?? ''}»، وأرشفة الفاتورة ${source.numberLabel} تلقائياً دون التأثير على المخزون.\n\nهل تريد المتابعة؟',
      confirmLabel: 'دمج الآن',
    );
    if (!ok || !mounted) return;

    setState(() => _merging = true);
    try {
      await ref.read(salesRepositoryProvider).mergeInvoices(
            targetInvoiceId: target.id,
            sourceInvoiceId: source.id,
            note: _noteCtrl.text.trim(),
          );
      ref.invalidate(invoiceDetailProvider(target.id));
      ref.invalidate(invoiceDetailProvider(source.id));
      ref.invalidate(pendingInvoicesProvider);
      ref.invalidate(allInvoicesProvider);
      ref.invalidate(myInvoicesProvider);
      ref.invalidate(dashboardStatsProvider);
      if (target.shopId.isNotEmpty) {
        ref.invalidate(shopInvoicesProvider(target.shopId));
        ref.invalidate(shopAccountProvider(target.shopId));
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppFeedback.success(
        context,
        'تم دمج الفاتورة ${source.numberLabel} في الفاتورة ${target.numberLabel} بنجاح',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _merging = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.baseInvoice;
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final myId = profile?.id ?? '';
    final shopInvoicesAsync = ref.watch(shopInvoicesProvider(base.shopId));
    final currentRate = ref.watch(usdSypRateProvider).valueOrNull;
    final effectiveRate = base.effectiveRate(currentRate);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.ofBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const AppIconTile(
                  icon: Icons.call_merge_rounded,
                  color: AppColors.primary,
                  size: 38,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'دمج فاتورتين لنفس المحل',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                      Text(
                        '${base.shopName ?? 'المحل'} · الفاتورة الرئيسية ${base.numberLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.infoSoft,
                borderRadius: AppRadius.borderSm,
                border: Border.all(color: AppColors.infoBorder),
              ),
              child: Text(
                'اختر فاتورة أخرى لنفس المحل (${base.invoiceType.label} · ${base.isDraft ? 'مسودة' : 'معتمدة'}) لدمج أصنافها ومجاميعها داخل الفاتورة ${base.numberLabel}.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: shopInvoicesAsync.when(
                loading: () =>
                    const LoadingView(message: 'جاري جلب فواتير المحل...'),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () => ref.invalidate(shopInvoicesProvider(base.shopId)),
                ),
                data: (allShopInvoices) {
                  final candidates = allShopInvoices.where((inv) {
                    if (inv.id == base.id) return false;
                    if (inv.isCancelled ||
                        inv.status == InvoiceStatus.partiallyReturned) {
                      return false;
                    }
                    if (inv.invoiceType != base.invoiceType) return false;
                    if (inv.isDraft != base.isDraft) return false;
                    if (!base.isPhonesInvoice && inv.vehicleId != base.vehicleId) {
                      return false;
                    }
                    if (!isAdmin && inv.distributorId != myId) return false;
                    return true;
                  }).toList();

                  if (candidates.isEmpty) {
                    return const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      message:
                          'لا توجد فاتورة أخرى متوافقة لنفس المحل للدمج\n(يجب أن تكون من نفس النوع ونفس الحالة مسودة/معتمدة)',
                    );
                  }

                  return ListView.separated(
                    itemCount: candidates.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final inv = candidates[i];
                      final selected = _selectedSource?.id == inv.id;
                      return AppCard(
                        padding: const EdgeInsets.all(12),
                        isSelected: selected,
                        onTap: () => setState(() => _selectedSource = inv),
                        child: Row(
                          children: [
                            Icon(
                              selected
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.ofMuted(context),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'فاتورة ${inv.numberLabel}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              AppColors.ofTextPrimary(context),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      StatusChip(
                                        label: inv.status.label,
                                        color: AppColors.invoiceStatus(
                                          inv.status.db,
                                        ),
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${Fmt.dateTime(inv.createdAt)}${inv.distributorName != null ? ' · ${inv.distributorName}' : ''}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.ofMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  Fmt.moneyInCurrency(
                                    inv.total,
                                    currency: inv.currency,
                                    usdSypRate: inv.effectiveRate(currentRate),
                                  ),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ofPrimaryText(context),
                                    fontFeatures: AppTypography.tabularFigures,
                                  ),
                                ),
                                StatusChip(
                                  label: inv.paymentStatus.label,
                                  color: AppColors.paymentStatus(
                                    inv.paymentStatus.db,
                                  ),
                                  compact: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (_selectedSource != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.ofPrimarySoft(context),
                  borderRadius: AppRadius.borderMd,
                  border: Border.all(color: AppColors.ofPrimaryBorder(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'معاينة الفاتورة بعد الدمج (${base.numberLabel} + ${_selectedSource!.numberLabel})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofPrimaryText(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'الإجمالي الجديد المتوقع:',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                        Text(
                          Fmt.moneyInCurrency(
                            base.total + _selectedSource!.total,
                            currency: base.currency,
                            usdSypRate: effectiveRate,
                          ),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.ofTextPrimary(context),
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة الدمج (اختياري)',
                  isDense: true,
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
            ],
            const SizedBox(height: 12),
            AppButton(
              label: _selectedSource == null
                  ? 'اختر فاتورة للدمج أولاً'
                  : 'تأكيد دمج ${_selectedSource!.numberLabel} في ${base.numberLabel}',
              icon: Icons.call_merge_rounded,
              isLoading: _merging,
              onPressed:
                  (_selectedSource == null || _merging) ? null : _confirmAndMerge,
            ),
          ],
        ),
      ),
    );
  }
}
