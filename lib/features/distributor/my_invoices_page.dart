import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/errors/app_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/services/offline_invoice_service.dart';
import '../../state/auth_controller.dart';
import '../../state/data_providers.dart';
import '../../state/offline_invoice_provider.dart';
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
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncDrafts(silent: true));
  }

  Future<void> _syncDrafts({bool silent = false}) async {
    if (_syncing) return;
    final notifier = ref.read(offlineDraftsProvider.notifier);
    await notifier.ensureLoaded();
    if (!mounted) return;
    final drafts = ref.read(offlineDraftsProvider);
    if (drafts.isEmpty) return;

    setState(() => _syncing = true);
    try {
      final res = await notifier.syncAll();
      if (!mounted) return;
      if (!silent) {
        if (res.synced > 0 && res.failed == 0) {
          AppFeedback.success(context, 'تم رفع ${res.synced} فاتورة بنجاح');
        } else if (res.synced > 0 && res.failed > 0) {
          AppFeedback.info(
            context,
            'تم رفع ${res.synced} وتعذّر رفع ${res.failed} مسودة',
          );
        } else if (res.failed > 0) {
          AppFeedback.error(context, 'تعذّر رفع المسودات، تحقق من الإنترنت');
        }
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _syncSingleDraft(String localId) async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final ok =
          await ref.read(offlineDraftsProvider.notifier).syncOne(localId);
      if (!mounted) return;
      if (ok) {
        AppFeedback.success(context, 'تم رفع الفاتورة بنجاح');
      } else {
        final failed = ref
            .read(offlineDraftsProvider)
            .where((d) => d.localId == localId)
            .firstOrNull;
        AppFeedback.error(
          context,
          failed?.lastError ?? 'تعذّر رفع الفاتورة',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _deleteDraft(OfflineInvoiceDraft draft) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'حذف المسودة المحلية',
      message: 'هل تريد حذف مسودة "${draft.shopName}"؟ لن يمكن استرجاعها.',
      confirmLabel: 'حذف',
      cancelLabel: 'إلغاء',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(offlineDraftsProvider.notifier).removeDraft(draft.localId);
    if (mounted) {
      AppFeedback.info(context, 'تم حذف المسودة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    final userId = profile?.id;
    final offlineDrafts = ref.watch(offlineDraftsProvider);

    return AppShell(
      title: 'فواتيري',
      body: userId == null
          ? const EmptyState(message: 'غير مسجّل الدخول')
          : RefreshIndicator(
              onRefresh: () async {
                await _syncDrafts(silent: false);
                ref.invalidate(myInvoicesProvider(userId));
                await ref.read(myInvoicesProvider(userId).future);
              },
              child: ref
                  .watch(myInvoicesProvider(userId))
                  .when(
                    loading: () => const LoadingView(),
                    error: (e, _) => offlineDrafts.isNotEmpty
                        ? ListView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                            children: [
                              _OfflineDraftsSection(
                                drafts: offlineDrafts,
                                syncing: _syncing,
                                onSyncAll: () => _syncDrafts(silent: false),
                                onSyncOne: _syncSingleDraft,
                                onDelete: _deleteDraft,
                              ),
                              const SizedBox(height: 16),
                              ErrorView(
                                message: describeError(e),
                                onRetry: () =>
                                    ref.invalidate(myInvoicesProvider(userId)),
                              ),
                            ],
                          )
                        : ErrorView(
                            message: describeError(e),
                            onRetry: () =>
                                ref.invalidate(myInvoicesProvider(userId)),
                          ),
                    data: (all) {
                      final invoices = _filter == null
                          ? all
                          : all.where((i) => i.status == _filter).toList();

                      return Column(
                        children: [
                          if (offlineDrafts.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                              child: _OfflineDraftsSection(
                                drafts: offlineDrafts,
                                syncing: _syncing,
                                onSyncAll: () => _syncDrafts(silent: false),
                                onSyncOne: _syncSingleDraft,
                                onDelete: _deleteDraft,
                              ),
                            ),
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

class _OfflineDraftsSection extends StatelessWidget {
  const _OfflineDraftsSection({
    required this.drafts,
    required this.syncing,
    required this.onSyncAll,
    required this.onSyncOne,
    required this.onDelete,
  });

  final List<OfflineInvoiceDraft> drafts;
  final bool syncing;
  final VoidCallback onSyncAll;
  final ValueChanged<String> onSyncOne;
  final ValueChanged<OfflineInvoiceDraft> onDelete;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.primarySoftDark : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.primaryBorderDark : AppColors.primaryBorder,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 18,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'مسودات بانتظار الرفع (${drafts.length})',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ofTextPrimary(context),
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: syncing ? null : onSyncAll,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: syncing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_outlined, size: 16),
                label: const Text('رفع الكل', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < drafts.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            _OfflineDraftTile(
              draft: drafts[i],
              syncing: syncing,
              onSync: () => onSyncOne(drafts[i].localId),
              onDelete: () => onDelete(drafts[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _OfflineDraftTile extends StatelessWidget {
  const _OfflineDraftTile({
    required this.draft,
    required this.syncing,
    required this.onSync,
    required this.onDelete,
  });

  final OfflineInvoiceDraft draft;
  final bool syncing;
  final VoidCallback onSync;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.ofSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ofBorder(context), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      draft.shopName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ofTextPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${draft.totalUnits} قطعة · ${Fmt.moneyWithCurrency(draft.total)} · ${Fmt.since(draft.createdAt)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.ofTextSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: syncing ? null : onSync,
                icon: const Icon(Icons.upload_rounded, size: 16),
                label: const Text('رفع', style: TextStyle(fontSize: 12)),
              ),
              IconButton(
                tooltip: 'حذف المسودة',
                onPressed: syncing ? null : onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppColors.ofDanger(context),
                ),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          if (draft.lastError != null && draft.lastError!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              draft.lastError!,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.ofDanger(context),
              ),
            ),
          ],
        ],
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
          return AppFilterChip(
            label: label,
            selected: selected,
            onSelected: (_) => onChanged(status),
          );
        },
      ),
    );
  }
}
