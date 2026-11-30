import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة تعديل رقم الواتساب الظاهر في شاشة تسجيل الدخول لطلب إنشاء حساب.
class WhatsappSettingsPage extends ConsumerStatefulWidget {
  const WhatsappSettingsPage({super.key});

  @override
  ConsumerState<WhatsappSettingsPage> createState() =>
      _WhatsappSettingsPageState();
}

class _WhatsappSettingsPageState extends ConsumerState<WhatsappSettingsPage> {
  final _phoneCtrl = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .adminSetWhatsappSignupPhone(_phoneCtrl.text.trim());
      ref.invalidate(whatsappSignupPhoneProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ رقم الواتساب بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phoneAsync = ref.watch(whatsappSignupPhoneProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('رقم واتساب تسجيل الدخول')),
      body: phoneAsync.when(
        loading: () => const LoadingView(message: 'جاري تحميل الإعدادات'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(whatsappSignupPhoneProvider),
        ),
        data: (currentPhone) {
          if (!_loaded) {
            _phoneCtrl.text = currentPhone;
            _loaded = true;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.chat_outlined,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'رقم واتساب طلب إنشاء حساب',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ofTextPrimary(context),
                                ),
                              ),
                              Text(
                                'يظهر هذا الرقم في شاشة تسجيل الدخول عند الضغط على طلب حساب جديد.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ofTextSecondary(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رقم الواتساب مع رمز الدولة',
                        hintText: '9639xxxxxxxx',
                        prefixIcon: Icon(Icons.phone_outlined),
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
                          : const Icon(Icons.save_outlined),
                      label: const Text('حفظ رقم الواتساب'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
