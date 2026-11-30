import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة العروض والتخفيضات (للإدارة فقط):
/// إضافة صورة عرض على منتج معين، تفعيل/إيقاف العرض، وإرسال إشعار للعملاء.
class OffersPage extends ConsumerWidget {
  const OffersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(offersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('العروض والتخفيضات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(offersProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOffer(context, ref),
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: const Text('إضافة عرض'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(offersProvider);
          await ref.read(offersProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(message: 'جاري تحميل العروض'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(offersProvider),
          ),
          data: (offers) {
            if (offers.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message: 'لا توجد عروض مضافة حالياً\nاضغط «إضافة عرض» لإنشاء عرض جديد للعملاء',
                    icon: Icons.local_offer_outlined,
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: offers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _OfferCard(offer: offers[i]),
            );
          },
        ),
      ),
    );
  }

  Future<void> _addOffer(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _CreateOfferDialog(),
    );
    if (created == true) {
      ref.invalidate(offersProvider);
      ref.invalidate(activeOfferProvider);
    }
  }
}

class _OfferCard extends ConsumerWidget {
  const _OfferCard({required this.offer});

  final AppOffer offer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: AppProductThumbnail(
                imageUrl: offer.imageUrl,
                size: 200,
                borderRadius: 12,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    if (offer.productName != null) ...[
                      const SizedBox(height: 4),
                      StatusChip(
                        label: 'المنتج: ${offer.productName}',
                        color: AppColors.primary,
                        icon: Icons.inventory_2_outlined,
                        compact: true,
                      ),
                    ],
                    if (offer.description != null &&
                        offer.description!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        offer.description!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Switch(
                value: offer.isActive,
                onChanged: (v) async {
                  try {
                    await ref
                        .read(catalogRepositoryProvider)
                        .setOfferActive(offer.id, v);
                    ref.invalidate(offersProvider);
                    ref.invalidate(activeOfferProvider);
                  } catch (e) {
                    if (context.mounted) AppFeedback.fromError(context, e);
                  }
                },
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _notifyCustomers(context, ref),
                  icon: const Icon(Icons.notifications_active_outlined, size: 18),
                  label: const Text('إرسال إشعار للعملاء'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'حذف العرض',
                onPressed: () => _delete(context, ref),
                icon: Icon(
                  Icons.delete_outline,
                  color: AppColors.ofDanger(context),
                ),
              ),
            ],
          ),
          if (offer.createdAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'أضيف: ${Fmt.dateTime(offer.createdAt)}',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.ofMuted(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _notifyCustomers(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'إرسال إشعار للعملاء',
      message: 'هل تريد إرسال إشعار لجميع العملاء بوجود هذا العرض؟',
      confirmLabel: 'إرسال الإشعار',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).sendOfferNotification(
            title: 'عرض جديد: ${offer.title}',
            body: offer.description?.isNotEmpty == true
                ? offer.description!
                : (offer.productName != null
                      ? 'تخفيض خاص على ${offer.productName} — افتح التطبيق الآن!'
                      : 'عرض تخفيض جديد متاح الآن للعملاء'),
            offerId: offer.id,
          );
      if (context.mounted) {
        AppFeedback.success(context, 'تم إرسال الإشعار للعملاء بنجاح');
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف العرض',
      message: 'هل أنت متأكد من حذف «${offer.title}»؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteOffer(offer.id);
      ref.invalidate(offersProvider);
      ref.invalidate(activeOfferProvider);
      if (context.mounted) AppFeedback.success(context, 'تم حذف العرض');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _CreateOfferDialog extends ConsumerStatefulWidget {
  const _CreateOfferDialog();

  @override
  ConsumerState<_CreateOfferDialog> createState() => _CreateOfferDialogState();
}

class _CreateOfferDialogState extends ConsumerState<_CreateOfferDialog> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  String? _imageUrl;
  String? _selectedProductId;
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;

    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final url = await ref
          .read(productImageServiceProvider)
          .processAndUploadImage(bytes);
      if (mounted) {
        setState(() {
          _imageUrl = url;
          _uploading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل عنوان العرض');
      return;
    }
    if (_imageUrl == null || _imageUrl!.isEmpty) {
      AppFeedback.info(context, 'اختر صورة العرض أولاً');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(catalogRepositoryProvider).createOffer(
            title: title,
            description: _desc.text.trim(),
            imageUrl: _imageUrl!,
            productId: _selectedProductId,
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
      title: const Text('إضافة عرض تخفيض جديد'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: _uploading ? null : _pickImage,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 150,
                  decoration: BoxDecoration(
                    color: AppColors.ofSurfaceSubtle(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.ofBorder(context)),
                  ),
                  child: _uploading
                      ? const Center(child: CircularProgressIndicator())
                      : (_imageUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AppProductThumbnail(
                                  imageUrl: _imageUrl,
                                  size: 150,
                                  borderRadius: 12,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 36,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'اضغط لاختيار صورة العرض',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.ofTextSecondary(context),
                                    ),
                                  ),
                                ],
                              )),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'عنوان العرض *',
                  hintText: 'مثال: خصم 20% على الشواحن السريعة',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _desc,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'تفاصيل العرض (اختياري)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedProductId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'المنتج المشمول بالعرض (اختياري)',
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('بدون منتج محدد (عرض عام)'),
                  ),
                  ...products.map(
                    (p) => DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _selectedProductId = v),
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
          onPressed: (_saving || _uploading) ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ العرض'),
        ),
      ],
    );
  }
}
