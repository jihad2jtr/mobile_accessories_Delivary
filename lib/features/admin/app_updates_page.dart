import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة إدارة التحديثات (للإدارة فقط):
/// تحديد رقم الإصدار الأحدث ورابط التحميل المباشر لتطبيق الأندرويد.
class AppUpdatesPage extends ConsumerStatefulWidget {
  const AppUpdatesPage({super.key});

  @override
  ConsumerState<AppUpdatesPage> createState() => _AppUpdatesPageState();
}

class _AppUpdatesPageState extends ConsumerState<AppUpdatesPage> {
  final _formKey = GlobalKey<FormState>();
  final _versionCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _isActive = true;
  bool _prefilled = false;
  bool _saving = false;

  @override
  void dispose() {
    _versionCtrl.dispose();
    _urlCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _prefill(AppUpdateConfig cfg) {
    if (_prefilled) return;
    _prefilled = true;
    _versionCtrl.text = cfg.version;
    _urlCtrl.text = cfg.downloadUrl;
    _notesCtrl.text = cfg.notes;
    _isActive = cfg.isActive;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final cfg = AppUpdateConfig(
        version: _versionCtrl.text.trim(),
        downloadUrl: _urlCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        isActive: _isActive,
      );
      await ref.read(authRepositoryProvider).adminSetAppUpdateConfig(cfg);
      ref.invalidate(appUpdateConfigProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ إعدادات التحديث بنجاح');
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
    final async = ref.watch(appUpdateConfigProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة التحديثات'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              _prefilled = false;
              ref.invalidate(appUpdateConfigProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: async.when(
        loading: () =>
            const LoadingView(message: 'جاري تحميل إعدادات التحديث...'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(appUpdateConfigProvider),
        ),
        data: (cfg) {
          _prefill(cfg);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.system_update_rounded,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'التحديث الداخلي للتطبيق',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.ofTextPrimary(context),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'عند رفع رقم الإصدار وتفعيل التحديث، يتم تنزيل ملف APK بالخلفية عند العميل ثم يظهر إشعار التثبيت.',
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
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _versionCtrl,
                          textDirection: TextDirection.ltr,
                          decoration: const InputDecoration(
                            labelText: 'رقم الإصدار الأحدث *',
                            hintText: '1.0.1',
                            prefixIcon: Icon(Icons.tag_rounded),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'أدخل رقم الإصدار'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _urlCtrl,
                          textDirection: TextDirection.ltr,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'رابط التحميل المباشر (APK) *',
                            hintText: 'https://example.com/app-release.apk',
                            prefixIcon: Icon(Icons.link_rounded),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'أدخل رابط التحميل';
                            }
                            final uri = Uri.tryParse(v.trim());
                            if (uri == null || !uri.hasScheme) {
                              return 'أدخل رابطاً صحيحاً يبدأ بـ https://';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notesCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'ملاحظات التحديث (اختياري)',
                            hintText: 'تحسينات وإصلاحات جديدة...',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('تفعيل التحديث التلقائي للعملاء'),
                          value: _isActive,
                          onChanged: (v) => setState(() => _isActive = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_rounded),
                    label: const Text('حفظ ونشر التحديث'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
