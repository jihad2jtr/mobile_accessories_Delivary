import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// الإشعارات — تبويب للمندوب، وصفحة مستقلة للإدارة.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(currentProfileProvider)?.isAdmin ?? false;
    final async = ref.watch(notificationsProvider);

    final closeButton = IconButton(
      tooltip: 'إغلاق',
      icon: const Icon(Icons.close),
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(isAdmin ? '/dashboard' : '/home');
        }
      },
    );

    final actions = <Widget>[
      IconButton(
        tooltip: 'تعليم الكل كمقروء',
        onPressed: () async {
          try {
            await ref
                .read(salesRepositoryProvider)
                .markAllNotificationsRead(isAdminUser: isAdmin);
            ref.invalidate(notificationsProvider);
            ref.invalidate(unreadNotificationsProvider);
          } catch (e) {
            if (context.mounted) AppFeedback.fromError(context, e);
          }
        },
        icon: const Icon(Icons.done_all),
      ),
    ];

    final body = RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(notificationsProvider);
        await ref.read(notificationsProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(notificationsProvider),
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                message: 'لا توجد إشعارات',
                icon: Icons.notifications_none,
              )
            : ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                children: [
                  UnifiedList(
                    children: [
                      for (final n in items) _NotificationTile(notification: n),
                    ],
                  ),
                ],
              ),
      ),
    );

    if (isAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('التنبيهات'),
          leading: closeButton,
          actions: actions,
        ),
        body: body,
      );
    }
    return AppShell(
      title: 'التنبيهات',
      leading: closeButton,
      actions: actions,
      body: body,
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = !notification.isRead;

    return InkWell(
      onTap: unread
          ? () async {
              try {
                await ref
                    .read(salesRepositoryProvider)
                    .markNotificationRead(notification.id);
                ref.invalidate(notificationsProvider);
                ref.invalidate(unreadNotificationsProvider);
              } catch (e) {
                if (context.mounted) AppFeedback.fromError(context, e);
              }
            }
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppIconTile(
              icon: _icon(notification.type),
              color: unread ? AppColors.primary : AppColors.ofMuted(context),
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    notification.title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  if (notification.body != null &&
                      notification.body!.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      notification.body!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    Fmt.since(notification.createdAt),
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ofMuted(context),
                    ),
                  ),
                ],
              ),
            ),
            if (unread)
              Container(
                margin: const EdgeInsets.only(top: 6),
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }

  IconData _icon(String type) => switch (type) {
    'invoice' => Icons.receipt_long_outlined,
    'route' => Icons.route_outlined,
    'stock' => Icons.inventory_2_outlined,
    'debt' => Icons.account_balance_wallet_outlined,
    'assignment' => Icons.local_shipping_outlined,
    _ => Icons.notifications_outlined,
  };
}
