import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import 'user_balance_page.dart';

enum _UserFilter { all, online, customers, distributors, admins, active, inactive }

/// إدارة المستخدمين: البحث، التصفية، الدور، التنشيط، والحذف.
class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _UserFilter _filter = _UserFilter.all;
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) ref.invalidate(usersProvider);
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(usersProvider);
    final currentUserId = ref.watch(currentProfileProvider)?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة المستخدمين'),
        actions: [
          IconButton(
            tooltip: 'إنشاء حساب جديد',
            onPressed: () => _createUser(context, ref),
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(usersProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createUser(context, ref),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('إنشاء حساب'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(usersProvider);
          await ref.read(usersProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(message: 'جاري تحميل المستخدمين'),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(usersProvider),
          ),
          data: (allUsers) {
            if (allUsers.isEmpty) {
              return const EmptyState(
                message: 'لا يوجد مستخدمون مسجلون حالياً',
                icon: Icons.people_outline_rounded,
              );
            }

            final adminsCount = allUsers.where((u) => u.isAdmin).length;
            final customersCount = allUsers.where((u) => u.isCustomer).length;
            final distsCount = allUsers.where((u) => u.isDistributor).length;
            final activeCount = allUsers.where((u) => u.isActive).length;
            final onlineCount = allUsers.where((u) => u.isOnline).length;
            final inactiveCount = allUsers.length - activeCount;

            final q = _query.trim().toLowerCase();
            final filtered = allUsers.where((u) {
              final matchesFilter = switch (_filter) {
                _UserFilter.all => true,
                _UserFilter.online => u.isOnline,
                _UserFilter.customers => u.isCustomer,
                _UserFilter.distributors => u.isDistributor,
                _UserFilter.admins => u.isAdmin,
                _UserFilter.active => u.isActive,
                _UserFilter.inactive => !u.isActive,
              };
              if (!matchesFilter) return false;
              if (q.isEmpty) return true;
              return u.displayName.toLowerCase().contains(q) ||
                  (u.phone ?? '').toLowerCase().contains(q) ||
                  (u.appVersion ?? '').toLowerCase().contains(q) ||
                  u.role.label.toLowerCase().contains(q);
            }).toList();

            return Column(
              children: [
                // شريط الإحصائيات والبحث والتصفية (مضغوط)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: CompactStatChip(
                              label: 'الإجمالي',
                              value: '${allUsers.length}',
                              icon: Icons.people_alt_outlined,
                              color: AppColors.primary,
                              isActive: _filter == _UserFilter.all,
                              onTap: () =>
                                  setState(() => _filter = _UserFilter.all),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CompactStatChip(
                              label: 'مندوبون',
                              value: '$distsCount',
                              icon: Icons.local_shipping_outlined,
                              color: AppColors.info,
                              isActive: _filter == _UserFilter.distributors,
                              onTap: () => setState(
                                () => _filter = _UserFilter.distributors,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: CompactStatChip(
                              label: 'نشطون',
                              value: '$activeCount',
                              icon: Icons.verified_user_outlined,
                              color: AppColors.success,
                              isActive: _filter == _UserFilter.active,
                              onTap: () =>
                                  setState(() => _filter = _UserFilter.active),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AppSearchField(
                        controller: _searchCtrl,
                        hintText: 'ابحث بالاسم أو رقم الهاتف...',
                        isCompact: true,
                        onChanged: (v) => setState(() => _query = v),
                        onClear: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            AppFilterChip(
                              label: 'الكل (${allUsers.length})',
                              selected: _filter == _UserFilter.all,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.all),
                            ),
                            const SizedBox(width: 5),
                            AppFilterChip(
                              label: 'متصل الآن ($onlineCount)',
                              selected: _filter == _UserFilter.online,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.online),
                            ),
                            const SizedBox(width: 5),
                            AppFilterChip(
                              label: 'عملاء ($customersCount)',
                              selected: _filter == _UserFilter.customers,
                              onSelected: (_) => setState(
                                () => _filter = _UserFilter.customers,
                              ),
                            ),
                            const SizedBox(width: 5),
                            AppFilterChip(
                              label: 'مندوبون ($distsCount)',
                              selected: _filter == _UserFilter.distributors,
                              onSelected: (_) => setState(
                                () => _filter = _UserFilter.distributors,
                              ),
                            ),
                            const SizedBox(width: 5),
                            AppFilterChip(
                              label: 'إدارة ($adminsCount)',
                              selected: _filter == _UserFilter.admins,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.admins),
                            ),
                            const SizedBox(width: 5),
                            AppFilterChip(
                              label: 'نشط ($activeCount)',
                              selected: _filter == _UserFilter.active,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.active),
                            ),
                            if (inactiveCount > 0) ...[
                              const SizedBox(width: 5),
                              AppFilterChip(
                                label: 'معطّل ($inactiveCount)',
                                selected: _filter == _UserFilter.inactive,
                                onSelected: (_) => setState(
                                  () => _filter = _UserFilter.inactive,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // قائمة المستخدمين
                Expanded(
                  child: filtered.isEmpty
                      ? const EmptyState(
                          message: 'لا يوجد مستخدمون مطابقون للبحث أو التصفية',
                          icon: Icons.search_off_rounded,
                        )
                      : ListView.separated(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 76),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 6),
                          itemBuilder: (context, index) {
                            final u = filtered[index];
                            final isSelf = u.id == currentUserId;
                            return _UserCard(
                              profile: u,
                              isSelf: isSelf,
                              onRoleChanged: (role) =>
                                  _setRole(context, ref, u, role),
                              onAssignShop: () =>
                                  _assignShop(context, ref, u),
                              onEditCredentials: () =>
                                  _editCredentials(context, ref, u),
                              onEditBalance: () =>
                                  _editBalance(context, ref, u),
                              onManageRestrictions: isSelf
                                  ? null
                                  : () => _manageRestrictions(context, ref, u),
                              onManagePermissions: u.isDistributor
                                  ? () => _managePermissions(context, ref, u)
                                  : null,
                              onSendNotification: isSelf
                                  ? null
                                  : () => _sendPrivateNotification(
                                        context,
                                        ref,
                                        u,
                                      ),
                              onOpenChat: u.isCustomer
                                  ? () => _openCustomerChat(context, ref, u)
                                  : null,
                              onOpenShopDiscount: (u.shopId != null &&
                                      u.shopId!.isNotEmpty)
                                  ? () => context.push(
                                        '/shop/${u.shopId}/discounts',
                                      )
                                  : null,
                              onActiveChanged: (active) =>
                                  _setActive(context, ref, u, active),
                              onDelete: isSelf
                                  ? null
                                  : () => _deleteUser(context, ref, u),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _managePermissions(
    BuildContext context,
    WidgetRef ref,
    Profile user,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _DistributorPermissionsSheet(user: user),
    );
    if (saved == true) {
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم حفظ صلاحيات المندوب «${user.displayName}» بنجاح',
        );
      }
    }
  }

  Future<void> _openCustomerChat(
    BuildContext context,
    WidgetRef ref,
    Profile user,
  ) async {
    try {
      final conv =
          await ref.read(chatRepositoryProvider).getOrCreateConversation(user.id);
      if (context.mounted) {
        context.push('/chat/${conv.id}');
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _editBalance(
    BuildContext context,
    WidgetRef ref,
    Profile user,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UserBalancePage(user: user),
      ),
    );
    ref.invalidate(usersProvider);
  }

  Future<void> _manageRestrictions(
    BuildContext context,
    WidgetRef ref,
    Profile user,
  ) async {
    var blockOrders = user.blockOrders;
    var blockPhones = user.blockPhones;
    var isBanned = user.isBanned;
    var saving = false;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'التحكم والقيود — ${user.displayName}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ofTextPrimary(ctx),
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('حظر من الطلب (إنشاء فاتورة)'),
                subtitle: const Text(
                  'منع العميل من إرسال طلبات أو إنشاء فواتير جديدة',
                ),
                value: blockOrders,
                onChanged: (v) => setSheetState(() => blockOrders = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('حظر من نشرة الجوالات'),
                subtitle: const Text(
                  'إخفاء نشرة الجوالات وإظهار «غير متوفر حالياً» فقط',
                ),
                value: blockPhones,
                onChanged: (v) => setSheetState(() => blockPhones = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.danger,
                title: Text(
                  'حظر نهائي من التطبيق',
                  style: TextStyle(
                    color: AppColors.ofDanger(ctx),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'منع المستخدم من الدخول للتطبيق نهائياً',
                ),
                value: isBanned,
                onChanged: (v) => setSheetState(() => isBanned = v),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: saving
                    ? null
                    : () async {
                        setSheetState(() => saving = true);
                        try {
                          await ref
                              .read(authRepositoryProvider)
                              .adminSetUserRestrictions(
                                userId: user.id,
                                blockOrders: blockOrders,
                                blockPhones: blockPhones,
                                isBanned: isBanned,
                              );
                          ref.invalidate(usersProvider);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          if (context.mounted) {
                            AppFeedback.success(
                              context,
                              'تم تحديث قيود «${user.displayName}»',
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            AppFeedback.fromError(context, e);
                          }
                        } finally {
                          if (ctx.mounted) setSheetState(() => saving = false);
                        }
                      },
                icon: const Icon(Icons.save_rounded),
                label: const Text('حفظ الإعدادات'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendPrivateNotification(
    BuildContext context,
    WidgetRef ref,
    Profile user,
  ) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _PrivateNotificationDialog(user: user),
    );
    if (result == null || !context.mounted) return;
    if (result.isEmpty) {
      AppFeedback.success(
        context,
        'تم إرسال الإشعار الخاص إلى «${user.displayName}»',
      );
    } else {
      AppFeedback.info(context, result);
    }
  }

  Future<void> _setRole(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
    UserRole role,
  ) async {
    if (profile.role == role) return;
    final ok = await AppFeedback.confirm(
      context,
      title: 'تغيير الدور',
      message: 'سيصبح ${profile.displayName} «${role.label}». هل أنت متأكد؟',
      confirmLabel: 'تغيير',
    );
    if (!ok) return;
    try {
      await ref.read(authRepositoryProvider).setUserRole(profile.id, role);
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      if (context.mounted) AppFeedback.success(context, 'تم تغيير الدور');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _createUser(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => const _CreateUserDialog(),
    );
    if (created == true && context.mounted) {
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      AppFeedback.success(context, 'تم إنشاء الحساب بنجاح');
    }
  }

  Future<void> _editCredentials(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _EditUserCredentialsDialog(profile: profile),
    );
    if (updated == true && context.mounted) {
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      AppFeedback.success(context, 'تم تحديث بيانات الحساب بنجاح');
    }
  }

  Future<void> _assignShop(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final shops = await ref.read(shopsProvider.future);
    if (!context.mounted) return;
    if (shops.isEmpty) {
      AppFeedback.info(context, 'لا توجد محلات مسجلة بعد');
      return;
    }

    String? selectedShopId = profile.shopId;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('ربط ${profile.displayName} بمحل'),
          content: DropdownButtonFormField<String?>(
            initialValue: selectedShopId,
            decoration: const InputDecoration(labelText: 'اختر المحل'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('بدون محل'),
              ),
              for (final s in shops)
                DropdownMenuItem<String?>(
                  value: s.id,
                  child: Text(s.name),
                ),
            ],
            onChanged: (v) => setLocal(() => selectedShopId = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref
          .read(authRepositoryProvider)
          .assignUserShop(profile.id, selectedShopId);
      ref.invalidate(usersProvider);
      if (context.mounted) AppFeedback.success(context, 'تم ربط المحل بنجاح');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _setActive(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
    bool isActive,
  ) async {
    try {
      await ref
          .read(authRepositoryProvider)
          .setUserActive(profile.id, isActive);
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          isActive
              ? 'تم تفعيل حساب ${profile.displayName}'
              : 'تم تعطيل حساب ${profile.displayName}',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _deleteUser(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'حذف المستخدم نهائياً',
      message:
          'هل أنت متأكد من حذف حساب «${profile.displayName}»؟ لا يمكن التراجع عن هذا الإجراء.\n\nملاحظة: إذا كان للمستخدم فواتير مسجلة يُنصح بتعطيل الحساب بدلاً من حذفه.',
      confirmLabel: 'تأكيد الحذف',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(authRepositoryProvider).deleteUser(profile.id);
      ref.invalidate(usersProvider);
      ref.invalidate(distributorsProvider);
      ref.invalidate(dashboardStatsProvider);
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم حذف المستخدم «${profile.displayName}» بنجاح',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.profile,
    required this.isSelf,
    required this.onRoleChanged,
    required this.onActiveChanged,
    this.onAssignShop,
    this.onEditCredentials,
    this.onEditBalance,
    this.onManageRestrictions,
    this.onManagePermissions,
    this.onSendNotification,
    this.onOpenChat,
    this.onOpenShopDiscount,
    this.onDelete,
  });

  final Profile profile;
  final bool isSelf;
  final ValueChanged<UserRole> onRoleChanged;
  final ValueChanged<bool> onActiveChanged;
  final VoidCallback? onAssignShop;
  final VoidCallback? onEditCredentials;
  final VoidCallback? onEditBalance;
  final VoidCallback? onManageRestrictions;
  final VoidCallback? onManagePermissions;
  final VoidCallback? onSendNotification;
  final VoidCallback? onOpenChat;
  final VoidCallback? onOpenShopDiscount;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final initial = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim().characters.first
        : 'م';
    final roleColor = profile.isAdmin ? AppColors.primary : AppColors.info;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // أفاتار المستخدم المصغر مع نقطة الحالة
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: profile.isActive
                          ? roleColor.withValues(alpha: 0.14)
                          : AppColors.ofSurfaceSubtle(context),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: profile.isActive
                            ? roleColor.withValues(alpha: 0.35)
                            : AppColors.ofBorder(context),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: profile.isActive
                            ? roleColor
                            : AppColors.ofMuted(context),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    bottom: 0,
                    end: 0,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: profile.isActive
                            ? AppColors.success
                            : AppColors.muted,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.ofSurface(context),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),

              // الاسم والدور والبيانات
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                        if (isSelf) ...[
                          const SizedBox(width: 4),
                          const StatusChip(
                            label: 'أنت',
                            color: AppColors.primary,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 4,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusChip(
                          label: profile.role.label,
                          color: roleColor,
                          icon: profile.isAdmin
                              ? Icons.shield_outlined
                              : Icons.local_shipping_outlined,
                          compact: true,
                        ),
                        StatusChip(
                          label: profile.isOnline
                              ? 'متصل الآن'
                              : (profile.lastSeenAt == null
                                    ? 'لم يظهر بعد'
                                    : 'آخر ظهور: ${Fmt.since(profile.lastSeenAt)}'),
                          color: profile.isOnline
                              ? AppColors.ofSuccess(context)
                              : AppColors.ofMuted(context),
                          icon: profile.isOnline
                              ? Icons.circle
                              : Icons.access_time_rounded,
                          compact: true,
                        ),
                        if (profile.appVersion != null &&
                            profile.appVersion!.trim().isNotEmpty)
                          StatusChip(
                            label: 'الإصدار: ${profile.appVersion!.trim()}',
                            color: AppColors.info,
                            icon: Icons.system_update_alt_rounded,
                            compact: true,
                          ),
                        if (profile.isCustomer || profile.customerBalance != 0)
                          StatusChip(
                            label: profile.customerBalance > 0
                                ? 'رصيد: +${Fmt.money(profile.customerBalance)}'
                                : (profile.customerBalance < 0
                                      ? 'رصيد: -${Fmt.money(profile.customerBalance.abs())}'
                                      : 'الرصيد: مسدد'),
                            color: profile.customerBalance > 0
                                ? AppColors.ofSuccess(context)
                                : (profile.customerBalance < 0
                                      ? AppColors.ofDanger(context)
                                      : AppColors.ofMuted(context)),
                            icon: Icons.account_balance_wallet_outlined,
                            compact: true,
                          ),
                        StatusChip(
                          label: profile.isBanned
                              ? 'محظور نهائياً'
                              : (profile.isActive ? 'نشط' : 'معطّل'),
                          color: profile.isPermanentlyBanned
                              ? AppColors.danger
                              : AppColors.success,
                          compact: true,
                        ),
                        if (profile.blockOrders)
                          StatusChip(
                            label: 'محظور من الطلب',
                            color: AppColors.warning,
                            compact: true,
                          ),
                        if (profile.blockPhones)
                          StatusChip(
                            label: 'محظور من الجوالات',
                            color: AppColors.warning,
                            compact: true,
                          ),
                        if (profile.isDistributor &&
                            profile.enabledPermissionsCount > 0)
                          StatusChip(
                            label:
                                'صلاحيات موسّعة (${profile.enabledPermissionsCount})',
                            color: AppColors.teal,
                            icon: Icons.admin_panel_settings_outlined,
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // مفتاح التنشيط المصغر + قائمة الخيارات
              Transform.scale(
                scale: 0.78,
                child: Switch(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  value: profile.isActive,
                  onChanged: isSelf ? null : onActiveChanged,
                ),
              ),
              SizedBox(
                width: 32,
                height: 32,
                child: PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: AppColors.ofMuted(context),
                  ),
                  onSelected: (value) {
                  HapticFeedback.selectionClick();
                  if (value == 'role_admin') {
                    onRoleChanged(UserRole.admin);
                  } else if (value == 'role_distributor') {
                    onRoleChanged(UserRole.distributor);
                  } else if (value == 'role_customer') {
                    onRoleChanged(UserRole.customer);
                  } else if (value == 'assign_shop') {
                    onAssignShop?.call();
                  } else if (value == 'edit_credentials') {
                    onEditCredentials?.call();
                  } else if (value == 'edit_balance') {
                    onEditBalance?.call();
                  } else if (value == 'restrictions') {
                    onManageRestrictions?.call();
                  } else if (value == 'permissions') {
                    onManagePermissions?.call();
                  } else if (value == 'send_notification') {
                    onSendNotification?.call();
                  } else if (value == 'open_chat') {
                    onOpenChat?.call();
                  } else if (value == 'shop_discount') {
                    onOpenShopDiscount?.call();
                  } else if (value == 'toggle_active') {
                    onActiveChanged(!profile.isActive);
                  } else if (value == 'delete') {
                    onDelete?.call();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'role_admin',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${UserRole.admin.label}${profile.isAdmin ? ' (الحالي)' : ''}',
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'role_distributor',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.local_shipping_outlined,
                          size: 18,
                          color: AppColors.info,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${UserRole.distributor.label}${profile.isDistributor ? ' (الحالي)' : ''}',
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'role_customer',
                    child: Row(
                      children: [
                        const Icon(
                          Icons.storefront_outlined,
                          size: 18,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${UserRole.customer.label}${profile.isCustomer ? ' (الحالي)' : ''}',
                        ),
                      ],
                    ),
                  ),
                  if (onManagePermissions != null)
                    const PopupMenuItem(
                      value: 'permissions',
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 18,
                            color: AppColors.teal,
                          ),
                          SizedBox(width: 8),
                          Text('صلاحيات المندوب'),
                        ],
                      ),
                    ),
                  if (onEditCredentials != null)
                    const PopupMenuItem(
                      value: 'edit_credentials',
                      child: Row(
                        children: [
                          Icon(
                            Icons.manage_accounts_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8),
                          Text('تعديل البريد وكلمة السر'),
                        ],
                      ),
                    ),
                  if (onEditBalance != null)
                    const PopupMenuItem(
                      value: 'edit_balance',
                      child: Row(
                        children: [
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 18,
                            color: AppColors.success,
                          ),
                          SizedBox(width: 8),
                          Text('تعديل الرصيد'),
                        ],
                      ),
                    ),
                  if (onManageRestrictions != null)
                    const PopupMenuItem(
                      value: 'restrictions',
                      child: Row(
                        children: [
                          Icon(
                            Icons.admin_panel_settings_outlined,
                            size: 18,
                            color: AppColors.warning,
                          ),
                          SizedBox(width: 8),
                          Text('التحكم والحظر'),
                        ],
                      ),
                    ),
                  if (onSendNotification != null)
                    const PopupMenuItem(
                      value: 'send_notification',
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                            color: AppColors.info,
                          ),
                          SizedBox(width: 8),
                          Text('إرسال إشعار خاص'),
                        ],
                      ),
                    ),
                  if (onOpenChat != null)
                    const PopupMenuItem(
                      value: 'open_chat',
                      child: Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: AppColors.sky,
                          ),
                          SizedBox(width: 8),
                          Text('فتح محادثة شات'),
                        ],
                      ),
                    ),
                  if (onOpenShopDiscount != null)
                    const PopupMenuItem(
                      value: 'shop_discount',
                      child: Row(
                        children: [
                          Icon(
                            Icons.percent_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8),
                          Text('حسم مخصص للمحل'),
                        ],
                      ),
                    ),
                  if (onAssignShop != null)
                    const PopupMenuItem(
                      value: 'assign_shop',
                      child: Row(
                        children: [
                          Icon(
                            Icons.link_rounded,
                            size: 18,
                            color: AppColors.accent,
                          ),
                          SizedBox(width: 8),
                          Text('ربط بمحل (عميل)'),
                        ],
                      ),
                    ),
                  if (!isSelf) ...[
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'toggle_active',
                      child: Row(
                        children: [
                          Icon(
                            profile.isActive
                                ? Icons.block_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 18,
                            color: profile.isActive
                                ? AppColors.warning
                                : AppColors.success,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            profile.isActive
                                ? 'تعطيل الحساب'
                                : 'تفعيل الحساب',
                          ),
                        ],
                      ),
                    ),
                    if (onDelete != null)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.danger,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'حذف المستخدم',
                              style: TextStyle(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
                ),
              ),
            ],
          ),

          // شريط التفاصيل السفلي (الهاتف وتاريخ الانضمام)
          const SizedBox(height: 10),
          Divider(height: 1, color: AppColors.ofBorder(context)),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.phone_outlined,
                size: 14,
                color: AppColors.ofMuted(context),
              ),
              const SizedBox(width: 5),
              Text(
                (profile.phone ?? '').isNotEmpty
                    ? profile.phone!
                    : 'لا يوجد رقم هاتف',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.ofTextSecondary(context),
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.schedule_rounded,
                size: 14,
                color: AppColors.ofMuted(context),
              ),
              const SizedBox(width: 4),
              Text(
                'منذ ${Fmt.since(profile.createdAt)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.ofMuted(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateUserDialog extends ConsumerStatefulWidget {
  const _CreateUserDialog();

  @override
  ConsumerState<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends ConsumerState<_CreateUserDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  UserRole _role = UserRole.distributor;
  String? _shopId;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;

    if (name.isEmpty) {
      AppFeedback.info(context, 'الاسم الكامل مطلوب');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      AppFeedback.info(context, 'أدخل بريداً إلكترونياً صحيحاً');
      return;
    }
    if (password.length < 6) {
      AppFeedback.info(context, 'كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      return;
    }
    if (_role == UserRole.customer && _shopId == null) {
      AppFeedback.info(context, 'اختر المحل المراد ربط الحساب به');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).adminCreateUser(
            email: email,
            password: password,
            fullName: name,
            phone: _phone.text,
            role: _role,
            shopId: _shopId,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(shopsProvider);

    return AlertDialog(
      title: const Text(
        'إنشاء حساب جديد',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'الاسم الكامل *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني *',
                hintText: 'user@masar.app',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'كلمة المرور *',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الهاتف (اختياري)'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'نوع الحساب *'),
              items: [
                for (final r in UserRole.values)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: _busy
                  ? null
                  : (v) {
                      if (v != null) {
                        setState(() {
                          _role = v;
                          if (_role != UserRole.customer) _shopId = null;
                        });
                      }
                    },
            ),
            if (_role == UserRole.customer) ...[
              const SizedBox(height: 10),
              shopsAsync.when(
                data: (shops) => DropdownButtonFormField<String?>(
                  initialValue: _shopId,
                  decoration: const InputDecoration(
                    labelText: 'اختيار المحل للربط *',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  items: [
                    for (final s in shops)
                      DropdownMenuItem<String?>(
                        value: s.id,
                        child: Text(s.name),
                      ),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _shopId = v),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('تعذر تحميل قائمة المحلات'),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('إنشاء الحساب'),
        ),
      ],
    );
  }
}

class _EditUserCredentialsDialog extends ConsumerStatefulWidget {
  const _EditUserCredentialsDialog({required this.profile});

  final Profile profile;

  @override
  ConsumerState<_EditUserCredentialsDialog> createState() =>
      _EditUserCredentialsDialogState();
}

class _EditUserCredentialsDialogState
    extends ConsumerState<_EditUserCredentialsDialog> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loadingEmail = true;
  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile.fullName);
    _phone = TextEditingController(text: widget.profile.phone ?? '');
    _loadEmail();
  }

  Future<void> _loadEmail() async {
    try {
      final email = await ref
          .read(authRepositoryProvider)
          .adminGetUserEmail(widget.profile.id);
      if (mounted && email != null) {
        _email.text = email;
      }
    } catch (_) {
      // في حال لم تُنفذ الدالة بعد يبقى الحقل قابلاً للإدخال اليدوي
    } finally {
      if (mounted) setState(() => _loadingEmail = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isNotEmpty && !email.contains('@')) {
      AppFeedback.info(context, 'أدخل بريداً إلكترونياً صحيحاً');
      return;
    }
    if (password.isNotEmpty && password.length < 6) {
      AppFeedback.info(context, 'كلمة المرور يجب أن تكون 6 أحرف على الأقل');
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).adminUpdateUserCredentials(
            userId: widget.profile.id,
            email: email.isEmpty ? null : email,
            password: password.isEmpty ? null : password,
            fullName: _name.text.trim(),
            phone: _phone.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        'تعديل بيانات ${widget.profile.displayName}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'الاسم الكامل'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الهاتف'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'البريد الإلكتروني',
                suffixIcon: _loadingEmail
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'كلمة المرور الجديدة (اختياري)',
                hintText: 'اتركها فارغة للإبقاء على الحالية',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ التعديلات'),
        ),
      ],
    );
  }
}

class _PrivateNotificationDialog extends ConsumerStatefulWidget {
  const _PrivateNotificationDialog({required this.user});

  final Profile user;

  @override
  ConsumerState<_PrivateNotificationDialog> createState() =>
      _PrivateNotificationDialogState();
}

class _PrivateNotificationDialogState
    extends ConsumerState<_PrivateNotificationDialog> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_titleCtrl.text.trim().isEmpty || _bodyCtrl.text.trim().isEmpty) {
      AppFeedback.info(context, 'أدخل عنوان ونص الإشعار');
      return;
    }
    setState(() => _sending = true);
    try {
      final warning =
          await ref.read(authRepositoryProvider).adminSendUserNotification(
                recipientId: widget.user.id,
                title: _titleCtrl.text,
                body: _bodyCtrl.text,
              );
      if (mounted) Navigator.of(context).pop(warning ?? '');
    } catch (e) {
      if (mounted) AppFeedback.fromError(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('إشعار خاص إلى ${widget.user.displayName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            enabled: !_sending,
            decoration: const InputDecoration(
              labelText: 'عنوان الإشعار *',
              hintText: 'مثال: تنبيه هام',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bodyCtrl,
            enabled: !_sending,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'نص الرسالة *',
              hintText: 'اكتب نص الإشعار هنا...',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton.icon(
          onPressed: _sending ? null : _send,
          icon: _sending
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send_rounded, size: 17),
          label: const Text('إرسال'),
        ),
      ],
    );
  }
}

/// نافذة تخصيص صلاحيات المندوب بشكل مرن (تفعيل / تعطيل كل صلاحية على حدة).
class _DistributorPermissionsSheet extends ConsumerStatefulWidget {
  const _DistributorPermissionsSheet({required this.user});

  final Profile user;

  @override
  ConsumerState<_DistributorPermissionsSheet> createState() =>
      _DistributorPermissionsSheetState();
}

class _DistributorPermissionsSheetState
    extends ConsumerState<_DistributorPermissionsSheet> {
  late final Map<String, bool> _perms = {
    for (final p in DistributorPermission.values)
      p.key: widget.user.permissions[p.key] == true,
  };
  bool _saving = false;

  int get _enabledCount => _perms.values.where((v) => v).length;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(authRepositoryProvider).adminSetUserPermissions(
            userId: widget.user.id,
            permissions: _perms,
          );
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
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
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
                    const AppIconTile(
                      icon: Icons.admin_panel_settings_outlined,
                      color: AppColors.teal,
                      size: 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'صلاحيات المندوب: ${widget.user.displayName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                          Text(
                            'مفعّل $_enabledCount من ${DistributorPermission.values.length} صلاحيات إضافية',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.ofTextSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  for (final p in DistributorPermission.values) {
                                    _perms[p.key] = true;
                                  }
                                }),
                        icon: const Icon(Icons.done_all_rounded, size: 16),
                        label: const Text('تفعيل الكل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  for (final p in DistributorPermission.values) {
                                    _perms[p.key] = false;
                                  }
                                }),
                        icon: const Icon(Icons.remove_done_rounded, size: 16),
                        label: const Text('إلغاء الكل'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              itemCount: DistributorPermission.values.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final p = DistributorPermission.values[i];
                final enabled = _perms[p.key] == true;
                return AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  isSelected: enabled,
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(
                      p.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    subtitle: Text(
                      p.description,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    value: enabled,
                    onChanged: _saving
                        ? null
                        : (v) => setState(() => _perms[p.key] = v),
                  ),
                );
              },
            ),
          ),
          BottomActionBar(
            children: [
              Expanded(
                child: AppButton(
                  label: 'حفظ الصلاحيات',
                  icon: Icons.save_outlined,
                  isLoading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
