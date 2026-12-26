import 'package:flutter_test/flutter_test.dart';
import 'package:universe/app/nav.dart';
import 'package:universe/app/shell.dart';

import '../helpers/harness.dart';

/// Renders every legacy page, empty and with data, on a phone-sized screen.
/// Fails on any exception or layout overflow.
void main() {
  for (final withData in [false, true]) {
    testWidgets('all pages render ${withData ? 'with data' : 'empty'}', (tester) async {
      final s = await testServices();
      if (withData) await seed(s.store);
      await pumpShell(tester, s);
      for (final page in pages.keys) {
        s.nav.go(page);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'page $page');
      }
      // Each game screen too.
      s.nav.go(P.games);
      for (final g in ['ttt', 'memory', 'sudoku', 'word', 'quiz']) {
        s.session.games.start(g);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'game $g');
      }
    });
  }

  testWidgets('home shows legacy content', (tester) async {
    final s = await testServices();
    await seed(s.store);
    await pumpShell(tester, s);
    expect(find.textContaining(', Ali!'), findsOneWidget);
    expect(find.text("Today's classes"), findsOneWidget);
    expect(find.text('Electronics'), findsWidgets);
    expect(find.text('Review circuit diagrams'), findsOneWidget);
    expect(find.text('Electronics midterm'), findsOneWidget);
    expect(find.textContaining('9 days remaining'), findsOneWidget);
    expect(find.textContaining('My Doubts 1'), findsOneWidget);
  });

  testWidgets('bottom nav switches tabs and back returns', (tester) async {
    final s = await testServices();
    await pumpShell(tester, s);
    await tester.tap(find.text('Planner'));
    await tester.pumpAndSettle();
    expect(find.text('Keep classes and deadlines in sight.'), findsOneWidget);
    await tester.tap(find.text('Edit timetable'));
    await tester.pumpAndSettle();
    expect(s.nav.page, P.timetable);
    expect(s.nav.back(), isTrue);
    expect(s.nav.page, P.planner);
  });

  testWidgets('short pages: content at the top, bottom nav at the bottom', (tester) async {
    final s = await testServices();
    await pumpShell(tester, s);
    for (final page in [P.bucket, P.home]) {
      s.nav.go(page);
      await tester.pumpAndSettle();
      final nav = tester.getRect(find.text('Campus').last);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(screen.height - nav.bottom, lessThan(30), reason: '$page: nav label must sit at the screen bottom');
      expect(tester.getRect(find.text('UniVerse').first).top, lessThan(80), reason: '$page: page starts at the top');
    }
  });
}
