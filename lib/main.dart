import 'package:firebase_core/firebase_core.dart';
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
import 'state/auth_controller.dart';
import 'state/core_providers.dart';
import 'state/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تهيئة Firebase
  try {
    await Firebase.initializeApp();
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

class _MasarAppState extends ConsumerState<MasarApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref.read(fcmServiceProvider).initialize();
      } catch (e) {
        debugPrint('fcmServiceProvider.initialize error: $e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // بدون إعدادات Supabase لا يمكن تشغيل قاعدة البيانات.
    if (!AppEnv.isConfigured) return const _SetupRequiredApp();

    ref.listen<Profile?>(currentProfileProvider, (_, profile) {
      if (profile != null) {
        try {
          final fcm = ref.read(fcmServiceProvider);
          fcm.syncToken(profile.role.db);
          fcm.listenToDatabaseAlerts();
        } catch (e) {
          debugPrint('fcmServiceProvider sync/listen error: $e');
        }
      }
    });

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
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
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
