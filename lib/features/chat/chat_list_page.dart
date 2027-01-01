import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/chat_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

enum _ChatListFilter { all, unread, online, assigned }

/// قائمة محادثات العملاء (للإدارة والمندوبين) مع تحديث لحظي وبحث وفلترة وبدء محادثة جديدة.
class ChatListPage extends ConsumerStatefulWidget {
  const ChatListPage({super.key});

  @override
  ConsumerState<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends ConsumerState<ChatListPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _ChatListFilter _filter = _ChatListFilter.all;
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    try {
      final client = ref.read(supabaseClientProvider);
      _channel = client
          .channel('chat_list_${DateTime.now().millisecondsSinceEpoch}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'chat_conversations',
            callback: (_) {
              if (!mounted) return;
              ref.invalidate(chatConversationsProvider);
              ref.invalidate(unreadChatCountProvider);
            },
          )
          .subscribe();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_channel != null) {
      ref.read(supabaseClientProvider).removeChannel(_channel!);
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _startNewChat() async {
    final users = await ref.read(usersProvider.future);
    if (!mounted) return;
    final customers = users.where((u) => u.isCustomer && u.isActive).toList();
    if (customers.isEmpty) {
      AppFeedback.info(context, 'لا يوجد عملاء نشطون لبدء محادثة');
      return;
    }

    final picked = await showModalBottomSheet<Profile>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PickCustomerForChatSheet(customers: customers),
    );
    if (picked == null || !mounted) return;

    try {
      final conv =
          await ref.read(chatRepositoryProvider).getOrCreateConversation(picked.id);
      ref.invalidate(chatConversationsProvider);
      if (mounted) {
        context.push('/chat/${conv.id}');
      }
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final isAdmin = profile?.isAdmin ?? false;
    final canStartChat = isAdmin ||
        (profile?.hasPermission(DistributorPermission.canViewAllChats) ??
            false);
    final async = ref.watch(chatConversationsProvider);
    final allConvs = async.valueOrNull ?? const <ChatConversation>[];
    final unreadTotal = allConvs.where((c) => c.adminUnreadCount > 0).length;
    final onlineTotal = allConvs.where((c) => c.isCustomerOnline).length;
    final assignedTotal = allConvs
        .where((c) =>
            c.assignedDistributorId != null &&
            c.assignedDistributorId!.isNotEmpty)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('محادثات العملاء'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(chatConversationsProvider);
              ref.invalidate(unreadChatCountProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: canStartChat
          ? AppPrimaryFab(
              label: 'محادثة جديدة',
              icon: Icons.chat_rounded,
              onPressed: _startNewChat,
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: AppSearchField(
              controller: _searchCtrl,
              hintText: 'بحث باسم المحل أو العميل أو الهاتف أو آخر رسالة',
              isCompact: true,
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _searchCtrl.clear();
                setState(() => _query = '');
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                AppFilterChip(
                  label: 'الكل (${allConvs.length})',
                  selected: _filter == _ChatListFilter.all,
                  onSelected: (_) =>
                      setState(() => _filter = _ChatListFilter.all),
                ),
                const SizedBox(width: 6),
                AppFilterChip(
                  label: 'غير مقروءة ($unreadTotal)',
                  icon: Icons.mark_chat_unread_outlined,
                  selected: _filter == _ChatListFilter.unread,
                  onSelected: (_) =>
                      setState(() => _filter = _ChatListFilter.unread),
                ),
                const SizedBox(width: 6),
                AppFilterChip(
                  label: 'متصل الآن ($onlineTotal)',
                  icon: Icons.circle,
                  selected: _filter == _ChatListFilter.online,
                  onSelected: (_) =>
                      setState(() => _filter = _ChatListFilter.online),
                ),
                if (isAdmin) ...[
                  const SizedBox(width: 6),
                  AppFilterChip(
                    label: 'موجّهة لمندوب ($assignedTotal)',
                    icon: Icons.local_shipping_outlined,
                    selected: _filter == _ChatListFilter.assigned,
                    onSelected: (_) =>
                        setState(() => _filter = _ChatListFilter.assigned),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(chatConversationsProvider);
                await ref.read(chatConversationsProvider.future);
              },
              child: async.when(
                loading: () =>
                    const LoadingView(message: 'جاري تحميل المحادثات...'),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () => ref.invalidate(chatConversationsProvider),
                ),
                data: (conversations) {
                  final q = _query.trim().toLowerCase();
                  final filtered = conversations.where((c) {
                    final matchesFilter = switch (_filter) {
                      _ChatListFilter.all => true,
                      _ChatListFilter.unread => c.adminUnreadCount > 0,
                      _ChatListFilter.online => c.isCustomerOnline,
                      _ChatListFilter.assigned =>
                        c.assignedDistributorId != null &&
                            c.assignedDistributorId!.isNotEmpty,
                    };
                    if (!matchesFilter) return false;
                    if (q.isEmpty) return true;
                    return c.displayTitle.toLowerCase().contains(q) ||
                        (c.customerName ?? '').toLowerCase().contains(q) ||
                        (c.customerPhone ?? '').toLowerCase().contains(q) ||
                        (c.lastMessageText ?? '').toLowerCase().contains(q);
                  }).toList();

                  if (filtered.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        EmptyState(
                          icon: Icons.forum_outlined,
                          message: q.isNotEmpty || _filter != _ChatListFilter.all
                              ? 'لا توجد محادثات مطابقة للتصفية الحالية'
                              : (canStartChat
                                  ? 'لا توجد محادثات بعد\nاضغط «محادثة جديدة» لبدء الشات مع أي عميل'
                                  : 'لا توجد محادثات موجّهة إليك حالياً'),
                        ),
                      ],
                    );
                  }

                  return ListView.separated(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final conv = filtered[i];
                      return _ConversationTile(
                        conversation: conv,
                        onTap: () async {
                          HapticFeedback.selectionClick();
                          await context.push('/chat/${conv.id}');
                          ref.invalidate(chatConversationsProvider);
                          ref.invalidate(unreadChatCountProvider);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.onTap,
  });

  final ChatConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = conversation.adminUnreadCount;
    final initial = conversation.displayTitle.isNotEmpty
        ? conversation.displayTitle.characters.first
        : 'ع';

    return AppCard(
      padding: const EdgeInsets.all(12),
      isSelected: unread > 0,
      onTap: onTap,
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: unread > 0
                      ? AppColors.primary
                      : AppColors.ofSurfaceSubtle(context),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: unread > 0
                        ? AppColors.primary
                        : AppColors.ofBorder(context),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: unread > 0
                        ? Colors.white
                        : AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              if (conversation.isCustomerOnline)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.ofSurface(context),
                        width: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        conversation.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              unread > 0 ? FontWeight.w800 : FontWeight.w700,
                          color: AppColors.ofTextPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      Fmt.since(conversation.lastMessageAt),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            unread > 0 ? FontWeight.w700 : FontWeight.w500,
                        color: unread > 0
                            ? AppColors.primary
                            : AppColors.ofMuted(context),
                      ),
                    ),
                  ],
                ),
                if (conversation.customerName != null &&
                    conversation.shopName != null &&
                    conversation.customerName != conversation.shopName) ...[
                  const SizedBox(height: 1),
                  Text(
                    conversation.customerName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.ofMuted(context),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      switch (conversation.lastMessageType) {
                        ChatMessageType.invoice ||
                        ChatMessageType.invoiceRequest =>
                          Icons.receipt_long_rounded,
                        ChatMessageType.image => Icons.image_outlined,
                        _ => Icons.chat_bubble_outline_rounded,
                      },
                      size: 13,
                      color: AppColors.ofMuted(context),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        (conversation.lastMessageText?.trim().isNotEmpty ??
                                false)
                            ? conversation.lastMessageText!
                            : 'ابدأ المحادثة...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              unread > 0 ? FontWeight.w700 : FontWeight.w400,
                          color: unread > 0
                              ? AppColors.ofTextPrimary(context)
                              : AppColors.ofTextSecondary(context),
                        ),
                      ),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: 6),
                      AppBadge(count: unread, color: AppColors.primary),
                    ],
                  ],
                ),
                if (conversation.distributorName != null &&
                    conversation.distributorName!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  StatusChip(
                    label: 'موجّهة للمندوب: ${conversation.distributorName}',
                    color: AppColors.info,
                    icon: Icons.local_shipping_outlined,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickCustomerForChatSheet extends StatefulWidget {
  const _PickCustomerForChatSheet({required this.customers});

  final List<Profile> customers;

  @override
  State<_PickCustomerForChatSheet> createState() =>
      _PickCustomerForChatSheetState();
}

class _PickCustomerForChatSheetState extends State<_PickCustomerForChatSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final filtered = q.isEmpty
        ? widget.customers
        : widget.customers
            .where(
              (c) =>
                  c.displayName.toLowerCase().contains(q) ||
                  (c.phone ?? '').toLowerCase().contains(q),
            )
            .toList();

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.ofBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'اختر عميلاً لبدء المحادثة',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
            const SizedBox(height: 10),
            AppSearchField(
              hintText: 'ابحث باسم العميل أو رقم الهاتف...',
              isCompact: true,
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      message: 'لا يوجد عملاء مطابقون',
                      icon: Icons.person_search_outlined,
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final c = filtered[i];
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () => Navigator.of(context).pop(c),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.primarySoft,
                                child: Text(
                                  c.displayName.characters.first,
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.displayName,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ofTextPrimary(context),
                                      ),
                                    ),
                                    if (c.phone != null && c.phone!.isNotEmpty)
                                      Text(
                                        c.phone!,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.ofMuted(context),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (c.isOnline)
                                const StatusChip(
                                  label: 'متصل',
                                  color: AppColors.success,
                                  compact: true,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
