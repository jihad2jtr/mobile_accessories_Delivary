import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة الضمان (للإدارة فقط):
/// تحديد المنتج من المخزون، تعيين تاريخ انتهاء الضمان، وإضافة ملاحظة تظهر عند الفحص.
class WarrantiesPage extends ConsumerWidget {
  const WarrantiesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(warrantiesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('قسم الضمان'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(warrantiesProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context, ref),
        icon: const Icon(Icons.verified_user_outlined),
        label: const Text('تحديد ضمان منتج'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(warrantiesProvider);
          await ref.read(warrantiesProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(message: 'جاري تحميل قائمة الضمان'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(warrantiesProvider),
          ),
          data: (list) {
            if (list.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message:
                        'لا توجد منتجات مضاف لها ضمان حالياً\nاضغط «تحديد ضمان منتج» لاختيار منتج وتحديد مدته',
                    icon: Icons.verified_user_outlined,
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final w = list[i];
                final valid = w.isValid;
                final color = valid
                    ? AppColors.ofSuccess(context)
                    : AppColors.ofDanger(context);

                return AppCard(
                  onTap: () => _openForm(context, ref, existing: w),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppProductThumbnail(
                        imageUrl: w.imageUrl,
                        size: 56,
                        borderRadius: 10,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    w.productName ?? 'منتج',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ofTextPrimary(context),
                                    ),
                                  ),
                                ),
                                StatusChip(
                                  label: valid ? 'ساري' : 'منتهي',
                                  color: color,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ينتهي في: ${Fmt.date(w.warrantyExpiresAt)}'
                              '${(w.barcode != null && w.barcode!.isNotEmpty) ? ' · باركود: ${w.barcode}' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                            if (w.note != null && w.note!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'ملاحظة: ${w.note}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف الضمان',
                        onPressed: () => _delete(context, ref, w),
                        icon: Icon(
                          Icons.delete_outline,
                          color: AppColors.ofDanger(context),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    ProductWarranty? existing,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _WarrantyFormDialog(existing: existing),
    );
    if (saved == true) {
      ref.invalidate(warrantiesProvider);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    ProductWarranty w,
  ) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف الضمان',
      message: 'هل تريد إزالة الضمان عن «${w.productName ?? 'هذا المنتج'}»؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteWarranty(w.id);
      ref.invalidate(warrantiesProvider);
      if (context.mounted) AppFeedback.success(context, 'تم حذف الضمان');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _WarrantyFormDialog extends ConsumerStatefulWidget {
  const _WarrantyFormDialog({this.existing});

  final ProductWarranty? existing;

  @override
  ConsumerState<_WarrantyFormDialog> createState() =>
      _WarrantyFormDialogState();
}

class _WarrantyFormDialogState extends ConsumerState<_WarrantyFormDialog> {
  late String? _productId = widget.existing?.productId;
  late DateTime _expiresAt =
      widget.existing?.warrantyExpiresAt ??
      DateTime.now().add(const Duration(days: 365));
  late final TextEditingController _noteCtrl = TextEditingController(
    text: widget.existing?.note ?? '',
  );
  late bool _isActive = widget.existing?.isActive ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiresAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null && mounted) {
      setState(() => _expiresAt = picked);
    }
  }

  void _addMonths(int months) {
    final now = DateTime.now();
    setState(() {
      _expiresAt = DateTime(now.year, now.month + months, now.day);
    });
  }

  Future<void> _save() async {
    if (_productId == null || _productId!.isEmpty) {
      AppFeedback.info(context, 'اختر المنتج من المخزون أولاً');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).upsertWarranty(
            productId: _productId!,
            expiresAt: _expiresAt,
            note: _noteCtrl.text.trim(),
            isActive: _isActive,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(activeProductsProvider).valueOrNull ?? const [];

    return AlertDialog(
      title: Text(
        widget.existing == null ? 'تحديد ضمان لمنتج' : 'تعديل ضمان المنتج',
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _productId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'المنتج من المخزون *',
                ),
                items: products
                    .map(
                      (p) => DropdownMenuItem<String>(
                        value: p.id,
                        child: Text(
                          p.barcode != null && p.barcode!.isNotEmpty
                              ? '${p.name} (${p.barcode})'
                              : p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: widget.existing != null
                    ? null
                    : (v) => setState(() => _productId = v),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'تاريخ انتهاء الضمان *',
                    prefixIcon: Icon(Icons.event_outlined),
                  ),
                  child: Text(
                    Fmt.date(_expiresAt),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  ActionChip(
                    label: const Text('3 أشهر'),
                    onPressed: () => _addMonths(3),
                  ),
                  ActionChip(
                    label: const Text('6 أشهر'),
                    onPressed: () => _addMonths(6),
                  ),
                  ActionChip(
                    label: const Text('سنة'),
                    onPressed: () => _addMonths(12),
                  ),
                  ActionChip(
                    label: const Text('سنتان'),
                    onPressed: () => _addMonths(24),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة الضمان (تظهر للمستخدم عند الفحص)',
                  hintText: 'مثال: هذا المنتج عليه ضمان أعطال لصاحب المحل',
                  prefixIcon: Icon(Icons.note_alt_outlined),
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('الضمان فعّال'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ الضمان'),
        ),
      ],
    );
  }
}
