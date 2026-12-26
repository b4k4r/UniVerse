import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:universe/app/nav.dart';
import 'package:universe/core/widgets/dialogs.dart';
import 'package:universe/data/models/models.dart';

import '../helpers/harness.dart';

void main() {
  testWidgets('add a task through the editor', (tester) async {
    final s = await testServices();
    await pumpShell(tester, s);
    s.nav.go(P.tasks);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add work'));
    await tester.pumpAndSettle();
    expect(find.text('Add task'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Lab report');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(s.store.tasks.single.title, 'Lab report');
    expect(s.store.tasks.single.type, 'Assignment');
    expect(find.text('Lab report'), findsOneWidget);
    expect(toastMessage.value, 'Saved');
    await tester.pump(const Duration(seconds: 3)); // let the toast timer finish
  });

  testWidgets('required field shows legacy message and keeps dialog open', (tester) async {
    final s = await testServices();
    await pumpShell(tester, s);
    s.nav.go(P.subjects);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add subject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(toastMessage.value, 'Please complete Subject name');
    expect(find.text('Add subject'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the toast timer finish
  });

  testWidgets('marks validation', (tester) async {
    final s = await testServices();
    await seed(s.store);
    await pumpShell(tester, s);
    s.nav.go(P.marks);
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Add marks'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Quiz 2');
    await tester.enterText(fields.at(1), '25');
    await tester.enterText(fields.at(2), '20');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(toastMessage.value, 'Choose a subject and enter valid marks.');
    await tester.pump(const Duration(seconds: 3)); // let the toast timer finish
  });

  testWidgets('toggle and delete a task', (tester) async {
    final s = await testServices();
    await s.store.save(T.tasks, {'title': 'Read chapter', 'type': 'Quiz', 'done': false});
    await pumpShell(tester, s);
    s.nav.go(P.tasks);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Toggle completion'));
    await tester.pumpAndSettle();
    expect(s.store.tasks.single.done, isTrue);
    expect(toastMessage.value, 'Marked complete');
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this item?'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(s.store.tasks, isEmpty);
    expect(toastMessage.value, 'Deleted');
    await tester.pump(const Duration(seconds: 3)); // let the toast timer finish
  });

  testWidgets('calculator evaluates like the web app', (tester) async {
    final s = await testServices();
    await pumpShell(tester, s);
    s.nav.go(P.calculator);
    await tester.pumpAndSettle();
    for (final k in ['7', '×', '8', '=']) {
      await tester.tap(find.text(k).last);
      await tester.pump();
    }
    expect(find.text('56'), findsOneWidget);
    expect(find.text('7×8'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // let the toast timer finish
  });
}
