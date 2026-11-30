import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'admin_vehicle_stock_page.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/sales_models.dart';
import '../../data/models/user_models.dart';
import '../../state/auth_controller.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../shell/app_shell.dart';

/// الأسطول: السيارات + الإسنادات + الرحلات.
class AdminFleetPage extends ConsumerStatefulWidget {
  const AdminFleetPage({super.key});

  @override
  ConsumerState<AdminFleetPage> createState() => _AdminFleetPageState();
}

class _AdminFleetPageState extends ConsumerState<AdminFleetPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(vehiclesProvider);
    ref.invalidate(activeVehiclesProvider);
    ref.invalidate(assignmentsProvider);
    ref.invalidate(routesProvider);
    ref.invalidate(openRoutesProvider);
    ref.invalidate(distributionLinesProvider);
    ref.invalidate(shopsProvider);
    ref.invalidate(distributorsProvider);
    ref.invalidate(dashboardStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      title: 'الأسطول',
      actions: [
        IconButton(
          tooltip: 'الخريطة الحية',
          onPressed: () => context.push('/live-map'),
          icon: const Icon(Icons.map_outlined),
        ),
        IconButton(
          tooltip: 'تحديث',
          onPressed: _refreshAll,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.ofSurface(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.ofBorder(context)),
              ),
              child: TabBar(
                controller: _tabs,
                indicator: BoxDecoration(
                  color: AppColors.ofSelectedTile(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: AppColors.transparent,
                labelColor: AppColors.ofTextPrimary(context),
                unselectedLabelColor: AppColors.ofTextSecondary(context),
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                tabs: const [
                  Tab(height: 36, text: 'السيارات'),
                  Tab(height: 36, text: 'الإسنادات'),
                  Tab(height: 36, text: 'الرحلات'),
                  Tab(height: 36, text: 'الخطوط'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _VehiclesTab(onChanged: _refreshAll),
                _AssignmentsTab(onChanged: _refreshAll),
                _RoutesTab(onChanged: _refreshAll),
                _LinesTab(onChanged: _refreshAll),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
//  السيارات
// ==========================================================

class _VehiclesTab extends ConsumerWidget {
  const _VehiclesTab({required this.onChanged});

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(vehiclesProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(vehiclesProvider);
        await ref.read(vehiclesProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(vehiclesProvider),
        ),
        data: (vehicles) => ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            Row(
              children: [
                const Expanded(
                  child: SectionTitle(
                    'السيارات',
                    icon: Icons.local_shipping_outlined,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _addVehicle(context, ref),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('إضافة'),
                ),
              ],
            ),
            if (vehicles.isEmpty)
              const EmptyState(
                message: 'لا توجد سيارات',
                icon: Icons.local_shipping_outlined,
              )
            else
              UnifiedList(
                children: [
                  for (final v in vehicles)
                    _VehicleRow(
                      vehicle: v,
                      onViewStock: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => AdminVehicleStockPage(vehicle: v),
                        ),
                      ),
                      onAssign: () => _assign(context, ref, v),
                      onToggleActive: () => _toggleActive(ref, v),
                      onDelete: () => _deleteVehicle(context, ref, v),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _addVehicle(BuildContext context, WidgetRef ref) async {
    final ownerId = ref.read(currentProfileProvider)?.id;
    if (ownerId == null) return;
    final vehicle = await showDialog<Vehicle>(
      context: context,
      builder: (_) => const _VehicleFormDialog(),
    );
    if (vehicle == null) return;
    try {
      await ref.read(fleetRepositoryProvider).createVehicle(vehicle, ownerId);
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تمت إضافة السيارة');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _toggleActive(WidgetRef ref, Vehicle vehicle) async {
    try {
      await ref.read(fleetRepositoryProvider).updateVehicle(vehicle.id, {
        'is_active': !vehicle.isActive,
      });
      onChanged();
    } catch (e) {
      // يُتجاهل بصمت؛ سيظهر الخطأ عند التحديث
    }
  }

  Future<void> _deleteVehicle(
    BuildContext context,
    WidgetRef ref,
    Vehicle vehicle,
  ) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'حذف السيارة',
      message:
          'هل أنت متأكد من حذف سيارة "${vehicle.name} (${vehicle.plateNumber})"؟ لا يمكن التراجع عن هذا الإجراء.',
      confirmLabel: 'تأكيد الحذف',
      destructive: true,
    );
    if (!confirmed) return;

    try {
      await ref.read(fleetRepositoryProvider).deleteVehicle(vehicle.id);
      onChanged();
      if (context.mounted) {
        AppFeedback.success(context, 'تم حذف سيارة "${vehicle.name}" بنجاح');
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.fromError(context, e);
      }
    }
  }

  Future<void> _assign(
    BuildContext context,
    WidgetRef ref,
    Vehicle vehicle,
  ) async {
    final distributor = await showModalBottomSheet<Profile>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.ofSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _DistributorPicker(),
    );
    if (distributor == null) return;
    try {
      await ref
          .read(fleetRepositoryProvider)
          .assignVehicle(vehicleId: vehicle.id, distributorId: distributor.id);
      onChanged();
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم إسناد السيارة إلى ${distributor.displayName}',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _VehicleRow extends StatelessWidget {
  const _VehicleRow({
    required this.vehicle,
    required this.onViewStock,
    required this.onAssign,
    required this.onToggleActive,
    required this.onDelete,
  });

  final Vehicle vehicle;
  final VoidCallback onViewStock;
  final VoidCallback onAssign;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onViewStock,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            AppIconTile(
              icon: Icons.local_shipping_outlined,
              color: vehicle.isActive
                  ? AppColors.ofSuccess(context)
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
                    vehicle.name,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ofTextPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      vehicle.plateNumber,
                      if ((vehicle.model ?? '').isNotEmpty) vehicle.model!,
                      if ((vehicle.capacityNote ?? '').isNotEmpty)
                        vehicle.capacityNote!,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.ofTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (!vehicle.isActive)
              StatusChip(
                label: 'متوقفة',
                color: AppColors.ofMuted(context),
                compact: true,
              ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert,
                size: 20,
                color: AppColors.ofMuted(context),
              ),
              onSelected: (v) {
                switch (v) {
                  case 'stock':
                    onViewStock();
                    break;
                  case 'assign':
                    onAssign();
                    break;
                  case 'toggle':
                    onToggleActive();
                    break;
                  case 'delete':
                    onDelete();
                    break;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'stock',
                  child: Row(
                    children: [
                      Icon(Icons.inventory_2_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('مخزون السيارة'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'assign',
                  child: Row(
                    children: [
                      Icon(Icons.person_add_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('إسناد لمندوب'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'toggle',
                  child: Row(
                    children: [
                      Icon(Icons.power_settings_new, size: 18),
                      SizedBox(width: 8),
                      Text(
                        vehicle.isActive ? 'إيقاف السيارة' : 'تنشيط السيارة',
                      ),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.ofDanger(context),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'حذف السيارة',
                        style: TextStyle(color: AppColors.ofDanger(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
//  الإسنادات
// ==========================================================

class _AssignmentsTab extends ConsumerWidget {
  const _AssignmentsTab({required this.onChanged});

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(assignmentsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(assignmentsProvider);
        await ref.read(assignmentsProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(assignmentsProvider),
        ),
        data: (assignments) => assignments.isEmpty
            ? const EmptyState(
                message: 'لا توجد إسنادات نشطة',
                icon: Icons.assignment_ind_outlined,
              )
            : ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  const SectionTitle(
                    'الإسنادات النشطة',
                    icon: Icons.assignment_ind_outlined,
                  ),
                  UnifiedList(
                    children: [
                      for (final a in assignments)
                        _AssignmentRow(
                          assignment: a,
                          onEnd: () => _end(context, ref, a),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _end(
    BuildContext context,
    WidgetRef ref,
    VehicleAssignment assignment,
  ) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'إنهاء الإسناد',
      message:
          'سيتم إنهاء إسناد ${assignment.distributorName ?? 'المندوب'} للسيارة ${assignment.vehicleName ?? ''}.',
      confirmLabel: 'إنهاء',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(fleetRepositoryProvider).endAssignment(assignment.id);
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تم إنهاء الإسناد');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _AssignmentRow extends StatelessWidget {
  const _AssignmentRow({required this.assignment, required this.onEnd});

  final VehicleAssignment assignment;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const AppIconTile(icon: Icons.assignment_ind_outlined, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${assignment.vehicleName ?? '—'} · ${assignment.vehiclePlate ?? ''}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${assignment.distributorName ?? '—'} · من ${Fmt.since(assignment.assignedAt)}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ofDanger(context),
            ),
            onPressed: onEnd,
            child: const Text('إنهاء'),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
//  الرحلات
// ==========================================================

class _RoutesTab extends ConsumerWidget {
  const _RoutesTab({required this.onChanged});

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(routesProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(routesProvider);
        await ref.read(routesProvider.future);
      },
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: describeError(e),
          onRetry: () => ref.invalidate(routesProvider),
        ),
        data: (routes) => ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
          children: [
            Row(
              children: [
                const Expanded(
                  child: SectionTitle('الرحلات', icon: Icons.route_outlined),
                ),
                TextButton.icon(
                  onPressed: () => context.push('/live-map'),
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('الخريطة الحية'),
                ),
              ],
            ),
            if (routes.isEmpty)
              const EmptyState(
                message:
                    'لا توجد رحلات حالياً.\nيبدأ المندوب الرحلة من حسابه عند استلام السيارة.',
                icon: Icons.route_outlined,
              )
            else
              UnifiedList(
                children: [
                  for (final r in routes)
                    _RouteRow(
                      route: r,
                      onClose: r.isOpen ? () => _close(context, ref, r) : null,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _close(
    BuildContext context,
    WidgetRef ref,
    DistributionRoute route,
  ) async {
    final odometer = await promptText(
      context,
      title: 'إغلاق الرحلة',
      hint: 'عدّاد النهاية (اختياري)',
      confirmLabel: 'إغلاق الرحلة',
    );
    if (odometer == null) return;
    try {
      await ref
          .read(fleetRepositoryProvider)
          .closeRoute(
            routeId: route.id,
            endOdometer: int.tryParse(odometer.trim()),
          );
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تم إغلاق الرحلة');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({required this.route, this.onClose});

  final DistributionRoute route;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          AppIconTile(
            icon: Icons.route_outlined,
            color: route.isOpen
                ? AppColors.ofSuccess(context)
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
                  route.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (route.distributorName != null) route.distributorName!,
                    if (route.vehicleName != null) route.vehicleName!,
                    'من ${Fmt.since(route.startedAt)}',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.ofTextSecondary(context),
                  ),
                ),
                if (route.startOdometer != null ||
                    route.endOdometer != null ||
                    route.calculatedDistanceKm != null) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (route.startOdometer != null)
                        StatusChip(
                          label: 'بدء: ${route.startOdometer} كم',
                          color: AppColors.ofMuted(context),
                          compact: true,
                        ),
                      if (route.endOdometer != null)
                        StatusChip(
                          label: 'انتهاء: ${route.endOdometer} كم',
                          color: AppColors.ofInfo(context),
                          compact: true,
                        ),
                      if (route.calculatedDistanceKm != null)
                        StatusChip(
                          label: 'المسافة: ${route.calculatedDistanceKm} كم',
                          color: AppColors.ofSuccess(context),
                          icon: Icons.speed_rounded,
                          compact: true,
                        ),
                      StatusChip(
                        label: 'الفواتير: ${route.invoicesCount}',
                        color: AppColors.primary,
                        icon: Icons.receipt_long_outlined,
                        compact: true,
                      ),
                      StatusChip(
                        label: 'المبيعات: ${Fmt.money(route.totalSales)}',
                        color: AppColors.teal,
                        compact: true,
                      ),
                      StatusChip(
                        label: 'المصاريف: ${Fmt.money(route.totalExpenses)}',
                        color: AppColors.coral,
                        compact: true,
                      ),
                    ],
                  ),
                ],
                if (route.startOdometer == null &&
                    route.endOdometer == null &&
                    route.calculatedDistanceKm == null) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      StatusChip(
                        label: 'الفواتير: ${route.invoicesCount}',
                        color: AppColors.primary,
                        icon: Icons.receipt_long_outlined,
                        compact: true,
                      ),
                      StatusChip(
                        label: 'المبيعات: ${Fmt.money(route.totalSales)}',
                        color: AppColors.teal,
                        compact: true,
                      ),
                      StatusChip(
                        label: 'المصاريف: ${Fmt.money(route.totalExpenses)}',
                        color: AppColors.coral,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          StatusChip(
            label: route.status.label,
            color: route.isOpen
                ? AppColors.ofSuccess(context)
                : AppColors.ofMuted(context),
            compact: true,
          ),
          if (route.isOpen)
            IconButton(
              tooltip: 'تتبع الموقع على الخريطة',
              icon: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primary,
              ),
              onPressed: () => context.push('/live-map'),
            ),
          if (onClose != null)
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ofDanger(context),
              ),
              onPressed: onClose,
              child: const Text('إغلاق'),
            ),
        ],
      ),
    );
  }
}

// ==========================================================
//  حوارات مساعدة
// ==========================================================

class _DistributorPicker extends ConsumerStatefulWidget {
  const _DistributorPicker();

  @override
  ConsumerState<_DistributorPicker> createState() => _DistributorPickerState();
}

class _DistributorPickerState extends ConsumerState<_DistributorPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(distributorsProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.ofBorder(context),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'اختر المندوب',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.ofTextPrimary(context),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'ابحث بالاسم...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: async.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(message: describeError(e)),
              data: (items) {
                final term = _query.trim().toLowerCase();
                final list = term.isEmpty
                    ? items
                    : items
                          .where(
                            (p) => p.displayName.toLowerCase().contains(term),
                          )
                          .toList();
                if (list.isEmpty) {
                  return const EmptyState(message: 'لا يوجد مندوبون');
                }
                return ListView.builder(
                  controller: controller,
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i];
                    return ListTile(
                      leading: const AppIconTile(
                        icon: Icons.person_outline,
                        size: 38,
                      ),
                      title: Text(p.displayName),
                      subtitle: Text(p.phone ?? ''),
                      onTap: () => Navigator.of(context).pop(p),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VehicleFormDialog extends StatefulWidget {
  const _VehicleFormDialog();

  @override
  State<_VehicleFormDialog> createState() => _VehicleFormDialogState();
}

class _VehicleFormDialogState extends State<_VehicleFormDialog> {
  final _name = TextEditingController();
  final _plate = TextEditingController();
  final _model = TextEditingController();
  final _capacity = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _plate.dispose();
    _model.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'سيارة جديدة',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم السيارة *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _plate,
              decoration: const InputDecoration(labelText: 'رقم اللوحة *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _model,
              decoration: const InputDecoration(labelText: 'الطراز'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _capacity,
              decoration: const InputDecoration(labelText: 'سعة التحميل'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: TextStyle(color: AppColors.ofTextSecondary(context)),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 18),
          ),
          onPressed: () {
            final name = _name.text.trim();
            final plate = _plate.text.trim();
            if (name.isEmpty || plate.isEmpty) {
              AppFeedback.info(context, 'الاسم ورقم اللوحة مطلوبان');
              return;
            }
            Navigator.of(context).pop(
              Vehicle(
                id: '',
                name: name,
                plateNumber: plate,
                model: _model.text,
                capacityNote: _capacity.text,
                isActive: true,
              ),
            );
          },
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}

// ==========================================================
//  خطوط التوزيع (مثل: الخط الشرقي)
// ==========================================================

class _LinesTab extends ConsumerWidget {
  const _LinesTab({required this.onChanged});

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(distributionLinesProvider);
    final allShops = ref.watch(shopsProvider).valueOrNull ?? const <Shop>[];

    return Scaffold(
      backgroundColor: AppColors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addLine(context, ref),
        icon: const Icon(Icons.add_road_rounded),
        label: const Text('إضافة خط'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(distributionLinesProvider);
          ref.invalidate(shopsProvider);
          await ref.read(distributionLinesProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(distributionLinesProvider),
          ),
          data: (lines) {
            if (lines.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  EmptyState(
                    message: 'لا توجد خطوط توزيع — أضف خطاً مثل "الخط الشرقي"',
                    icon: Icons.route_outlined,
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: lines.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final line = lines[i];
                final lineShopsCount =
                    allShops.where((s) => s.lineId == line.id).length;
                return _LineCard(
                  line: line,
                  shopsCount: lineShopsCount,
                  onToggleActive: () => _toggleActive(context, ref, line),
                  onAssignVehicle: () => _assignVehicle(context, ref, line),
                  onManageShops: () => _manageShops(context, ref, line),
                  onDelete: () => _deleteLine(context, ref, line),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _addLine(BuildContext context, WidgetRef ref) async {
    final ownerId = ref.read(currentProfileProvider)?.id;
    if (ownerId == null) return;

    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة خط توزيع جديد'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'اسم الخط *',
                hintText: 'مثال: الخط الشرقي',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'وصف الخط (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      AppFeedback.info(context, 'اسم الخط مطلوب');
      return;
    }
    try {
      await ref.read(fleetRepositoryProvider).createLine(
            name: name,
            description: descCtrl.text,
            createdBy: ownerId,
          );
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تمت إضافة $name');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    DistributionLine line,
  ) async {
    final next = !line.isActive;
    final ok = await AppFeedback.confirm(
      context,
      title: next ? 'تفعيل ${line.name}' : 'إيقاف ${line.name}',
      message: next
          ? 'سيتم إرسال إشعار فوري لجميع عملاء ${line.name} وسيتمكنون من رؤية مخزون السيارة المسندة.'
          : 'سيتم إيقاف ${line.name} مؤقتاً.',
      confirmLabel: next ? 'تفعيل وإرسال إشعار' : 'إيقاف',
      destructive: !next,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(fleetRepositoryProvider).activateLine(line.id, next);
      onChanged();
      if (context.mounted) {
        AppFeedback.success(
          context,
          next
              ? 'تم تفعيل ${line.name} وإرسال الإشعار للعملاء'
              : 'تم إيقاف ${line.name}',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _assignVehicle(
    BuildContext context,
    WidgetRef ref,
    DistributionLine line,
  ) async {
    final vehicles = await ref.read(activeVehiclesProvider.future);
    if (!context.mounted) return;
    String? selectedVehicleId = line.vehicleId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('إسناد سيارة إلى ${line.name}'),
          content: DropdownButtonFormField<String?>(
            initialValue: selectedVehicleId,
            decoration: const InputDecoration(labelText: 'اختر السيارة'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('بدون سيارة'),
              ),
              for (final v in vehicles)
                DropdownMenuItem<String?>(
                  value: v.id,
                  child: Text('${v.name} · ${v.plateNumber}'),
                ),
            ],
            onChanged: (v) => setLocal(() => selectedVehicleId = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('حفظ الإسناد'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await ref
          .read(fleetRepositoryProvider)
          .assignVehicleToLine(line.id, selectedVehicleId);
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تم تحديث سيارة الخط');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _manageShops(
    BuildContext context,
    WidgetRef ref,
    DistributionLine line,
  ) async {
    final shops = await ref.read(shopsProvider.future);
    if (!context.mounted) return;
    if (shops.isEmpty) {
      AppFeedback.info(context, 'لا توجد محلات مسجلة بعد');
      return;
    }

    final selectedIds =
        shops.where((s) => s.lineId == line.id).map((s) => s.id).toSet();
    String query = '';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? shops
              : shops
                    .where(
                      (s) =>
                          s.name.toLowerCase().contains(q) ||
                          (s.area ?? '').toLowerCase().contains(q),
                    )
                    .toList();

          return AlertDialog(
            title: Text('محلات ${line.name} (${selectedIds.length})'),
            content: SizedBox(
              width: double.maxFinite,
              height: 380,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث عن محل...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setLocal(() => query = v),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final shop = filtered[i];
                        final checked = selectedIds.contains(shop.id);
                        final otherLine =
                            shop.lineId != null && shop.lineId != line.id
                                ? shop.lineName
                                : null;
                        return CheckboxListTile(
                          value: checked,
                          dense: true,
                          title: Text(shop.name),
                          subtitle: otherLine != null
                              ? Text('مرتبط حالياً بـ: $otherLine')
                              : (shop.area != null ? Text(shop.area!) : null),
                          onChanged: (v) {
                            setLocal(() {
                              if (v == true) {
                                selectedIds.add(shop.id);
                              } else {
                                selectedIds.remove(shop.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('حفظ المحلات'),
              ),
            ],
          );
        },
      ),
    );

    if (saved != true || !context.mounted) return;
    try {
      await ref
          .read(fleetRepositoryProvider)
          .setLineShops(line.id, selectedIds.toList());
      onChanged();
      if (context.mounted) {
        AppFeedback.success(
          context,
          'تم حفظ ${selectedIds.length} محل في ${line.name}',
        );
      }
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }

  Future<void> _deleteLine(
    BuildContext context,
    WidgetRef ref,
    DistributionLine line,
  ) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف ${line.name}',
      message: 'هل أنت متأكد من حذف هذا الخط؟',
      confirmLabel: 'حذف',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(fleetRepositoryProvider).deleteLine(line.id);
      onChanged();
      if (context.mounted) AppFeedback.success(context, 'تم حذف الخط');
    } catch (e) {
      if (context.mounted) AppFeedback.fromError(context, e);
    }
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.line,
    required this.shopsCount,
    required this.onToggleActive,
    required this.onAssignVehicle,
    required this.onManageShops,
    required this.onDelete,
  });

  final DistributionLine line;
  final int shopsCount;
  final VoidCallback onToggleActive;
  final VoidCallback onAssignVehicle;
  final VoidCallback onManageShops;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final statusColor = line.isActive
        ? AppColors.ofSuccess(context)
        : AppColors.ofMuted(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconTile(
                icon: Icons.route_rounded,
                color: line.isActive
                    ? AppColors.ofSuccess(context)
                    : AppColors.primary,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      line.hasVehicle
                          ? 'السيارة: ${line.vehicleName ?? '-'} (${line.vehiclePlate ?? '-'})'
                          : 'لم تُسند سيارة للخط بعد',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'المحلات المرتبطة: $shopsCount',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(
                label: line.isActive ? 'مفعل' : 'غير مفعل',
                color: statusColor,
                compact: true,
              ),
            ],
          ),
          if (line.description != null && line.description!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              line.description!,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.ofTextSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onToggleActive,
                  style: FilledButton.styleFrom(
                    backgroundColor: line.isActive
                        ? AppColors.ofWarning(context)
                        : AppColors.ofSuccess(context),
                  ),
                  icon: Icon(
                    line.isActive
                        ? Icons.pause_circle_outline_rounded
                        : Icons.notifications_active_outlined,
                    size: 18,
                  ),
                  label: Text(line.isActive ? 'إيقاف الخط' : 'تفعيل الخط'),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'حذف',
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.ofDanger(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onAssignVehicle,
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: const Text('إسناد سيارة'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onManageShops,
                  icon: const Icon(Icons.storefront_outlined, size: 18),
                  label: Text('محلات الخط ($shopsCount)'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
