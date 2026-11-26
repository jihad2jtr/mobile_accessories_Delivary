import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

enum _UserFilter { all, distributors, admins, active, inactive }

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

  @override
  void dispose() {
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
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(usersProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
            final distsCount = allUsers.where((u) => u.isDistributor).length;
            final activeCount = allUsers.where((u) => u.isActive).length;
            final inactiveCount = allUsers.length - activeCount;

            final q = _query.trim().toLowerCase();
            final filtered = allUsers.where((u) {
              final matchesFilter = switch (_filter) {
                _UserFilter.all => true,
                _UserFilter.distributors => u.isDistributor,
                _UserFilter.admins => u.isAdmin,
                _UserFilter.active => u.isActive,
                _UserFilter.inactive => !u.isActive,
              };
              if (!matchesFilter) return false;
              if (q.isEmpty) return true;
              return u.displayName.toLowerCase().contains(q) ||
                  (u.phone ?? '').toLowerCase().contains(q) ||
                  u.role.label.toLowerCase().contains(q);
            }).toList();

            return Column(
              children: [
                // شريط الإحصائيات والبحث والتصفية
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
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
                          const SizedBox(width: 8),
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
                          const SizedBox(width: 8),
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
                      const SizedBox(height: 10),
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
                      const SizedBox(height: 8),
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
                            const SizedBox(width: 6),
                            AppFilterChip(
                              label: 'مندوبون ($distsCount)',
                              selected: _filter == _UserFilter.distributors,
                              onSelected: (_) => setState(
                                () => _filter = _UserFilter.distributors,
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppFilterChip(
                              label: 'إدارة ($adminsCount)',
                              selected: _filter == _UserFilter.admins,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.admins),
                            ),
                            const SizedBox(width: 6),
                            AppFilterChip(
                              label: 'نشط ($activeCount)',
                              selected: _filter == _UserFilter.active,
                              onSelected: (_) =>
                                  setState(() => _filter = _UserFilter.active),
                            ),
                            if (inactiveCount > 0) ...[
                              const SizedBox(width: 6),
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
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final u = filtered[index];
                            final isSelf = u.id == currentUserId;
                            return _UserCard(
                              profile: u,
                              isSelf: isSelf,
                              onRoleChanged: (role) =>
                                  _setRole(context, ref, u, role),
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
    this.onDelete,
  });

  final Profile profile;
  final bool isSelf;
  final ValueChanged<UserRole> onRoleChanged;
  final ValueChanged<bool> onActiveChanged;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final initial = profile.displayName.trim().isNotEmpty
        ? profile.displayName.trim().characters.first
        : 'م';
    final roleColor = profile.isAdmin ? AppColors.primary : AppColors.info;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // أفاتار المستخدم مع نقطة الحالة
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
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
                        fontSize: 17,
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
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: profile.isActive
                            ? AppColors.success
                            : AppColors.muted,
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
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ofTextPrimary(context),
                            ),
                          ),
                        ),
                        if (isSelf) ...[
                          const SizedBox(width: 6),
                          const StatusChip(
                            label: 'أنت',
                            color: AppColors.primary,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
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
                          label: profile.isActive ? 'نشط' : 'معطّل',
                          color: profile.isActive
                              ? AppColors.success
                              : AppColors.danger,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // مفتاح التنشيط + قائمة الخيارات
              Switch(
                value: profile.isActive,
                onChanged: isSelf ? null : onActiveChanged,
              ),
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: AppColors.ofMuted(context),
                ),
                onSelected: (value) {
                  HapticFeedback.selectionClick();
                  if (value == 'role_admin') {
                    onRoleChanged(UserRole.admin);
                  } else if (value == 'role_distributor') {
                    onRoleChanged(UserRole.distributor);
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
