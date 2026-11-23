import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/user_models.dart';
import '../data/repositories/auth_repository.dart';
import 'core_providers.dart';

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
    return repo.fetchProfile();
  }

  Future<void> _reload() async {
    if (_disposed) return;
    final repo = ref.read(authRepositoryProvider);
    if (!repo.isSignedIn) {
      state = const AsyncData(null);
      return;
    }
    final profile = await AsyncValue.guard(() => repo.fetchProfile());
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
      return repo.fetchProfile();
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
    await repo.signOut();
    state = const AsyncData(null);
  }

  Future<void> refreshProfile() async {
    final repo = ref.read(authRepositoryProvider);
    if (!repo.isSignedIn) return;
    state = await AsyncValue.guard(() => repo.fetchProfile());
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
