import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:universe/app/session_state.dart';
import 'package:universe/core/utils/format.dart';
import 'package:universe/core/widgets/dialogs.dart';
import 'package:universe/data/files/upload_rules.dart';
import 'package:universe/data/models/models.dart';
import 'package:universe/features/notifications/reminders.dart';

import '../helpers/fakes.dart';
import '../helpers/harness.dart';

PickedFile picked(String name, String mime, int size) =>
    PickedFile(name: name, mime: mime, size: size, read: () async => Uint8List(size));

void main() {
  group('calculator (arithmetic port)', () {
    num ev(String s) => Calculator.evaluate(s);
    test('precedence, power, percent, sqrt', () {
      expect(ev('2+3*4'), 14);
      expect(ev('2^3^2'), 512); // right-associative
      expect(ev('50%'), .5);
      expect(ev('√16+1'), 5);
      expect(ev('-(2+3)*2'), -10);
      expect(ev('0.1+0.2'), .3); // toPrecision(12)
    });
    test('errors', () {
      expect(() => ev('2+'), throwsFormatException);
      expect(() => ev('(2'), throwsFormatException);
      expect(() => ev('1/0'), throwsFormatException);
      expect(() => ev('abc'), throwsFormatException);
    });
  });

  group('games', () {
    test('tic-tac-toe win and draw', () async {
      final g = SessionState(await memoryStore()).games..start('ttt');
      for (final i in [0, 3, 1, 4, 2]) {
        g.tttPlay(i);
      }
      expect(g.tttWinner, 'X wins!');
      g.start('ttt');
      for (final i in [0, 1, 2, 4, 3, 5, 7, 6, 8]) {
        g.tttPlay(i);
      }
      expect(g.tttWinner, 'Draw!');
    });
    test('sudoku check accepts the solution only', () async {
      final g = SessionState(await memoryStore()).games..start('sudoku');
      expect(g.sudokuSolved(), isFalse);
      const sol = [1, 2, 3, 4, 3, 4, 1, 2, 2, 1, 4, 3, 4, 3, 2, 1];
      for (var i = 0; i < 16; i++) {
        g.sudokuSet(i, '${sol[i]}');
      }
      expect(g.sudokuSolved(), isTrue);
    });
    test('quiz scoring and word scramble', () async {
      final g = SessionState(await memoryStore()).games..start('quiz');
      g.answerQuiz(1); // Mars — correct
      g.answerQuiz(0); // ignored, already answered
      expect(g.quizScore, 1);
      expect(g.wordCheck('study'), isTrue);
      expect(g.wordCheck('nope'), isFalse);
    });
  });

  group('focus timer', () {
    tearDown(() => clock = DateTime.now);
    test('completing a focus session records it', () async {
      final store = await memoryStore();
      final t = SessionState(store).timer;
      var now = DateTime(2026, 12, 26, 10);
      clock = () => now;
      expect(t.setCustom('1'), isNull);
      t.toggle();
      now = now.add(const Duration(seconds: 61));
      t.tick();
      expect(t.running, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(store.sessions.single.minutes, 1);
      expect(toastMessage.value, 'Focus session complete!');
      t.reset();
    });
    test('custom duration validation', () async {
      final t = SessionState(await memoryStore()).timer;
      expect(t.setCustom('0'), 'Choose 1–180 whole minutes.');
      expect(t.setCustom('2.5'), 'Choose 1–180 whole minutes.');
      expect(t.setCustom('181'), 'Choose 1–180 whole minutes.');
    });
  });

  group('prepareUpload (upload rules port)', () {
    test('rejects wrong types with legacy messages', () async {
      final c = FakeCodec();
      expect(
        () => prepareUpload(picked('a.pdf', 'application/pdf', 10), 'memories', c),
        throwsA(isA<UserError>().having((e) => e.message, 'm', 'Use a JPG, PNG or WebP image.')),
      );
      expect(
        () => prepareUpload(picked('a.doc', 'application/msword', 10), 'notes', c),
        throwsA(
          isA<UserError>().having((e) => e.message, 'm', 'Use a JPG, PNG or WebP image, PDF or plain text file.'),
        ),
      );
      expect(
        () => prepareUpload(picked('a.pdf', 'application/pdf', 13 * 1024 * 1024), 'notes', c),
        throwsA(isA<UserError>().having((e) => e.message, 'm', 'PDF and text files must be 12 MB or smaller.')),
      );
    });
    test('PDF passes through unchanged', () async {
      final f = await prepareUpload(picked('notes.pdf', 'application/pdf', 1000), 'notes', FakeCodec());
      expect(f.mime, 'application/pdf');
      expect(f.size, 1000);
    });
    test('profile photo scaled to 512px and compressed under target', () async {
      final c = FakeCodec(width: 4000, height: 3000, bytesPerPixelAtQ1: 2);
      final f = await prepareUpload(picked('me.jpg', 'image/jpeg', 3000000), 'profile', c);
      expect(c.calls.first.w, 512);
      expect(c.calls.first.h, 384);
      expect(f.name, 'me.webp');
      expect(f.mime, 'image/webp');
      expect(f.size, lessThanOrEqualTo(350 * 1024));
    });
    test('note images keep high quality and max 2800px', () async {
      final c = FakeCodec(width: 6000, height: 4000, bytesPerPixelAtQ1: .1);
      await prepareUpload(picked('board.png', 'image/png', 9000000), 'notes', c);
      expect(c.calls.single.w, 2800);
      expect(c.calls.single.q, .94);
    });
  });

  group('reminders plan', () {
    test('tasks/events at 8 AM, classes 30 min before, prefs respected', () async {
      final s = await memoryStore();
      final now = DateTime(2026, 12, 26, 7, 0); // Saturday 7 AM
      await s.save(T.tasks, {'title': 'Essay', 'type': 'Assignment', 'due_date': '2026-12-28', 'done': false});
      await s.save(T.tasks, {'title': 'Done one', 'type': 'Quiz', 'due_date': '2026-12-28', 'done': true});
      await s.save(T.events, {'title': 'Fair', 'event_date': '2026-12-26', 'location': 'Hall'});
      await s.save(T.classes, {'weekday': 1, 'start_time': '09:00', 'end_time': '10:00'});
      final plan = planReminders(s, now);
      expect(plan.map((r) => r.body), ['Event today: Fair', 'Due today: Essay', 'General starts at 9:00 AM']);
      expect(plan[0].when, DateTime(2026, 12, 26, 8));
      expect(plan[2].when, DateTime(2026, 12, 28, 8, 30));
      expect(plan[2].weekly, isTrue);
      await s.saveProfile({
        'prefs': {
          'notifications': {'tasks': false, 'events': false},
        },
      });
      expect(planReminders(s, now), isEmpty);
    });
    test('item due today after 8 AM is reminded shortly', () async {
      final s = await memoryStore();
      final now = DateTime(2026, 12, 26, 15, 0);
      await s.save(T.tasks, {'title': 'Late', 'type': 'Quiz', 'due_date': '2026-12-26', 'done': false});
      expect(planReminders(s, now).single.when, now.add(const Duration(minutes: 1)));
    });
    test('a reminder booked today is not repeated when re-planned later', () async {
      final s = await memoryStore();
      await s.save(T.tasks, {'title': 'Late', 'type': 'Quiz', 'due_date': '2026-12-26', 'done': false});
      final first = planReminders(s, DateTime(2026, 12, 26, 15, 0)).single;
      final later = DateTime(2026, 12, 26, 16, 0);
      expect(planReminders(s, later, bookedToday: {first.key}), isEmpty);
      // An 8 AM reminder booked the evening before is also done once 8 AM passed.
      expect(planReminders(s, DateTime(2026, 12, 26, 9, 0), bookedToday: {first.key}), isEmpty);
    });
  });
}
