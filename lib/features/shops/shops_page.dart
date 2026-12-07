import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import 'map_location_picker.dart';
import 'shop_auto_account_helper.dart';

/// قائمة المحلات — للمندوب والإدارة.
class ShopsPage extends ConsumerStatefulWidget {
  const ShopsPage({super.key});

  @override
  ConsumerState<ShopsPage> createState() => _ShopsPageState();
}

class _ShopsPageState extends ConsumerState<ShopsPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(shopsProvider);
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المحلات'),
        actions: [
          IconButton(
            tooltip: 'إضافة محل',
            onPressed: _addShop,
            icon: const Icon(Icons.add_business_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AppSearchField(
              hintText: 'ابحث بالاسم أو المنطقة أو الهاتف...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(shopsProvider);
                await ref.read(shopsProvider.future);
              },
              child: async.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () => ref.invalidate(shopsProvider),
                ),
                data: (all) {
                  final term = _query.trim().toLowerCase();
                  final shops = term.isEmpty
                      ? all
                      : all
                            .where(
                              (s) =>
                                  s.name.toLowerCase().contains(term) ||
                                  (s.area ?? '').toLowerCase().contains(term) ||
                                  (s.phone ?? '').contains(term),
                            )
                            .toList();

                  if (shops.isEmpty) {
                    return const EmptyState(
                      message: 'لا توجد محلات',
                      icon: Icons.storefront_outlined,
                    );
                  }

                  return ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                    children: [
                      UnifiedList(
                        children: [
                          for (final shop in shops)
                            _ShopTile(
                              shop: shop,
                              onCreateAccount: isAdmin
                                  ? () => createAutoAccountForShop(
                                        context,
                                        ref,
                                        shop,
                                      )
                                  : null,
                              onEditLocation: () => _editShopLocation(shop),
                              onDelete: () => _deleteShop(shop),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: AppPrimaryFab(
        label: 'محل جديد',
        icon: Icons.add,
        onPressed: _addShop,
      ),
    );
  }

  Future<void> _editShopLocation(Shop shop) async {
    final picked = await pickLocationOnMap(
      context,
      initialLat: shop.latitude,
      initialLng: shop.longitude,
      title: 'موقع ${shop.name}',
    );
    if (picked == null || !mounted) return;
    try {
      await ref.read(salesRepositoryProvider).updateShop(shop.id, {
        'latitude': picked.latitude,
        'longitude': picked.longitude,
      });
      ref.invalidate(shopsProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم تحديث موقع "${shop.name}" على الخريطة');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _deleteShop(Shop shop) async {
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
      if (mounted) {
        AppFeedback.success(context, 'تم حذف محل "${shop.name}" بنجاح');
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _addShop() async {
    final ownerId = ref.read(currentProfileProvider)?.id;
    if (ownerId == null) {
      AppFeedback.info(context, 'غير مسجّل الدخول');
      return;
    }
    final shop = await showDialog<Shop>(
      context: context,
      builder: (_) => const _ShopFormDialog(),
    );
    if (shop == null) return;
    try {
      await ref.read(salesRepositoryProvider).createShop(shop, ownerId);
      ref.invalidate(shopsProvider);
      if (mounted) AppFeedback.success(context, 'تمت إضافة المحل');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _ShopTile extends StatelessWidget {
  const _ShopTile({
    required this.shop,
    this.onCreateAccount,
    this.onEditLocation,
    this.onDelete,
  });

  final Shop shop;
  final VoidCallback? onCreateAccount;
  final VoidCallback? onEditLocation;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        context.push('/shop/${shop.id}');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            AppIconTile(
              icon: Icons.storefront_outlined,
              color: shop.previousDebt > 0
                  ? AppColors.ofDanger(context)
                  : AppColors.primary,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (shop.lineName != null) 'خط: ${shop.lineName!}',
                      if (shop.area != null) shop.area!,
                      if (shop.phone != null) shop.phone!,
                      if (shop.contactName != null) shop.contactName!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (shop.previousDebt > 0)
              StatusChip(
                label: 'دين ${Fmt.money(shop.previousDebt)}',
                color: AppColors.ofDanger(context),
                compact: true,
              ),
            if (shop.hasLocation)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Tooltip(
                  message: 'موقع جغرافي محدد',
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on,
                      size: 14,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                size: 20,
                color: AppColors.ofMuted(context),
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onSelected: (val) {
                if (val == 'details') {
                  context.push('/shop/${shop.id}');
                } else if (val == 'create_account') {
                  onCreateAccount?.call();
                } else if (val == 'edit_location') {
                  onEditLocation?.call();
                } else if (val == 'delete') {
                  onDelete?.call();
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'details',
                  child: Row(
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: AppColors.ofTextPrimary(context),
                      ),
                      const SizedBox(width: 8),
                      const Text('عرض التفاصيل'),
                    ],
                  ),
                ),
                if (onCreateAccount != null)
                  const PopupMenuItem(
                    value: 'create_account',
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_add_alt_1_outlined,
                          size: 18,
                          color: AppColors.success,
                        ),
                        SizedBox(width: 8),
                        Text('إنشاء حساب تلقائي'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'edit_location',
                  child: Row(
                    children: [
                      Icon(
                        Icons.edit_location_alt_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Text('تعديل الموقع على الخريطة'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.ofDanger(context),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'حذف المحل',
                        style: TextStyle(color: AppColors.ofDanger(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShopFormDialog extends ConsumerStatefulWidget {
  const _ShopFormDialog();

  @override
  ConsumerState<_ShopFormDialog> createState() => _ShopFormDialogState();
}

class _ShopFormDialogState extends ConsumerState<_ShopFormDialog> {
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _debt = TextEditingController(text: '0');

  String? _lineId;
  double? _latitude;
  double? _longitude;
  bool _fetchingLocation = false;

  @override
  void dispose() {
    _name.dispose();
    _contact.dispose();
    _phone.dispose();
    _area.dispose();
    _address.dispose();
    _debt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'محل جديد',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم المحل *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contact,
              decoration: const InputDecoration(labelText: 'اسم المسؤول'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'الهاتف'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _area,
              decoration: const InputDecoration(labelText: 'المنطقة'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'العنوان'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _debt,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'دين سابق'),
            ),
            const SizedBox(height: 10),
            ref.watch(distributionLinesProvider).when(
                  data: (lines) => DropdownButtonFormField<String?>(
                    initialValue: _lineId,
                    decoration: const InputDecoration(
                      labelText: 'خط التوزيع',
                      prefixIcon: Icon(Icons.route_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('بدون خط توزيع'),
                      ),
                      for (final line in lines)
                        DropdownMenuItem<String?>(
                          value: line.id,
                          child: Text(line.name),
                        ),
                    ],
                    onChanged: (v) => setState(() => _lineId = v),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: _latitude != null
                    ? AppColors.accent.withValues(alpha: 0.08)
                    : AppColors.ofSurfaceSubtle(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _latitude != null
                      ? AppColors.accent.withValues(alpha: 0.3)
                      : AppColors.ofBorder(context),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    _latitude != null
                        ? Icons.location_on
                        : Icons.location_off_outlined,
                    color: _latitude != null
                        ? AppColors.accent
                        : AppColors.ofMuted(context),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _latitude != null
                          ? 'الموقع: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}'
                          : 'الموقع الجغرافي (GPS) غير محدد',
                      style: TextStyle(
                        fontSize: 12,
                        color: _latitude != null
                            ? AppColors.ofTextPrimary(context)
                            : AppColors.ofMuted(context),
                        fontWeight: _latitude != null
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (_fetchingLocation)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else ...[
                    IconButton(
                      tooltip: 'تحديد يدوياً على الخريطة',
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        final picked = await pickLocationOnMap(
                          context,
                          initialLat: _latitude,
                          initialLng: _longitude,
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _latitude = picked.latitude;
                            _longitude = picked.longitude;
                          });
                        }
                      },
                      icon: const Icon(
                        Icons.map_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      onPressed: () async {
                        setState(() => _fetchingLocation = true);
                        try {
                          final pos = await const LocationService()
                              .currentPosition();
                          if (pos != null && mounted) {
                            setState(() {
                              _latitude = pos.latitude;
                              _longitude = pos.longitude;
                            });
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AppFeedback.error(context, e.toString());
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _fetchingLocation = false);
                          }
                        }
                      },
                      icon: const Icon(Icons.my_location, size: 16),
                      label: Text(_latitude != null ? 'تحديث' : 'الحالي'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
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
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) {
              AppFeedback.info(context, 'اسم المحل مطلوب');
              return;
            }
            Navigator.of(context).pop(
              Shop(
                id: '',
                name: name,
                contactName: _contact.text,
                phone: _phone.text,
                area: _area.text,
                address: _address.text,
                previousDebt: double.tryParse(_debt.text.trim()) ?? 0,
                lineId: _lineId,
                latitude: _latitude,
                longitude: _longitude,
              ),
            );
          },
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}
