import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:masar/core/theme/app_theme.dart';

void main() {
  testWidgets('يبني الثيم الأساسي ويعرض المحتوى العربي', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: Text('مسار'))),
      ),
    );

    expect(find.text('مسار'), findsOneWidget);
  });
}
