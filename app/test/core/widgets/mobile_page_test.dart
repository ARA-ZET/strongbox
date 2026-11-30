import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/theme/app_theme.dart';
import 'package:strong_box/core/widgets/app_navigation_bar.dart';
import 'package:strong_box/core/widgets/grouped_list.dart';
import 'package:strong_box/core/widgets/mobile_page.dart';
import 'package:strong_box/core/widgets/segmented_tabs.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Opacity barTitle(WidgetTester tester, String text) => tester.widget<Opacity>(
      find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first);

  group('MobilePage', () {
    testWidgets('a large title tucks into the bar as the page scrolls',
        (tester) async {
      await phone(tester);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.compact,
        home: MobilePage(
          title: 'Hello, Thandi',
          collapsedTitle: 'Home',
          largeTitle: true,
          child: Container(height: 3000, color: Colors.white),
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(barTitle(tester, 'Home').opacity, 0);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull); // no overflow when collapsed
      expect(barTitle(tester, 'Home').opacity, 1);
    });

    testWidgets('back pops, or goes to the fallback with nothing to pop',
        (tester) async {
      await phone(tester);
      final router = GoRouter(
        initialLocation: '/detail',
        routes: [
          GoRoute(
            path: '/list',
            builder: (context, state) => const Scaffold(body: Text('List')),
          ),
          GoRoute(
            path: '/detail',
            builder: (context, state) => const MobilePage(
              title: 'Detail',
              leading: PageLeading.back,
              fallbackRoute: '/list',
              child: Text('Body'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
          MaterialApp.router(theme: AppTheme.compact, routerConfig: router));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('List'), findsOneWidget);

      router.push('/detail');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('List'), findsOneWidget);
      expect(find.text('Body'), findsNothing);
    });

    testWidgets('a flow shows close and runs onLeading', (tester) async {
      await phone(tester);
      var closed = 0;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.compact,
        home: MobilePage(
          title: 'Get items back',
          leading: PageLeading.close,
          onLeading: () => closed++,
          bottomBar: const PageBottomBar(child: Text('Continue')),
          child: const Text('Step 1'),
        ),
      ));
      await tester.tap(find.byTooltip('Close'));
      expect(closed, 1);
      expect(find.text('Continue'), findsOneWidget);
    });
  });

  testWidgets('SegmentedTabs reports a new segment, not the current one',
      (tester) async {
    final picked = <bool>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedTabs<bool>(
          segments: const [(false, 'Active (2)'), (true, 'Past (1)')],
          selected: false,
          onChanged: picked.add,
        ),
      ),
    ));
    await tester.tap(find.text('Active (2)'));
    await tester.tap(find.text('Past (1)'));
    expect(picked, [true]);
  });

  testWidgets('AppNavigationBar fills the selected icon', (tester) async {
    int? tapped;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.compact,
      home: Scaffold(
        bottomNavigationBar: AppNavigationBar(
          selectedIndex: 0,
          onSelected: (index) => tapped = index,
          destinations: const [
            AppNavDestination(
                label: 'Home',
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded),
            AppNavDestination(
                label: 'Orders',
                icon: Icons.local_shipping_outlined,
                selectedIcon: Icons.local_shipping),
          ],
        ),
      ),
    ));
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.byIcon(Icons.local_shipping_outlined), findsOneWidget);
    await tester.tap(find.text('Orders'));
    expect(tapped, 1);
  });

  testWidgets('GroupedTile: chevron when it opens something, not for '
      'destructive rows', (tester) async {
    var signedOut = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: GroupedSection(
          title: 'Account',
          children: [
            GroupedTile(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                onTap: () {}),
            GroupedTile(
                icon: Icons.logout,
                title: 'Sign out',
                destructive: true,
                onTap: () => signedOut = true),
          ],
        ),
      ),
    ));
    expect(find.text('ACCOUNT'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    expect(signedOut, isTrue);
  });
}
