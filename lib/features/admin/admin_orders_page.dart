import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../invoices/invoice_preview_dialog.dart';
import '../invoices/invoice_widgets.dart';
import '../shell/app_shell.dart';

/// فواتير الإدارة: بانتظار المراجعة / الكل.
class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final async = _pendingOnly
        ? ref.watch(pendingInvoicesProvider)
        : ref.watch(allInvoicesProvider);

    return AppShell(
      title: 'الفواتير',
      actions: [
        IconButton(
          tooltip: 'تحديث',
          onPressed: () {
            ref.invalidate(pendingInvoicesProvider);
            ref.invalidate(allInvoicesProvider);
          },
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
              child: Row(
                children: [
                  Expanded(
                    child: _OrderSegmentedTab(
                      label: 'بانتظار المراجعة',
                      selected: _pendingOnly,
                      onTap: () => setState(() => _pendingOnly = true),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _OrderSegmentedTab(
                      label: 'كل الفواتير',
                      selected: !_pendingOnly,
                      onTap: () => setState(() => _pendingOnly = false),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                if (_pendingOnly) {
                  ref.invalidate(pendingInvoicesProvider);
                  await ref.read(pendingInvoicesProvider.future);
                } else {
                  ref.invalidate(allInvoicesProvider);
                  await ref.read(allInvoicesProvider.future);
                }
              },
              child: async.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(
                  message: describeError(e),
                  onRetry: () {
                    ref.invalidate(pendingInvoicesProvider);
                    ref.invalidate(allInvoicesProvider);
                  },
                ),
                data: (invoices) => invoices.isEmpty
                    ? EmptyState(
                        message: _pendingOnly
                            ? 'لا توجد فواتير بانتظار المراجعة'
                            : 'لا توجد فواتير',
                        icon: Icons.receipt_long_outlined,
                      )
                    : ListView.separated(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                        itemCount: invoices.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (context, i) {
                          final inv = invoices[i];
                          return InvoiceTile(
                            invoice: inv,
                            showDistributor: true,
                            onPreview: () => showInvoicePreviewDialog(
                              context,
                              ref,
                              inv,
                            ),
                            onTap: () async {
                              await context.push('/invoice/${inv.id}');
                              ref.invalidate(pendingInvoicesProvider);
                              ref.invalidate(allInvoicesProvider);
                            },
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderSegmentedTab extends StatelessWidget {
  const _OrderSegmentedTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? (AppColors.isDark(context)
                  ? const Color(0xFF33240B)
                  : AppColors.goldSoft)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? AppColors.ofTextPrimary(context)
                : AppColors.ofTextSecondary(context),
          ),
        ),
      ),
    );
  }
}
