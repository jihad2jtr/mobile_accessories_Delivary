import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/catalog_models.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';

/// سجل حركات المخزون (الإدارة).
class StockMovementsPage extends ConsumerWidget {
  const StockMovementsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(stockMovementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('حركات المخزون'),
        actions: [
          IconButton(
            tooltip: 'تحديث',
            onPressed: () => ref.invalidate(stockMovementsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(stockMovementsProvider);
          await ref.read(stockMovementsProvider.future);
        },
        child: async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(
            message: describeError(e),
            onRetry: () => ref.invalidate(stockMovementsProvider),
          ),
          data: (movements) => movements.isEmpty
              ? const EmptyState(
                  message: 'لا توجد حركات مخزون',
                  icon: Icons.swap_vert_outlined,
                )
              : ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    UnifiedList(
                      children: [
                        for (final m in movements) _MovementRow(movement: m),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement});

  final StockMovement movement;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.movementColor(
      movement.movementType.db,
      movement.quantity,
    );
    final sign = movement.quantity > 0 ? '+' : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          AppIconTile(
            icon: movement.isInbound
                ? Icons.arrow_downward
                : Icons.arrow_upward,
            color: color,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  movement.productName ?? 'صنف',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    movement.movementType.label,
                    Fmt.since(movement.createdAt),
                    if ((movement.note ?? '').isNotEmpty) movement.note!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${movement.quantity}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (movement.centralStockAfter != null)
                Text(
                  'المخزن: ${movement.centralStockAfter}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                )
              else if (movement.vehicleStockAfter != null)
                Text(
                  'السيارة: ${movement.vehicleStockAfter}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.muted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
