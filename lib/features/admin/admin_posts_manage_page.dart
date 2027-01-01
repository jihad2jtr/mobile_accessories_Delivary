import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/catalog_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة منشورات وعروض قسم «الأخبار» (للإدارة فقط):
/// إنشاء وتعديل وحذف وتثبيت المنشورات بالصور مع خيار إرسال إشعار فوري عند النشر.
class AdminPostsManagePage extends ConsumerStatefulWidget {
  const AdminPostsManagePage({super.key});

  @override
  ConsumerState<AdminPostsManagePage> createState() =>
      _AdminPostsManagePageState();
}

class _AdminPostsManagePageState extends ConsumerState<AdminPostsManagePage> {
  void _refresh() {
    ref.invalidate(adminPostsProvider);
    ref.invalidate(activeAdminPostsProvider);
  }

  Future<void> _openEditor({AdminPost? existing}) async {
    List<Product> products = const [];
    try {
      products = await ref.read(activeProductsProvider.future);
    } catch (_) {
      products = ref.read(activeProductsProvider).valueOrNull ?? const [];
    }
    if (!mounted) return;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AdminPostEditorSheet(
        existing: existing,
        products: products,
      ),
    );
    if (saved == true) {
      _refresh();
      if (mounted) {
        AppFeedback.success(
          context,
          existing == null ? 'تم نشر المنشور بنجاح' : 'تم تحديث المنشور بنجاح',
        );
      }
    }
  }

  Future<void> _togglePin(AdminPost post) async {
    try {
      await ref
          .read(catalogRepositoryProvider)
          .updateAdminPost(post.copyWith(isPinned: !post.isPinned));
      _refresh();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _toggleActive(AdminPost post, bool active) async {
    try {
      await ref
          .read(catalogRepositoryProvider)
          .updateAdminPost(post.copyWith(isActive: active));
      _refresh();
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _deletePost(AdminPost post) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف المنشور',
      message: 'هل أنت متأكد من حذف المنشور «${post.title}»؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteAdminPost(post.id);
      _refresh();
      if (mounted) AppFeedback.success(context, 'تم حذف المنشور');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminPostsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('منشورات وعروض الإدارة'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: AppPrimaryFab(
        label: 'منشور جديد',
        icon: Icons.add_rounded,
        onPressed: () => _openEditor(),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await ref.read(adminPostsProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(message: 'جاري تحميل المنشورات...'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: _refresh,
          ),
          data: (posts) {
            if (posts.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    icon: Icons.newspaper_rounded,
                    message:
                        'لا توجد منشورات بعد\nاضغط «منشور جديد» لإضافة إعلان أو عرض يظهر في صفحة الأخبار للعملاء',
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: posts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final post = posts[i];
                final targetLabel = switch (post.targetRole) {
                  'customer' => 'العملاء',
                  'distributor' => 'المندوبون',
                  _ => 'الجميع',
                };
                return AppCard(
                  padding: const EdgeInsets.all(12),
                  isSelected: post.isPinned,
                  onTap: () => _openEditor(existing: post),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              post.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                          ),
                          Switch(
                            value: post.isActive,
                            onChanged: (v) => _toggleActive(post, v),
                          ),
                        ],
                      ),
                      if (post.body != null && post.body!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          post.body!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.ofTextSecondary(context),
                          ),
                        ),
                      ],
                      if (post.hasImage) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: AppRadius.borderSm,
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: AppProductThumbnail(
                              imageUrl: post.imageUrl,
                              size: 180,
                              borderRadius: AppRadius.sm,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          StatusChip(
                            label: post.category.label,
                            color: AppColors.primary,
                            compact: true,
                          ),
                          StatusChip(
                            label: targetLabel,
                            color: AppColors.info,
                            compact: true,
                          ),
                          if (post.isPinned)
                            const StatusChip(
                              label: 'مثبّت بالأعلى',
                              color: AppColors.coral,
                              icon: Icons.push_pin_rounded,
                              compact: true,
                            ),
                          if (post.productName != null &&
                              post.productName!.isNotEmpty)
                            StatusChip(
                              label: post.productName!,
                              color: AppColors.teal,
                              icon: Icons.inventory_2_outlined,
                              compact: true,
                            ),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        children: [
                          Text(
                            Fmt.dateTime(post.createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.ofMuted(context),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: post.isPinned ? 'إلغاء التثبيت' : 'تثبيت بالأعلى',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              _togglePin(post);
                            },
                            icon: Icon(
                              post.isPinned
                                  ? Icons.push_pin_rounded
                                  : Icons.push_pin_outlined,
                              size: 19,
                              color: post.isPinned
                                  ? AppColors.primary
                                  : AppColors.ofMuted(context),
                            ),
                          ),
                          IconButton(
                            tooltip: 'تعديل',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _openEditor(existing: post),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                          ),
                          IconButton(
                            tooltip: 'حذف',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _deletePost(post),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: AppColors.ofDanger(context),
                            ),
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
    );
  }
}

class _AdminPostEditorSheet extends ConsumerStatefulWidget {
  const _AdminPostEditorSheet({
    required this.products,
    this.existing,
  });

  final AdminPost? existing;
  final List<Product> products;

  @override
  ConsumerState<_AdminPostEditorSheet> createState() =>
      _AdminPostEditorSheetState();
}

class _AdminPostEditorSheetState extends ConsumerState<_AdminPostEditorSheet> {
  late final _titleCtrl =
      TextEditingController(text: widget.existing?.title ?? '');
  late final _bodyCtrl =
      TextEditingController(text: widget.existing?.body ?? '');
  late AdminPostCategory _category =
      widget.existing?.category ?? AdminPostCategory.announcement;
  late String _targetRole = widget.existing?.targetRole ?? 'all';
  late bool _isPinned = widget.existing?.isPinned ?? false;
  late bool _isActive = widget.existing?.isActive ?? true;
  late String? _imageUrl = widget.existing?.imageUrl;
  late String? _productId = widget.existing?.productId;
  bool _sendPushAlso = true;
  bool _uploading = false;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, imageQuality: 85);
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
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل عنوان المنشور أولاً');
      return;
    }

    setState(() => _saving = true);
    try {
      final post = AdminPost(
        id: widget.existing?.id ?? '',
        title: title,
        body: _bodyCtrl.text.trim(),
        category: _category,
        imageUrl: _imageUrl,
        productId: _productId,
        targetRole: _targetRole,
        isPinned: _isPinned,
        isActive: _isActive,
      );

      final repo = ref.read(catalogRepositoryProvider);
      if (widget.existing == null) {
        final created = await repo.createAdminPost(post);
        if (_sendPushAlso && _isActive) {
          try {
            await ref
                .read(salesRepositoryProvider)
                .adminSendBroadcastNotification(
                  title: created.title,
                  body: created.body ?? 'منشور جديد من الإدارة في قسم الأخبار',
                  targetRole: _targetRole,
                  imageUrl: created.imageUrl,
                  extraData: {'post_id': created.id, 'route': '/news'},
                );
          } catch (_) {}
        }
      } else {
        await repo.updateAdminPost(post);
      }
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.90,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.ofBorder(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? 'نشر منشور أو عرض جديد'
                            : 'تعديل المنشور',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 20),
              children: [
                Text(
                  'التصنيف',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cat in AdminPostCategory.values)
                      AppFilterChip(
                        label: cat.label,
                        selected: _category == cat,
                        onSelected: (_) => setState(() => _category = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عنوان المنشور *',
                    hintText: 'مثال: وصول شحنة شواحن أصلية بعرض خاص',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'تفاصيل المنشور أو العرض',
                    hintText: 'اكتب التفاصيل الكاملة للعملاء...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'الجمهور المستهدف',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AppFilterChip(
                      label: 'الجميع',
                      selected: _targetRole == 'all',
                      onSelected: (_) => setState(() => _targetRole = 'all'),
                    ),
                    AppFilterChip(
                      label: 'العملاء فقط',
                      selected: _targetRole == 'customer',
                      onSelected: (_) =>
                          setState(() => _targetRole = 'customer'),
                    ),
                    AppFilterChip(
                      label: 'المندوبون فقط',
                      selected: _targetRole == 'distributor',
                      onSelected: (_) =>
                          setState(() => _targetRole = 'distributor'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: widget.products.any((p) => p.id == _productId)
                      ? _productId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'ربط بمنتج معين (اختياري)',
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('بدون ربط بمنتج'),
                    ),
                    for (final p in widget.products)
                      DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _productId = v),
                ),
                const SizedBox(height: 12),
                Text(
                  'صورة المنشور (اختياري)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                if (_imageUrl != null)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: AppRadius.borderMd,
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: AppProductThumbnail(
                            imageUrl: _imageUrl,
                            size: 200,
                            borderRadius: 14,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: Material(
                          color: AppColors.scrim.withValues(alpha: 0.55),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'إزالة الصورة',
                            onPressed: () => setState(() => _imageUrl = null),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.ofSurfaceSubtle(context),
                      borderRadius: AppRadius.borderMd,
                      border: Border.all(color: AppColors.ofBorder(context)),
                    ),
                    child: _uploading
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(10),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickImage(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('من المعرض'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickImage(ImageSource.camera),
                                  icon: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('التقاط صورة'),
                                ),
                              ),
                            ],
                          ),
                  ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تثبيت المنشور في أعلى الصفحة'),
                  value: _isPinned,
                  onChanged: (v) => setState(() => _isPinned = v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إظهار المنشور الآن'),
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
                if (widget.existing == null)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('إرسال إشعار فوري عند النشر'),
                    subtitle: const Text(
                      'ينبّه المستخدمين بوجود منشور جديد دون استبدال صفحة التنبيهات العلوية',
                    ),
                    value: _sendPushAlso,
                    onChanged: (v) => setState(() => _sendPushAlso = v),
                  ),
              ],
            ),
          ),
          BottomActionBar(
            children: [
              Expanded(
                child: AppButton(
                  label: widget.existing == null ? 'نشر الآن' : 'حفظ التعديلات',
                  icon: Icons.publish_rounded,
                  isLoading: _saving,
                  onPressed: (_uploading || _saving) ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
