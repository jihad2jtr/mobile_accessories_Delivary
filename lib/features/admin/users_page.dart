import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/user_models.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// إدارة المستخدمين: الدور والتنشيط.
class UsersPage extends ConsumerWidget {
  const UsersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(usersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('المستخدمون'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(usersProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(usersProvider);
          await ref.read(usersProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(usersProvider),
          ),
          data: (users) => users.isEmpty
              ? const EmptyState(
                  message: 'لا يوجد مستخدمون',
                  icon: Icons.people_outline,
                )
              : ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    UnifiedList(
                      children: [
                        for (final u in users)
                          _UserRow(
                            profile: u,
                            onRoleChanged: (role) =>
                                _setRole(context, ref, u, role),
                            onActiveChanged: (active) =>
                                _setActive(context, ref, u, active),
                          ),
                      ],
                    ),
                  ],
                ),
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
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({
    required this.profile,
    required this.onRoleChanged,
    required this.onActiveChanged,
  });

  final Profile profile;
  final ValueChanged<UserRole> onRoleChanged;
  final ValueChanged<bool> onActiveChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          AppIconTile(
            icon: profile.isAdmin
                ? Icons.shield_outlined
                : Icons.person_outline,
            color: profile.isAdmin
                ? AppColors.primary
                : AppColors.ofMuted(context),
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    profile.role.label,
                    if ((profile.phone ?? '').isNotEmpty) profile.phone!,
                    'منذ ${Fmt.since(profile.createdAt)}',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.ofMuted(context),
                  ),
                ),
              ],
            ),
          ),
          Switch(value: profile.isActive, onChanged: onActiveChanged),
          PopupMenuButton<UserRole>(
            icon: Icon(
              Icons.more_vert,
              size: 20,
              color: AppColors.ofMuted(context),
            ),
            onSelected: onRoleChanged,
            itemBuilder: (_) => [
              for (final role in UserRole.values)
                PopupMenuItem(
                  value: role,
                  child: Text(
                    '${role.label}${role == profile.role ? ' (الحالي)' : ''}',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
