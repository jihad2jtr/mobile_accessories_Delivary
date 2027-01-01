import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/services/location_service.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../invoices/invoice_preview_dialog.dart';
import '../invoices/invoice_widgets.dart';
import 'map_location_picker.dart';
import 'shop_auto_account_helper.dart';

/// تفاصيل محل + حساب الديون + فواتيره.
class ShopDetailPage extends ConsumerWidget {
  const ShopDetailPage({super.key, required this.shopId});

  final String shopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final canManageDebt = isAdmin ||
        (profile?.hasPermission(DistributorPermission.canManageShopDebt) ??
            false);
    final canManageDiscounts = isAdmin ||
        (profile?.hasPermission(DistributorPermission.canManageDiscounts) ??
            false);
    final shop = _findShop(ref.watch(shopsProvider));
    final accountAsync = ref.watch(shopAccountProvider(shopId));
    final invoicesAsync = ref.watch(shopInvoicesProvider(shopId));

    return Scaffold(
      appBar: AppBar(
        title: Text(shop?.name ?? 'المحل'),
        actions: [
          if (isAdmin && shop != null)
            IconButton(
              tooltip: 'إنشاء حساب تلقائي للمحل',
              onPressed: () => createAutoAccountForShop(context, ref, shop),
              icon: const Icon(
                Icons.person_add_alt_1_outlined,
                color: AppColors.success,
              ),
            ),
          if (canManageDiscounts && shop != null)
            IconButton(
              tooltip: 'حسم مخصص للمحل',
              onPressed: () => context.push('/shop/${shop.id}/discounts'),
              icon: const Icon(
                Icons.percent_rounded,
                color: AppColors.primary,
              ),
            ),
          if (canManageDebt && shop != null)
            IconButton(
              tooltip: 'تعديل الدين',
              onPressed: () => _editDebt(context, ref, shop),
              icon: const Icon(Icons.edit_outlined),
            ),
          if (shop != null)
            IconButton(
              tooltip: 'حذف المحل',
              onPressed: () => _deleteShop(context, ref, shop),
              icon: Icon(
                Icons.delete_outline_rounded,
                color: AppColors.ofDanger(context),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(shopsProvider);
          ref.invalidate(shopAccountProvider(shopId));
          ref.invalidate(shopInvoicesProvider(shopId));
          await ref.read(shopAccountProvider(shopId).future);
        },
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverList.list(
                children: [
                  if (shop != null) _ShopHeader(shop: shop),
                  if (shop != null &&
                      (canManageDiscounts || shop.hasCustomDiscount)) ...[
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: canManageDiscounts
                          ? () => context.push('/shop/${shop.id}/discounts')
                          : null,
                      child: Row(
                        children: [
                          const AppIconTile(
                            icon: Icons.percent_rounded,
                            color: AppColors.primary,
                            size: 38,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'الحسم المخصص للمحل',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ofTextPrimary(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  shop.hasCustomDiscount
                                      ? shop.discountLabel
                                      : 'لا يوجد حسم عام — اضغط لتخصيص الحسم أو أسعار المنتجات',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: shop.hasCustomDiscount
                                        ? AppColors.ofSuccess(context)
                                        : AppColors.ofTextSecondary(context),
                                    fontWeight: shop.hasCustomDiscount
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (canManageDiscounts)
                            Icon(
                              Icons.chevron_left_rounded,
                              color: AppColors.ofMuted(context),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  const SectionTitle(
                    'الحساب',
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                  accountAsync.when(
                    loading: () =>
                        const SizedBox(height: 120, child: LoadingView()),
                    error: (e, _) => ErrorView(
                      message: describeError(e),
                      onRetry: () =>
                          ref.invalidate(shopAccountProvider(shopId)),
                    ),
                    data: (account) => UnifiedList(
                      footer: account.debtNote == null
                          ? null
                          : Text(
                              'ملاحظة الدين: ${account.debtNote}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                      children: [
                        InfoRow(
                          label: 'دين سابق',
                          value: Fmt.moneyWithCurrency(account.previousDebt),
                        ),
                        InfoRow(
                          label: 'إجمالي الفواتير',
                          value: Fmt.moneyWithCurrency(account.invoicesTotal),
                        ),
                        InfoRow(
                          label: 'المدفوع',
                          value: Fmt.moneyWithCurrency(account.paidTotal),
                          valueColor: AppColors.ofSuccess(context),
                        ),
                        InfoRow(
                          label: 'غير المدفوع',
                          value: Fmt.moneyWithCurrency(account.unpaidTotal),
                          valueColor: AppColors.ofWarning(context),
                        ),
                        InfoRow(
                          label: 'الرصيد الحالي',
                          value: Fmt.moneyWithCurrency(account.currentDebt),
                          valueColor: account.hasDebt
                              ? AppColors.ofDanger(context)
                              : AppColors.ofSuccess(context),
                        ),
                        InfoRow(
                          label: 'عدد الفواتير',
                          value: '${account.invoicesCount}',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const SectionTitle(
                    'فواتير المحل',
                    icon: Icons.receipt_long_outlined,
                  ),
                ],
              ),
            ),
            ...invoicesAsync.when<List<Widget>>(
              loading: () => const [
                SliverToBoxAdapter(
                  child: SizedBox(height: 120, child: LoadingView()),
                ),
              ],
              error: (e, _) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ErrorView(
                      message: describeError(e),
                      onRetry: () =>
                          ref.invalidate(shopInvoicesProvider(shopId)),
                    ),
                  ),
                ),
              ],
              data: (invoices) {
                if (invoices.isEmpty) {
                  return const [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 0, 16, 32),
                        child: EmptyState(
                          message: 'لا توجد فواتير لهذا المحل',
                          icon: Icons.receipt_long_outlined,
                        ),
                      ),
                    ),
                  ];
                }
                final usdSypRate = ref.watch(usdSypRateProvider).valueOrNull;
                return [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                    sliver: SliverList.separated(
                      itemCount: invoices.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (context, i) {
                        final inv = invoices[i];
                        return InvoiceTile(
                          invoice: inv,
                          showDistributor: isAdmin,
                          usdSypRate: usdSypRate,
                          onTap: () => context.push('/invoice/${inv.id}'),
                          onPreview: () =>
                              showInvoicePreviewDialog(context, ref, inv),
                        );
                      },
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      ),
    );
  }

  Shop? _findShop(AsyncValue<List<Shop>> async) {
    final list = async.valueOrNull;
    if (list == null) return null;
    for (final s in list) {
      if (s.id == shopId) return s;
    }
    return null;
  }

  Future<void> _deleteShop(
    BuildContext context,
    WidgetRef ref,
    Shop shop,
  ) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'حذف المحل',
      message:
          'هل أنت متأكد من حذف محل "${shop.name}"؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'تأكيد الحذف',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(salesRepositoryProvider).deleteShop(shop.id);
      ref.invalidate(shopsProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم حذف محل "${shop.name}" بنجاح');
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _editDebt(BuildContext context, WidgetRef ref, Shop shop) async {
    final result = await showDialog<(double, String?)>(
      context: context,
      builder: (_) => _DebtDialog(shop: shop),
    );
    if (result == null) return;
    try {
      await ref
          .read(salesRepositoryProvider)
          .updateShopDebt(
            shopId: shop.id,
            previousDebt: result.$1,
            debtNote: result.$2,
          );
      ref.invalidate(shopsProvider);
      ref.invalidate(shopAccountProvider(shopId));
      if (context.mounted) AppFeedback.success(context, 'تم تحديث الدين');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _ShopHeader extends ConsumerStatefulWidget {
  const _ShopHeader({required this.shop});

  final Shop shop;

  @override
  ConsumerState<_ShopHeader> createState() => _ShopHeaderState();
}

class _ShopHeaderState extends ConsumerState<_ShopHeader> {
  bool _updatingLocation = false;

  Future<void> _updateLocation() async {
    setState(() => _updatingLocation = true);
    try {
      final pos = await const LocationService().currentPosition();
      if (pos != null && mounted) {
        await ref.read(salesRepositoryProvider).updateShop(widget.shop.id, {
          'latitude': pos.latitude,
          'longitude': pos.longitude,
        });
        ref.invalidate(shopsProvider);
        if (mounted) {
          AppFeedback.success(context, 'تم حفظ موقع المحل على الخريطة بنجاح');
        }
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e.toString());
    } finally {
      if (mounted) setState(() => _updatingLocation = false);
    }
  }

  Future<void> _editLocationOnMap() async {
    final picked = await pickLocationOnMap(
      context,
      initialLat: widget.shop.latitude,
      initialLng: widget.shop.longitude,
      title: 'موقع ${widget.shop.name}',
    );
    if (picked == null || !mounted) return;

    setState(() => _updatingLocation = true);
    try {
      await ref.read(salesRepositoryProvider).updateShop(widget.shop.id, {
        'latitude': picked.latitude,
        'longitude': picked.longitude,
      });
      ref.invalidate(shopsProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم تعديل موقع المحل على الخريطة بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e.toString());
    } finally {
      if (mounted) setState(() => _updatingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    final lines = <String>[
      if (shop.area != null && shop.area!.isNotEmpty) shop.area!,
      if (shop.address != null && shop.address!.isNotEmpty) shop.address!,
      if (shop.phone != null && shop.phone!.isNotEmpty) shop.phone!,
      if (shop.contactName != null && shop.contactName!.isNotEmpty)
        'المسؤول: ${shop.contactName!}',
    ];

    return Container(
      key: const Key('shop-detail-header'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.ofBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIconTile(icon: Icons.storefront_outlined, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lines.isEmpty
                          ? 'لا توجد بيانات إضافية'
                          : lines.join(' · '),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (shop.previousDebt > 0)
                StatusChip(
                  label: Fmt.money(shop.previousDebt),
                  color: AppColors.ofDanger(context),
                  icon: Icons.warning_amber_rounded,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.ofDivider(context)),
          const SizedBox(height: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    shop.hasLocation
                        ? Icons.location_on
                        : Icons.location_off_outlined,
                    size: 16,
                    color: shop.hasLocation
                        ? AppColors.ofPrimaryText(context)
                        : AppColors.ofMuted(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      shop.hasLocation
                          ? 'محدد على الخريطة: ${shop.latitude!.toStringAsFixed(4)}, ${shop.longitude!.toStringAsFixed(4)}'
                          : 'الموقع غير محدد على الخريطة',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: shop.hasLocation
                            ? AppColors.ofTextPrimary(context)
                            : AppColors.ofMuted(context),
                        fontWeight: shop.hasLocation
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (_updatingLocation)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              if (!_updatingLocation) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _editLocationOnMap,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                        icon: const Icon(
                          Icons.edit_location_alt_outlined,
                          size: 14,
                        ),
                        label: const Text(
                          'من الخريطة',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _updateLocation,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                        icon: const Icon(Icons.my_location, size: 14),
                        label: Text(
                          shop.hasLocation ? 'تحديث GPS' : 'تحديد GPS',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.push('/invoice/new', extra: shop),
              icon: const Icon(Icons.add_shopping_cart, size: 18),
              label: const Text('إنشاء فاتورة جديدة للمحل'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DebtDialog extends StatefulWidget {
  const _DebtDialog({required this.shop});

  final Shop shop;

  @override
  State<_DebtDialog> createState() => _DebtDialogState();
}

class _DebtDialogState extends State<_DebtDialog> {
  late final TextEditingController _debt = TextEditingController(
    text: Fmt.formatClean(widget.shop.previousDebt),
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.shop.debtNote ?? '',
  );

  @override
  void dispose() {
    _debt.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'تعديل الدين',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _debt,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'الدين السابق'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'ملاحظة'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: TextStyle(color: AppColors.ofMuted(context)),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          onPressed: () => Navigator.of(
            context,
          ).pop((double.tryParse(_debt.text.trim()) ?? 0, _note.text.trim())),
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
