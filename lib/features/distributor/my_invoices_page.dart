import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../widgets/app_widgets.dart';
import '../invoices/invoice_preview_dialog.dart';
import '../invoices/invoice_widgets.dart';
import '../shell/app_shell.dart';

class MyInvoicesPage extends ConsumerStatefulWidget {
  const MyInvoicesPage({super.key});

  @override
  ConsumerState<MyInvoicesPage> createState() => _MyInvoicesPageState();
}

class _MyInvoicesPageState extends ConsumerState<MyInvoicesPage> {
  InvoiceStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final userId = profile?.id;

    return AppShell(
      title: 'فواتيري',
      body: userId == null
          ? const EmptyState(message: 'غير مسجّل الدخول')
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(myInvoicesProvider(userId));
                await ref.read(myInvoicesProvider(userId).future);
              },
              child: ref
                  .watch(myInvoicesProvider(userId))
                  .when(
                    loading: () => const LoadingView(),
                    error: (e, _) => ErrorView(
                      message: describeError(e),
                      onRetry: () => ref.invalidate(myInvoicesProvider(userId)),
                    ),
                    data: (all) {
                      final invoices = _filter == null
                          ? all
                          : all.where((i) => i.status == _filter).toList();

                      return Column(
                        children: [
                          _FilterBar(
                            value: _filter,
                            onChanged: (v) => setState(() => _filter = v),
                            total: all.length,
                          ),
                          Expanded(
                            child: invoices.isEmpty
                                ? const EmptyState(
                                    message: 'لا توجد فواتير مطابقة',
                                    icon: Icons.receipt_long_outlined,
                                  )
                                : ListView.separated(
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      80,
                                    ),
                                    itemCount: invoices.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 4),
                                    itemBuilder: (context, i) {
                                      final inv = invoices[i];
                                      return InvoiceTile(
                                        invoice: inv,
                                        onPreview: () =>
                                            showInvoicePreviewDialog(
                                          context,
                                          ref,
                                          inv,
                                        ),
                                        onTap: () => context.push(
                                          '/invoice/${inv.id}',
                                        ),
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
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.value,
    required this.onChanged,
    required this.total,
  });

  final InvoiceStatus? value;
  final ValueChanged<InvoiceStatus?> onChanged;
  final int total;

  @override
  Widget build(BuildContext context) {
    final options = <(InvoiceStatus?, String)>[
      (null, 'الكل ($total)'),
      (InvoiceStatus.reviewed, 'تمت المراجعة'),
      (InvoiceStatus.sentToAdmin, 'مُرسلة للإدارة'),
      (InvoiceStatus.draft, 'مسودات'),
      (InvoiceStatus.approved, 'معتمدة'),
      (InvoiceStatus.printed, 'مطبوعة'),
      (InvoiceStatus.cancelled, 'ملغاة'),
    ];

    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final (status, label) = options[i];
          final selected = status == value;
          return ChoiceChip(
            label: Text(label),
            selected: selected,
            onSelected: (_) => onChanged(status),
            selectedColor: AppColors.primarySoft,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.2 : 0.9,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.primaryDark : AppColors.textSecondary,
            ),
          );
        },
      ),
    );
  }
}
