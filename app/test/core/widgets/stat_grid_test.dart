import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/widgets/stat_grid.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child,
      {double width = 360}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ));
  }

  Widget card(String key, int lines) => Container(
        key: ValueKey(key),
        color: Colors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < lines; i++) const Text('line')],
        ),
      );

  testWidgets('cards in a row share the tallest card\'s height',
      (tester) async {
    await pump(tester, StatGrid(children: [card('a', 1), card('b', 4)]));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(const ValueKey('a'))).height,
        tester.getSize(find.byKey(const ValueKey('b'))).height);
  });

  testWidgets('wraps into rows of [columns]; a short last row keeps widths',
      (tester) async {
    await pump(
        tester,
        StatGrid(spacing: 10, children: [
          card('a', 1),
          card('b', 1),
          card('c', 1),
        ]));
    final a = tester.getRect(find.byKey(const ValueKey('a')));
    final b = tester.getRect(find.byKey(const ValueKey('b')));
    final c = tester.getRect(find.byKey(const ValueKey('c')));
    expect(a.top, b.top);
    expect(c.top, greaterThan(a.bottom));
    expect(c.width, a.width);
    expect(b.left - a.right, 10);
  });

  testWidgets('tall content grows the card instead of overflowing',
      (tester) async {
    // A fixed aspect ratio grid clips this on a narrow phone.
    await pump(tester, StatGrid(children: [card('a', 12), card('b', 1)]),
        width: 320);
    expect(tester.takeException(), isNull);
  });
}
