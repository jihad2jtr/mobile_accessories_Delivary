import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// «المزيد» — كل الأدوات الإدارية التي لا تظهر في التبويبات السفلية.
class AdminMorePage extends ConsumerWidget {
  const AdminMorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider).valueOrNull ?? 0;
    final unreadChats =
        ref.watch(unreadChatCountProvider(false)).valueOrNull ?? 0;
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
            icon: Icons.forum_outlined,
            title: 'محادثات العملاء',
            subtitle: unreadChats > 0
                ? '$unreadChats رسالة غير مقروءة'
                : 'شات احترافي مع كل عميل وإرسال الفواتير',
            color: AppColors.sky,
            badge: unreadChats,
            onTap: () => context.push('/chats'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.newspaper_rounded,
            title: 'الأخبار ومنشورات الإدارة',
            subtitle: 'نشر الإعلانات والعروض بالصور لصفحة الأخبار',
            color: AppColors.coral,
            onTap: () => context.push('/admin-posts'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.campaign_outlined,
            title: 'إشعارات عامة بالصور',
            subtitle: 'إرسال إعلانات وتنبيهات بالصور للمستخدمين',
            color: AppColors.primary,
            onTap: () => context.push('/broadcast-notifications'),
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
            icon: Icons.smartphone_outlined,
            title: 'الجوالات',
            subtitle: 'إضافة وتعديل أسعار الجوالات والمواصفات',
            color: AppColors.primary,
            onTap: () => context.push('/phones'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.local_offer_outlined,
            title: 'العروض والتخفيضات',
            subtitle: 'عروض الصور، عروض الكميات، وعروض إجمالي الفاتورة',
            color: AppColors.coral,
            onTap: () => context.push('/offers'),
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
            icon: Icons.view_carousel_outlined,
            title: 'إدارة صفحات العميل',
            subtitle: 'إضافة صفحات جديدة وتخصيص التصنيفات والمنتجات داخلها',
            color: AppColors.primary,
            onTap: () => context.push('/customer-pages-settings'),
          ),
          const SizedBox(height: 10),
          NavCard(
            icon: Icons.chat_outlined,
            title: 'رقم واتساب لطلب الحساب',
            subtitle: ref
                .watch(whatsappSignupPhoneProvider)
                .when(
                  data: (phone) =>
                      phone.isEmpty ? 'غير محدد — اضغط للتعيين' : phone,
                  loading: () => 'جاري التحميل...',
                  error: (_, _) => 'اضغط للتعديل',
                ),
            color: AppColors.success,
            onTap: () => context.push('/whatsapp-settings'),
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
}
