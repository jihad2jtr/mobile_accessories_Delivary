import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/app_error.dart';
import '../data/services/offline_invoice_service.dart';
import 'auth_controller.dart';
import 'core_providers.dart';
import 'data_providers.dart';

final offlineInvoiceServiceProvider = Provider<OfflineInvoiceService>(
  (_) => const OfflineInvoiceService(),
);

/// إدارة المسودات المحلية المحفوظة أثناء انقطاع الإنترنت ورفعها لاحقاً.
final offlineDraftsProvider =
    StateNotifierProvider<OfflineDraftsNotifier, List<OfflineInvoiceDraft>>(
  (ref) {
    final userId = ref.watch(currentProfileProvider)?.id;
    return OfflineDraftsNotifier(ref, userId);
  },
);

class OfflineDraftsNotifier extends StateNotifier<List<OfflineInvoiceDraft>> {
  OfflineDraftsNotifier(this._ref, this._userId) : super(const []) {
    if (_userId != null) {
      _loadFuture = _load();
    }
  }

  final Ref _ref;
  final String? _userId;
  Future<void>? _loadFuture;
  bool _isSyncing = false;

  OfflineInvoiceService get _service => _ref.read(offlineInvoiceServiceProvider);

  Future<void> ensureLoaded() async {
    if (_loadFuture != null) {
      await _loadFuture;
    }
  }

  Future<void> _load() async {
    if (_userId == null) return;
    final loaded = await _service.loadDrafts(_userId);
    if (!mounted) return;
    if (state.isEmpty) {
      state = loaded;
    } else {
      final existingIds = state.map((d) => d.localId).toSet();
      final merged = [
        ...state,
        ...loaded.where((d) => !existingIds.contains(d.localId)),
      ];
      state = merged;
    }
  }

  Future<void> addDraft(OfflineInvoiceDraft draft) async {
    if (_userId == null) return;
    await ensureLoaded();
    final next = [draft, ...state.where((d) => d.localId != draft.localId)];
    state = next;
    await _service.saveDrafts(_userId, next);
  }

  Future<void> removeDraft(String localId) async {
    if (_userId == null) return;
    await ensureLoaded();
    final next = state.where((d) => d.localId != localId).toList();
    state = next;
    await _service.saveDrafts(_userId, next);
  }

  Future<void> _setDraftError(String localId, String? error) async {
    if (_userId == null) return;
    await ensureLoaded();
    final next = state
        .map(
          (d) => d.localId == localId
              ? d.copyWith(lastError: error, clearError: error == null)
              : d,
        )
        .toList();
    state = next;
    await _service.saveDrafts(_userId, next);
  }

  /// رفع مسودة واحدة إلى السيرفر. يعيد `true` عند النجاح.
  Future<bool> syncOne(String localId) async {
    if (_userId == null || _isSyncing) return false;
    await ensureLoaded();
    final idx = state.indexWhere((d) => d.localId == localId);
    if (idx == -1) return false;

    _isSyncing = true;
    try {
      return await _uploadDraft(state[idx]);
    } finally {
      _isSyncing = false;
    }
  }

  /// رفع جميع المسودات المعلقة بالترتيب.
  Future<({int synced, int failed})> syncAll() async {
    if (_userId == null || _isSyncing) {
      return (synced: 0, failed: 0);
    }
    await ensureLoaded();
    if (state.isEmpty) {
      return (synced: 0, failed: 0);
    }

    _isSyncing = true;
    var synced = 0;
    var failed = 0;
    try {
      final snapshot = List<OfflineInvoiceDraft>.from(state);
      for (final draft in snapshot) {
        final ok = await _uploadDraft(draft);
        if (ok) {
          synced++;
        } else {
          failed++;
          // إذا كان السبب انقطاع الإنترنت، نتوقف عن محاولة البقية
          final updated = state.where((d) => d.localId == draft.localId).firstOrNull;
          if (updated?.lastError == 'لا يوجد نت، حاول مرة أخرى') {
            break;
          }
        }
      }
      return (synced: synced, failed: failed);
    } finally {
      _isSyncing = false;
    }
  }

  Future<bool> _uploadDraft(OfflineInvoiceDraft draft) async {
    final sales = _ref.read(salesRepositoryProvider);
    try {
      final apiItems = draft.items
          .map(
            (item) => {
              'product_id': item['product_id'],
              'quantity': item['quantity'],
              'unit_price': item['unit_price'],
            },
          )
          .toList();

      final invoiceId = await sales.saveInvoice(
        shopId: draft.shopId,
        routeId: draft.routeId,
        discount: draft.discount,
        paymentStatus: draft.paymentStatus,
        paidAmount: draft.paidAmount,
        notes: draft.notes,
        items: apiItems,
      );

      if (draft.thenApprove) {
        await sales.approveInvoice(invoiceId);
      }

      await removeDraft(draft.localId);
      if (_userId != null) {
        _ref.invalidate(myInvoicesProvider(_userId));
      }
      _ref.invalidate(myContextProvider);
      return true;
    } catch (e) {
      await _setDraftError(draft.localId, describeError(e));
      return false;
    }
  }
}
