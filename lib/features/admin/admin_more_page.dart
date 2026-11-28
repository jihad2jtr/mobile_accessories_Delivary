import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui_helpers.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// «المزيد» — كل الأدوات الإدارية التي لا تظهر في التبويبات السفلية.
class AdminMorePage extends ConsumerWidget {
  const AdminMorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final pending = ref.watch(pendingInvoicesProvider).valueOrNull?.length ?? 0;

    return AppShell(
      title: 'المزيد',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          const SectionTitle('المتابعة', icon: Icons.monitor_heart_outlined),
          NavCard(
            icon: Icons.map_outlined,
            title: 'الخريطة الحية',
            subtitle: 'مواقع السيارات لحظياً',
            color: AppColors.navyLight,
            onTap: () => context.push('/live-map'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.receipt_long_outlined,
            title: 'الفواتير',
            subtitle: pending > 0
                ? '$pending فاتورة بانتظار المراجعة'
                : 'كل الفواتير',
            color: AppColors.primary,
            badge: pending,
            onTap: () => context.go('/orders'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.swap_vert_outlined,
            title: 'حركات المخزون',
            subtitle: 'سجل كل حركات المخزون',
            color: AppColors.warning,
            onTap: () => context.push('/stock-movements'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'المصروفات',
            subtitle: 'سجل ومتابعة مصروفات المندوبين والسيارات',
            color: AppColors.success,
            onTap: () => context.push('/expenses'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.notifications_outlined,
            title: 'الإشعارات',
            subtitle: unread > 0 ? '$unread غير مقروء' : 'لا جديد',
            color: AppColors.info,
            badge: unread,
            onTap: () => context.push('/notifications'),
          ),
          const SizedBox(height: 18),
          const SectionTitle('الإدارة', icon: Icons.settings_outlined),
          NavCard(
            icon: Icons.inventory_2_outlined,
            title: 'المنتجات',
            subtitle: 'تعريف الأصناف والأسعار',
            color: AppColors.primaryDark,
            onTap: () => context.push('/products'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.storefront_outlined,
            title: 'المحلات',
            subtitle: 'قائمة المحلات والديون',
            color: AppColors.warning,
            onTap: () => context.push('/shops'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.people_outline,
            title: 'المستخدمون',
            subtitle: 'الأدوار وتنشيط الحسابات',
            color: AppColors.navyLight,
            onTap: () => context.push('/users'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.chat_outlined,
            title: 'رقم واتساب لطلب الحساب',
            subtitle: ref.watch(whatsappSignupPhoneProvider).when(
                  data: (phone) =>
                      phone.isEmpty ? 'غير محدد — اضغط للتعيين' : phone,
                  loading: () => 'جاري التحميل...',
                  error: (_, _) => 'اضغط للتعديل',
                ),
            color: AppColors.success,
            onTap: () => _editWhatsappPhone(context, ref),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.print_outlined,
            title: 'إعدادات الطابعة',
            color: AppColors.muted,
            onTap: () => context.push('/printer'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.person_outline,
            title: 'حسابي',
            color: AppColors.muted,
            onTap: () => context.push('/profile'),
          ),
        ],
      ),
    );
  }

  Future<void> _editWhatsappPhone(BuildContext context, WidgetRef ref) async {
    final current =
        ref.read(whatsappSignupPhoneProvider).valueOrNull ?? '';
    final result = await promptText(
      context,
      title: 'رقم واتساب لطلب الحساب',
      hint: 'أدخل الرقم مع رمز الدولة (مثال: 9639xxxxxxxx)',
      initialValue: current,
      confirmLabel: 'حفظ',
      keyboardType: TextInputType.phone,
    );
    if (result == null || !context.mounted) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .adminSetWhatsappSignupPhone(result);
      ref.invalidate(whatsappSignupPhoneProvider);
      if (context.mounted) {
        AppFeedback.success(context, 'تم تحديث رقم الواتساب بنجاح');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.error(context, describeError(e));
      }
    }
  }
}
