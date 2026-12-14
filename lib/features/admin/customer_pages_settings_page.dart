import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// صفحة الإدارة للتحكم بإظهار أو إخفاء صفحات العميل:
/// (الإكسسوارات، الهواتف، اكسسوارات الهواتف، منتجات أخرى).
class CustomerPagesSettingsPage extends ConsumerStatefulWidget {
  const CustomerPagesSettingsPage({super.key});

  @override
  ConsumerState<CustomerPagesSettingsPage> createState() =>
      _CustomerPagesSettingsPageState();
}

class _CustomerPagesSettingsPageState
    extends ConsumerState<CustomerPagesSettingsPage> {
  bool _showAccessories = true;
  bool _showPhones = true;
  bool _showAllProducts = true;
  bool _showOtherProducts = true;
  bool _showSeries = true;
  bool _loaded = false;
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final config = CustomerPagesConfig(
        showAccessories: _showAccessories,
        showPhones: _showPhones,
        showAllProducts: _showAllProducts,
        showOtherProducts: _showOtherProducts,
        showSeries: _showSeries,
      );
      await ref
          .read(authRepositoryProvider)
          .adminSetCustomerPagesConfig(config);
      ref.invalidate(customerPagesConfigProvider);
      if (mounted) {
        AppFeedback.success(context, 'تم حفظ إعدادات صفحات العميل بنجاح');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfgAsync = ref.watch(customerPagesConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('إدارة صفحات العميل')),
      body: cfgAsync.when(
        loading: () => const LoadingView(message: 'جاري تحميل الإعدادات...'),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(customerPagesConfigProvider),
        ),
        data: (current) {
          if (!_loaded) {
            _showAccessories = current.showAccessories;
            _showPhones = current.showPhones;
            _showAllProducts = current.showAllProducts;
            _showOtherProducts = current.showOtherProducts;
            _showSeries = current.showSeries;
            _loaded = true;
          }

          final noneVisible =
              !_showAccessories &&
              !_showPhones &&
              !_showAllProducts &&
              !_showOtherProducts &&
              !_showSeries;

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
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.view_carousel_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'التحكم بصفحات العميل',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ofTextPrimary(context),
                                ),
                              ),
                              Text(
                                'اختر الصفحات التي تظهر للعميل في الشاشة الرئيسية للمتجر.',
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
                    _PageToggleTile(
                      icon: Icons.headphones_outlined,
                      color: AppColors.primary,
                      title: 'صفحة الإكسسوارات (أكسسوارات)',
                      subtitle:
                          'عرض الأصناف المتوفرة في مخزون السيارة أو المخزن الرئيسي حسب الكمية المتاحة.',
                      value: _showAccessories,
                      onChanged: (v) => setState(() => _showAccessories = v),
                    ),
                    const Divider(height: 20),
                    _PageToggleTile(
                      icon: Icons.smartphone_rounded,
                      color: AppColors.info,
                      title: 'صفحة الهواتف (أسعار الجوالات)',
                      subtitle:
                          'عرض قائمة الجوالات والمواصفات والأسعار للعملاء.',
                      value: _showPhones,
                      onChanged: (v) => setState(() => _showPhones = v),
                    ),
                    const Divider(height: 20),
                    _PageToggleTile(
                      icon: Icons.inventory_2_outlined,
                      color: AppColors.success,
                      title: 'صفحة اكسسوارات الهواتف',
                      subtitle:
                          'عرض جميع الأصناف الموجودة مع إمكانية طلب فاتورة بأي كمية دون حدود.',
                      value: _showAllProducts,
                      onChanged: (v) => setState(() => _showAllProducts = v),
                    ),
                    const Divider(height: 20),
                    _PageToggleTile(
                      icon: Icons.devices_other_outlined,
                      color: AppColors.warning,
                      title: 'صفحة منتجات أخرى',
                      subtitle:
                          'عرض منتجات الكاميرا والراوتر ومعدات الشبكة والمعدات الأخرى مع إمكانية الطلب بأي كمية دون حدود.',
                      value: _showOtherProducts,
                      onChanged: (v) => setState(() => _showOtherProducts = v),
                    ),
                    const Divider(height: 20),
                    _PageToggleTile(
                      icon: Icons.layers_outlined,
                      color: Colors.deepPurple,
                      title: 'صفحة سيريهات',
                      subtitle:
                          'عرض المنتجات التي تحتوي على عدة موديلات مدعومة مع إمكانية تحديد كمية كل موديل وحد أدنى للطلب.',
                      value: _showSeries,
                      onChanged: (v) => setState(() => _showSeries = v),
                    ),
                    if (noneVisible) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warningSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppColors.warning,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'تنبيه: إخفاء جميع الصفحات سيمنع العميل من تصفح المتجر حتى يتم إظهار صفحة واحدة على الأقل.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.ofTextPrimary(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('حفظ الإعدادات'),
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

class _PageToggleTile extends StatelessWidget {
  const _PageToggleTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      secondary: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.ofTextPrimary(context),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.ofTextSecondary(context),
        ),
      ),
      value: value,
      onChanged: onChanged,
    );
  }
}
