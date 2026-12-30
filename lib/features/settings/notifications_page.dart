import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/sales_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_product_image.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// الإشعارات — مع عرض الصور المرفقة والانتقال الذكي حسب نوع الإشعار.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final isCustomer = profile?.isCustomer ?? false;
    final async = ref.watch(notificationsProvider);

    final closeButton = IconButton(
      tooltip: 'إغلاق',
      icon: const Icon(Icons.close),
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(
            isAdmin ? '/dashboard' : (isCustomer ? '/customer-home' : '/home'),
          );
        }
      },
    );

    final actions = <Widget>[
      if (isAdmin)
        IconButton(
          tooltip: 'إرسال إشعار عام بالصور',
          onPressed: () => context.push('/broadcast-notifications'),
          icon: const Icon(Icons.campaign_outlined),
        ),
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
            : ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 90),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => _NotificationTile(
                  notification: items[i],
                  isAdmin: isAdmin,
                  isCustomer: isCustomer,
                ),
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
        floatingActionButton: AppPrimaryFab(
          label: 'إشعار عام',
          icon: Icons.campaign_rounded,
          onPressed: () => context.push('/broadcast-notifications'),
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
  const _NotificationTile({
    required this.notification,
    required this.isAdmin,
    required this.isCustomer,
  });

  final AppNotification notification;
  final bool isAdmin;
  final bool isCustomer;

  Future<void> _handleTap(BuildContext context, WidgetRef ref) async {
    if (!notification.isRead) {
      try {
        await ref
            .read(salesRepositoryProvider)
            .markNotificationRead(notification.id);
        ref.invalidate(notificationsProvider);
        ref.invalidate(unreadNotificationsProvider);
      } catch (_) {}
    }

    if (!context.mounted) return;
    final data = notification.data;
    final type = notification.type;

    if (type == 'chat' && data['conversation_id'] != null) {
      context.push('/chat/${data['conversation_id']}');
      return;
    }
    if (type == 'invoice_tracking') {
      if (isCustomer) {
        final reqId = data['request_id']?.toString();
        final invId = data['invoice_id']?.toString();
        if (reqId != null || invId != null) {
          final q = Uri(
            path: '/track-order',
            queryParameters: {
              if (reqId != null && reqId.isNotEmpty) 'requestId': reqId,
              if (invId != null && invId.isNotEmpty) 'invoiceId': invId,
            },
          ).toString();
          context.push(q);
          return;
        }
        context.go('/customer-requests');
        return;
      }
      if (data['invoice_id'] != null) {
        context.push('/invoice/${data['invoice_id']}');
        return;
      }
    }
    if (type == 'invoice_request') {
      if (isAdmin) {
        context.go('/orders?tab=requests');
      } else if (!isCustomer) {
        context.push('/invoice-requests');
      }
      return;
    }
    if (type == 'invoice_request_converted' ||
        type == 'invoice_request_update') {
      if (isCustomer) {
        context.go('/customer-requests');
        return;
      }
    }
    if (!isCustomer && data['invoice_id'] != null) {
      context.push('/invoice/${data['invoice_id']}');
      return;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = !notification.isRead;
    final accent = _accentColor(notification.type);

    return AppCard(
      padding: const EdgeInsets.all(12),
      isSelected: unread,
      onTap: () => _handleTap(context, ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIconTile(
                icon: _icon(notification.type),
                color: unread ? accent : AppColors.ofMuted(context),
                size: 38,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight:
                                  unread ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            margin: const EdgeInsetsDirectional.only(start: 6),
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (notification.body != null &&
                        notification.body!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notification.body!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          Fmt.since(notification.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.ofMuted(context),
                          ),
                        ),
                        if (notification.type == 'broadcast') ...[
                          const SizedBox(width: 8),
                          const StatusChip(
                            label: 'إعلان عام',
                            color: AppColors.primary,
                            compact: true,
                          ),
                        ] else if (notification.type == 'invoice_tracking') ...[
                          const SizedBox(width: 8),
                          const StatusChip(
                            label: 'تتبع الفاتورة',
                            color: AppColors.teal,
                            compact: true,
                          ),
                        ] else if (notification.type == 'chat') ...[
                          const SizedBox(width: 8),
                          const StatusChip(
                            label: 'محادثة',
                            color: AppColors.sky,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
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
                    size: 200,
                    borderRadius: 10,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _accentColor(String type) => switch (type) {
        'broadcast' => AppColors.primary,
        'chat' => AppColors.sky,
        'invoice_tracking' => AppColors.teal,
        'offer' => AppColors.coral,
        'debt' => AppColors.warning,
        _ => AppColors.primary,
      };

  IconData _icon(String type) => switch (type) {
        'broadcast' => Icons.campaign_rounded,
        'chat' => Icons.chat_bubble_outline_rounded,
        'invoice_tracking' => Icons.local_shipping_outlined,
        'offer' => Icons.local_offer_outlined,
        'invoice' ||
        'invoice_request' ||
        'invoice_request_converted' ||
        'invoice_request_update' =>
          Icons.receipt_long_outlined,
        'route' => Icons.route_outlined,
        'stock' => Icons.inventory_2_outlined,
        'debt' => Icons.account_balance_wallet_outlined,
        'assignment' => Icons.local_shipping_outlined,
        _ => Icons.notifications_outlined,
      };
}
