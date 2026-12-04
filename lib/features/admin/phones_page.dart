import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة الجوالات (للإدارة فقط):
/// إضافة، تعديل، وحذف الجوالات (الماركة، اسم الجوال، السعر، الرام، الذاكرة).
class PhonesPage extends ConsumerStatefulWidget {
  const PhonesPage({super.key});

  @override
  ConsumerState<PhonesPage> createState() => _PhonesPageState();
}

class _PhonesPageState extends ConsumerState<PhonesPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _onlyActive = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(phonesProvider);
    ref.invalidate(activePhonesProvider);
    await ref.read(phonesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(phonesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الجوالات'),
        actions: [
          IconButton(
            tooltip: _onlyActive ? 'عرض الكل' : 'المتاحة فقط',
            onPressed: () => setState(() => _onlyActive = !_onlyActive),
            icon: Icon(
              _onlyActive ? Icons.filter_alt : Icons.filter_alt_outlined,
            ),
          ),
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('إضافة جوال'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AppSearchField(
              controller: _searchCtrl,
              hintText: 'ابحث بالماركة أو اسم الجوال أو الرام أو الذاكرة...',
              onChanged: (v) => setState(() => _query = v),
              suffixWidget: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: async.when(
                loading: () =>
                    const LoadingView(message: 'جاري تحميل قائمة الجوالات'),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: _refresh,
                ),
                data: (phones) {
                  final q = _query.trim().toLowerCase();
                  final filtered = phones.where((p) {
                    if (_onlyActive && !p.isActive) return false;
                    if (q.isEmpty) return true;
                    return p.brand.toLowerCase().contains(q) ||
                        p.modelName.toLowerCase().contains(q) ||
                        p.ram.toLowerCase().contains(q) ||
                        p.storage.toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          message: phones.isEmpty
                              ? 'لا توجد جوالات مضافة حالياً\nاضغط «إضافة جوال» لإضافة أول جوال'
                              : 'لا توجد جوالات مطابقة للبحث',
                          icon: Icons.smartphone_outlined,
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final phone = filtered[i];
                      return _PhoneAdminCard(
                        phone: phone,
                        onEdit: () => _openForm(context, existing: phone),
                        onDelete: () => _confirmDelete(context, phone),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {PhoneItem? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _PhoneFormSheet(existing: existing),
    );
    if (saved == true) {
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
    }
  }

  Future<void> _confirmDelete(BuildContext context, PhoneItem phone) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف الجوال',
      message: 'هل تريد حذف "${phone.brand} ${phone.modelName}"؟',
      confirmLabel: 'حذف',
      cancelLabel: 'إلغاء',
      destructive: true,
    );
    if (!ok || !context.mounted) return;

    try {
      await ref.read(catalogRepositoryProvider).deletePhone(phone.id);
      ref.invalidate(phonesProvider);
      ref.invalidate(activePhonesProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم حذف الجوال بنجاح');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }
}

class _PhoneAdminCard extends StatelessWidget {
  const _PhoneAdminCard({
    required this.phone,
    required this.onEdit,
    required this.onDelete,
  });

  final PhoneItem phone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.smartphone_rounded,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.navyLight.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        phone.brand,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!phone.isActive)
                      StatusChip(
                        label: 'غير متاح',
                        color: AppColors.ofDanger(context),
                        compact: true,
                      ),
                    const Spacer(),
                    Text(
                      Fmt.moneyWithCurrency(phone.price),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofSuccess(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  phone.modelName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _SpecBadge(
                      icon: Icons.memory_rounded,
                      label: 'الرام: ${phone.ram}',
                    ),
                    _SpecBadge(
                      icon: Icons.sd_storage_outlined,
                      label: 'الذاكرة: ${phone.storage}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.ofDanger(context),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecBadge extends StatelessWidget {
  const _SpecBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.ofBg(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.ofTextSecondary(context)),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ofTextSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneFormSheet extends ConsumerStatefulWidget {
  const _PhoneFormSheet({this.existing});

  final PhoneItem? existing;

  @override
  ConsumerState<_PhoneFormSheet> createState() => _PhoneFormSheetState();
}

class _PhoneFormSheetState extends ConsumerState<_PhoneFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _ramCtrl;
  late final TextEditingController _storageCtrl;
  late bool _isActive;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _brandCtrl = TextEditingController(text: e?.brand ?? '');
    _modelCtrl = TextEditingController(text: e?.modelName ?? '');
    _priceCtrl = TextEditingController(
      text: e != null ? Fmt.formatClean(e.price) : '',
    );
    _ramCtrl = TextEditingController(text: e?.ram ?? '');
    _storageCtrl = TextEditingController(text: e?.storage ?? '');
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _priceCtrl.dispose();
    _ramCtrl.dispose();
    _storageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final price = Fmt.toDouble(_priceCtrl.text);
    if (price == null || price < 0) {
      AppFeedback.error(context, 'يرجى إدخال سعر صحيح');
      return;
    }

    setState(() => _saving = true);
    try {
      final repo = ref.read(catalogRepositoryProvider);
      if (_isEdit) {
        await repo.updatePhone(
          id: widget.existing!.id,
          brand: _brandCtrl.text,
          modelName: _modelCtrl.text,
          price: price,
          ram: _ramCtrl.text,
          storage: _storageCtrl.text,
          isActive: _isActive,
        );
      } else {
        await repo.createPhone(
          brand: _brandCtrl.text,
          modelName: _modelCtrl.text,
          price: price,
          ram: _ramCtrl.text,
          storage: _storageCtrl.text,
          isActive: _isActive,
        );
      }
      if (mounted) {
        AppFeedback.success(
          context,
          _isEdit ? 'تم تحديث بيانات الجوال' : 'تمت إضافة الجوال بنجاح',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.error(context, describeError(e));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.ofBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                _isEdit ? 'تعديل بيانات الجوال' : 'إضافة جوال جديد',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(context),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _brandCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'ماركة الجوال *',
                  hintText: 'مثال: Samsung, Apple, Xiaomi',
                  prefixIcon: Icon(Icons.branding_watermark_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل ماركة الجوال' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _modelCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'اسم الجوال *',
                  hintText: 'مثال: Galaxy A55, iPhone 15 Pro',
                  prefixIcon: Icon(Icons.smartphone_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'أدخل اسم الجوال' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceCtrl,
                textInputAction: TextInputAction.next,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'سعر الجوال *',
                  hintText: 'مثال: 250',
                  prefixIcon: Icon(Icons.attach_money_rounded),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'أدخل سعر الجوال';
                  final parsed = Fmt.toDouble(v);
                  if (parsed == null || parsed < 0) return 'أدخل سعراً صحيحاً';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _ramCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'الرام *',
                        hintText: 'مثال: 8GB',
                        prefixIcon: Icon(Icons.memory_rounded),
                      ),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'أدخل الرام' : null,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _storageCtrl,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'الذاكرة *',
                        hintText: 'مثال: 256GB',
                        prefixIcon: Icon(Icons.sd_storage_outlined),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'أدخل الذاكرة'
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('متاح للعرض للعملاء'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _saving ? null : _submit,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_isEdit ? 'حفظ التعديلات' : 'إضافة الجوال'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
