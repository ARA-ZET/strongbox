import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/theme/app_theme.dart';
import 'package:strong_box/core/theme/responsive.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<TextTheme> textThemeAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late TextTheme seen;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => ResponsiveTheme(child: child!),
      home: Builder(builder: (context) {
        seen = Theme.of(context).textTheme;
        return const SizedBox();
      }),
    ));
    return seen;
  }

  testWidgets('phones get the compact type scale', (tester) async {
    final tt = await textThemeAt(tester, 390);
    expect(tt.displaySmall!.fontSize, 24);
    expect(tt.headlineSmall!.fontSize, 18);
    expect(tt.bodyMedium!.fontSize, 14);
  });

  testWidgets('tablets and desktops keep the full scale', (tester) async {
    final tt = await textThemeAt(tester, 1200);
    expect(tt.displaySmall!.fontSize, 28);
    expect(tt.headlineSmall!.fontSize, 22);
  });

  test('every text style is set, so none falls back to Material defaults',
      () {
    for (final theme in [AppTheme.light, AppTheme.compact]) {
      final tt = theme.textTheme;
      final styles = [
        tt.displayLarge, tt.displayMedium, tt.displaySmall,
        tt.headlineLarge, tt.headlineMedium, tt.headlineSmall,
        tt.titleLarge, tt.titleMedium, tt.titleSmall,
        tt.bodyLarge, tt.bodyMedium, tt.bodySmall,
        tt.labelLarge, tt.labelMedium, tt.labelSmall,
      ];
      for (final style in styles) {
        expect(style!.fontFamily, startsWith('Inter'));
        // Material's defaults add 0.25–0.5px tracking; Inter needs none.
        expect(style.letterSpacing, lessThanOrEqualTo(0.3));
      }
      expect(tt.displayMedium!.fontSize, lessThan(40));
    }
  });
}
