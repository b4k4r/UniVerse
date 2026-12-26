import 'package:flutter_test/flutter_test.dart';
import 'package:universe/core/utils/format.dart';
import 'package:universe/data/models/models.dart';

import '../helpers/fakes.dart';

void main() {
  tearDown(() => clock = DateTime.now);

  test('save assigns id, persists and survives reload', () async {
    final s = await memoryStore();
    final row = await s.save(T.tasks, {'title': 'Lab report', 'type': 'Assignment', 'done': false});
    expect(row['id'], isNotEmpty);
    expect(s.tasks.single.title, 'Lab report');
    await s.load(); // reload from SQLite
    expect(s.tasks.single.title, 'Lab report');
    expect(await s.db.pendingCount(), 1);
  });

  test('delete is a soft delete that hides the row', () async {
    final s = await memoryStore();
    final row = await s.save(T.subjects, {'name': 'Calculus', 'color': 'sage'});
    await s.delete(T.subjects, row['id']);
    expect(s.subjects, isEmpty);
    expect(s.subjectName(row['id']), 'General');
    await s.load();
    expect(s.subjects, isEmpty);
  });

  test('upcoming, remaining and subject helpers follow legacy rules', () async {
    final s = await memoryStore();
    final sub = await s.save(T.subjects, {'name': 'Electronics', 'color': 'peach'});
    await s.save(T.tasks, {'title': 'b', 'type': 'Quiz', 'due_date': '2026-12-30', 'done': false});
    await s.save(T.tasks, {'title': 'a', 'type': 'Quiz', 'due_date': '2026-12-27', 'done': false});
    await s.save(T.tasks, {'title': 'undated', 'type': 'Exam', 'done': false});
    await s.save(T.tasks, {'title': 'done', 'type': 'Quiz', 'due_date': '2026-12-01', 'done': true});
    expect(s.upcoming().map((t) => t.title), ['a', 'b', 'undated']);
    expect(s.remaining('Quiz'), 2);
    expect(s.subjectColor(sub['id']), 'peach');
    expect(s.subjectColor(null), 'lav');
  });

  test('classesOn sorts by start time', () async {
    final s = await memoryStore();
    await s.save(T.classes, {'weekday': 2, 'start_time': '11:00', 'end_time': '12:00'});
    await s.save(T.classes, {'weekday': 2, 'start_time': '09:00', 'end_time': '10:00'});
    await s.save(T.classes, {'weekday': 3, 'start_time': '08:00', 'end_time': '09:00'});
    expect(s.classesOn('Tue').map((c) => c.start), ['09:00', '11:00']);
  });

  test('budget falls back to default budget', () async {
    final s = await memoryStore();
    await s.saveProfile({
      'prefs': {'default_budget': 15000},
    });
    expect(s.budgetFor('2026-12'), 15000);
    await s.save(T.budgets, {'month': '2026-12', 'amount': 9000});
    expect(s.budgetFor('2026-12'), 9000);
    expect(s.budgetFor('2027-01'), 15000);
  });
}
