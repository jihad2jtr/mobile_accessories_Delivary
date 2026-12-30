import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/app_error.dart';
import '../data/models/user_models.dart';
import '../data/repositories/auth_repository.dart';
import '../data/services/offline_invoice_service.dart';
import '../features/customer/state/customer_cart_provider.dart';
import 'core_providers.dart';
import 'data_providers.dart';
import 'tracking_controller.dart';

/// حالة المصادقة والملف الشخصي الحالي.
///
/// `null` تعني غير مسجّل الدخول.
class AuthController extends AsyncNotifier<Profile?> {
  StreamSubscription? _sub;
  bool _disposed = false;

  @override
  Future<Profile?> build() async {
    final AuthRepository repo = ref.watch(authRepositoryProvider);

    _sub?.cancel();
    _sub = repo.authStateChanges.listen((_) => _reload());
    ref.onDispose(() {
      _disposed = true;
      _sub?.cancel();
    });

    if (!repo.isSignedIn) return null;
    return _fetchProfileWithOfflineFallback(repo);
  }

  Future<Profile?> _fetchProfileWithOfflineFallback(AuthRepository repo) async {
    const cache = OfflineInvoiceService();
    try {
      final profile = await repo.fetchProfile();
      if (profile != null) {
        await cache.cacheProfile(profile);
      }
      return profile;
    } catch (e) {
      if (isNetworkError(e)) {
        final cached = await cache.loadCachedProfile();
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<void> _cleanupLocalSession({bool clearRemoteToken = false}) async {
    try {
      ref.read(trackingControllerProvider.notifier).stop();
    } catch (_) {}
    try {
      await ref
          .read(fcmServiceProvider)
          .cleanupOnSignOut(clearRemoteToken: clearRemoteToken);
    } catch (_) {}
    try {
      ref.read(customerCartProvider.notifier).clear();
      ref.read(recentSubmittedRequestProvider.notifier).clear();
    } catch (_) {}
    try {
      await const OfflineInvoiceService().clearCachedSession();
    } catch (_) {}
    invalidateSessionDataProviders(ref);
  }

  Future<void> _reload() async {
    if (_disposed) return;
    final repo = ref.read(authRepositoryProvider);
    if (!repo.isSignedIn) {
      await _cleanupLocalSession(clearRemoteToken: false);
      if (!_disposed) state = const AsyncData(null);
      return;
    }
    final profile = await AsyncValue.guard(
      () => _fetchProfileWithOfflineFallback(repo),
    );
    if (!_disposed) state = profile;
  }

  bool get isSignedIn => ref.read(authRepositoryProvider).isSignedIn;

  String? get userId => ref.read(authRepositoryProvider).currentUserId;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    final repo = ref.read(authRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repo.signIn(email: email, password: password);
      return _fetchProfileWithOfflineFallback(repo);
    });
  }

  /// يعيد true إن أُنشئت جلسة فوراً، وfalse إذا كان الحساب بحاجة لتأكيد البريد.
  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    state = const AsyncLoading();
    final repo = ref.read(authRepositoryProvider);
    try {
      final res = await repo.signUp(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
      );
      final hasSession = res.session != null;
      state = AsyncData(hasSession ? await repo.fetchProfile() : null);
      return hasSession;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  Future<void> signOut() async {
    final repo = ref.read(authRepositoryProvider);
    await _cleanupLocalSession(clearRemoteToken: true);
    await repo.signOut();
    if (!_disposed) state = const AsyncData(null);
  }

  Future<void> refreshProfile() async {
    final repo = ref.read(authRepositoryProvider);
    if (!repo.isSignedIn) return;
    state = await AsyncValue.guard(() => _fetchProfileWithOfflineFallback(repo));
  }

  Future<void> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    final profile = await repo.updateMyProfile(fullName: fullName, phone: phone);
    if (!_disposed) state = AsyncData(profile);
  }

  Future<void> sendPasswordReset(String email) =>
      ref.read(authRepositoryProvider).sendPasswordReset(email);
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, Profile?>(AuthController.new);

/// الملف الشخصي الحالي (اختصار) — `null` إن لم يكن مسجّلاً.
final currentProfileProvider = Provider<Profile?>(
  (ref) => ref.watch(authControllerProvider).valueOrNull,
);
