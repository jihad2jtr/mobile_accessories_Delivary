import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/router.dart';
import 'core/config/app_env.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_models.dart';
import 'data/services/fcm_service.dart';
import 'state/auth_controller.dart';
import 'state/core_providers.dart';
import 'state/data_providers.dart';
import 'state/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة Firebase وتسجيل معالج الخلفية قبل runApp
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  } catch (e) {
    debugPrint('Firebase.initializeApp error: $e');
  }

  // ملف البيئة (اختياري — يمكن الاعتماد على --dart-define بدلاً منه).
  try {
    await dotenv.load();
  } catch (_) {
    // لا يوجد ملف .env؛ سنعتمد على قيم --dart-define إن توفّرت.
  }

  if (AppEnv.isConfigured) {
    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      publishableKey: AppEnv.supabasePublishableKey,
    );
  }

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const ProviderScope(child: MasarApp()));
}

class MasarApp extends ConsumerStatefulWidget {
  const MasarApp({super.key});

  @override
  ConsumerState<MasarApp> createState() => _MasarAppState();
}

class _MasarAppState extends ConsumerState<MasarApp>
    with WidgetsBindingObserver {
  Future<void> _startupQueue = Future<void>.value();
  Timer? _lastSeenTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startLastSeenHeartbeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _queueStartupAutomation();
    });
  }

  @override
  void dispose() {
    _lastSeenTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startLastSeenHeartbeat() {
    _lastSeenTimer?.cancel();
    _lastSeenTimer = Timer.periodic(const Duration(minutes: 2), (_) {
      if (!mounted || !AppEnv.isConfigured) return;
      if (ref.read(currentProfileProvider) != null) {
        ref.read(authRepositoryProvider).updateLastSeen();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startLastSeenHeartbeat();
      if (AppEnv.isConfigured && ref.read(currentProfileProvider) != null) {
        ref.read(authRepositoryProvider).updateLastSeen();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _lastSeenTimer?.cancel();
    }
  }

  void _queueStartupAutomation() {
    if (!mounted || !AppEnv.isConfigured) return;
    _startupQueue = _startupQueue
        .then((_) => _runStartupAutomation())
        .catchError((Object error, StackTrace stack) {
          debugPrint('Startup automation error: $error');
        });
  }

  Future<void> _runStartupAutomation() async {
    final fcm = ref.read(fcmServiceProvider);
    try {
      await fcm.initialize();
    } catch (e) {
      debugPrint('fcmServiceProvider.initialize error: $e');
    }

    if (!mounted) return;
    final profile = ref.read(currentProfileProvider);
    if (profile == null) return;

    await fcm.syncToken(profile.role.db);
    await ref.read(authRepositoryProvider).updateLastSeen();
    if (!mounted) return;
    fcm.listenToDatabaseAlerts();

    final preloads = <Future<void>>[
      _preload('notifications', () => ref.read(notificationsProvider.future)),
      _preload('unread', () => ref.read(unreadNotificationsProvider.future)),
      _preload('usd_syp_rate', () => ref.read(usdSypRateProvider.future)),
      _preload('default_currency', () => ref.read(defaultCurrencyProvider.future)),
      _preload('syp_rounding', () => ref.read(sypRoundingStepProvider.future)),
      _preload('order_controls', () => ref.read(orderControlsProvider.future)),
      if (profile.isCustomer)
        _preload(
          'customer_context',
          () => ref.read(customerLineContextProvider.future),
        )
      else
        _preload('context', () => ref.read(myContextProvider.future)),
      if (profile.isAdmin)
        _preload('dashboard', () => ref.read(dashboardStatsProvider.future))
      else
        _preload('products', () => ref.read(activeProductsProvider.future)),
    ];
    await Future.wait(preloads);
    if (mounted && ref.read(splashAnimationDoneProvider)) {
      fcm.flushPendingNavigation();
    }
  }

  Future<void> _preload<T>(String label, Future<T> Function() load) async {
    try {
      await load();
    } catch (e) {
      debugPrint('Startup preload $label error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    // بدون إعدادات Supabase لا يمكن تشغيل قاعدة البيانات.
    if (!AppEnv.isConfigured) return const _SetupRequiredApp();

    final profile = ref.watch(currentProfileProvider);
    ref.listen<Profile?>(currentProfileProvider, (previous, next) {
      if (previous?.id != next?.id) _queueStartupAutomation();
    });
    ref.listen<bool>(splashAnimationDoneProvider, (previous, next) {
      if (next && ref.read(currentProfileProvider) != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) ref.read(fcmServiceProvider).flushPendingNavigation();
        });
      }
    });

    if (profile != null) {
      if (profile.isCustomer) {
        ref.listen(customerLineContextProvider, (_, _) {});
      } else {
        ref.listen(myContextProvider, (_, _) {});
      }
      ref.listen(notificationsProvider, (_, _) {});
      ref.listen(unreadNotificationsProvider, (_, _) {});
      ref.listen(defaultCurrencyProvider, (_, _) {});
      ref.listen(sypRoundingStepProvider, (_, _) {});
      ref.listen(orderControlsProvider, (_, _) {});
      if (profile.isAdmin) {
        ref.listen(dashboardStatsProvider, (_, _) {});
      } else {
        ref.listen(activeProductsProvider, (_, _) {});
      }
    }

    return MaterialApp.router(
      title: 'الجملاني',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
    );
  }
}

/// شاشة تُعرض عند غياب إعدادات Supabase في ملف .env.
class _SetupRequiredApp extends StatelessWidget {
  const _SetupRequiredApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.primaryBorder),
                    ),
                    child: const Icon(
                      Icons.settings_suggest_outlined,
                      color: AppColors.primary,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'إعداد مطلوب',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ملف البيئة .env لا يحتوي بيانات مشروع Supabase.\n'
                    'انسخ .env.example إلى .env ثم عبّئ:\n'
                    'SUPABASE_URL و SUPABASE_PUBLISHABLE_KEY',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.8,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
