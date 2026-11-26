import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:masar/app/router.dart';
import 'package:masar/core/constants/enums.dart';
import 'package:masar/core/theme/app_colors.dart';
import 'package:masar/core/theme/app_theme.dart';
import 'package:masar/core/utils/ui_helpers.dart';
import 'package:masar/data/models/user_models.dart';
import 'package:masar/features/admin/users_page.dart';
import 'package:masar/features/auth/login_page.dart';
import 'package:masar/features/shell/app_shell.dart';
import 'package:masar/state/auth_controller.dart';
import 'package:masar/state/data_providers.dart';
import 'package:masar/widgets/app_widgets.dart';

void main() {
  test('distributor-only routes are blocked for admins', () {
    const admin = Profile(
      id: 'admin-1',
      fullName: 'مدير النظام',
      role: UserRole.admin,
      isActive: true,
    );

    for (final location in ['/invoices', '/stock']) {
      expect(
        resolveAuthRedirect(
          profile: admin,
          isLoading: false,
          location: location,
        ),
        '/dashboard',
      );
    }

    expect(
      resolveAuthRedirect(
        profile: admin,
        isLoading: false,
        location: '/orders',
      ),
      isNull,
    );
  });

  test('distributors retain access to their invoices and stock', () {
    const distributor = Profile(
      id: 'distributor-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
    );

    for (final location in ['/invoices', '/stock']) {
      expect(
        resolveAuthRedirect(
          profile: distributor,
          isLoading: false,
          location: location,
        ),
        isNull,
      );
    }
  });

  testWidgets('يبني الثيم الأساسي ويعرض المحتوى العربي', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: Text('مسار'))),
      ),
    );

    expect(find.text('مسار'), findsOneWidget);
  });

  test('light theme uses the unified surfaces and navigation palette', () {
    final theme = AppTheme.light;

    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.cardTheme.color, AppColors.surface);
    expect(
      theme.cardTheme.shape,
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
        side: BorderSide(color: AppColors.border, width: 1),
      ),
    );

    final appBarShape = theme.appBarTheme.shape as RoundedRectangleBorder;
    expect(theme.appBarTheme.backgroundColor, AppColors.surface);
    expect(
      appBarShape.borderRadius,
      const BorderRadius.vertical(bottom: Radius.circular(AppRadius.md)),
    );
    expect(appBarShape.side.color, AppColors.border);

    expect(theme.drawerTheme.backgroundColor, AppColors.charcoal);
    expect(theme.navigationBarTheme.backgroundColor, AppColors.charcoal);
    expect(
      theme.navigationBarTheme.iconTheme?.resolve({
        WidgetState.selected,
      })?.color,
      AppColors.white,
    );
    expect(
      theme.navigationBarTheme.labelTextStyle?.resolve({
        WidgetState.selected,
      })?.color,
      AppColors.white,
    );
  });

  test('primary actions use the coral-orange gradient', () {
    expect(AppColors.primaryGradient.colors, [
      AppColors.primary,
      AppColors.coral,
    ]);
    expect(
      AppTheme.light.filledButtonTheme.style?.backgroundBuilder,
      isNotNull,
    );
    expect(
      AppTheme.light.filledButtonTheme.style?.textStyle
          ?.resolve({})
          ?.fontWeight,
      FontWeight.w700,
    );
  });

  testWidgets('section cards share a clean icon treatment', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 120,
              height: 140,
              child: SectionGridCard(
                icon: Icons.inventory_2_outlined,
                label: 'المخزون',
                color: AppColors.teal,
                onTap: null,
              ),
            ),
          ),
        ),
      ),
    );

    final icon = tester.widget<Icon>(find.byIcon(Icons.inventory_2_outlined));
    expect(icon.size, 34);
    expect(icon.color, AppColors.teal);

    final card = tester.widget<Container>(find.byType(Container));
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, isNull);
    expect(decoration.border, Border.all(color: AppColors.border, width: 1));
  });

  testWidgets('primary floating action uses the gradient CTA', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppPrimaryFab(
            label: 'إضافة',
            icon: Icons.add,
            onPressed: () {},
          ),
        ),
      ),
    );

    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.gradient, AppColors.primaryGradient);
    expect(decoration.borderRadius, AppRadius.borderMd);
  });

  testWidgets('floating dock keeps safe spacing and rounded slate surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: AppFloatingDock(child: SizedBox.expand()),
          ),
        ),
      ),
    );

    final dock = tester.widget<Container>(
      find.descendant(
        of: find.byType(AppFloatingDock),
        matching: find.byType(Container),
      ),
    );
    final decoration = dock.decoration! as BoxDecoration;
    expect(dock.constraints?.maxHeight, 72);
    expect(decoration.color, AppColors.charcoal);
    expect(decoration.borderRadius, AppRadius.borderXl);
    expect(decoration.boxShadow, AppShadows.floatingBar);

    final dockFinder = find.descendant(
      of: find.byType(AppFloatingDock),
      matching: find.byType(Container),
    );
    final dockRect = tester.getRect(dockFinder);
    final scaffoldRect = tester.getRect(find.byType(Scaffold));
    expect(dockRect.left, scaffoldRect.left + 12);
    expect(dockRect.right, scaffoldRect.right - 12);
    expect(dockRect.bottom, scaffoldRect.bottom - 10);
  });

  testWidgets('adaptive color helpers follow the active brightness', (
    tester,
  ) async {
    final lightKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(key: lightKey, builder: (_) => const SizedBox.shrink()),
      ),
    );

    final lightContext = lightKey.currentContext!;
    expect(AppColors.ofSurface(lightContext), AppColors.surface);
    expect(AppColors.ofTextPrimary(lightContext), AppColors.textPrimary);
    expect(AppColors.ofSuccess(lightContext), AppColors.success);
    expect(AppColors.ofPrimarySoft(lightContext), AppColors.primarySoft);

    final darkKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.dark,
        home: Builder(key: darkKey, builder: (_) => const SizedBox.shrink()),
      ),
    );
    await tester.pumpAndSettle();

    final darkContext = darkKey.currentContext!;
    expect(AppColors.ofSurface(darkContext), AppColors.darkSurface);
    expect(AppColors.ofBorder(darkContext), AppColors.darkBorder);
    expect(AppColors.ofTextPrimary(darkContext), AppColors.darkTextPrimary);
    expect(AppColors.ofTextSecondary(darkContext), AppColors.darkTextSecondary);
    expect(AppColors.ofSuccess(darkContext), AppColors.darkSuccess);
    expect(AppColors.ofWarning(darkContext), AppColors.darkWarning);
    expect(AppColors.ofDanger(darkContext), AppColors.darkDanger);
    expect(AppColors.ofInfo(darkContext), AppColors.darkInfo);
    expect(AppColors.ofPrimarySoft(darkContext), AppColors.primarySoftDark);
    expect(AppColors.ofPrimaryText(darkContext), AppColors.primaryLight);
  });

  testWidgets('shared card and gauge adapt to the dark theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: AppCard(
            child: StatGauge(
              value: 0.75,
              displayValue: '75%',
              label: 'الإنجاز',
            ),
          ),
        ),
      ),
    );

    final cardContainer = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    final decoration = cardContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.darkSurface);
    expect(decoration.border, Border.all(color: AppColors.darkBorder));

    final valueText = tester.widget<Text>(find.text('75%'));
    expect(valueText.style?.color, AppColors.darkTextPrimary);
    final labelText = tester.widget<Text>(find.text('الإنجاز'));
    expect(labelText.style?.color, AppColors.darkTextSecondary);

    final gaugePaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(StatGauge),
        matching: find.byType(CustomPaint),
      ),
    );
    final painter = gaugePaint.painter as dynamic;
    expect(painter.trackColor, AppColors.darkBorder);
  });

  testWidgets('confirmation dialog uses dark adaptive colors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => AppFeedback.confirm(
                  context,
                  title: 'تسجيل الخروج',
                  message: 'هل تريد تسجيل الخروج الآن؟',
                  confirmLabel: 'تأكيد',
                ),
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();

    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, AppColors.darkSurface);
    final shape = dialog.shape! as RoundedRectangleBorder;
    expect(shape.side.color, AppColors.darkBorder);

    final title = tester.widget<Text>(find.text('تسجيل الخروج'));
    expect(title.style?.color, AppColors.darkTextPrimary);
    final message = tester.widget<Text>(
      find.text('هل تريد تسجيل الخروج الآن؟'),
    );
    expect(message.style?.color, AppColors.darkTextSecondary);
  });

  testWidgets('sidebar shows a flat list without section headers', (
    tester,
  ) async {
    const admin = Profile(
      id: 'admin-1',
      fullName: 'مدير النظام',
      role: UserRole.admin,
      isActive: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileProvider.overrideWithValue(admin),
          myContextProvider.overrideWith((ref) async => const MyContext()),
          unreadNotificationsProvider.overrideWith((ref) async => 0),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: AppDropdownMenuCard(currentLocation: '/dashboard'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('العمليات والمبيعات'), findsNothing);
    expect(find.text('الأدوات والإعدادات'), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('إعدادات الطابعة'), findsOneWidget);
    expect(find.text('الملف الشخصي'), findsOneWidget);
  });

  testWidgets('users page text adapts to the dark theme', (tester) async {
    const profile = Profile(
      id: 'user-1',
      fullName: 'أحمد المندوب',
      role: UserRole.distributor,
      isActive: true,
      phone: '0912345678',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usersProvider.overrideWith((ref) async => [profile]),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: UsersPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final name = tester.widget<Text>(find.text('أحمد المندوب'));
    expect(name.style?.color, AppColors.darkTextPrimary);

    final details = tester.widget<Text>(
      find.text('مندوب · 0912345678 · منذ -'),
    );
    expect(details.style?.color, AppColors.darkMuted);
  });

  testWidgets('login page uses shared themed card and primary button', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: LoginPage(),
          ),
        ),
      ),
    );

    expect(find.byType(AppCard), findsOneWidget);
    final cardContainer = tester.widget<AnimatedContainer>(
      find
          .descendant(
            of: find.byType(AppCard),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final cardDecoration = cardContainer.decoration! as BoxDecoration;
    expect(cardDecoration.color, AppColors.surface);
    expect(cardDecoration.borderRadius, AppRadius.borderMd);
    expect(
      cardDecoration.border,
      Border.all(color: AppColors.border, width: 1),
    );

    final button = tester.widget<AppButton>(find.byType(AppButton));
    expect(button.label, 'تسجيل الدخول');
    expect(button.isFullWidth, isTrue);

    final buttonContainer = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(AppButton),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final buttonDecoration = buttonContainer.decoration! as BoxDecoration;
    expect(buttonDecoration.gradient, AppColors.primaryGradient);
    expect(buttonDecoration.borderRadius, AppRadius.borderMd);
  });
}
