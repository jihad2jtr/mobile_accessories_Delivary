import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إرسال إشعارات عامة (أو مخصصة) مع صور — للإدارة فقط.
class BroadcastNotificationsPage extends ConsumerStatefulWidget {
  const BroadcastNotificationsPage({super.key});

  @override
  ConsumerState<BroadcastNotificationsPage> createState() =>
      _BroadcastNotificationsPageState();
}

class _BroadcastNotificationsPageState
    extends ConsumerState<BroadcastNotificationsPage> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

  String _targetRole = 'all'; // all | customer | distributor | single
  String? _selectedUserId;
  String? _imageUrl;
  bool _uploading = false;
  bool _sending = false;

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

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty) {
      AppFeedback.info(context, 'أدخل عنوان الإشعار أولاً');
      return;
    }
    if (_targetRole == 'single' && (_selectedUserId?.isEmpty ?? true)) {
      AppFeedback.info(context, 'اختر المستخدم المستهدف أولاً');
      return;
    }

    final targetLabel = switch (_targetRole) {
      'all' => 'جميع المستخدمين',
      'customer' => 'جميع العملاء',
      'distributor' => 'جميع المندوبين',
      _ => 'المستخدم المحدد',
    };

    final confirmed = await AppFeedback.confirm(
      context,
      title: 'تأكيد إرسال الإشعار',
      message: 'سيتم إرسال الإشعار «$title» إلى $targetLabel فوراً.',
      confirmLabel: 'إرسال الآن',
    );
    if (!confirmed || !mounted) return;

    setState(() => _sending = true);
    try {
      await ref.read(salesRepositoryProvider).adminSendBroadcastNotification(
            title: title,
            body: body,
            targetRole: _targetRole == 'single' ? 'customer' : _targetRole,
            imageUrl: _imageUrl,
            recipientId: _targetRole == 'single' ? _selectedUserId : null,
          );
      _titleCtrl.clear();
      _bodyCtrl.clear();
      if (mounted) {
        setState(() {
          _imageUrl = null;
          _sending = false;
        });
        ref.invalidate(broadcastNotificationsProvider);
        ref.invalidate(notificationsProvider);
        AppFeedback.success(context, 'تم إرسال الإشعار بنجاح إلى $targetLabel');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        AppFeedback.fromError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider).valueOrNull ?? const <Profile>[];
    final historyAsync = ref.watch(broadcastNotificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإشعارات العامة بالصور'),
        actions: [
          IconButton(
            tooltip: 'تحديث السجل',
            onPressed: () => ref.invalidate(broadcastNotificationsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(broadcastNotificationsProvider);
          await ref.read(broadcastNotificationsProvider.future);
        },
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            // بطاقة إنشاء وإرسال إشعار جديد
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.ofPrimarySoft(context),
                          borderRadius: AppRadius.borderSm,
                        ),
                        child: const Icon(
                          Icons.campaign_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'إرسال إشعار جديد',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ofTextPrimary(context),
                              ),
                            ),
                            Text(
                              'يصل كإشعار فوري على الهاتف مع الصورة ويبقى داخل صفحة التنبيهات',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.ofTextSecondary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // الفئة المستهدفة
                  Text(
                    'الفئة المستهدفة',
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
                        icon: Icons.public_rounded,
                        selected: _targetRole == 'all',
                        onSelected: (_) => setState(() => _targetRole = 'all'),
                      ),
                      AppFilterChip(
                        label: 'العملاء فقط',
                        icon: Icons.storefront_outlined,
                        selected: _targetRole == 'customer',
                        onSelected: (_) =>
                            setState(() => _targetRole = 'customer'),
                      ),
                      AppFilterChip(
                        label: 'المندوبون فقط',
                        icon: Icons.local_shipping_outlined,
                        selected: _targetRole == 'distributor',
                        onSelected: (_) =>
                            setState(() => _targetRole = 'distributor'),
                      ),
                      AppFilterChip(
                        label: 'مستخدم محدد',
                        icon: Icons.person_outline,
                        selected: _targetRole == 'single',
                        onSelected: (_) =>
                            setState(() => _targetRole = 'single'),
                      ),
                    ],
                  ),

                  if (_targetRole == 'single') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedUserId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'اختر المستخدم *',
                        prefixIcon: Icon(Icons.person_search_outlined),
                      ),
                      items: [
                        for (final u in users)
                          DropdownMenuItem<String>(
                            value: u.id,
                            child: Text(
                              '${u.displayName} (${u.role.label})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedUserId = v),
                    ),
                  ],

                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'عنوان الإشعار *',
                      hintText: 'مثال: وصول تشكيلة جديدة بعروض مميزة',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bodyCtrl,
                    maxLines: 3,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'نص الإشعار',
                      hintText: 'اكتب تفاصيل الإعلان أو التنبيه هنا...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // اختيار صورة الإشعار
                  Text(
                    'صورة الإشعار (اختياري)',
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
                            color: Colors.black54,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: 'إزالة الصورة',
                              onPressed: () => setState(() => _imageUrl = null),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.ofSurfaceSubtle(context),
                        borderRadius: AppRadius.borderMd,
                        border: Border.all(color: AppColors.ofBorder(context)),
                      ),
                      child: _uploading
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(12),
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

                  const SizedBox(height: 16),
                  AppButton(
                    label: 'إرسال الإشعار الآن',
                    icon: Icons.send_rounded,
                    isLoading: _sending,
                    onPressed: (_uploading || _sending) ? null : _send,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(
              'سجل الإشعارات المرسلة',
              icon: Icons.history_rounded,
            ),
            historyAsync.when(
              loading: () => const SizedBox(
                height: 120,
                child: LoadingView(message: 'جاري تحميل السجل...'),
              ),
              error: (e, _) => ErrorView(
                message: describeError(e),
                onRetry: () => ref.invalidate(broadcastNotificationsProvider),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyState(
                    message: 'لم يتم إرسال إشعارات عامة بعد',
                    icon: Icons.notifications_none_rounded,
                  );
                }
                return Column(
                  children: [
                    for (final n in items) ...[
                      _SentNotificationCard(notification: n),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SentNotificationCard extends StatelessWidget {
  const _SentNotificationCard({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context) {
    final targetLabel = notification.recipientId != null
        ? 'مستخدم محدد'
        : switch (notification.targetRole) {
            'customer' => 'العملاء',
            'distributor' => 'المندوبون',
            'admin' => 'الإدارة',
            _ => 'الجميع',
          };

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  notification.title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              StatusChip(
                label: targetLabel,
                color: AppColors.primary,
                compact: true,
              ),
            ],
          ),
          if (notification.body != null &&
              notification.body!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              notification.body!,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],
          if (notification.hasImage) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                showProductFullScreenImage(
                  context,
                  imageUrl: notification.imageUrl,
                  title: notification.title,
                );
              },
              child: ClipRRect(
                borderRadius: AppRadius.borderSm,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AppProductThumbnail(
                    imageUrl: notification.imageUrl,
                    size: 180,
                    borderRadius: AppRadius.sm,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            Fmt.dateTime(notification.createdAt),
            style: TextStyle(
              fontSize: 11,
              color: AppColors.ofMuted(context),
            ),
          ),
        ],
      ),
    );
  }
}
